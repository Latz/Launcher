## LaunchRibbon: programs on a curved ribbon that swells below the cursor. The hotkey opens it at the mouse pointer, a click
## or key focuses or starts the program. At rest only RegisterHotKey and GetMessage (0 % CPU).
import std/strutils
import winim/lean
import config, ribbon, render
import ../../core/[dpi_window, focus, launch_exec, spring, tray, hotkey_dialog, state_machine, theme, windows_apps]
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
  SpringSpeed = 65'f32               # the wave arrives within about 120 ms

var
  cfg: Config
  view: View
  hwnd: HWND
  monitor: MonitorMetrics
  windowSize: tuple[width, height: int32]
  overlay: OverlayController
  clock: FrameClock
  trayIcon: Tray
  mousePosition: POINT               # see onMouseMove
  wheelRest: int
  waveSpring = Spring1D(omega: SpringSpeed)      # DIPs
  scrollSpring = Spring1D(omega: SpringSpeed)    # cards
  programPaths: seq[string]          # what a running window of the app reports as its path
  staysOpen: bool                    # closeOnLaunch = false: the next loss of focus comes from our own launch

proc warn(text: string) =
  MessageBoxW(0, +$text, L"LaunchRibbon", MB_ICONWARNING or MB_SETFOREGROUND)

# --- Overlay -----------------------------------------------------------------------

proc redraw() = draw(hwnd, windowSize.width, windowSize.height, monitor.dpi, view)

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
  windowSize = (monitor.dipToPx(windowWidth(view.ribbon)), monitor.dipToPx(windowHeight(view.ribbon)))
  let position = clampRectToWork(monitor.cursor.x - windowSize.width div 2, monitor.cursor.y - monitor.dipToPx(baseline(view.ribbon)),
                                 windowSize.width, windowSize.height, workArea)
  captureGlass(position.x, position.y, windowSize.width, windowSize.height)
  SetWindowPos(hwnd, HWND_TOPMOST, position.x, position.y, windowSize.width, windowSize.height, SWP_NOACTIVATE)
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
  view.dark = if cfg.theme == themeAuto: systemDark() else: cfg.theme == themeDark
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
  if overlay.state in {osOpening, osActive}:
    wakeTimer()
    discard overlay.beginClose()

proc stepTo(spring: var Spring1D, seconds, positionTolerance: float32): bool =
  ## true once the spring rests exactly on its target.
  discard stepSpring(spring, seconds)
  result = isSettled(spring, positionTolerance, positionTolerance * 20)
  if result: (spring.pos, spring.vel) = (spring.target, 0'f32)

proc animate() =
  let seconds = clock.tick()
  let fadeStep = seconds / FadeSeconds
  let waveRests = waveSpring.stepTo(seconds, 0.3)
  let scrollRests = scrollSpring.stepTo(seconds, 0.003)
  view.ribbon.waveX = waveSpring.pos
  view.ribbon.scroll = scrollSpring.pos
  if overlay.state == osClosing:
    view.ribbon.swell = max(0.0, view.ribbon.swell - fadeStep)
    if view.ribbon.swell == 0:
      overlay.finishClose()
      setOverlayAlpha(hwnd, 0)
      ShowWindow(hwnd, SW_HIDE)
      releaseGlass()
      trimWorkingSet()
      return
  else:
    view.ribbon.swell = min(1.0, view.ribbon.swell + fadeStep)
    if view.ribbon.swell == 1: overlay.settleOpen()
    if overlay.state == osActive:
      if waveRests and scrollRests: overlay.stopTimer() else: overlay.startTimer()
  setOverlayAlpha(hwnd, byte(view.ribbon.swell * 255))
  redraw()

proc isInteractive(): bool = overlay.state in {osOpening, osActive}

# --- Actions -----------------------------------------------------------------------

proc openConfig() =
  close()
  if not shellRun(0, "open", configPath(), "", ""):      # no program registered for .json
    discard shellRun(0, "open", "notepad.exe", "\"" & configPath() & "\"", "")

proc openApp(appIndex: int, forceNew: bool) =
  ## Brings the running program to the front; starts it if it is not running or `forceNew` is set.
  if appIndex notin 0 .. view.apps.high: return
  let app = view.apps[appIndex]
  let programPath = programPaths[appIndex]
  let runningWindow = if forceNew: 0
                      else: findWindow(proc (window: HWND): bool = cmpIgnoreCase(appPathOf(window), programPath) == 0, hwnd)
  if cfg.closeOnLaunch: close() else: staysOpen = true
  if runningWindow != 0:
    discard activate(runningWindow)
    return
  let workingDirectory = if app.workdir.len > 0: app.workdir else: defaultWorkdir(app.path)
  if not executeTargetAsync(hwnd, ResolvedTarget(path: app.path, args: app.args, workdir: workingDirectory), lvOpenNormal,
                            WM_APP_FAIL, tag = appIndex, trimIfHidden = true):
    trayIcon.balloon("LaunchRibbon", "Start fehlgeschlagen: " & app.path)

proc moveFocus(step: int) =
  ## Keys and mouse wheel: the wave travels to the card, the band rolls if the card is not visible yet.
  if view.apps.len == 0: return
  view.focused = clamp(view.focused + step, 0, view.apps.high)
  scrollSpring.target = scrollToShow(settledRibbon(), view.focused).float32
  waveSpring.target = nodeX(settledRibbon(), view.focused).float32
  wakeTimer()

proc onKey(virtualKey: int, isRepeat: bool) =
  if not isInteractive(): return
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

proc toDip(position: LPARAM): tuple[x, y: float] =
  (monitor.scaleToDip(GET_X_LPARAM(position).float32).float, monitor.scaleToDip(GET_Y_LPARAM(position).float32).float)

proc onMouseMove(position: LPARAM) =
  ## Windows also sends this when a window appears below a resting cursor; that must not change the focus.
  var currentPosition: POINT
  GetCursorPos(currentPosition.addr)
  if not isInteractive() or view.apps.len == 0 or
     (currentPosition.x == mousePosition.x and currentPosition.y == mousePosition.y): return
  mousePosition = currentPosition
  let settled = settledRibbon()
  let x = toDip(position).x
  view.focused = nearestNode(settled, x)
  let firstVisible = settled.scroll.int
  waveSpring.target = clamp(x, nodeX(settled, firstVisible), nodeX(settled, firstVisible + settled.visibleCount - 1)).float32
  wakeTimer()

proc onClick(position: LPARAM, forceNew: bool) =
  if not isInteractive(): return
  let (x, y) = toDip(position)
  let appIndex = nodeAtPoint(settledRibbon(), x, y)
  if appIndex >= 0: openApp(appIndex, forceNew)
  elif not insideBand(settledRibbon(), x, y): close()  # transparent rim: looks like outside, so it acts like it

# --- Program -----------------------------------------------------------------------

proc applyConfig() =
  let (loaded, error) = loadConfig()
  if error.len > 0: warn(error)
  if loaded.warnings.len > 0: warn(configPath() & ":\n" & loaded.warnings.join("\n"))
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
  let parsedHotkey = parseHotkey(cfg.hotkey)
  if not parsedHotkey.ok: warn("Ungültiger Hotkey \"" & cfg.hotkey & "\" in " & configPath())
  elif not installHotkey(hwnd, HotkeyId, parsedHotkey):
    warn("Hotkey " & cfg.hotkey & " ist bereits belegt.\nAnderen Hotkey in " & configPath() & " eintragen und über das Tray-Menü neu laden.")

proc trayMenu() =
  case showMenu(hwnd, [(MenuHotkey, "Hotkey ändern …"), (MenuReload, "Konfiguration neu laden"), (MenuOpenConfig, "Konfiguration öffnen"),
                       (0, ""), (MenuExit, "Beenden")])
  of MenuHotkey:
    if changeHotkey(hwnd, HotkeyId, "LaunchRibbon", configPath(), cfg.hotkey): applyConfig()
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
    else: onKey(int wParam, isRepeat = (lParam and (1 shl 30)) != 0)
  of WM_CHAR, WM_SYSCHAR: discard                   # no beep for Alt+digit
  of WM_SYSCOMMAND:
    if (wParam and 0xFFF0) == SC_KEYMENU: return 0  # otherwise releasing Alt opens the menu mode
    return DefWindowProcW(windowHandle, msg, wParam, lParam)
  of WM_MOUSEMOVE: onMouseMove(lParam)
  of WM_MOUSEWHEEL:
    let notches = accumulateWheel(wheelRest, GET_WHEEL_DELTA_WPARAM(wParam).int)
    if notches != 0 and isInteractive(): moveFocus(-notches)
  of WM_LBUTTONUP: onClick(lParam, forceNew = (wParam and MK_SHIFT) != 0)
  of WM_MBUTTONUP: onClick(lParam, forceNew = true)
  of WM_TIMER: animate()
  of WM_ACTIVATE:
    if LOWORD(wParam) == WA_INACTIVE:               # click outside, Alt+Tab, or the program we just opened
      if staysOpen: staysOpen = false else: close()
  of WM_ERASEBKGND: return 1
  of WM_PAINT:
    finishPaint(windowHandle)
    if overlay.state != osHidden: redraw()
  of WM_APP_FAIL:
    if int(lParam) <= view.apps.high:               # the configuration may have been reloaded meanwhile
      trayIcon.balloon("LaunchRibbon", "Start fehlgeschlagen (Fehler " & $wParam & "): " & view.apps[int lParam].path)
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
  if not acquireSingleInstance("LaunchRibbon.SingleInstance"):
    warn("LaunchRibbon läuft bereits (Tray-Icon).")
    return
  initCom()
  initRenderer()
  hwnd = createOverlayWindow(GetModuleHandleW(nil), L"LaunchRibbon", wndProc)
  doAssert hwnd != 0
  enablePerPixelAlpha(hwnd)                         # curved band with smooth edges
  overlay = initController(hwnd, AnimationTimer)
  trayIcon = initTray(hwnd, WM_APP_TRAY, "LaunchRibbon", appIcon())
  trayIcon.add()
  applyConfig()
  trimWorkingSet()
  var message: MSG
  while GetMessageW(addr message, 0, 0, 0) > 0:
    TranslateMessage(addr message)
    DispatchMessageW(addr message)

main()
