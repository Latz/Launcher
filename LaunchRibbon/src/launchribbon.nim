## LaunchRibbon: programs on a curved ribbon that swells below the cursor. The hotkey opens it at the mouse pointer, a click
## or key focuses or starts the program. At rest only RegisterHotKey and GetMessage (0 % CPU).
from std/strutils import cmpIgnoreCase
import winim/lean
import config, language, ribbon, render
import ../../core/[app_shell, dpi_window, focus, launch_exec, overlay_renderer, spring, state_machine, theme, windows_apps]

const
  AnimationTimer = 1
  FadeSeconds = 0.1
  SpringSpeed = 65'f32               # the wave arrives within about 120 ms

var
  cfg: Config
  view: View
  hwnd: HWND
  monitor: MonitorMetrics
  overlay: OverlayController
  clock: FrameClock
  mousePosition: POINT               # see onMouseMove
  wheelRest: int
  waveSpring = Spring1D(omega: SpringSpeed)      # DIPs
  scrollSpring = Spring1D(omega: SpringSpeed)    # cards
  programPaths: seq[string]          # what a running window of the app reports as its path
  staysOpen: bool                    # closeOnLaunch = false: the next loss of focus comes from our own launch

# --- Overlay -----------------------------------------------------------------------

proc redraw() = draw(hwnd, monitor.dpi, view)

proc settledRibbon(): Ribbon =
  ## Where everything will be once the springs rest. Hit tests use this, so a moving card cannot be missed.
  result = view.ribbon
  (result.waveX, result.scroll, result.swell) = (waveSpring.target.float, scrollSpring.target.float, 1.0)

proc place() =
  ## Size, position and glass: the middle of the band at the cursor, moved inwards at the edges of the screen.
  monitor = queryMonitorForCursor()
  let workArea = monitor.workPx
  view.ribbon = Ribbon(appCount: view.apps.len, liftAmount: cfg.liftAmount, waveRadius: cfg.waveRadius)
  view.ribbon.visibleCount = fitVisibleCount(view.apps.len, cfg.maxVisibleItems, monitor.scaleToDip(float32(workArea.right - workArea.left)).float)
  let (width, height) = (monitor.dipToPx(windowWidth(view.ribbon)), monitor.dipToPx(windowHeight(view.ribbon)))
  let position = clampRectToWork(monitor.cursor.x - width div 2, monitor.cursor.y - monitor.dipToPx(baseline(view.ribbon)), width, height, workArea)
  captureGlass(position.x, position.y, width, height)
  moveOverlay(hwnd, (position.x, position.y, width, height))
  # The card below the cursor is focused from the first frame on.
  let cursorX = monitor.scaleToDip(float32(monitor.cursor.x - position.x)).float
  view.focused = nearestNode(view.ribbon, cursorX)
  let waveX = if view.focused < 0: windowWidth(view.ribbon) / 2 else: nodeX(view.ribbon, view.focused)
  waveSpring = Spring1D(pos: waveX.float32, target: waveX.float32, omega: SpringSpeed)
  scrollSpring = Spring1D(omega: SpringSpeed)
  view.ribbon.waveX = waveX
  mousePosition = monitor.cursor

proc markRunning() =
  ## One pass over all program windows instead of one per app; the topmost window of a program wins.
  for running in view.running.mitems: running = false
  discard findWindow(proc (window: HWND): bool =
    let windowPath = appPathOf(window)
    if windowPath.len > 0:
      for appIndex, programPath in programPaths:
        if not view.running[appIndex] and cmpIgnoreCase(windowPath, programPath) == 0:
          view.running[appIndex] = true
          view.windowTitles[appIndex] = titleOf(window)
    false, hwnd)

proc open() =
  if overlay.state != osHidden: return
  view.dark = cfg.theme.isDark
  view.solid = not transparencyEnabled()
  staysOpen = false
  wheelRest = 0
  markRunning()
  setOverlayAlpha(hwnd, 0)
  place()
  redraw()
  showAndFocus(hwnd)
  clock = initClock()
  discard overlay.beginOpen()

proc wakeTimer() =
  if not overlay.timerOn: discard clock.tick()   # the clock stood still while no timer was running
  overlay.startTimer()

proc close() =
  if overlay.isInteractive:
    wakeTimer()
    discard overlay.beginClose()

proc stepTo(spring: var Spring1D, seconds, positionTolerance: float32): bool =
  ## true once the spring rests exactly on its target.
  discard stepSpring(spring, seconds)
  result = isSettled(spring, positionTolerance, positionTolerance * 20)
  if result: (spring.pos, spring.vel) = (spring.target, 0'f32)

proc animate() =
  let seconds = clock.tick()
  let waveRests = waveSpring.stepTo(seconds, 0.3)
  let scrollRests = scrollSpring.stepTo(seconds, 0.003)
  view.ribbon.waveX = waveSpring.pos
  view.ribbon.scroll = scrollSpring.pos
  if not overlay.fade(view.ribbon.swell, seconds / FadeSeconds):
    releaseGlass()
    trimWorkingSet()
    return
  if overlay.state == osActive:
    if waveRests and scrollRests: overlay.stopTimer() else: overlay.startTimer()
  redraw()

# --- Actions -----------------------------------------------------------------------

proc openConfig() =
  close()
  openConfigFile(configPath())

proc openApp(appIndex: int, forceNew: bool) =
  if appIndex notin 0 .. view.apps.high: return
  let app = view.apps[appIndex]
  if cfg.closeOnLaunch: close() else: staysOpen = true
  focusOrStart(app.path, app.args, app.workdir, forceNew, windowPath = programPaths[appIndex])

proc moveFocus(step: int) =
  ## Keys and mouse wheel: the wave travels to the card, the band rolls if the card is not visible yet.
  if view.apps.len == 0: return
  view.focused = clamp(view.focused + step, 0, view.apps.high)
  scrollSpring.target = scrollToShow(settledRibbon(), view.focused).float32
  waveSpring.target = nodeX(settledRibbon(), view.focused).float32
  wakeTimer()

proc onKey(virtualKey: int, isRepeat: bool) =
  if not overlay.isInteractive: return
  if virtualKey == VK_LEFT: moveFocus(-1); return
  if virtualKey == VK_RIGHT: moveFocus(1); return
  if isRepeat: return                                # keys of the hotkey may still be held; they must not start anything
  let shiftHeld = GetKeyState(VK_SHIFT) < 0
  case virtualKey
  of VK_RETURN: openApp(view.focused, forceNew = shiftHeld)
  of VK_ESCAPE: close()
  of 0x30 .. 0x39, 0x41 .. 0x5A, VK_NUMPAD0 .. VK_NUMPAD9:
    let shortcut = chr(if virtualKey >= VK_NUMPAD0: virtualKey - VK_NUMPAD0 + 0x30 else: virtualKey)
    for appIndex, app in view.apps:
      if app.shortcut == shortcut: openApp(appIndex, forceNew = shiftHeld); return
  else: discard

proc onMouseMove(position: LPARAM) =
  if not overlay.isInteractive or view.apps.len == 0 or not mouseMoved(mousePosition): return
  let settled = settledRibbon()
  let x = monitor.toDip(position).x
  view.focused = nearestNode(settled, x)
  let firstVisible = settled.scroll.int
  waveSpring.target = clamp(x, nodeX(settled, firstVisible), nodeX(settled, firstVisible + settled.visibleCount - 1)).float32
  wakeTimer()

proc onClick(position: LPARAM, forceNew: bool) =
  if not overlay.isInteractive: return
  let (x, y) = monitor.toDip(position)
  let appIndex = nodeAtPoint(settledRibbon(), x, y)
  if appIndex >= 0: openApp(appIndex, forceNew)
  elif not insideBand(settledRibbon(), x, y): close()  # transparent rim: looks like outside, so it acts like it

# --- Program -----------------------------------------------------------------------

proc applyConfig() =
  applyLanguage(loadConfig().cfg.language)          # before the real loading: its warnings are texts as well
  let (loaded, error) = loadConfig()
  reportConfigProblems(configPath(), error, loaded.warnings)
  cfg = loaded
  view.apps = cfg.apps
  view.running = newSeq[bool](cfg.apps.len)
  view.windowTitles = newSeq[string](cfg.apps.len)
  view.iconSources = @[]
  programPaths = @[]
  for app in cfg.apps:
    var appPath = resolvePath(app.path)              # full path for names such as msedge.exe
    if appPath.len == 0: appPath = app.path          # URIs and shell items stay as they are
    programPaths.add resolveShortcutOrPath(appPath).path      # a window reports the exe, not the .lnk
    view.iconSources.add appPath
  loadIcons(view)
  discard applyHotkey(cfg.hotkey, configPath())

proc wndProc(windowHandle: HWND, msg: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_HOTKEY:
    if overlay.state == osHidden: open() else: close()
  of WM_KEYDOWN, WM_SYSKEYDOWN:                     # SYS: Alt from the hotkey is still held
    if msg == WM_SYSKEYDOWN and wParam == VK_F4: close()
    else: onKey(int wParam, isRepeat = (lParam and (1 shl 30)) != 0)
  of WM_MOUSEMOVE: onMouseMove(lParam)
  of WM_MOUSEWHEEL:
    let notches = accumulateWheel(wheelRest, GET_WHEEL_DELTA_WPARAM(wParam).int)
    if notches != 0 and overlay.isInteractive: moveFocus(-notches)
  of WM_LBUTTONUP: onClick(lParam, forceNew = (wParam and MK_SHIFT) != 0)
  of WM_MBUTTONUP: onClick(lParam, forceNew = true)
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
  if not acquireSingleInstance("LaunchRibbon.SingleInstance"):
    warnAlreadyRunning("LaunchRibbon")
    return
  initRenderer()
  hwnd = startShell("LaunchRibbon", wndProc)
  overlay = initController(hwnd, AnimationTimer)
  applyConfig()
  trimWorkingSet()
  runMessageLoop()

main()
