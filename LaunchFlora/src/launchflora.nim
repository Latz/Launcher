## LaunchFlora: programs as leaves of a tree, the more and the more recently used the larger and the higher.
## A key focuses or starts the program. At rest only RegisterHotKey, a WinEvent hook and GetMessage (0 % CPU).
import std/[os, sequtils, times]
import winim/lean
import config, flora, language, ornaments, render
import ../../core/[app_shell, dpi_window, overlay_renderer, state_machine, theme, windows_apps]

const
  AnimationTimer = 1
  DebounceTimer = 2
  BloomSeconds = 0.16

var
  cfg: Config
  view: View                       # usage data and what is shown of it
  hwnd: HWND
  monitor: MonitorMetrics          # its dpi is reduced if the tree would not fit on the screen, see place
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
  ## Computes the layout, then position and glass; covers the work area of the monitor under the cursor.
  let now = getTime().toUnix
  let ranking = visibleIndices(view.entries, now, cfg.halfLifeHours, cfg.maxSprouts)
  if view.entries.assignKeys(ranking): saveUsage(usagePath(), view.entries)
  view.leaves = generateTreeLayout(view.entries, ranking, now, cfg.halfLifeHours)
  monitor = queryMonitorForCursor()
  let workArea = monitor.workPx
  view.ornaments = growOrnaments(view.leaves)
  monitor.shrinkToFit(neededWidth(view), neededHeight(view))
  let bounds: WindowBounds = (workArea.left, workArea.top, workArea.right - workArea.left, workArea.bottom - workArea.top)
  view.width = monitor.scaleToDip(bounds.width.float32)
  view.height = monitor.scaleToDip(bounds.height.float32)
  if refreshGlass: captureGlass(bounds.x, bounds.y, bounds.width, bounds.height, radius = 1)
  moveOverlay(hwnd, bounds)

proc selectBest() =
  ## Largest leaf = highest vitality.
  view.selected = 0
  for leafIndex, leaf in view.leaves:
    if leaf.radius > view.leaves[view.selected].radius: view.selected = leafIndex

proc open() =
  if overlay.state != osHidden: return
  # Take over a program whose debounce time has not passed yet.
  if KillTimer(hwnd, DebounceTimer) != 0: recordForeground()
  view.dark = cfg.theme.isDark
  view.solid = not transparencyEnabled()
  view.hotkey = cfg.hotkey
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
  if overlay.fade(view.progress, clock.tick() / BloomSeconds): redraw()
  else:
    releaseGlass()
    trimWorkingSet()

proc openLeaf(leafIndex: int, forceNew = false) =
  if leafIndex notin 0 ..< view.leaves.len: return
  let entry = view.entries[view.leaves[leafIndex].entryIndex]
  close()
  countUse(entry.path, entry.name)
  useTracker.launchedPath = entry.path
  focusOrStart(entry.path, entry.args, entry.workdir, forceNew)

proc openByKey(key: char) =
  for leafIndex, leaf in view.leaves:
    if view.entries[leaf.entryIndex].customKey == $key:
      openLeaf(leafIndex)
      return

proc select(leafIndex: int) =
  if leafIndex == view.selected or leafIndex notin 0 ..< view.leaves.len: return
  view.selected = leafIndex
  redraw()

proc selectNeighbour(directionX, directionY: int) =
  if view.leaves.len > 0: select(view.leaves.neighbour(view.selected, directionX, directionY))

proc removeSelected() =
  if view.leaves.len == 0: return
  view.entries.delete view.leaves[view.selected].entryIndex
  saveUsage(usagePath(), view.entries)
  place(refreshGlass = false)                      # the open overlay would end up in its own backdrop
  view.selected = clamp(view.selected, 0, max(0, view.leaves.high))
  redraw()

proc onKey(virtualKey: int, isRepeat: bool) =
  if not overlay.isInteractive: return
  # Holding a key must not remove several entries; also keeps the G of a held Alt+G from starting something.
  if isRepeat and virtualKey notin [VK_LEFT, VK_RIGHT, VK_UP, VK_DOWN, VK_TAB]: return
  let shiftHeld = GetKeyState(VK_SHIFT) < 0
  case virtualKey
  of VK_LEFT: selectNeighbour(-1, 0)
  of VK_RIGHT: selectNeighbour(1, 0)
  of VK_UP: selectNeighbour(0, -1)
  of VK_DOWN: selectNeighbour(0, 1)
  of VK_TAB:
    if view.leaves.len > 0:
      select((view.selected + (if shiftHeld: view.leaves.len - 1 else: 1)) mod view.leaves.len)
  of VK_ESCAPE: close()
  of VK_RETURN: openLeaf(view.selected, forceNew = shiftHeld)
  of VK_DELETE: removeSelected()
  of 0x30 .. 0x39, 0x41 .. 0x5A: openByKey(chr(virtualKey))
  of VK_NUMPAD0 .. VK_NUMPAD9: openByKey(chr(virtualKey - VK_NUMPAD0 + ord('0')))
  else: discard

proc leafUnder(position: LPARAM): int =
  let (x, y) = monitor.toDip(position)
  view.leafAtPoint(x, y)

proc onMouseMove(position: LPARAM) =
  if not overlay.isInteractive or not mouseMoved(mousePosition): return
  select(leafUnder(position))

proc onClick(position: LPARAM, action: UINT) =
  if not overlay.isInteractive: return
  let leafIndex = leafUnder(position)
  if leafIndex >= 0:
    openLeaf(leafIndex, forceNew = action == WM_MBUTTONUP or GetKeyState(VK_SHIFT) < 0)
  else: close()                                   # the desktop shines through everywhere else, so it acts like outside

# --- Program -----------------------------------------------------------------------

proc applyConfig() =
  applyLanguage(loadConfig().cfg.language)          # before the real loading: its warnings are texts as well
  let (loaded, error) = loadConfig()
  reportConfigProblems(configPath(), error, loaded.warnings)
  cfg = loaded
  if view.entries.len == 0:
    # Not every Windows version has all of the default programs.
    view.entries = cfg.seedItems.filterIt(not it.path.isAbsolute or fileExists(it.path))
  for entryIndex in visibleIndices(view.entries, getTime().toUnix, cfg.halfLifeHours, cfg.maxSprouts):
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
  of WM_LBUTTONUP, WM_MBUTTONUP: onClick(lParam, msg)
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
  if not acquireSingleInstance("LaunchFlora.SingleInstance"):
    warnAlreadyRunning("LaunchFlora")
    return
  initRenderer()
  hwnd = startShell("LaunchFlora", wndProc, perPixelAlpha = false)
  overlay = initController(hwnd, AnimationTimer)
  view.entries = loadUsage(usagePath())
  applyConfig()
  trimWorkingSet()
  runMessageLoop()

main()
