## LaunchStack: the most recently used programs as a stack of cards (last in, first out). The hotkey opens it,
## a digit focuses or starts the program. At rest only RegisterHotKey, a WinEvent hook and GetMessage (0 % CPU).
import std/[strutils, times]
import winim/lean
import config, render, stack, windows_apps
import ../../core/[dpi_window, focus, launch_exec, tray, hooks, hotkey_dialog, state_machine, theme]
from ../../core/hotkey import parseHotkey, ok
from ../../core/icon_cache import ResolvedTarget
from ../../core/d2d_gfx import initCom
from ../../core/spring import accumulateWheel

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
  FadeSeconds = 0.11
  MaxFrameRetries = 10             # see recordForeground

var
  cfg: Config
  view: View                       # stack and what is shown of it
  hwnd: HWND
  monitor: MonitorMetrics
  overlay: OverlayController
  clock: FrameClock
  trayIcon: Tray
  wheelRemainder: int
  windowBeforeOpen: HWND           # returning to it after Esc does not count as a new use
  topInFront: bool                 # entry 0 is the program in use right now
  frameRetries: int
  lastStartedPath: string          # for the error message from the worker thread

proc warn(text: string) =
  MessageBoxW(0, +$text, L"LaunchStack", MB_ICONWARNING or MB_SETFOREGROUND)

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
  let title = titleOf(window)
  let exeName = exeNameOf(window)
  # A starting Store app first shows an empty frame; the app moves in seconds later without another event.
  # Look again a limited number of times.
  if cmpIgnoreCase(exeName, FrameHostExe) == 0 and frameRetries < MaxFrameRetries:
    inc frameRetries
    SetTimer(hwnd, DebounceTimer, UINT max(cfg.debounceMs, 300), nil)
    return
  frameRetries = 0
  if not isAppWindow(window, owned = true) or isIgnored(exeName, title, cfg.ignoreProcesses): return
  let path = appPathOf(window)
  if path.len == 0: return
  view.entries.push(StackEntry(path: path, name: displayNameOf(path), title: title, lastUsed: getTime().toUnix), cfg.maxItems)
  topInFront = true
  preloadIcon(path)
  saveHistory(view.entries)

# --- Overlay -----------------------------------------------------------------------

proc redraw() = draw(hwnd, monitor.dpi.int, view)

proc place() =
  ## Size for the current number of cards, centred on the monitor under the cursor.
  let workArea = monitor.workPx
  view.step = fitStep(view.entries.len, monitor.scaleToDip(float32(workArea.bottom - workArea.top)))
  let widthPx = monitor.dipToPx(WindowWidth.float32)
  let heightPx = monitor.dipToPx(windowHeight(view.entries.len, view.step).float32)
  let position = clampRectToWork((workArea.left + workArea.right - widthPx) div 2, (workArea.top + workArea.bottom - heightPx) div 2,
                                 widthPx, heightPx, workArea)
  SetWindowPos(hwnd, HWND_TOPMOST, position.x, position.y, widthPx, heightPx, SWP_NOACTIVATE)

proc open() =
  if overlay.state != osHidden: return
  # Take over a program whose debounce time has not passed yet, otherwise the stack would be one step behind.
  recordForeground()
  KillTimer(hwnd, DebounceTimer)
  touchTop()
  windowBeforeOpen = GetForegroundWindow()
  view.selected = initialSelection(view.entries, appPathOf(windowBeforeOpen))
  view.dark = if cfg.theme == themeAuto: systemDark() else: cfg.theme == themeDark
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
  let step = clock.tick() / FadeSeconds
  if overlay.state == osClosing:
    view.progress = max(0.0, view.progress - step)
    if view.progress == 0:
      overlay.finishClose()
      setOverlayAlpha(hwnd, 0)
      ShowWindow(hwnd, SW_HIDE)
      trimWorkingSet()
      return
  else:
    view.progress = min(1.0, view.progress + step)
    if view.progress == 1: overlay.settleOpen()
  setOverlayAlpha(hwnd, byte(view.progress * 255))
  redraw()

proc openEntry(entryIndex: int, forceNew = false) =
  ## Brings the running program to the front; starts it if it is not running or `forceNew` is set.
  if entryIndex notin 0 ..< view.entries.len: return
  let entry = view.entries[entryIndex]
  let runningWindow = if forceNew: 0 else: findWindow(proc (window: HWND): bool = sameApp(appPathOf(window), entry.path), hwnd)
  close()
  if runningWindow != 0:
    discard activate(runningWindow)
    return
  lastStartedPath = entry.path
  let workingDirectory = if entry.workdir.len > 0: entry.workdir else: defaultWorkdir(entry.path)
  if not executeTargetAsync(hwnd, ResolvedTarget(path: entry.path, args: entry.args, workdir: workingDirectory), lvOpenNormal,
                            WM_APP_FAIL, trimIfHidden = true):
    trayIcon.balloon("LaunchStack", "Start fehlgeschlagen: " & entry.path)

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
  if overlay.state notin {osOpening, osActive}: return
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
  if overlay.state notin {osOpening, osActive}: return
  let x = monitor.scaleToDip(GET_X_LPARAM(position).float32).float
  let y = monitor.scaleToDip(GET_Y_LPARAM(position).float32).float
  let entryIndex = view.cardAt(x, y)
  if entryIndex >= 0: openEntry(entryIndex, forceNew)
  elif not view.insidePanel(x, y): close()    # transparent rim: looks like outside, so it acts like it

# --- Program -----------------------------------------------------------------------

proc applyConfig() =
  let (loaded, error) = loadConfig()
  if error.len > 0: warn(error)
  if loaded.warnings.len > 0: warn(configPath() & ":\n" & loaded.warnings.join("\n"))
  cfg = loaded
  if view.entries.len == 0: view.entries = cfg.seedItems
  if view.entries.len > cfg.maxItems: view.entries.setLen cfg.maxItems
  for entry in view.entries: preloadIcon(entry.path)
  startFocusHook(hwnd, DebounceTimer, cfg.debounceMs)
  let parsedHotkey = parseHotkey(cfg.hotkey)
  if not parsedHotkey.ok: warn("Ungültiger Hotkey \"" & cfg.hotkey & "\" in " & configPath())
  elif not installHotkey(hwnd, HotkeyId, parsedHotkey):
    warn("Hotkey " & cfg.hotkey & " ist bereits belegt.\nAnderen Hotkey in " & configPath() & " eintragen und über das Tray-Menü neu laden.")

proc trayMenu() =
  case showMenu(hwnd, [(MenuHotkey, "Hotkey ändern …"), (MenuReload, "Konfiguration neu laden"), (MenuOpenConfig, "Konfiguration öffnen"),
                       (0, ""), (MenuExit, "Beenden")])
  of MenuHotkey:
    if changeHotkey(hwnd, HotkeyId, "LaunchStack", configPath(), cfg.hotkey): applyConfig()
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
    onKey(int wParam, isRepeat = (lParam and (1 shl 30)) != 0)
  of WM_CHAR, WM_SYSCHAR: discard                   # no beep for Alt+letter
  of WM_SYSCOMMAND:
    if (wParam and 0xFFF0) == SC_KEYMENU: return 0  # otherwise releasing Alt opens the menu mode
    return DefWindowProcW(windowHandle, msg, wParam, lParam)
  of WM_MOUSEWHEEL:
    let notches = accumulateWheel(wheelRemainder, GET_WHEEL_DELTA_WPARAM(wParam).int)
    if notches != 0 and overlay.state in {osOpening, osActive}: select(view.selected - notches)
  of WM_LBUTTONUP: onClick(lParam, forceNew = false)
  of WM_MBUTTONUP: onClick(lParam, forceNew = true)
  of WM_TIMER:
    if wParam == AnimationTimer: animate() else: recordForeground()
  of WM_ACTIVATE:
    if LOWORD(wParam) == WA_INACTIVE: close()       # click outside or Alt+Tab
  of WM_ERASEBKGND: return 1
  of WM_PAINT:
    finishPaint(windowHandle)
    if overlay.state != osHidden: redraw()
  of WM_APP_FAIL:
    trayIcon.balloon("LaunchStack", "Start fehlgeschlagen (Fehler " & $wParam & "): " & lastStartedPath)
  of WM_APP_TRAY:
    if LOWORD(lParam) in [WORD WM_RBUTTONUP, WM_LBUTTONUP]: trayMenu()
  of WM_DESTROY:
    stopFocusHook()
    clearMouseHook()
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
  if not acquireSingleInstance("LaunchStack.SingleInstance"):
    warn("LaunchStack läuft bereits (Tray-Icon).")
    return
  initCom()
  initRenderer()
  hwnd = createOverlayWindow(GetModuleHandleW(nil), L"LaunchStack", wndProc)
  doAssert hwnd != 0
  enablePerPixelAlpha(hwnd)                         # rounded corners and translucent panel
  overlay = initController(hwnd, AnimationTimer)
  trayIcon = initTray(hwnd, WM_APP_TRAY, "LaunchStack", appIcon())
  trayIcon.add()
  view.entries = loadHistory()
  applyConfig()
  trimWorkingSet()
  var message: MSG
  while GetMessageW(addr message, 0, 0, 0) > 0:
    TranslateMessage(addr message)
    DispatchMessageW(addr message)

main()
