## LaunchSplit: the hotkey opens an overlay with two columns; each key halves the list, until one entry remains and launches.
## Rendering only happens on open and on a key press (no timer, 0 % CPU at rest).
import std/[strutils, unicode]
import winim/lean
import gettext_i18n
import bisect_core, config, language
import ../../core/[app_shell, dpi_window, launch_exec, overlay_renderer, state_machine]

useDomain "launchsplit"

const
  # Geometry in DIPs
  W = 620.0
  Pad = 10.0
  Gap = 10.0
  Head = 30.0
  Foot = 22.0
  MaxRow = 34.0
  MinRow = 18.0
  ColW = (W - 2 * Pad - Gap) / 2
  # Colours
  BgColor = 0x16181D
  BorderColor = 0x3B4252
  ColBg = 0x1E222A
  HeadBg = 0x2A2E38
  Accent = 0x88C0D0
  TextColor = 0xECEFF4
  DimColor = 0x7B849A

var
  cfg: Config
  bisectState: Bisect
  iconSources: seq[string]           # file (or URI) the icon of each item comes from
  path: seq[Side]                    # chosen sides (for the highlight)
  filterMode = false
  query = ""
  consumed = false                   # WM_KEYDOWN was navigation: do not take the following WM_CHAR as filter text
  hwnd: HWND
  monitor: MonitorMetrics
  rowH = MaxRow
  rows = 8                           # visible rows per column
  heightDip = 0.0
  rowTextFormat, subTextFormat, headTextFormat, letterTextFormat: ptr IDWriteTextFormat

# ---------------------------------------------------------------- Rendering

proc glyph(virtualKey: uint32): string =
  case virtualKey
  of 0x25: "←"
  of 0x26: "↑"
  of 0x27: "→"
  of 0x28: "↓"
  of 0x08: "⌫"
  of 0x1B: "Esc"
  of 0x0D: "⏎"
  of 0x20: "␣"
  of 0x70 .. 0x87: "F" & $(virtualKey - 0x6F)
  of 0x30 .. 0x39, 0x41 .. 0x5A: $chr(virtualKey.int)
  else: "?"

proc glyphs(keys: seq[uint32]): string =
  for key in keys: result.add (if result.len > 0: " " else: "") & glyph(key)

proc drawRow(itemIndex: int, left, top, width: float) =
  let item = cfg.items[itemIndex]
  let icon = icons.bitmap(renderTarget, iconSources[itemIndex])
  let iconSize = min(24.0, rowH - 8)
  let iconY = top + (rowH - iconSize) / 2
  if icon != nil: renderTarget.drawBitmap(icon, rect(left + 8, iconY, left + 8 + iconSize, iconY + iconSize), 1)
  else:
    paint(Accent, 0.35); renderTarget.fillRect(rect(left + 8, iconY, left + 8 + iconSize, iconY + iconSize), brush)
    paint(TextColor); renderTarget.drawText(if item.label.len > 0: $item.label.runeAt(0) else: "?", letterTextFormat, rect(left + 8, iconY, left + 8 + iconSize, iconY + iconSize), brush)
  paint(TextColor)
  renderTarget.drawText(item.label, rowTextFormat, rect(left + 16 + iconSize, top, left + (if item.args.len > 0: width * 0.53 else: width - 6), top + rowH), brush)
  if item.args.len > 0:
    paint(DimColor)
    renderTarget.drawText(item.args, subTextFormat, rect(left + width * 0.55, top, left + width - 8, top + rowH), brush)

proc drawList(items: seq[int], left, top, width: float) =
  ## Rows below each other; if not everything fits, "… +N" replaces the last row.
  let itemCount = items.len
  let shown = if itemCount > rows: rows - 1 else: itemCount
  for rowIndex in 0 ..< shown: drawRow(items[rowIndex], left, top + rowIndex.float * rowH, width)
  if itemCount > shown:
    paint(DimColor)
    renderTarget.drawText("… +" & $(itemCount - shown), subTextFormat, rect(left + 8, top + shown.float * rowH, left + width, top + (shown + 1).float * rowH), brush)

proc render() =
  beginFrame(hwnd, monitor.dpi, transparent = false)
  renderTarget.clear(toColor(BorderColor))
  paint(BgColor); renderTarget.fillRect(rect(1, 1, W - 1, heightDip - 1), brush)
  let top = Pad + Head
  let bodyHeight = heightDip - Pad - Foot - top
  if filterMode:
    paint(HeadBg); renderTarget.fillRect(rect(Pad, Pad, W - Pad, top), brush)
    paint(TextColor); renderTarget.drawText(tr("Filter: $1", [query]) & "▏", headTextFormat, rect(Pad + 10, Pad, W - Pad, top), brush)
    var labels: seq[string]
    for item in cfg.items: labels.add item.label
    paint(ColBg); renderTarget.fillRect(rect(Pad, top, W - Pad, top + bodyHeight), brush)
    drawList(filterItems(labels, query), Pad, top, W - 2 * Pad)
  else:
    let last = if path.len > 0: int(path[^1]) else: -1
    for side in [sLeft, sRight]:
      let columnX = Pad + (if side == sRight: ColW + Gap else: 0)
      let (rangeStart, rangeEnd) = if side == sLeft: bisectState.leftRange else: bisectState.rightRange
      paint(Accent, 0.30) ; (if last != side.int: paint(HeadBg))
      renderTarget.fillRect(rect(columnX, Pad, columnX + ColW, top), brush)
      paint(TextColor); renderTarget.drawText(glyphs(if side == sLeft: cfg.left else: cfg.right), headTextFormat, rect(columnX + 10, Pad, columnX + ColW, top), brush)
      paint(ColBg); renderTarget.fillRect(rect(columnX, top, columnX + ColW, top + bodyHeight), brush)
      var itemIndices: seq[int]
      for itemIndex in rangeStart ..< rangeEnd: itemIndices.add itemIndex
      drawList(itemIndices, columnX, top, ColW)
      if rangeEnd - rangeStart >= 2:                                    # hints at the next split
        let splitRow = splitMid(rangeStart, rangeEnd) - rangeStart
        if splitRow < rows:
          let splitY = top + splitRow.float * rowH
          paint(Accent, 0.45)
          renderTarget.drawLine(D2D1_POINT_2F(x: (columnX + 8).float32, y: splitY.float32), D2D1_POINT_2F(x: (columnX + ColW - 8).float32, y: splitY.float32), brush, 1)
  paint(DimColor)
  renderTarget.drawText(tr"Esc close", subTextFormat, rect(Pad + 4, heightDip - Foot, W / 2, heightDip - 2), brush)
  if bisectState.depth > 0 or filterMode:
    renderTarget.drawText((if filterMode: tr"⌫ delete · ⏎ launch" else: tr("⌫ back · step $1", [$bisectState.depth])), subTextFormat,
                rect(W / 2, heightDip - Foot, W - Pad - 4, heightDip - 2), brush)
  endFrame()

# ---------------------------------------------------------------- State

proc hide() =
  ShowWindow(hwnd, SW_HIDE)
  bisectState.reset()
  path.setLen 0
  filterMode = false
  query = ""
  trimWorkingSet()

proc open() =
  monitor = queryMonitorForCursor()
  let workDip = monitor.scaleToDip(float32(monitor.workPx.bottom - monitor.workPx.top)).float
  let avail = workDip * 0.8 - Pad - Head - Foot
  let wanted = max((cfg.items.len + 1) div 2, min(cfg.items.len, 8))
  rows = max(2, min(wanted, int(avail / MinRow)))
  rowH = min(MaxRow, avail / rows.float)
  heightDip = Pad + Head + rows.float * rowH + Foot
  setOverlayAlpha(hwnd, 255)
  moveOverlay(hwnd, monitor.centredBounds(W, heightDip))
  render()
  showAndFocus(hwnd)

proc launch(itemIndex: int) =
  let item = cfg.items[itemIndex]
  hide()
  startProgram(item.target, item.args, item.workdir)

proc applyConfig() =
  applyLanguage(loadConfig().cfg.language)          # before the real loading: its warnings are texts as well
  let (loaded, error) = loadConfig()
  reportConfigProblems(configPath(), error, loaded.warnings)
  cfg = loaded
  discardTarget()
  icons.clear()
  iconSources = @[]
  for item in cfg.items.mitems:
    if item.target.toLowerAscii.endsWith(".lnk"):
      let resolved = resolveShortcutOrPath(item.target)
      if resolved.path != item.target and resolved.path.len > 0:       # config values take precedence over those of the shortcut
        item.target = resolved.path
        if item.args.len == 0: item.args = resolved.args
        if item.workdir.len == 0: item.workdir = resolved.workdir
    let fullPath = resolvePath(item.target)           # names such as msedge.exe only have a default icon
    iconSources.add(if fullPath.len > 0: fullPath else: item.target)
  bisectState = initBisect(cfg.items.len)
  path.setLen 0
  discard applyHotkey(cfg.hotkey, configPath())

proc choose(side: Side) =
  let launchIndex = bisectState.choose(side)
  if launchIndex >= 0: launch(launchIndex)
  else:
    path.add side
    render()

proc onKey(virtualKey: uint32) =
  if virtualKey == VK_ESCAPE: hide(); return
  if filterMode:
    case virtualKey
    of 0x08:
      if query.len > 0: query.setLen(query.len - 1)
      else: filterMode = false
      consumed = true; render()
    of 0x0D:
      var labels: seq[string]
      for item in cfg.items: labels.add item.label
      let matchingIndices = filterItems(labels, query)
      if matchingIndices.len > 0: launch(matchingIndices[0])
    else: discard
    return
  consumed = true
  if virtualKey in cfg.left: choose(sLeft)
  elif virtualKey in cfg.right: choose(sRight)
  elif virtualKey in cfg.back:
    if bisectState.back():
      discard path.pop
      render()
  else: consumed = false

proc onChar(character: Rune) =
  if consumed: consumed = false; return
  let characterText = $character
  if filterMode:
    if character.int >= 32: query.add characterText; render()
  elif cfg.filter and character.int < 128 and characterText[0] in {'a' .. 'z', 'A' .. 'Z', '0' .. '9'}:
    filterMode = true
    query = characterText
    render()

proc wndProc(windowHandle: HWND, msg: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_HOTKEY:
    if IsWindowVisible(windowHandle) != 0: hide() else: open()
  of WM_KEYDOWN: onKey(uint32 wParam)
  of WM_CHAR: onChar(Rune(wParam.int))
  of WM_ACTIVATE:
    if LOWORD(wParam) == WA_INACTIVE and IsWindowVisible(windowHandle) != 0: hide()
  of WM_PAINT:
    finishPaint(windowHandle)
    if IsWindowVisible(windowHandle) != 0: render()
  of WM_APP_TRAY:
    if isTrayClick(lParam): showProgramMenu(configPath(), cfg.hotkey, applyConfig)
  of WM_DESTROY:
    closeGraphics()
    closeShell()
  else: return defaultMessage(windowHandle, msg, wParam, lParam)
  0

proc main() =
  applyLanguage("auto")   # until the configuration is loaded; also decides the names in a new configuration file
  enablePerMonitorDpiV2()
  if not acquireSingleInstance("LaunchSplit.SingleInstance"):
    warnAlreadyRunning("LaunchSplit")
    return
  initGraphics()
  rowTextFormat = textFormat(14, 400, DWRITE_TEXT_ALIGNMENT_LEADING, ellipsis = true)
  subTextFormat = textFormat(11, 400, DWRITE_TEXT_ALIGNMENT_LEADING, ellipsis = true)
  headTextFormat = textFormat(13, 600, DWRITE_TEXT_ALIGNMENT_LEADING)
  letterTextFormat = textFormat(13, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  hwnd = startShell("LaunchSplit", wndProc, perPixelAlpha = false)
  applyConfig()
  trimWorkingSet()
  runMessageLoop()

main()
