## LaunchStack: the most recently used programs as a stack of cards (last in, first out). The hotkey opens it,
## a digit focuses or starts the program. At rest only RegisterHotKey, a WinEvent hook and GetMessage (0 % CPU).
import std/times
import winim/lean
import config, language, render, stack
import ../../core/[app_shell, dpi_window, hooks, overlay_renderer, state_machine, theme, windows_apps]
from ../../core/spring import accumulateWheel

const
  AnimationTimer = 1
  DebounceTimer = 2
  FadeSeconds = 0.11

var
  cfg: Config
  view: View                       # stack and what is shown of it
  hwnd: HWND
  monitor: MonitorMetrics
  overlay: OverlayController
  clock: FrameClock
  wheelRemainder: int
  windowBeforeOpen: HWND           # returning to it after Esc does not count as a new use
  topInFront: bool                 # entry 0 is the program in use right now

# --- Recording ---------------------------------------------------------------------

proc touchTop() =
  ## The time shown is the end of use, not its beginning.
  if topInFront and view.entries.len > 0: view.entries[0].lastUsed = getTime().toUnix

proc recordForeground() =
  ## Puts the program in front on top of the stack, unless it is filtered.
  KillTimer(hwnd, DebounceTimer)
  let window = GetForegroundWindow()
  let returned = window == windowBeforeOpen
  windowBeforeOpen = 0
  if window == 0 or window == hwnd or returned: return
  touchTop()
  topInFront = false
  let (path, title) = trackedProgram(window, cfg.debounceMs, cfg.ignoreProcesses)
  if path.len == 0: return
  view.entries.push(StackEntry(path: path, name: displayNameOf(path), title: title, lastUsed: getTime().toUnix), cfg.maxItems)
  topInFront = true
  preloadIcon(path)
  saveHistory(view.entries)

# --- Overlay -----------------------------------------------------------------------

proc redraw() = draw(hwnd, monitor.dpi, view)

proc place() =
  ## Size for the current number of cards, centred on the monitor under the cursor.
  let workArea = monitor.workPx
  view.step = fitStep(view.entries.len, monitor.scaleToDip(float32(workArea.bottom - workArea.top)))
  moveOverlay(hwnd, monitor.centredBounds(WindowWidth, windowHeight(view.entries.len, view.step)))

proc open() =
  if overlay.state != osHidden: return
  # Take over a program whose debounce time has not passed yet, otherwise the stack would be one step behind.
  recordForeground()
  KillTimer(hwnd, DebounceTimer)
  touchTop()
  windowBeforeOpen = GetForegroundWindow()
  view.selected = initialSelection(view.entries, appPathOf(windowBeforeOpen))
  view.dark = cfg.theme.isDark
  view.solid = not transparencyEnabled()
  view.progress = 0
  wheelRemainder = 0
  monitor = queryMonitorForCursor()
  setOverlayAlpha(hwnd, 0)
  place()
  redraw()
  showAndFocus(hwnd)
  setMouseHook(MouseHookCfg(target: hwnd, wheelRedirect: true))   # wheel works wherever the cursor is
  clock = initClock()
  discard overlay.beginOpen()

proc close() =
  if overlay.beginClose():
    clearMouseHook()
    discard clock.tick()             # the clock stood still while no timer was running

proc animate() =
  if overlay.fade(view.progress, clock.tick() / FadeSeconds): redraw()
  else:
    trimWorkingSet()

proc openEntry(entryIndex: int, forceNew = false) =
  if entryIndex notin 0 ..< view.entries.len: return
  let entry = view.entries[entryIndex]
  close()
  focusOrStart(entry.path, entry.args, entry.workdir, forceNew)

proc select(entryIndex: int) =
  view.selected = clamp(entryIndex, 0, max(0, view.entries.high))
  redraw()

proc removeSelected() =
  if view.selected >= view.entries.len: return
  view.entries.delete view.selected
  if view.selected == 0: topInFront = false
  saveHistory(view.entries)
  place()
  select(view.selected)

proc onKey(virtualKey: int, isRepeat: bool) =
  if not overlay.isInteractive: return
  if isRepeat and virtualKey notin [VK_UP, VK_DOWN]: return   # holding a key must not delete several entries
  case virtualKey
  of VK_UP: select(view.selected - 1)
  of VK_DOWN: select(view.selected + 1)
  of VK_ESCAPE: close()
  of VK_RETURN: openEntry(view.selected, forceNew = GetKeyState(VK_SHIFT) < 0)
  of VK_DELETE, VK_BACK: removeSelected()
  of 0x30 .. 0x39: openEntry(digitToIndex(virtualKey - 0x30))
  of VK_NUMPAD0 .. VK_NUMPAD9: openEntry(digitToIndex(virtualKey - VK_NUMPAD0))
  else: discard

proc onClick(position: LPARAM, forceNew: bool) =
  if not overlay.isInteractive: return
  let (x, y) = monitor.toDip(position)
  let entryIndex = view.cardAt(x, y)
  if entryIndex >= 0: openEntry(entryIndex, forceNew)
  elif not view.insidePanel(x, y): close()    # transparent rim: looks like outside, so it acts like it

# --- Program -----------------------------------------------------------------------

proc applyConfig() =
  let (loaded, error) = loadConfig()
  applyLanguage(loaded.language)
  reportConfigProblems(configPath(), error, loaded.warnings)
  cfg = loaded
  if view.entries.len == 0: view.entries = cfg.seedItems
  if view.entries.len > cfg.maxItems: view.entries.setLen cfg.maxItems
  for entry in view.entries: preloadIcon(entry.path)
  startFocusHook(hwnd, DebounceTimer, cfg.debounceMs)
  discard applyHotkey(cfg.hotkey, configPath())

proc wndProc(windowHandle: HWND, msg: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_HOTKEY:
    if overlay.state == osHidden: open() else: close()
  of WM_KEYDOWN, WM_SYSKEYDOWN:                     # SYS: Alt from the hotkey is still held
    onKey(int wParam, isRepeat = (lParam and (1 shl 30)) != 0)
  of WM_MOUSEWHEEL:
    let notches = accumulateWheel(wheelRemainder, GET_WHEEL_DELTA_WPARAM(wParam).int)
    if notches != 0 and overlay.isInteractive: select(view.selected - notches)
  of WM_LBUTTONUP: onClick(lParam, forceNew = false)
  of WM_MBUTTONUP: onClick(lParam, forceNew = true)
  of WM_TIMER:
    if wParam == AnimationTimer: animate() else: recordForeground()
  of WM_ACTIVATE:
    if LOWORD(wParam) == WA_INACTIVE: close()       # click outside or Alt+Tab
  of WM_PAINT:
    finishPaint(windowHandle)
    if overlay.state != osHidden: redraw()
  of WM_APP_TRAY:
    if isTrayClick(lParam): showProgramMenu(configPath(), cfg.hotkey, applyConfig)
  of WM_DESTROY:
    stopFocusHook()
    clearMouseHook()
    closeGraphics()
    closeShell()
  else: return defaultMessage(windowHandle, msg, wParam, lParam)
  0

proc main() =
  applyLanguage("auto")   # until the configuration is loaded; also decides the names in a new configuration file
  enablePerMonitorDpiV2()
  if not acquireSingleInstance("LaunchStack.SingleInstance"):
    warnAlreadyRunning("LaunchStack")
    return
  initRenderer()
  hwnd = startShell("LaunchStack", wndProc)
  overlay = initController(hwnd, AnimationTimer)
  view.entries = loadHistory()
  applyConfig()
  trimWorkingSet()
  runMessageLoop()

main()
