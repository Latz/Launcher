## LaunchLeader: hotkey, then a sequence of letters (e.g. d, c). Anyone typing quickly sees nothing; only after `delay_ms`
## of hesitation the current level appears. At rest only RegisterHotKey + GetMessage (0 % CPU).
##
## Invisible phase: the window is already shown and has the focus, but opacity 0. This way the keys
## arrive as WM_KEYDOWN, without a global keyboard hook.
from std/strutils import toLowerAscii
import winim/lean
import config, language, leader, render
import ../../core/[app_shell, dpi_window, overlay_renderer, state_machine]

const
  DelayTimer = 1

var
  cfg: Config
  leaderTree: Leader
  hwnd: HWND
  monitor: MonitorMetrics

proc place() =
  ## Fit the size to the level; centred horizontally, slightly below the middle vertically.
  moveOverlay(hwnd, monitor.centredBounds(W, heightFor(leaderTree.level.children.len, cfg.columns), verticalShare = 0.58))

proc redraw() =
  place()
  draw(hwnd, monitor.dpi, leaderTree, cfg)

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
  startProgram(node.exec, node.args, node.workdir)

proc apply(action: Action) =
  case action
  of acIgnore: discard
  of acCancel: hide()
  of acLaunch: launch(leaderTree.launched)
  of acLevel:
    if leaderTree.phase == phVisible: redraw()
    else: SetTimer(hwnd, DelayTimer, UINT cfg.delayMs, nil)   # same id: the timer starts again

proc onKey(virtualKey: uint32) =
  case virtualKey
  of VK_ESCAPE: hide()
  of VK_BACK: apply(leaderTree.back())
  of VK_SPACE: apply(leaderTree.press(RecentKey))
  of 0x41 .. 0x5A: apply(leaderTree.press(chr(virtualKey.int).toLowerAscii))
  of 0x30 .. 0x39: apply(leaderTree.press(chr(virtualKey.int)))
  of VK_NUMPAD0 .. VK_NUMPAD9: apply(leaderTree.press(chr(ord('0') + int(virtualKey - VK_NUMPAD0))))
  else: discard

proc applyConfig() =
  applyLanguage(loadConfig().cfg.language)          # before the real loading: its warnings are texts as well
  let (loaded, error) = loadConfig()
  reportConfigProblems(configPath(), error, loaded.warnings)
  cfg = loaded
  let recent = leaderTree.recent
  leaderTree = initLeader(cfg.root)
  leaderTree.recent = recent
  discard applyHotkey(cfg.hotkey, configPath())

proc wndProc(windowHandle: HWND, msg: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_HOTKEY:
    if leaderTree.phase == phIdle: arm() else: hide()
  of WM_KEYDOWN, WM_SYSKEYDOWN:                     # SYS: Alt from the hotkey is still held
    if (lParam and (1 shl 30)) == 0: onKey(uint32 wParam)   # ignore key repeat
  of WM_TIMER:
    if wParam == DelayTimer and leaderTree.phase == phArmed: reveal()
  of WM_ACTIVATE:
    if LOWORD(wParam) == WA_INACTIVE and leaderTree.phase != phIdle: hide()
  of WM_PAINT:
    finishPaint(windowHandle)
    if leaderTree.phase == phVisible: draw(hwnd, monitor.dpi, leaderTree, cfg)
  of WM_APP_TRAY:
    if isTrayClick(lParam): showProgramMenu(configPath(), cfg.hotkey, applyConfig, "settings")
  of WM_DESTROY:
    closeGraphics()
    closeShell()
  else: return defaultMessage(windowHandle, msg, wParam, lParam)
  0

proc main() =
  applyLanguage("auto")   # until the configuration is loaded; also decides the names in a new configuration file
  enablePerMonitorDpiV2()
  if not acquireSingleInstance("LaunchLeader.SingleInstance"):
    warnAlreadyRunning("LaunchLeader")
    return
  initRenderer()
  hwnd = startShell("LaunchLeader", wndProc)
  applyConfig()
  trimWorkingSet()
  runMessageLoop()

main()
