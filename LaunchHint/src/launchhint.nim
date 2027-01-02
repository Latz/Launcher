## LaunchHint: the hotkey opens tiles with two-letter abbreviations (e.g. FF for Firefox). Two keys launch.
## The abbreviations are derived from the names, fixed ones are set in the configuration. 0 % CPU at rest.
from std/strutils import toLowerAscii
import winim/lean
import config, hints, language, render
import ../../core/[app_shell, dpi_window, launch_exec, overlay_renderer, state_machine]

var
  cfg: Config
  hintList: seq[string]
  iconSources: seq[string]           # file (or URI) the icon of each item comes from
  typed = ""
  shown = false
  hwnd: HWND
  monitor: MonitorMetrics

proc redraw() = draw(hwnd, monitor.dpi, cfg, hintList, iconSources, typed)

proc hide() =
  shown = false
  typed = ""
  ShowWindow(hwnd, SW_HIDE)
  trimWorkingSet()

proc open() =
  ## Centred horizontally, slightly below the middle vertically, on the monitor with the mouse pointer.
  monitor = queryMonitorForCursor()
  shown = true
  typed = ""
  moveOverlay(hwnd, monitor.centredBounds(W, heightFor(cfg.items.len, cfg.columns), verticalShare = 0.58))
  redraw()
  setOverlayAlpha(hwnd, 255)
  showAndFocus(hwnd)

proc launch(itemIndex: int) =
  let item = cfg.items[itemIndex]
  hide()
  startProgram(item.exec, item.args, item.workdir)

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

proc applyConfig() =
  applyLanguage(loadConfig().cfg.language)          # before the real loading: its warnings are texts as well
  let (loaded, error) = loadConfig()
  reportConfigProblems(configPath(), error, loaded.warnings)
  cfg = loaded
  var labels, fixed: seq[string]
  iconSources = @[]
  for item in cfg.items:
    labels.add item.label
    fixed.add item.hint
    let fullPath = resolvePath(item.exec)           # names such as msedge.exe only have a default icon
    iconSources.add(if fullPath.len > 0: fullPath else: item.exec)
  hintList = assignHints(labels, fixed)
  discardTarget()
  icons.clear()
  discard applyHotkey(cfg.hotkey, configPath())

proc wndProc(windowHandle: HWND, msg: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_HOTKEY:
    if shown: hide() else: open()
  of WM_KEYDOWN, WM_SYSKEYDOWN:                     # SYS: Alt from the hotkey is still held
    if (lParam and (1 shl 30)) == 0: onKey(uint32 wParam)   # ignore key repeat
  of WM_ACTIVATE:
    if LOWORD(wParam) == WA_INACTIVE and shown: hide()
  of WM_PAINT:
    finishPaint(windowHandle)
    if shown: redraw()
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
  if not acquireSingleInstance("LaunchHint.SingleInstance"):
    warnAlreadyRunning("LaunchHint")
    return
  initRenderer()
  hwnd = startShell("LaunchHint", wndProc)
  applyConfig()
  trimWorkingSet()
  runMessageLoop()

main()
