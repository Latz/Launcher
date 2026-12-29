## LaunchGridMini: nine programs, laid out like the numpad. The hotkey opens the grid, a digit focuses or starts the
## program on that key. At rest only RegisterHotKey and GetMessage (0 % CPU).
import std/strutils
import winim/lean
import config, numpad, render
import ../../core/[dpi_window, focus, launch_exec, tray, hotkey_dialog, state_machine, theme, windows_apps]
from ../../core/hooks import installHotkey, removeHotkey
from ../../core/hotkey import parseHotkey, ok
from ../../core/icon_cache import ResolvedTarget, resolveShortcutOrPath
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
  FadeSeconds = 0.1
  HomeDigit = 5                    # where the hand rests on the numpad

var
  cfg: Config
  view: View
  hwnd: HWND
  monitor: MonitorMetrics
  windowSize: tuple[width, height: int32]
  overlay: OverlayController
  clock: FrameClock
  trayIcon: Tray
  mousePosition: POINT             # see onMouseMove
  programPaths: array[1 .. 9, string]   # what a running window of the slot reports as its path
  staysOpen: bool                  # closeOnLaunch = false: the next loss of focus comes from our own launch

proc warn(text: string) =
  MessageBoxW(0, +$text, L"LaunchGridMini", MB_ICONWARNING or MB_SETFOREGROUND)

# --- Overlay -----------------------------------------------------------------------

proc redraw() = draw(hwnd, windowSize.width, windowSize.height, monitor.dpi, view)

proc place() =
  ## Size, position and glass; centred on the monitor under the cursor.
  monitor = queryMonitorForCursor()
  let workArea = monitor.workPx
  let fittingScale = min(monitor.scaleToDip(float32(workArea.right - workArea.left)) / WindowWidth,
                         monitor.scaleToDip(float32(workArea.bottom - workArea.top)) / WindowHeight)
  # A lower dpi shrinks drawing, window and hit test alike.
  if fittingScale < 1: monitor.dpi = int32(monitor.dpi.float * fittingScale)
  windowSize = (monitor.dipToPx(WindowWidth), monitor.dipToPx(WindowHeight))
  let position = clampRectToWork((workArea.left + workArea.right - windowSize.width) div 2,
                                 (workArea.top + workArea.bottom - windowSize.height) div 2,
                                 windowSize.width, windowSize.height, workArea)
  captureGlass(position.x, position.y, windowSize.width, windowSize.height)
  SetWindowPos(hwnd, HWND_TOPMOST, position.x, position.y, windowSize.width, windowSize.height, SWP_NOACTIVATE)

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
  view.dark = if cfg.theme == themeAuto: systemDark() else: cfg.theme == themeDark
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
  let step = clock.tick() / FadeSeconds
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

# --- Actions -----------------------------------------------------------------------

proc openConfig() =
  close()
  if not shellRun(0, "open", configPath(), "", ""):      # no program registered for .json
    discard shellRun(0, "open", "notepad.exe", "\"" & configPath() & "\"", "")

proc openSlot(digit: int, forceNew: bool) =
  ## Brings the running program to the front; starts it if it is not running or `forceNew` is set.
  let slot = view.slots[digit]
  if slot.path.len == 0: return
  let programPath = programPaths[digit]
  let runningWindow = if forceNew: 0
                      else: findWindow(proc (window: HWND): bool = cmpIgnoreCase(appPathOf(window), programPath) == 0, hwnd)
  if cfg.closeOnLaunch: close() else: staysOpen = true
  if runningWindow != 0:
    discard activate(runningWindow)
    return
  let workingDirectory = if slot.workdir.len > 0: slot.workdir else: defaultWorkdir(slot.path)
  if not executeTargetAsync(hwnd, ResolvedTarget(path: slot.path, args: slot.args, workdir: workingDirectory), lvOpenNormal,
                            WM_APP_FAIL, tag = digit, trimIfHidden = true):
    trayIcon.balloon("LaunchGridMini", "Start fehlgeschlagen: " & slot.path)

proc press(digit: int, forceNew: bool) =
  ## Same effect for key and click; NoDigit does nothing.
  if digit == 0: openConfig()
  elif digit in 1 .. 9: openSlot(digit, forceNew)

proc select(digit: int) =
  if digit notin 1 .. 9 or digit == view.selected: return
  view.selected = digit
  redraw()

proc onKey(virtualKey: int, isExtended, isRepeat: bool) =
  if not isInteractive(): return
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

proc toDip(position: LPARAM): tuple[x, y: float] =
  (monitor.scaleToDip(GET_X_LPARAM(position).float32).float, monitor.scaleToDip(GET_Y_LPARAM(position).float32).float)

proc onMouseMove(position: LPARAM) =
  ## Windows also sends this when a window appears below a resting cursor; that must not change the selection.
  var currentPosition: POINT
  GetCursorPos(currentPosition.addr)
  if not isInteractive() or (currentPosition.x == mousePosition.x and currentPosition.y == mousePosition.y): return
  mousePosition = currentPosition
  let (x, y) = toDip(position)
  select(digitAtPoint(x, y))

proc onClick(position: LPARAM, forceNew: bool) =
  if not isInteractive(): return
  let (x, y) = toDip(position)
  if insidePanel(x, y): press(digitAtPoint(x, y), forceNew)
  else: close()                                     # transparent rim: looks like outside, so it acts like it

# --- Program -----------------------------------------------------------------------

proc applyConfig() =
  let (loaded, error) = loadConfig()
  if error.len > 0: warn(error)
  if loaded.warnings.len > 0: warn(configPath() & ":\n" & loaded.warnings.join("\n"))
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
  let parsedHotkey = parseHotkey(cfg.hotkey)
  if not parsedHotkey.ok: warn("Ungültiger Hotkey \"" & cfg.hotkey & "\" in " & configPath())
  elif not installHotkey(hwnd, HotkeyId, parsedHotkey):
    warn("Hotkey " & cfg.hotkey & " ist bereits belegt.\nAnderen Hotkey in " & configPath() & " eintragen und über das Tray-Menü neu laden.")

proc trayMenu() =
  case showMenu(hwnd, [(MenuHotkey, "Hotkey ändern …"), (MenuReload, "Konfiguration neu laden"), (MenuOpenConfig, "Konfiguration öffnen"),
                       (0, ""), (MenuExit, "Beenden")])
  of MenuHotkey:
    if changeHotkey(hwnd, HotkeyId, "LaunchGridMini", configPath(), cfg.hotkey): applyConfig()
  of MenuReload: applyConfig()
  of MenuOpenConfig: openConfig()
  of MenuExit: DestroyWindow(hwnd)
  else: discard

proc wndProc(windowHandle: HWND, msg: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_HOTKEY:
    if overlay.state == osHidden: open() else: close()
  of WM_KEYDOWN, WM_SYSKEYDOWN:                     # SYS: Alt from the hotkey is still held
    if msg == WM_SYSKEYDOWN and wParam == VK_F4: close()
    else: onKey(int wParam, isExtended = (lParam and (1 shl 24)) != 0, isRepeat = (lParam and (1 shl 30)) != 0)
  of WM_CHAR, WM_SYSCHAR: discard                   # no beep for Alt+digit
  of WM_SYSCOMMAND:
    if (wParam and 0xFFF0) == SC_KEYMENU: return 0  # otherwise releasing Alt opens the menu mode
    return DefWindowProcW(windowHandle, msg, wParam, lParam)
  of WM_MOUSEMOVE: onMouseMove(lParam)
  of WM_LBUTTONUP, WM_MBUTTONUP: onClick(lParam, forceNew = msg == WM_MBUTTONUP)
  of WM_TIMER: animate()
  of WM_ACTIVATE:
    if LOWORD(wParam) == WA_INACTIVE:               # click outside, Alt+Tab, or the program we just opened
      if staysOpen: staysOpen = false else: close()
  of WM_ERASEBKGND: return 1
  of WM_PAINT:
    finishPaint(windowHandle)
    if overlay.state != osHidden: redraw()
  of WM_APP_FAIL:
    trayIcon.balloon("LaunchGridMini", "Start fehlgeschlagen (Fehler " & $wParam & "): " & view.slots[int lParam].path)
  of WM_APP_TRAY:
    if LOWORD(lParam) in [WORD WM_RBUTTONUP, WM_LBUTTONUP]: trayMenu()
  of WM_DESTROY:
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
  if not acquireSingleInstance("LaunchGridMini.SingleInstance"):
    warn("LaunchGridMini läuft bereits (Tray-Icon).")
    return
  initCom()
  initRenderer()
  hwnd = createOverlayWindow(GetModuleHandleW(nil), L"LaunchGridMini", wndProc)
  doAssert hwnd != 0
  enablePerPixelAlpha(hwnd)                         # rounded corners with smooth edges
  overlay = initController(hwnd, AnimationTimer)
  trayIcon = initTray(hwnd, WM_APP_TRAY, "LaunchGridMini", appIcon())
  trayIcon.add()
  applyConfig()
  trimWorkingSet()
  var message: MSG
  while GetMessageW(addr message, 0, 0, 0) > 0:
    TranslateMessage(addr message)
    DispatchMessageW(addr message)

main()
