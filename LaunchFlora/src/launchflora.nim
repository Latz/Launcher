## LaunchFlora: programs as leaves of a tree, the more and the more recently used the larger and the higher.
## A key focuses or starts the program. At rest only RegisterHotKey, a WinEvent hook and GetMessage (0 % CPU).
import std/[os, sequtils, strutils, times]
import winim/lean
import config, flora, ornaments, render
import ../../core/[dpi_window, focus, launch_exec, tray, hotkey_dialog, state_machine, theme, windows_apps]
from ../../core/hooks import installHotkey, removeHotkey
from ../../core/hotkey import parseHotkey, ok
from ../../core/icon_cache import ResolvedTarget
from ../../core/d2d_gfx import initCom

const
  WM_APP_TRAY = WM_APP + 1
  WM_APP_FAIL = WM_APP + 2
  MenuReload = 1
  MenuOpenConfig = 2
  MenuExit = 3
  MenuHotkey = 4
  HotkeyId = 1
  AnimationTimer = 1
  DebounceTimer = 2
  BloomSeconds = 0.16
  MaxFrameRetries = 10             # see recordForeground

var
  cfg: Config
  view: View                       # usage data and what is shown of it
  hwnd: HWND
  monitor: MonitorMetrics          # its dpi is reduced if the tree would not fit on the screen, see place
  overlay: OverlayController
  clock: FrameClock
  trayIcon: Tray
  windowSize: tuple[width, height: int32]
  mousePosition: POINT             # screen pixels
  lastCountedPath: string          # coming back to the same program is not a new use
  launchedPath: string             # opened and counted by us; its window coming to the front is not a second use
  frameRetries: int
  lastStartedPath: string          # for the error message from the worker thread

proc warn(text: string) =
  MessageBoxW(0, +$text, L"LaunchFlora", MB_ICONWARNING or MB_SETFOREGROUND)

# --- Recording ---------------------------------------------------------------------

proc countUse(path, name: string) =
  view.entries.recordUse(path, name, getTime().toUnix, cfg.halfLifeHours)
  saveUsage(view.entries)

proc recordForeground() =
  ## Counts the program in front, unless it is filtered or was the last one counted already.
  KillTimer(hwnd, DebounceTimer)
  let window = GetForegroundWindow()
  if window == 0 or window == hwnd: return
  let exeName = exeNameOf(window)
  # A starting Store app first shows an empty frame; the app moves in seconds later without another event.
  # Look again a limited number of times.
  if cmpIgnoreCase(exeName, FrameHostExe) == 0 and frameRetries < MaxFrameRetries:
    inc frameRetries
    SetTimer(hwnd, DebounceTimer, UINT max(cfg.debounceMs, 300), nil)
    return
  frameRetries = 0
  if exeName.len == 0 or exeName.toLowerAscii in cfg.ignoreProcesses or not isAppWindow(window, owned = true) or
     titleOf(window).strip.len == 0: return
  let path = appPathOf(window)
  if path.len == 0: return
  # While a program starts, the previous one is in front again for a moment: the launched path has to wait until then.
  let countedAlready = sameApp(path, lastCountedPath) or sameApp(path, launchedPath)
  if sameApp(path, launchedPath): launchedPath = ""
  lastCountedPath = path
  if countedAlready: return
  preloadIcon(path)
  countUse(path, displayNameOf(path))

# --- Overlay -----------------------------------------------------------------------

proc redraw() = draw(hwnd, windowSize.width, windowSize.height, monitor.dpi, view)

proc place(refreshGlass = true) =
  ## Computes the layout, then position and glass; covers the work area of the monitor under the cursor.
  let now = getTime().toUnix
  let ranking = visibleIndices(view.entries, now, cfg.halfLifeHours, cfg.maxSprouts)
  if view.entries.assignKeys(ranking): saveUsage(view.entries)
  view.leaves = generateTreeLayout(view.entries, ranking, now, cfg.halfLifeHours)
  monitor = queryMonitorForCursor()
  let workArea = monitor.workPx
  view.ornaments = growOrnaments(view.leaves)
  windowSize = (workArea.right - workArea.left, workArea.bottom - workArea.top)
  let fittingScale = min(monitor.scaleToDip(windowSize.width.float32) / neededWidth(view),
                         monitor.scaleToDip(windowSize.height.float32) / neededHeight(view))
  # A lower dpi shrinks drawing and hit test alike.
  if fittingScale < 1: monitor.dpi = int32(monitor.dpi.float * fittingScale)
  view.width = monitor.scaleToDip(windowSize.width.float32)
  view.height = monitor.scaleToDip(windowSize.height.float32)
  if refreshGlass: captureGlass(workArea.left, workArea.top, windowSize.width, windowSize.height)
  SetWindowPos(hwnd, HWND_TOPMOST, workArea.left, workArea.top, windowSize.width, windowSize.height, SWP_NOACTIVATE)

proc selectBest() =
  ## Largest leaf = highest vitality.
  view.selected = 0
  for leafIndex, leaf in view.leaves:
    if leaf.radius > view.leaves[view.selected].radius: view.selected = leafIndex

proc open() =
  if overlay.state != osHidden: return
  # Take over a program whose debounce time has not passed yet.
  if KillTimer(hwnd, DebounceTimer) != 0: recordForeground()
  view.dark = if cfg.theme == themeAuto: systemDark() else: cfg.theme == themeDark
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
  let step = clock.tick() / BloomSeconds
  if overlay.state == osClosing:
    view.progress = max(0.0, view.progress - step)
    if view.progress == 0:
      overlay.finishClose()
      setOverlayAlpha(hwnd, 0)
      ShowWindow(hwnd, SW_HIDE)
      releaseGlass()
      trimWorkingSet()
      return
  else:
    view.progress = min(1.0, view.progress + step)
    if view.progress == 1: overlay.settleOpen()
  setOverlayAlpha(hwnd, byte(view.progress * 255))
  redraw()

proc isInteractive(): bool = overlay.state in {osOpening, osActive}

proc openLeaf(leafIndex: int, forceNew = false) =
  ## Brings the running program to the front; starts it if it is not running or `forceNew` is set.
  if leafIndex notin 0 ..< view.leaves.len: return
  let entry = view.entries[view.leaves[leafIndex].entryIndex]
  let runningWindow = if forceNew: 0 else: findWindow(proc (window: HWND): bool = sameApp(appPathOf(window), entry.path), hwnd)
  close()
  countUse(entry.path, entry.name)
  launchedPath = entry.path
  if runningWindow != 0:
    discard activate(runningWindow)
    return
  lastStartedPath = entry.path
  let workingDirectory = if entry.workdir.len > 0: entry.workdir else: defaultWorkdir(entry.path)
  if not executeTargetAsync(hwnd, ResolvedTarget(path: entry.path, args: entry.args, workdir: workingDirectory), lvOpenNormal,
                            WM_APP_FAIL, trimIfHidden = true):
    trayIcon.balloon("LaunchFlora", "Start fehlgeschlagen: " & entry.path)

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
  saveUsage(view.entries)
  place(refreshGlass = false)                      # the open overlay would end up in its own backdrop
  view.selected = clamp(view.selected, 0, max(0, view.leaves.high))
  redraw()

proc onKey(virtualKey: int, isRepeat: bool) =
  if not isInteractive(): return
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
  let x = monitor.scaleToDip(GET_X_LPARAM(position).float32).float
  let y = monitor.scaleToDip(GET_Y_LPARAM(position).float32).float
  view.leafAtPoint(x, y)

proc onMouseMove(position: LPARAM) =
  ## Windows also sends this when a window appears below a resting cursor; that must not change the selection.
  var currentPosition: POINT
  GetCursorPos(currentPosition.addr)
  if not isInteractive() or (currentPosition.x == mousePosition.x and currentPosition.y == mousePosition.y): return
  mousePosition = currentPosition
  select(leafUnder(position))

proc onClick(position: LPARAM, action: UINT) =
  if not isInteractive(): return
  let leafIndex = leafUnder(position)
  if leafIndex >= 0:
    openLeaf(leafIndex, forceNew = action == WM_MBUTTONUP or GetKeyState(VK_SHIFT) < 0)
  else: close()                                   # the desktop shines through everywhere else, so it acts like outside

# --- Program -----------------------------------------------------------------------

proc applyConfig() =
  let (loaded, error) = loadConfig()
  if error.len > 0: warn(error)
  if loaded.warnings.len > 0: warn(configPath() & ":\n" & loaded.warnings.join("\n"))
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
  let parsedHotkey = parseHotkey(cfg.hotkey)
  if not parsedHotkey.ok: warn("Ungültiger Hotkey \"" & cfg.hotkey & "\" in " & configPath())
  elif not installHotkey(hwnd, HotkeyId, parsedHotkey):
    warn("Hotkey " & cfg.hotkey & " ist bereits belegt.\nAnderen Hotkey in " & configPath() & " eintragen und über das Tray-Menü neu laden.")

proc trayMenu() =
  case showMenu(hwnd, [(MenuHotkey, "Hotkey ändern …"), (MenuReload, "Konfiguration neu laden"), (MenuOpenConfig, "Konfiguration öffnen"),
                       (0, ""), (MenuExit, "Beenden")])
  of MenuHotkey:
    if changeHotkey(hwnd, HotkeyId, "LaunchFlora", configPath(), cfg.hotkey): applyConfig()
  of MenuReload: applyConfig()
  of MenuOpenConfig:
    if not shellRun(0, "open", configPath(), "", ""):      # no program registered for .json
      discard shellRun(0, "open", "notepad.exe", "\"" & configPath() & "\"", "")
  of MenuExit: DestroyWindow(hwnd)
  else: discard

proc wndProc(windowHandle: HWND, msg: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_HOTKEY:
    if overlay.state == osHidden: open() else: close()
  of WM_KEYDOWN, WM_SYSKEYDOWN:                     # SYS: Alt from the hotkey is still held
    if msg == WM_SYSKEYDOWN and wParam == VK_F4: close()
    else: onKey(int wParam, isRepeat = (lParam and (1 shl 30)) != 0)
  of WM_CHAR, WM_SYSCHAR: discard                   # no beep for Alt+letter
  of WM_SYSCOMMAND:
    if (wParam and 0xFFF0) == SC_KEYMENU: return 0  # otherwise releasing Alt opens the menu mode
    return DefWindowProcW(windowHandle, msg, wParam, lParam)
  of WM_MOUSEMOVE: onMouseMove(lParam)
  of WM_LBUTTONUP, WM_MBUTTONUP: onClick(lParam, msg)
  of WM_TIMER:
    if wParam == AnimationTimer: animate() else: recordForeground()
  of WM_ACTIVATE:
    if LOWORD(wParam) == WA_INACTIVE: close()       # click outside or Alt+Tab
  of WM_ERASEBKGND: return 1
  of WM_PAINT:
    finishPaint(windowHandle)
    if overlay.state != osHidden: redraw()
  of WM_APP_FAIL:
    launchedPath = ""
    trayIcon.balloon("LaunchFlora", "Start fehlgeschlagen (Fehler " & $wParam & "): " & lastStartedPath)
  of WM_APP_TRAY:
    if LOWORD(lParam) in [WORD WM_RBUTTONUP, WM_LBUTTONUP]: trayMenu()
  of WM_DESTROY:
    stopFocusHook()
    removeHotkey(windowHandle, HotkeyId)
    trayIcon.remove()
    closeRenderer()
    PostQuitMessage(0)
  else:
    if not trayIcon.onTaskbarCreated(msg):
      return DefWindowProcW(windowHandle, msg, wParam, lParam)
  0

proc main() =
  enablePerMonitorDpiV2()
  if not acquireSingleInstance("LaunchFlora.SingleInstance"):
    warn("LaunchFlora läuft bereits (Tray-Icon).")
    return
  initCom()
  initRenderer()
  hwnd = createOverlayWindow(GetModuleHandleW(nil), L"LaunchFlora", wndProc)
  doAssert hwnd != 0
  overlay = initController(hwnd, AnimationTimer)
  trayIcon = initTray(hwnd, WM_APP_TRAY, "LaunchFlora", appIcon())
  trayIcon.add()
  view.entries = loadUsage()
  applyConfig()
  trimWorkingSet()
  var message: MSG
  while GetMessageW(addr message, 0, 0, 0) > 0:
    TranslateMessage(addr message)
    DispatchMessageW(addr message)

main()
