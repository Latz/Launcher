## LaunchGridMini: nine programs, laid out like the numpad. The hotkey opens the grid, a digit focuses or starts the
## program on that key. At rest only RegisterHotKey and GetMessage (0 % CPU).
from std/strutils import cmpIgnoreCase
import winim/lean
import config, language, numpad, render
import ../../core/[app_shell, dpi_window, focus, launch_exec, overlay_renderer, state_machine, theme, windows_apps]

const
  AnimationTimer = 1
  FadeSeconds = 0.1
  HomeDigit = 5                    # where the hand rests on the numpad

var
  cfg: Config
  view: View
  hwnd: HWND
  monitor: MonitorMetrics
  overlay: OverlayController
  clock: FrameClock
  mousePosition: POINT             # see onMouseMove
  programPaths: array[1 .. 9, string]   # what a running window of the slot reports as its path
  staysOpen: bool                  # closeOnLaunch = false: the next loss of focus comes from our own launch

# --- Overlay -----------------------------------------------------------------------

proc redraw() = draw(hwnd, monitor.dpi, view)

proc place() =
  ## Size, position and glass; centred on the monitor under the cursor.
  monitor = queryMonitorForCursor()
  monitor.shrinkToFit(WindowWidth, WindowHeight)
  let bounds = monitor.centredBounds(WindowWidth, WindowHeight)
  captureGlass(bounds.x, bounds.y, bounds.width, bounds.height)
  moveOverlay(hwnd, bounds)

proc markRunning() =
  ## One pass over all program windows instead of one per slot.
  var openPaths: seq[string]
  discard findWindow(proc (window: HWND): bool =
    openPaths.add appPathOf(window)
    false, hwnd)
  for digit, programPath in programPaths:
    view.running[digit] = false
    for openPath in openPaths:
      if programPath.len > 0 and cmpIgnoreCase(openPath, programPath) == 0: view.running[digit] = true

proc open() =
  if overlay.state != osHidden: return
  view.dark = cfg.theme.isDark
  view.solid = not transparencyEnabled()
  view.progress = 0
  view.selected = HomeDigit
  staysOpen = false
  markRunning()
  setOverlayAlpha(hwnd, 0)
  place()
  GetCursorPos(mousePosition.addr)
  redraw()
  showAndFocus(hwnd)
  clock = initClock()
  discard overlay.beginOpen()

proc close() =
  if overlay.beginClose():
    discard clock.tick()             # the clock stood still while no timer was running

proc animate() =
  if overlay.fade(view.progress, clock.tick() / FadeSeconds): redraw()
  else:
    releaseGlass()
    trimWorkingSet()

# --- Actions -----------------------------------------------------------------------

proc openConfig() =
  close()
  openConfigFile(configPath())

proc openSlot(digit: int, forceNew: bool) =
  let slot = view.slots[digit]
  if slot.path.len == 0: return
  if cfg.closeOnLaunch: close() else: staysOpen = true
  focusOrStart(slot.path, slot.args, slot.workdir, forceNew, windowPath = programPaths[digit])

proc press(digit: int, forceNew: bool) =
  ## Same effect for key and click; NoDigit does nothing.
  if digit == 0: openConfig()
  elif digit in 1 .. 9: openSlot(digit, forceNew)

proc select(digit: int) =
  if digit notin 1 .. 9 or digit == view.selected: return
  view.selected = digit
  redraw()

proc onKey(virtualKey: int, isExtended, isRepeat: bool) =
  if not overlay.isInteractive: return
  let digit = keyToDigit(virtualKey, isExtended)
  # A digit of the hotkey itself (e.g. Alt+1) is still held and repeats; that must not start anything.
  if isRepeat and (digit != NoDigit or virtualKey notin [VK_LEFT, VK_RIGHT, VK_UP, VK_DOWN]): return
  let shiftHeld = GetKeyState(VK_SHIFT) < 0
  if digit != NoDigit:
    # Shift+numpad with NumLock on: Windows sends the navigation key and pretends that Shift was released.
    let hiddenShift = isNumpadNavigation(virtualKey, isExtended) and (GetKeyState(VK_NUMLOCK) and 1) != 0
    press(digit, forceNew = shiftHeld or hiddenShift)
    return
  case virtualKey
  of VK_LEFT: select(neighbour(view.selected, -1, 0))
  of VK_RIGHT: select(neighbour(view.selected, 1, 0))
  of VK_UP: select(neighbour(view.selected, 0, -1))
  of VK_DOWN: select(neighbour(view.selected, 0, 1))
  of VK_RETURN: openSlot(view.selected, forceNew = shiftHeld)
  of VK_ESCAPE: close()
  else: discard

proc onMouseMove(position: LPARAM) =
  if not overlay.isInteractive or not mouseMoved(mousePosition): return
  let (x, y) = monitor.toDip(position)
  select(digitAtPoint(x, y))

proc onClick(position: LPARAM, forceNew: bool) =
  if not overlay.isInteractive: return
  let (x, y) = monitor.toDip(position)
  if insidePanel(x, y): press(digitAtPoint(x, y), forceNew)
  else: close()                                     # transparent rim: looks like outside, so it acts like it

# --- Program -----------------------------------------------------------------------

proc applyConfig() =
  applyLanguage(loadConfig().cfg.language)          # before the real loading: its warnings are texts as well
  let (loaded, error) = loadConfig()
  reportConfigProblems(configPath(), error, loaded.warnings)
  cfg = loaded
  view.slots = cfg.slots
  view.showSubtitles = cfg.showSubtitles
  proc located(path: string): string =
    ## Full path for names such as msedge.exe; URIs and shell items stay as they are.
    result = resolvePath(path)
    if result.len == 0: result = path
  for digit, slot in cfg.slots:
    let slotPath = located(slot.path)
    programPaths[digit] = resolveShortcutOrPath(slotPath).path      # a window reports the exe, not the .lnk
    view.iconSources[digit] = if slot.icon.len > 0: located(slot.icon) else: slotPath
  loadIcons(view)
  discard applyHotkey(cfg.hotkey, configPath())

proc wndProc(windowHandle: HWND, msg: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_HOTKEY:
    if overlay.state == osHidden: open() else: close()
  of WM_KEYDOWN, WM_SYSKEYDOWN:                     # SYS: Alt from the hotkey is still held
    if msg == WM_SYSKEYDOWN and wParam == VK_F4: close()
    else: onKey(int wParam, isExtended = (lParam and (1 shl 24)) != 0, isRepeat = (lParam and (1 shl 30)) != 0)
  of WM_MOUSEMOVE: onMouseMove(lParam)
  of WM_LBUTTONUP, WM_MBUTTONUP: onClick(lParam, forceNew = msg == WM_MBUTTONUP)
  of WM_TIMER: animate()
  of WM_ACTIVATE:
    if LOWORD(wParam) == WA_INACTIVE:               # click outside, Alt+Tab, or the program we just opened
      if staysOpen: staysOpen = false else: close()
  of WM_PAINT:
    finishPaint(windowHandle)
    if overlay.state != osHidden: redraw()
  of WM_APP_TRAY:
    if isTrayClick(lParam): showProgramMenu(configPath(), cfg.hotkey, applyConfig)
  of WM_DESTROY:
    closeGraphics()
    closeShell()
  else: return defaultMessage(windowHandle, msg, wParam, lParam)
  0

proc main() =
  applyLanguage("auto")   # until the configuration is loaded; also decides the names in a new configuration file
  enablePerMonitorDpiV2()
  if not acquireSingleInstance("LaunchGridMini.SingleInstance"):
    warnAlreadyRunning("LaunchGridMini")
    return
  initRenderer()
  hwnd = startShell("LaunchGridMini", wndProc)
  overlay = initController(hwnd, AnimationTimer)
  applyConfig()
  trimWorkingSet()
  runMessageLoop()

main()
