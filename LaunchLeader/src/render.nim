## Direct2D overlay in "stealth glass" style: header line (path), grid of the current level, footer line.
## Drawing only happens on fade-in and on a key press.
import std/[math, os]
import winim/lean
import config, leader
import ../../core/d2d_gfx

const
  W* = 720.0               # Breite in DIPs
  Radius = 12.0
  Head = 54.0
  Foot = 46.0
  RowH = 46.0
  GridPad = 12.0
  Side = 22.0
  # Farben
  Bg = 0x0F141C
  White = 0xFFFFFF
  TextColor = 0xE6EDF3
  DimColor = 0x7D8590
  BadgeBg = 0x1B2432
  Accent = 0x5CE1E6

var
  factory: ptr ID2D1Factory
  dwriteFactory: ptr IDWriteFactory
  pathTextFormat, infoTextFormat, badgeTextFormat, labelTextFormat, footerTextFormat: ptr IDWriteTextFormat
  renderTarget: ptr ID2D1HwndRenderTarget
  brush: ptr ID2D1SolidColorBrush
  renderTargetSize: (int32, int32)
  renderTargetDpi: float32

proc initRenderer*() =
  factory = createD2DFactory()
  dwriteFactory = createDWriteFactory()
  # Cascadia Mono only exists from Windows 11; a missing name would fall back to a proportional font
  let monospaceFont = if fileExists(getEnv("WINDIR") / "Fonts" / "CascadiaMono.ttf"): "Cascadia Mono" else: "Consolas"
  pathTextFormat = dwriteFactory.createTextFormat(monospaceFont, 16, 400, DWRITE_TEXT_ALIGNMENT_LEADING)
  infoTextFormat = dwriteFactory.createTextFormat("Segoe UI", 12, 400, DWRITE_TEXT_ALIGNMENT_TRAILING)
  badgeTextFormat = dwriteFactory.createTextFormat(monospaceFont, 15, 400, DWRITE_TEXT_ALIGNMENT_CENTER)
  labelTextFormat = dwriteFactory.createTextFormat("Segoe UI", 15, 400, DWRITE_TEXT_ALIGNMENT_LEADING)
  footerTextFormat = dwriteFactory.createTextFormat("Segoe UI", 12.5, 400, DWRITE_TEXT_ALIGNMENT_LEADING)

proc discardTarget*() =
  release brush
  release renderTarget

proc heightFor*(items, columns: int): float =
  ## Height in DIPs for a level with `items` entries.
  Head + 2 * GridPad + ceil(items / columns).float * RowH + Foot

proc col(hexColor: int, alpha = 1.0): D2D1_COLOR_F =
  D2D1_COLOR_F(r: float32((hexColor shr 16) and 0xFF) / 255, g: float32((hexColor shr 8) and 0xFF) / 255,
               b: float32(hexColor and 0xFF) / 255, a: alpha.float32)

proc rect(left, top, right, bottom: float): D2D1_RECT_F =
  D2D1_RECT_F(left: left.float32, top: top.float32, right: right.float32, bottom: bottom.float32)

proc rounded(rectangle: D2D1_RECT_F, radius: float): D2D1_ROUNDED_RECT =
  D2D1_ROUNDED_RECT(rect: rectangle, radiusX: radius.float32, radiusY: radius.float32)

proc paint(color: int, alpha = 1.0) = brush.setColor(col(color, alpha))

proc hline(lineY, totalHeight: float) =
  paint(White, 0.06)
  renderTarget.drawLine(D2D1_POINT_2F(x: Side.float32, y: lineY.float32), D2D1_POINT_2F(x: float32(W - Side), y: lineY.float32), brush, 1)

proc draw*(hwnd: HWND, dpi: int, leader: Leader, cfg: Config) =
  let currentLevel = leader.level
  let totalHeight = heightFor(currentLevel.children.len, cfg.columns)
  let size = (int32(W * dpi.float / 96 + 0.5), int32(totalHeight * dpi.float / 96 + 0.5))
  if renderTarget != nil and (size != renderTargetSize or dpi.float32 != renderTargetDpi): discardTarget()
  if renderTarget == nil:
    renderTarget = createHwndRenderTarget(factory, hwnd, size[0], size[1], dpi.float32, rkDefault, premultiplied = true)
    brush = createSolidBrush(renderTarget)
    (renderTargetSize, renderTargetDpi) = (size, dpi.float32)
  renderTarget.beginDraw()
  renderTarget.setTransform(D2D1_MATRIX_3X2_F(m11: 1, m22: 1))
  renderTarget.clear(D2D1_COLOR_F())                            # transparent: only the rounded box is visible
  let box = rounded(rect(0.5, 0.5, W - 0.5, totalHeight - 0.5), Radius)
  paint(Bg, 0.92); renderTarget.fillRoundedRect(box, brush)
  paint(White, 0.08); renderTarget.drawRoundedRect(box, brush, 1)

  # Kopfzeile
  paint(TextColor); renderTarget.drawText(leader.pathText, pathTextFormat, rect(Side, 0, W - 260, Head), brush)
  paint(DimColor); renderTarget.drawText("DELAY: " & $cfg.delayMs & "ms  •  ESC TO CANCEL", infoTextFormat, rect(W - 300, 0, W - Side, Head), brush)
  hline(Head, totalHeight)

  # Raster
  let columnWidth = (W - 2 * Side) / cfg.columns.float
  for childIndex, childNode in currentLevel.children:
    let cellX = Side + (childIndex mod cfg.columns).float * columnWidth
    let cellY = Head + GridPad + (childIndex div cfg.columns).float * RowH
    let badge = rect(cellX, cellY + 8, cellX + 40, cellY + RowH - 8)
    paint(BadgeBg); renderTarget.fillRoundedRect(rounded(badge, 4), brush)
    paint(White, 0.05); renderTarget.drawRoundedRect(rounded(badge, 4), brush, 1)
    paint(Accent); renderTarget.drawText("[" & $childNode.key & "]", badgeTextFormat, badge, brush)
    let group = childNode.children.len > 0
    if group: paint(Accent) else: paint(TextColor)
    renderTarget.drawText((if group: "+ " & childNode.label & "…" else: childNode.label), labelTextFormat, rect(cellX + 50, cellY, cellX + columnWidth - 8, cellY + RowH), brush, clip = true)

  # footer line
  let footerY = totalHeight - Foot
  hline(footerY, totalHeight)
  var footerText = ""
  if leader.stack.len > 1:
    let currentKey = leader.level.key
    footerText.add "[⌫] Back (" & (if currentKey == RecentKey: "Space" else: $currentKey) & ")      "
  footerText.add "[Esc] Cancel"
  if leader.stack.len == 1 and leader.recent.len > 0: footerText.add "      [Space] Recent Apps"
  paint(DimColor); renderTarget.drawText(footerText, footerTextFormat, rect(Side, footerY, W - Side, totalHeight), brush)
  if renderTarget.endDraw() == D2DERR_RECREATE_TARGET: discardTarget()
