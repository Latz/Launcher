## Direct2D drawing of the 3x3 grid. Only runs while the overlay animates or after an input.
import std/unicode
import winim/lean
import numpad
import ../../core/[d2d_gfx, glass, icon_cache]

type
  Palette = object
    panel, tile, border, text, dim, accent: int
  View* = object
    slots*: SlotSet
    iconSources*: array[1 .. 9, string]   ## file (or shell item) the icon of each slot comes from
    running*: array[1 .. 9, bool]
    selected*: int                        ## digit of the highlighted tile
    showSubtitles*: bool
    dark*, solid*: bool
    progress*: float                      ## 0 = just opening, 1 = at rest

const
  PanelRadius = 16.0
  TileRadius = 10.0
  IconSize = 40.0
  DarkPalette = Palette(panel: 0x12151B, tile: 0x2A303C, border: 0xFFFFFF, text: 0xECEFF4, dim: 0x98A2B3, accent: 0x88C0D0)
  LightPalette = Palette(panel: 0xE4E8EE, tile: 0xFFFFFF, border: 0x000000, text: 0x1B1F27, dim: 0x5B6472, accent: 0x2B6C86)

var
  factory: ptr ID2D1Factory
  dwriteFactory: ptr IDWriteFactory
  nameFormat, subtitleFormat, badgeFormat, letterFormat: ptr IDWriteTextFormat
  renderTarget: ptr ID2D1HwndRenderTarget
  brush: ptr ID2D1SolidColorBrush
  renderTargetSize: (int32, int32)
  renderTargetDpi: float32
  icons: IconCache
  backdrop: tuple[pixels: seq[uint32], width, height: int]
  backdropBitmap: ptr ID2D1Bitmap
  backdropBrush: ptr ID2D1BitmapBrush

proc initRenderer*() =
  icons = initIconCache()
  factory = createD2DFactory()
  dwriteFactory = createDWriteFactory()
  nameFormat = dwriteFactory.createTextFormat("Segoe UI", 13, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  subtitleFormat = dwriteFactory.createTextFormat("Segoe UI", 11, 400, DWRITE_TEXT_ALIGNMENT_CENTER)
  badgeFormat = dwriteFactory.createTextFormat("Segoe UI", 12, 700, DWRITE_TEXT_ALIGNMENT_CENTER)
  letterFormat = dwriteFactory.createTextFormat("Segoe UI", 24, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  for textFormat in [nameFormat, subtitleFormat]: dwriteFactory.trimWithEllipsis(textFormat)

proc discardBackdropBrush() =
  release backdropBrush
  release backdropBitmap

proc discardTarget() =
  discardBackdropBrush()
  icons.invalidateBitmaps()
  release brush
  release renderTarget

proc loadIcons*(view: View) =
  ## Extracting an icon can take 100 ms and more; done with the configuration, the hotkey does not have to wait for it.
  icons.clear()
  for iconSource in view.iconSources:
    if iconSource.len > 0: discard icons.pixels(iconSource)

proc closeRenderer*() =
  discardTarget()
  icons.close()
  for textFormat in [nameFormat.addr, subtitleFormat.addr, badgeFormat.addr, letterFormat.addr]: release textFormat[]
  release dwriteFactory
  release factory

# --- Glass -------------------------------------------------------------------------

proc captureGlass*(x, y, widthPx, heightPx: int32) =
  ## Remember what is behind the window; it is drawn blurred below the panel.
  backdrop = captureBlurred(x, y, widthPx, heightPx)
  discardBackdropBrush()

proc releaseGlass*() =
  ## The copy of the screen is of no use while the overlay is hidden.
  backdrop.pixels = @[]
  discardBackdropBrush()

proc prepareGlass(view: View): bool =
  ## false = no backdrop: transparency switched off in Windows, or capture failed. The panel is then opaque.
  if view.solid or backdrop.pixels.len == 0: return false
  if backdropBrush == nil:
    try:
      backdropBitmap = renderTarget.createBitmap(backdrop.width, backdrop.height, backdrop.pixels[0].addr)
      backdropBrush = renderTarget.createBitmapBrush(backdropBitmap)
    except OSError: discard
    if backdropBrush == nil: return false
    backdropBrush.setScale(float32(WindowWidth / backdrop.width.float), float32(WindowHeight / backdrop.height.float))
  true

# --- Drawing -------------------------------------------------------------------------

proc paint(color: int, alpha = 1.0) =
  brush.setColor(D2D1_COLOR_F(r: float32((color shr 16) and 0xFF) / 255, g: float32((color shr 8) and 0xFF) / 255,
                              b: float32(color and 0xFF) / 255, a: alpha.float32))

proc rect(left, top, right, bottom: float): D2D1_RECT_F =
  D2D1_RECT_F(left: left.float32, top: top.float32, right: right.float32, bottom: bottom.float32)

proc rounded(box: Box, radius: float, grow = 0.0): D2D1_ROUNDED_RECT =
  D2D1_ROUNDED_RECT(rect: rect(box.left - grow, box.top - grow, box.right + grow, box.bottom + grow),
                    radiusX: float32(radius + grow), radiusY: float32(radius + grow))

proc drawBadge(palette: Palette, digit: int, right, top, opacity: float) =
  ## The key cap in the upper right corner of a tile.
  let badge = Box(left: right - 22, top: top, right: right, bottom: top + 20)
  paint(palette.accent, 0.20 * opacity); renderTarget.fillRoundedRect(rounded(badge, 5), brush)
  paint(palette.text, opacity)
  renderTarget.drawText($digit, badgeFormat, rect(badge.left, badge.top - 0.5, badge.right, badge.bottom - 0.5), brush)

proc drawTile(view: View, palette: Palette, digit: int) =
  let slot = view.slots[digit]
  let box = tileBox(digit)
  let isEmpty = slot.path.len == 0
  let isSelected = digit == view.selected
  let isRunning = view.running[digit]
  paint(palette.tile, if isEmpty: 0.25 elif isSelected: 1.0 else: 0.80)
  renderTarget.fillRoundedRect(rounded(box, TileRadius), brush)
  if isSelected: paint(palette.accent)
  elif isRunning: paint(palette.accent, 0.45)
  else: paint(palette.border, 0.10)
  renderTarget.drawRoundedRect(rounded(box, TileRadius), brush, if isSelected: 2 else: 1)
  drawBadge(palette, digit, box.right - 7, box.top + 7, if isEmpty: 0.4 else: 1.0)
  if isEmpty: return

  if isRunning:
    paint(palette.accent)
    renderTarget.fillEllipse(D2D1_ELLIPSE(point: D2D1_POINT_2F(x: float32(box.left + 14), y: float32(box.top + 14)), radiusX: 3.5, radiusY: 3.5), brush)

  # Icon, name and subtitle are one block; without a subtitle it moves down a little to stay centred.
  let hasSubtitle = view.showSubtitles and slot.subtitle.len > 0
  let contentTop = box.top + (if hasSubtitle: 13.0 else: 21.0)
  let centreX = (box.left + box.right) / 2
  let iconBox = rect(centreX - IconSize / 2, contentTop, centreX + IconSize / 2, contentTop + IconSize)
  let icon = icons.bitmap(renderTarget, view.iconSources[digit])
  if icon != nil: renderTarget.drawBitmap(icon, iconBox, 1)
  else:
    paint(palette.text)
    renderTarget.drawText(if slot.name.len > 0: $slot.name.runeAt(0) else: "?", letterFormat, iconBox, brush)
  let nameTop = contentTop + IconSize + 5
  paint(palette.text)
  renderTarget.drawText(slot.name, nameFormat, rect(box.left + 8, nameTop, box.right - 8, nameTop + 18), brush, clip = true)
  if hasSubtitle:
    paint(palette.dim)
    renderTarget.drawText(slot.subtitle, subtitleFormat, rect(box.left + 8, nameTop + 18, box.right - 8, nameTop + 34), brush, clip = true)

proc drawFooter(palette: Palette) =
  let footer = footerBox()
  paint(palette.tile, 0.45); renderTarget.fillRoundedRect(rounded(footer, 8), brush)
  drawBadge(palette, 0, footer.right - 7, footer.top + 5, 1.0)
  paint(palette.dim)
  renderTarget.drawText("Konfiguration öffnen", subtitleFormat, rect(footer.left, footer.top, footer.right, footer.bottom - 1), brush)

proc draw*(hwnd: HWND, widthPx, heightPx, dpi: int32, view: View) =
  ## `dpi` includes the shrinking on small screens, so everything here stays in unscaled DIPs.
  let size = (widthPx, heightPx)
  if renderTarget != nil and (size != renderTargetSize or dpi.float32 != renderTargetDpi): discardTarget()
  if renderTarget == nil:
    renderTarget = createHwndRenderTarget(factory, hwnd, widthPx, heightPx, dpi.float32, rkDefault, premultiplied = true)
    brush = createSolidBrush(renderTarget)
    (renderTargetSize, renderTargetDpi) = (size, dpi.float32)
  let palette = if view.dark: DarkPalette else: LightPalette
  renderTarget.beginDraw()
  # Opening: the panel grows slightly from its centre.
  let zoom = 0.95 + 0.05 * view.progress
  renderTarget.setTransform(D2D1_MATRIX_3X2_F(m11: zoom.float32, m22: zoom.float32, dx: float32(WindowWidth / 2 * (1 - zoom)),
                                              dy: float32(WindowHeight / 2 * (1 - zoom))))
  renderTarget.clear(D2D1_COLOR_F())                            # transparent outside the panel

  let panel = panelBox()
  for layer in 1 .. 7:
    paint(0x000000, 0.05 * (1 - layer / 8)); renderTarget.drawRoundedRect(rounded(panel, PanelRadius, grow = layer.float), brush, 2)
  let hasGlass = prepareGlass(view)
  if hasGlass: renderTarget.fillRoundedRect(rounded(panel, PanelRadius), backdropBrush)
  paint(palette.panel, if hasGlass: 0.78 else: 1.0); renderTarget.fillRoundedRect(rounded(panel, PanelRadius), brush)
  paint(palette.border, 0.12); renderTarget.drawRoundedRect(rounded(panel, PanelRadius), brush, 1)

  for digit in 1 .. 9: drawTile(view, palette, digit)
  drawFooter(palette)
  if icons.onEndDraw(renderTarget.endDraw()): discardTarget()
