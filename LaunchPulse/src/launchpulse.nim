## LaunchPulse: programs as bubbles around a centre, the more and the more recently used the larger and the closer.
## A key focuses or starts the program. At rest only RegisterHotKey, a WinEvent hook and GetMessage (0 % CPU).
import std/times
import winim/lean
import config, language, pulse, render
import ../../core/[app_shell, dpi_window, overlay_renderer, state_machine, theme, windows_apps]

const
  AnimationTimer = 1
  DebounceTimer = 2
  FadeSeconds = 0.14

var
  cfg: Config
  view: View                       # usage data and what is shown of it
  hwnd: HWND
  monitor: MonitorMetrics          # its dpi is reduced if the cluster would not fit on the screen, see place
  overlay: OverlayController
  clock: FrameClock
  mousePosition: POINT             # screen pixels
  useTracker: UseTracker

# --- Recording ---------------------------------------------------------------------

proc countUse(path, name: string) =
  view.entries.recordUse(path, name, getTime().toUnix, cfg.halfLifeHours)
  saveUsage(usagePath(), view.entries)

proc recordForeground() =
  ## Counts the program in front, unless it is filtered or was the last one counted already.
  KillTimer(hwnd, DebounceTimer)
  let window = GetForegroundWindow()
  if window == 0 or window == hwnd: return
  let path = trackedProgram(window, cfg.debounceMs, cfg.ignoreProcesses).path
  if path.len == 0 or not useTracker.isNewUse(path): return
  preloadIcon(path)
  countUse(path, displayNameOf(path))

# --- Overlay -----------------------------------------------------------------------

proc redraw() = draw(hwnd, monitor.dpi, view)

proc place(refreshGlass = true) =
  ## Computes the layout, then size, position and glass; centred on the monitor under the cursor.
  let now = getTime().toUnix
  let ranking = visibleIndices(view.entries, now, cfg.halfLifeHours, cfg.maxBubbles)
  if view.entries.assignKeys(ranking): saveUsage(usagePath(), view.entries)
  view.bubbles = packCircles(view.entries, assignZones(view.entries, ranking, now, cfg.halfLifeHours))
  monitor = queryMonitorForCursor()
  monitor.shrinkToFit(windowWidth(view), windowHeight(view))
  let bounds = monitor.centredBounds(windowWidth(view), windowHeight(view))
  if refreshGlass: captureGlass(bounds.x, bounds.y, bounds.width, bounds.height)
  moveOverlay(hwnd, bounds)

proc selectBest() =
  ## Largest bubble = highest score.
  view.selected = 0
  for bubbleIndex, bubble in view.bubbles:
    if bubble.radius > view.bubbles[view.selected].radius: view.selected = bubbleIndex

proc open() =
  if overlay.state != osHidden: return
  # Take over a program whose debounce time has not passed yet.
  if KillTimer(hwnd, DebounceTimer) != 0: recordForeground()
  view.dark = cfg.theme.isDark
  view.solid = not transparencyEnabled()
  view.progress = 0
  setOverlayAlpha(hwnd, 0)
  place()
  selectBest()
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

proc openBubble(bubbleIndex: int, forceNew = false) =
  if bubbleIndex notin 0 ..< view.bubbles.len: return
  let entry = view.entries[view.bubbles[bubbleIndex].entryIndex]
  close()
  countUse(entry.path, entry.name)
  useTracker.launchedPath = entry.path
  focusOrStart(entry.path, entry.args, entry.workdir, forceNew)

proc openByKey(key: char) =
  for bubbleIndex, bubble in view.bubbles:
    if view.entries[bubble.entryIndex].customKey == $key:
      openBubble(bubbleIndex)
      return

proc select(bubbleIndex: int) =
  if bubbleIndex == view.selected or bubbleIndex notin 0 ..< view.bubbles.len: return
  view.selected = bubbleIndex
  redraw()

proc selectNeighbour(directionX, directionY: int) =
  if view.bubbles.len > 0: select(view.bubbles.neighbour(view.selected, directionX, directionY))

proc removeSelected() =
  if view.bubbles.len == 0: return
  view.entries.delete view.bubbles[view.selected].entryIndex
  saveUsage(usagePath(), view.entries)
  place(refreshGlass = false)                      # the open overlay would end up in its own backdrop
  view.selected = clamp(view.selected, 0, max(0, view.bubbles.high))
  redraw()

proc togglePin(bubbleIndex: int) =
  let entryIndex = view.bubbles[bubbleIndex].entryIndex
  view.entries[entryIndex].pinned = not view.entries[entryIndex].pinned
  saveUsage(usagePath(), view.entries)
  place(refreshGlass = false)  # the zone may have changed: keep the same program selected
  view.selected = 0
  for newIndex, bubble in view.bubbles:
    if bubble.entryIndex == entryIndex: view.selected = newIndex
  redraw()

proc onKey(virtualKey: int, isRepeat: bool) =
  if not overlay.isInteractive: return
  # Holding a key must not remove several entries; also keeps the P of a held Alt+P from starting something.
  if isRepeat and virtualKey notin [VK_LEFT, VK_RIGHT, VK_UP, VK_DOWN, VK_TAB]: return
  let shiftHeld = GetKeyState(VK_SHIFT) < 0
  case virtualKey
  of VK_LEFT: selectNeighbour(-1, 0)
  of VK_RIGHT: selectNeighbour(1, 0)
  of VK_UP: selectNeighbour(0, -1)
  of VK_DOWN: selectNeighbour(0, 1)
  of VK_TAB:
    if view.bubbles.len > 0:
      select((view.selected + (if shiftHeld: view.bubbles.len - 1 else: 1)) mod view.bubbles.len)
  of VK_ESCAPE: close()
  of VK_RETURN: openBubble(view.selected, forceNew = shiftHeld)
  of VK_DELETE: removeSelected()
  of 0x30 .. 0x39, 0x41 .. 0x5A: openByKey(chr(virtualKey))
  of VK_NUMPAD0 .. VK_NUMPAD9: openByKey(chr(virtualKey - VK_NUMPAD0 + ord('0')))
  else: discard

proc bubbleUnder(position: LPARAM): tuple[bubbleIndex: int, inside: bool] =
  let (x, y) = monitor.toDip(position)
  (view.bubbleAtPoint(x, y), view.insidePanel(x, y))

proc onMouseMove(position: LPARAM) =
  if not overlay.isInteractive or not mouseMoved(mousePosition): return
  select(bubbleUnder(position).bubbleIndex)

proc onClick(position: LPARAM, action: UINT) =
  if not overlay.isInteractive: return
  let (bubbleIndex, inside) = bubbleUnder(position)
  if bubbleIndex >= 0:
    if action == WM_RBUTTONUP: togglePin(bubbleIndex)
    else: openBubble(bubbleIndex, forceNew = action == WM_MBUTTONUP)
  elif not inside: close()                        # transparent corner: looks like outside, so it acts like it

# --- Program -----------------------------------------------------------------------

proc applyConfig() =
  let (loaded, error) = loadConfig()
  applyLanguage(loaded.language)
  reportConfigProblems(configPath(), error, loaded.warnings)
  cfg = loaded
  if view.entries.len == 0: view.entries = cfg.seedItems
  for entryIndex in visibleIndices(view.entries, getTime().toUnix, cfg.halfLifeHours, cfg.maxBubbles):
    preloadIcon(view.entries[entryIndex].path)
  if cfg.passiveTracking: startFocusHook(hwnd, DebounceTimer, cfg.debounceMs)
  else:
    stopFocusHook()
    KillTimer(hwnd, DebounceTimer)
  discard applyHotkey(cfg.hotkey, configPath())

proc wndProc(windowHandle: HWND, msg: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_HOTKEY:
    if overlay.state == osHidden: open() else: close()
  of WM_KEYDOWN, WM_SYSKEYDOWN:                     # SYS: Alt from the hotkey is still held
    if msg == WM_SYSKEYDOWN and wParam == VK_F4: close()
    else: onKey(int wParam, isRepeat = (lParam and (1 shl 30)) != 0)
  of WM_MOUSEMOVE: onMouseMove(lParam)
  of WM_LBUTTONUP, WM_MBUTTONUP, WM_RBUTTONUP: onClick(lParam, msg)
  of WM_TIMER:
    if wParam == AnimationTimer: animate() else: recordForeground()
  of WM_ACTIVATE:
    if LOWORD(wParam) == WA_INACTIVE: close()       # click outside or Alt+Tab
  of WM_PAINT:
    finishPaint(windowHandle)
    if overlay.state != osHidden: redraw()
  of WM_APP_FAIL:
    useTracker.launchedPath = ""
    return defaultMessage(windowHandle, msg, wParam, lParam)
  of WM_APP_TRAY:
    if isTrayClick(lParam): showProgramMenu(configPath(), cfg.hotkey, applyConfig)
  of WM_DESTROY:
    stopFocusHook()
    closeGraphics()
    closeShell()
  else: return defaultMessage(windowHandle, msg, wParam, lParam)
  0

proc main() =
  applyLanguage("auto")   # until the configuration is loaded; also decides the names in a new configuration file
  enablePerMonitorDpiV2()
  if not acquireSingleInstance("LaunchPulse.SingleInstance"):
    warnAlreadyRunning("LaunchPulse")
    return
  initRenderer()
  hwnd = startShell("LaunchPulse", wndProc)
  overlay = initController(hwnd, AnimationTimer)
  view.entries = loadUsage(usagePath())
  applyConfig()
  trimWorkingSet()
  runMessageLoop()

main()
