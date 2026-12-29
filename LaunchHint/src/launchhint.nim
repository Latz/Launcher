## LaunchHint: the hotkey opens tiles with two-letter abbreviations (e.g. FF for Firefox). Two keys launch.
## The abbreviations are derived from the names, fixed ones are set in the configuration. 0 % CPU at rest.
import std/strutils
import winim/lean, winim/inc/shellapi
import config, hints, render
import ../../core/[dpi_window, launch_exec, tray, hooks, hotkey_dialog, state_machine]
from ../../core/hotkey import parseHotkey, ok
from ../../core/icon_cache import ResolvedTarget, clear
from ../../core/d2d_gfx import initCom

const
  WM_APP_TRAY = WM_APP + 1
  WM_APP_FAIL = WM_APP + 2
  MenuReload = 1
  MenuOpenConfig = 2
  MenuExit = 3
  MenuHotkey = 4
  HotkeyId = 1

var
  cfg: Config
  hintList: seq[string]
  typed = ""
  shown = false
  hwnd: HWND
  monitor: MonitorMetrics
  trayIcon: Tray

proc warn(text: string) =
  MessageBoxW(0, +$text, L"LaunchHint", MB_ICONWARNING or MB_SETFOREGROUND)

proc redraw() = draw(hwnd, monitor.dpi.int, cfg, hintList, typed)

proc hide() =
  shown = false
  typed = ""
  ShowWindow(hwnd, SW_HIDE)
  trimWorkingSet()

proc open() =
  ## Centred horizontally, slightly below the middle vertically, on the monitor with the mouse pointer.
  monitor = queryMonitorForCursor()
  let widthPx = monitor.dipToPx(W.float32)
  let heightPx = monitor.dipToPx(heightFor(cfg.items.len, cfg.columns).float32)
  let workArea = monitor.workPx
  let centerY = workArea.top + int32((workArea.bottom - workArea.top).float * 0.58)
  let position = clampRectToWork((workArea.left + workArea.right - widthPx) div 2, centerY - heightPx div 2, widthPx, heightPx, workArea)
  shown = true
  typed = ""
  SetWindowPos(hwnd, HWND_TOPMOST, position.x, position.y, widthPx, heightPx, SWP_NOACTIVATE)
  redraw()
  setOverlayAlpha(hwnd, 255)
  showAndFocus(hwnd)

proc launch(itemIndex: int) =
  let item = cfg.items[itemIndex]
  hide()
  let workingDirectory = if item.workdir.len > 0: item.workdir else: defaultWorkdir(item.exec)
  if not executeTargetAsync(hwnd, ResolvedTarget(path: item.exec, args: item.args, workdir: workingDirectory), lvOpenNormal, WM_APP_FAIL, itemIndex):
    trayIcon.balloon("LaunchHint", "Start fehlgeschlagen: " & item.exec)

proc onKey(virtualKey: uint32) =
  case virtualKey
  of VK_ESCAPE: hide()
  of VK_BACK:
    if typed.len > 0: (typed.setLen(typed.len - 1); redraw())
    else: hide()
  of 0x41 .. 0x5A:
    let next = typed & chr(virtualKey.int).toLowerAscii
    let matchingIndices = matches(hintList, next)
    if matchingIndices.len == 0: return                           # no abbreviation starts like this: ignore the key
    if next.len == 2: launch(matchingIndices[0])
    else: (typed = next; redraw())
  else: discard

proc applyConfig(): bool =
  ## false = hotkey not available.
  let (loaded, err) = loadConfig()
  if err.len > 0: warn(err)
  if loaded.warnings.len > 0: warn("Einträge in " & configPath() & ":\n" & loaded.warnings.join("\n"))
  cfg = loaded
  var labels, fixed: seq[string]
  for item in cfg.items: (labels.add item.label; fixed.add item.hint)
  hintList = assignHints(labels, fixed)
  discardTarget()
  icons.clear()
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
    if changeHotkey(hwnd, HotkeyId, "LaunchHint", configPath(), cfg.hotkey, "settings"): discard applyConfig()
  of MenuReload: discard applyConfig()
  of MenuOpenConfig:
    if ShellExecuteW(0, L"open", +$configPath(), nil, nil, SW_SHOWNORMAL) <= 32:
      ShellExecuteW(0, L"open", L"notepad.exe", +$("\"" & configPath() & "\""), nil, SW_SHOWNORMAL)
  of MenuExit: DestroyWindow(hwnd)
  else: discard

proc wndProc(windowHandle: HWND, msg: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_HOTKEY:
    if shown: hide() else: open()
  of WM_KEYDOWN, WM_SYSKEYDOWN:                     # SYS: Alt from the hotkey is still held
    if (lParam and (1 shl 30)) == 0: onKey(uint32 wParam)   # Tastenwiederholung ignorieren
  of WM_SYSCHAR, WM_CHAR: discard                   # no beep for Alt+letter
  of WM_SYSCOMMAND:
    if (wParam and 0xFFF0) == SC_KEYMENU: return 0      # otherwise releasing Alt opens the menu mode
    return DefWindowProcW(windowHandle, msg, wParam, lParam)
  of WM_ACTIVATE:
    if LOWORD(wParam) == WA_INACTIVE and shown: hide()
  of WM_ERASEBKGND: return 1
  of WM_PAINT:
    finishPaint(windowHandle)
    if shown: redraw()
  of WM_APP_FAIL:
    if lParam >= 0 and lParam < cfg.items.len:
      trayIcon.balloon("LaunchHint", "Start fehlgeschlagen (Fehler " & $wParam & "): " & cfg.items[lParam].exec)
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
  if not acquireSingleInstance("LaunchHint.SingleInstance"):
    warn("LaunchHint läuft bereits (Tray-Icon).")
    return
  initCom()
  initRenderer()
  hwnd = createOverlayWindow(GetModuleHandleW(nil), L"LaunchHint", wndProc)
  doAssert hwnd != 0
  enablePerPixelAlpha(hwnd)                         # rounded corners and 92 % background
  trayIcon = initTray(hwnd, WM_APP_TRAY, "LaunchHint", appIcon())
  trayIcon.add()
  if not applyConfig():                             # without the hotkey the program cannot be operated
    DestroyWindow(hwnd)
  trimWorkingSet()
  var message: MSG
  while GetMessageW(addr message, 0, 0, 0) > 0:
    TranslateMessage(addr message)
    DispatchMessageW(addr message)

main()
