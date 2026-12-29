## LaunchSplit: the hotkey opens an overlay with two columns; each key halves the list, until one entry remains and launches.
## Rendering only happens on open and on a key press (no timer, 0 % CPU at rest).
import std/[os, strutils, unicode]
import winim/lean, winim/inc/shellapi
import bisect_core, config
import ../../core/[dpi_window, launch_exec, d2d_gfx, icon_cache, tray, hooks, hotkey_dialog, state_machine]
from ../../core/hotkey import Hotkey, parseHotkey, ok

const
  WM_APP_TRAY = WM_APP + 1
  WM_APP_FAIL = WM_APP + 2
  MenuReload = 1
  MenuOpenConfig = 2
  MenuExit = 3
  MenuHotkey = 4
  HotkeyId = 1
  # Geometrie in DIPs
  W = 620.0
  Pad = 10.0
  Gap = 10.0
  Head = 30.0
  Foot = 22.0
  MaxRow = 34.0
  MinRow = 18.0
  ColW = (W - 2 * Pad - Gap) / 2
  # Farben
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
  path: seq[Side]                    # chosen sides (for the highlight)
  filterMode = false
  query = ""
  consumed = false                   # WM_KEYDOWN was navigation: do not take the following WM_CHAR as filter text
  hwnd: HWND
  dpi: UINT = 96
  rowH = MaxRow
  rows = 8                           # visible rows per column
  heightDip = 0.0
  factory: ptr ID2D1Factory
  dwriteFactory: ptr IDWriteFactory
  rowTextFormat, subTextFormat, headTextFormat, letterTextFormat: ptr IDWriteTextFormat
  renderTarget: ptr ID2D1HwndRenderTarget
  brush: ptr ID2D1SolidColorBrush
  icons: IconCache
  trayIcon: Tray

proc warn(text: string) =
  MessageBoxW(0, +$text, L"LaunchSplit", MB_ICONWARNING or MB_SETFOREGROUND)

# ---------------------------------------------------------------- Rendering

proc discardTarget() =
  icons.invalidateBitmaps()
  release brush
  release renderTarget

proc col(hexColor: int): D2D1_COLOR_F =
  D2D1_COLOR_F(r: float32((hexColor shr 16) and 0xFF) / 255, g: float32((hexColor shr 8) and 0xFF) / 255,
               b: float32(hexColor and 0xFF) / 255, a: 1)

proc rect(left, top, right, bottom: float): D2D1_RECT_F =
  D2D1_RECT_F(left: left.float32, top: top.float32, right: right.float32, bottom: bottom.float32)

proc paint(color: int, opacity = 1.0) =
  brush.setColor(col(color))
  brush.setOpacity(opacity.float32)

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
  let icon = icons.bitmap(renderTarget, item.target)
  let iconSize = min(24.0, rowH - 8)
  let iconY = top + (rowH - iconSize) / 2
  if icon != nil: renderTarget.drawBitmap(icon, rect(left + 8, iconY, left + 8 + iconSize, iconY + iconSize), 1)
  else:
    paint(Accent, 0.35); renderTarget.fillRect(rect(left + 8, iconY, left + 8 + iconSize, iconY + iconSize), brush)
    paint(TextColor); renderTarget.drawText(if item.label.len > 0: $item.label.runeAt(0) else: "?", letterTextFormat, rect(left + 8, iconY, left + 8 + iconSize, iconY + iconSize), brush)
  paint(TextColor)
  renderTarget.drawText(item.label, rowTextFormat, rect(left + 16 + iconSize, top, left + width - 6, top + rowH), brush)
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
  if renderTarget == nil:
    let targetSize = (width: int32(W * dpi.float / 96 + 0.5), height: int32(heightDip * dpi.float / 96 + 0.5))
    renderTarget = createHwndRenderTarget(factory, hwnd, targetSize.width, targetSize.height, dpi.float32, rkDefault)
    brush = createSolidBrush(renderTarget)
  renderTarget.beginDraw()
  renderTarget.setTransform(D2D1_MATRIX_3X2_F(m11: 1, m22: 1))
  renderTarget.clear(col(BorderColor))
  paint(BgColor); renderTarget.fillRect(rect(1, 1, W - 1, heightDip - 1), brush)
  let top = Pad + Head
  let bodyHeight = heightDip - Pad - Foot - top
  if filterMode:
    paint(HeadBg); renderTarget.fillRect(rect(Pad, Pad, W - Pad, top), brush)
    paint(TextColor); renderTarget.drawText("Filter: " & query & "▏", headTextFormat, rect(Pad + 10, Pad, W - Pad, top), brush)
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
  renderTarget.drawText("Esc schließen", subTextFormat, rect(Pad + 4, heightDip - Foot, W / 2, heightDip - 2), brush)
  if bisectState.depth > 0 or filterMode:
    renderTarget.drawText((if filterMode: "⌫ löschen · ⏎ starten" else: "⌫ zurück · Schritt " & $bisectState.depth), subTextFormat,
                rect(W / 2, heightDip - Foot, W - Pad - 4, heightDip - 2), brush)
  if icons.onEndDraw(renderTarget.endDraw()): discardTarget()

# ---------------------------------------------------------------- Zustand

proc hide() =
  ShowWindow(hwnd, SW_HIDE)
  bisectState.reset()
  path.setLen 0
  filterMode = false
  query = ""
  trimWorkingSet()

proc open() =
  let monitorMetrics = queryMonitorForCursor()
  dpi = monitorMetrics.dpi.UINT
  let workArea = monitorMetrics.workPx
  let workDip = (workArea.bottom - workArea.top).float * 96 / dpi.float
  let avail = workDip * 0.8 - Pad - Head - Foot
  let wanted = max((cfg.items.len + 1) div 2, min(cfg.items.len, 8))
  rows = max(2, min(wanted, int(avail / MinRow)))
  rowH = min(MaxRow, avail / rows.float)
  heightDip = Pad + Head + rows.float * rowH + Foot
  let widthPx = int32(W * dpi.float / 96 + 0.5)
  let heightPx = int32(heightDip * dpi.float / 96 + 0.5)
  let position = clampRectToWork((workArea.left + workArea.right - widthPx) div 2, (workArea.top + workArea.bottom - heightPx) div 2, widthPx, heightPx, workArea)
  discardTarget()                                      # size/DPI may have changed
  setOverlayAlpha(hwnd, 255)
  SetWindowPos(hwnd, HWND_TOPMOST, position.x, position.y, widthPx, heightPx, SWP_SHOWWINDOW)
  render()
  showAndFocus(hwnd)

proc launch(itemIndex: int) =
  let item = cfg.items[itemIndex]
  let workingDirectory = if item.workdir.len > 0: item.workdir else: defaultWorkdir(item.target)
  hide()
  if not executeTargetAsync(hwnd, ResolvedTarget(path: item.target, args: item.args, workdir: workingDirectory), lvOpenNormal, WM_APP_FAIL, itemIndex):
    trayIcon.balloon("LaunchSplit", "Start fehlgeschlagen: " & item.target)

proc applyConfig() =
  let (loaded, err) = loadConfig()
  if err.len > 0: warn(err)
  if loaded.warnings.len > 0: warn("Tasten in " & configPath() & ":\n" & loaded.warnings.join("\n"))
  cfg = loaded
  discardTarget()
  icons.clear()
  for item in cfg.items.mitems:
    if item.target.toLowerAscii.endsWith(".lnk"):
      let resolved = resolveShortcutOrPath(item.target)
      if resolved.path != item.target and resolved.path.len > 0:       # config values take precedence over those of the shortcut
        item.target = resolved.path
        if item.args.len == 0: item.args = resolved.args
        if item.workdir.len == 0: item.workdir = resolved.workdir
  bisectState = initBisect(cfg.items.len)
  path.setLen 0
  let parsedHotkey = parseHotkey(cfg.hotkey)
  if not parsedHotkey.ok: warn("Ungültiger Hotkey \"" & cfg.hotkey & "\" in " & configPath())
  elif not installHotkey(hwnd, HotkeyId, parsedHotkey):
    warn("Hotkey " & cfg.hotkey & " ist bereits belegt.\nAnderen Hotkey in " & configPath() & " eintragen und über das Tray-Menü neu laden.")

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

proc trayMenu() =
  case showMenu(hwnd, [(MenuHotkey, "Hotkey ändern …"), (MenuReload, "Konfiguration neu laden"), (MenuOpenConfig, "Konfiguration öffnen"),
                       (0, ""), (MenuExit, "Beenden")])
  of MenuHotkey:
    if changeHotkey(hwnd, HotkeyId, "LaunchSplit", configPath(), cfg.hotkey): applyConfig()
  of MenuReload: applyConfig()
  of MenuOpenConfig:
    if ShellExecuteW(0, L"open", +$configPath(), nil, nil, SW_SHOWNORMAL) <= 32:
      ShellExecuteW(0, L"open", L"notepad.exe", +$("\"" & configPath() & "\""), nil, SW_SHOWNORMAL)
  of MenuExit: DestroyWindow(hwnd)
  else: discard

proc wndProc(windowHandle: HWND, msg: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_HOTKEY:
    if IsWindowVisible(windowHandle) != 0: hide() else: open()
  of WM_KEYDOWN: onKey(uint32 wParam)
  of WM_CHAR: onChar(Rune(wParam.int))
  of WM_ACTIVATE:
    if LOWORD(wParam) == WA_INACTIVE and IsWindowVisible(windowHandle) != 0: hide()
  of WM_ERASEBKGND: return 1
  of WM_PAINT:
    finishPaint(windowHandle)
    if IsWindowVisible(windowHandle) != 0: render()
  of WM_APP_FAIL:
    if lParam >= 0 and lParam < cfg.items.len:
      trayIcon.balloon("LaunchSplit", "Start fehlgeschlagen (Fehler " & $wParam & "): " & cfg.items[lParam].target)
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
  if not acquireSingleInstance("LaunchSplit.SingleInstance"):
    warn("LaunchSplit läuft bereits (Tray-Icon).")
    return
  initCom()
  icons = initIconCache()
  factory = createD2DFactory()
  dwriteFactory = createDWriteFactory()
  rowTextFormat = dwriteFactory.createTextFormat("Segoe UI", 14, 400, DWRITE_TEXT_ALIGNMENT_LEADING)
  subTextFormat = dwriteFactory.createTextFormat("Segoe UI", 11, 400, DWRITE_TEXT_ALIGNMENT_LEADING)
  headTextFormat = dwriteFactory.createTextFormat("Segoe UI", 13, 600, DWRITE_TEXT_ALIGNMENT_LEADING)
  letterTextFormat = dwriteFactory.createTextFormat("Segoe UI", 13, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  hwnd = createOverlayWindow(GetModuleHandleW(nil), L"LaunchSplit", wndProc)
  doAssert hwnd != 0
  trayIcon = initTray(hwnd, WM_APP_TRAY, "LaunchSplit", appIcon())
  trayIcon.add()
  applyConfig()
  trimWorkingSet()
  var message: MSG
  while GetMessageW(addr message, 0, 0, 0) > 0:
    TranslateMessage(addr message)
    DispatchMessageW(addr message)

main()
