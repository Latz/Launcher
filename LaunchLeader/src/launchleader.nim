## LaunchLeader: hotkey, then a sequence of letters (e.g. d, c). Anyone typing quickly sees nothing; only after `delay_ms`
## of hesitation the current level appears. At rest only RegisterHotKey + GetMessage (0 % CPU).
##
## Invisible phase: the window is already shown and has the focus, but opacity 0. This way the keys
## per WM_KEYDOWN an, ohne globalen Tastatur-Hook.
import std/strutils
import winim/lean, winim/inc/shellapi
import config, leader, render
import ../../core/[dpi_window, launch_exec, tray, hooks, hotkey_dialog, state_machine]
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
  DelayTimer = 1

var
  cfg: Config
  leaderTree: Leader
  hwnd: HWND
  monitor: MonitorMetrics
  trayIcon: Tray
  failed: seq[string]          # target per launch tag, for the error message from the worker thread

proc warn(text: string) =
  MessageBoxW(0, +$text, L"LaunchLeader", MB_ICONWARNING or MB_SETFOREGROUND)

proc place() =
  ## Fit the size to the level; centred horizontally, slightly below the middle vertically.
  let totalHeight = heightFor(leaderTree.level.children.len, cfg.columns)
  let widthPx = monitor.dipToPx(W.float32)
  let heightPx = monitor.dipToPx(totalHeight.float32)
  let workArea = monitor.workPx
  let centerY = workArea.top + int32((workArea.bottom - workArea.top).float * 0.58)
  let position = clampRectToWork((workArea.left + workArea.right - widthPx) div 2, centerY - heightPx div 2, widthPx, heightPx, workArea)
  SetWindowPos(hwnd, HWND_TOPMOST, position.x, position.y, widthPx, heightPx, SWP_NOACTIVATE)

proc redraw() =
  place()
  draw(hwnd, monitor.dpi.int, leaderTree, cfg)

proc hide() =
  KillTimer(hwnd, DelayTimer)
  leaderTree.cancel()
  setOverlayAlpha(hwnd, 0)
  ShowWindow(hwnd, SW_HIDE)
  trimWorkingSet()

proc reveal() =
  KillTimer(hwnd, DelayTimer)
  leaderTree.phase = phVisible
  redraw()
  setOverlayAlpha(hwnd, 255)

proc arm() =
  ## After the hotkey: grab the focus, stay invisible, start the delay.
  monitor = queryMonitorForCursor()
  leaderTree.start()
  setOverlayAlpha(hwnd, 0)
  place()
  showAndFocus(hwnd)
  if cfg.delayMs == 0: reveal()
  else: SetTimer(hwnd, DelayTimer, UINT cfg.delayMs, nil)

proc launch(node: Node) =
  hide()
  let workingDirectory = if node.workdir.len > 0: node.workdir else: defaultWorkdir(node.exec)
  failed.add node.exec
  if not executeTargetAsync(hwnd, ResolvedTarget(path: node.exec, args: node.args, workdir: workingDirectory), lvOpenNormal,
                            WM_APP_FAIL, failed.high):
    trayIcon.balloon("LaunchLeader", "Start fehlgeschlagen: " & node.exec)

proc apply(action: Action) =
  case action
  of acIgnore: discard
  of acCancel: hide()
  of acLaunch: launch(leaderTree.launched)
  of acLevel:
    if leaderTree.phase == phVisible: redraw()
    else: SetTimer(hwnd, DelayTimer, UINT cfg.delayMs, nil)   # gleiche ID: Timer startet neu

proc onKey(virtualKey: uint32) =
  case virtualKey
  of VK_ESCAPE: hide()
  of VK_BACK: apply(leaderTree.back())
  of VK_SPACE: apply(leaderTree.press(RecentKey))
  of 0x41 .. 0x5A: apply(leaderTree.press(chr(virtualKey.int).toLowerAscii))
  of 0x30 .. 0x39: apply(leaderTree.press(chr(virtualKey.int)))
  of VK_NUMPAD0 .. VK_NUMPAD9: apply(leaderTree.press(chr(ord('0') + int(virtualKey - VK_NUMPAD0))))
  else: discard

proc applyConfig(): bool =
  ## false = hotkey not available.
  let (loaded, err) = loadConfig()
  if err.len > 0: warn(err)
  if loaded.warnings.len > 0: warn("Einträge in " & configPath() & " übersprungen:\n" & loaded.warnings.join("\n"))
  cfg = loaded
  let recent = leaderTree.recent
  leaderTree = initLeader(cfg.root)
  leaderTree.recent = recent
  let parsedHotkey = parseHotkey(cfg.hotkey)
  if not parsedHotkey.ok:
    warn("Ungültiger Hotkey \"" & cfg.hotkey & "\" in " & configPath()); return false
  if not installHotkey(hwnd, HotkeyId, parsedHotkey):
    warn("Hotkey " & cfg.hotkey & " ist bereits belegt (z. B. durch PowerToys Run).\n" &
         "Anderen Hotkey in " & configPath() & " eintragen."); return false
  true

proc trayMenu() =
  case showMenu(hwnd, [(MenuHotkey, "Hotkey ändern …"), (MenuReload, "Konfiguration neu laden"), (MenuOpenConfig, "Konfiguration öffnen"),
                       (0, ""), (MenuExit, "Beenden")])
  of MenuHotkey:
    if changeHotkey(hwnd, HotkeyId, "LaunchLeader", configPath(), cfg.hotkey, "settings"): discard applyConfig()
  of MenuReload: discard applyConfig()
  of MenuOpenConfig:
    if ShellExecuteW(0, L"open", +$configPath(), nil, nil, SW_SHOWNORMAL) <= 32:
      ShellExecuteW(0, L"open", L"notepad.exe", +$("\"" & configPath() & "\""), nil, SW_SHOWNORMAL)
  of MenuExit: DestroyWindow(hwnd)
  else: discard

proc wndProc(windowHandle: HWND, msg: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_HOTKEY:
    if leaderTree.phase == phIdle: arm() else: hide()
  of WM_KEYDOWN, WM_SYSKEYDOWN:                     # SYS: Alt from the hotkey is still held
    if (lParam and (1 shl 30)) == 0: onKey(uint32 wParam)   # Tastenwiederholung ignorieren
  of WM_SYSCHAR, WM_CHAR: discard                   # no beep for Alt+letter
  of WM_SYSCOMMAND:
    if (wParam and 0xFFF0) == SC_KEYMENU: return 0      # otherwise releasing Alt opens the menu mode
    return DefWindowProcW(windowHandle, msg, wParam, lParam)
  of WM_TIMER:
    if wParam == DelayTimer and leaderTree.phase == phArmed: reveal()
  of WM_ACTIVATE:
    if LOWORD(wParam) == WA_INACTIVE and leaderTree.phase != phIdle: hide()
  of WM_ERASEBKGND: return 1
  of WM_PAINT:
    finishPaint(windowHandle)
    if leaderTree.phase == phVisible: draw(hwnd, monitor.dpi.int, leaderTree, cfg)
  of WM_APP_FAIL:
    if lParam >= 0 and lParam < failed.len:
      trayIcon.balloon("LaunchLeader", "Start fehlgeschlagen (Fehler " & $wParam & "): " & failed[lParam])
  of WM_APP_TRAY:
    if LOWORD(lParam) in [WORD WM_RBUTTONUP, WM_LBUTTONUP]: trayMenu()
  of WM_DESTROY:
    trayIcon.remove()
    removeHotkey(windowHandle, HotkeyId)
    PostQuitMessage(0)
  else:
    if not trayIcon.onTaskbarCreated(msg):
      return DefWindowProcW(windowHandle, msg, wParam, lParam)
  0

proc main() =
  enablePerMonitorDpiV2()
  if not acquireSingleInstance("LaunchLeader.SingleInstance"):
    warn("LaunchLeader läuft bereits (Tray-Icon).")
    return
  initCom()
  initRenderer()
  hwnd = createOverlayWindow(GetModuleHandleW(nil), L"LaunchLeader", wndProc)
  doAssert hwnd != 0
  enablePerPixelAlpha(hwnd)                         # rounded corners and 90 % background
  trayIcon = initTray(hwnd, WM_APP_TRAY, "LaunchLeader", appIcon())
  trayIcon.add()
  if not applyConfig():                             # without the hotkey the program cannot be operated
    DestroyWindow(hwnd)
  trimWorkingSet()
  var message: MSG
  while GetMessageW(addr message, 0, 0, 0) > 0:
    TranslateMessage(addr message)
    DispatchMessageW(addr message)

main()
