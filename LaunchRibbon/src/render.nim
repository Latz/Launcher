## Direct2D drawing of the ribbon. Only runs while something moves or after an input.
import std/unicode
import winim/lean
import config, ribbon
import ../../core/[d2d_gfx, glass, icon_cache]

type
  Palette = object
    panel, card, border, text, dim: int
  View* = object
    apps*: seq[App]
    iconSources*: seq[string]        ## file (or shell item) the icon of each app comes from
    windowTitles*: seq[string]
    running*: seq[bool]
    ribbon*: Ribbon
    focused*: int                    ## index into `apps`, -1 = no apps
    dark*, solid*: bool

const
  IconSize = 38.0
  TooltipMaxWidth = 376.0
  ThreadColors = [0x22D3EE, 0x8B5CF6, 0xE879F9]          # cyan, violet, magenta
  Accent = 0x8B5CF6
  RunningColor = 0x22C55E
  DarkPalette = Palette(panel: 0x12151B, card: 0x2A303C, border: 0xFFFFFF, text: 0xECEFF4, dim: 0x98A2B3)
  LightPalette = Palette(panel: 0xE4E8EE, card: 0xFFFFFF, border: 0x000000, text: 0x1B1F27, dim: 0x5B6472)

var
  factory: ptr ID2D1Factory
  dwriteFactory: ptr IDWriteFactory
  nameFormat, badgeFormat, letterFormat, tooltipFormat, arrowFormat: ptr IDWriteTextFormat
  renderTarget: ptr ID2D1HwndRenderTarget
  brush: ptr ID2D1SolidColorBrush
  threadBrush: ptr ID2D1LinearGradientBrush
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
  nameFormat = dwriteFactory.createTextFormat("Segoe UI", 12, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  badgeFormat = dwriteFactory.createTextFormat("Segoe UI", 11, 700, DWRITE_TEXT_ALIGNMENT_CENTER)
  letterFormat = dwriteFactory.createTextFormat("Segoe UI", 24, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  tooltipFormat = dwriteFactory.createTextFormat("Segoe UI", 12, 400, DWRITE_TEXT_ALIGNMENT_CENTER)
  arrowFormat = dwriteFactory.createTextFormat("Segoe UI", 20, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  for textFormat in [nameFormat, tooltipFormat]: dwriteFactory.trimWithEllipsis(textFormat)

proc discardBackdropBrush() =
  release backdropBrush
  release backdropBitmap

proc discardTarget() =
  discardBackdropBrush()
  icons.invalidateBitmaps()
  release threadBrush
  release brush
  release renderTarget

proc loadIcons*(view: View) =
  ## Extracting an icon can take 100 ms and more; done with the configuration, the hotkey does not have to wait for it.
  discardTarget()                                # the gradient depends on the length of the band
  icons.clear()
  for iconSource in view.iconSources: discard icons.pixels(iconSource)

proc closeRenderer*() =
  discardTarget()
  icons.close()
  for textFormat in [nameFormat.addr, badgeFormat.addr, letterFormat.addr, tooltipFormat.addr, arrowFormat.addr]: release textFormat[]
  release dwriteFactory
  release factory

# --- Glass -------------------------------------------------------------------------

proc captureGlass*(x, y, widthPx, heightPx: int32) =
  ## Remember what is behind the window; it is drawn blurred below the band.
  backdrop = captureBlurred(x, y, widthPx, heightPx)
  discardBackdropBrush()

proc releaseGlass*() =
  ## The copy of the screen is of no use while the overlay is hidden.
  backdrop.pixels = @[]
  discardBackdropBrush()

proc prepareGlass(view: View): bool =
  ## false = no backdrop: transparency switched off in Windows, or capture failed. The band is then opaque.
  if view.solid or backdrop.pixels.len == 0: return false
  if backdropBrush == nil:
    try:
      backdropBitmap = renderTarget.createBitmap(backdrop.width, backdrop.height, backdrop.pixels[0].addr)
      backdropBrush = renderTarget.createBitmapBrush(backdropBitmap)
    except OSError: discard
    if backdropBrush == nil: return false
    backdropBrush.setScale(float32(windowWidth(view.ribbon) / backdrop.width.float), float32(windowHeight(view.ribbon) / backdrop.height.float))
  true

# --- Drawing -------------------------------------------------------------------------

proc toColor(color: int, alpha = 1.0): D2D1_COLOR_F =
  D2D1_COLOR_F(r: float32((color shr 16) and 0xFF) / 255, g: float32((color shr 8) and 0xFF) / 255, b: float32(color and 0xFF) / 255, a: alpha.float32)

proc paint(color: int, alpha = 1.0) = brush.setColor(toColor(color, alpha))

proc toD2D(point: CurvePoint): D2D1_POINT_2F = D2D1_POINT_2F(x: point.x.float32, y: point.y.float32)

proc rect(left, top, right, bottom: float): D2D1_RECT_F =
  D2D1_RECT_F(left: left.float32, top: top.float32, right: right.float32, bottom: bottom.float32)

proc rounded(left, top, right, bottom, radius: float): D2D1_ROUNDED_RECT =
  D2D1_ROUNDED_RECT(rect: rect(left, top, right, bottom), radiusX: radius.float32, radiusY: radius.float32)

proc createPath(start: CurvePoint, segments: seq[Bezier], closed: bool): ptr ID2D1PathGeometry =
  var d2dSegments: seq[D2D1_BEZIER_SEGMENT]
  for segment in segments:
    d2dSegments.add D2D1_BEZIER_SEGMENT(point1: toD2D(segment.control1), point2: toD2D(segment.control2), point3: toD2D(segment.finish))
  factory.createBezierPath(toD2D(start), d2dSegments, closed)

proc createBand(ribbon: Ribbon): ptr ID2D1PathGeometry =
  ## Upper edge, round end, lower edge back, round end.
  let (left, right) = (bandLeft(ribbon) + BandHalfHeight, bandRight(ribbon) - BandHalfHeight)
  let (leftY, rightY) = (bandY(ribbon, left), bandY(ribbon, right))
  const Handle = BandHalfHeight * 4 / 3            # one Bézier that looks like a half circle
  let start: CurvePoint = (left, leftY - BandHalfHeight)
  var outline = bezierSegments(ribbon, left, right, -BandHalfHeight)
  outline.add (control1: (right + Handle, rightY - BandHalfHeight), control2: (right + Handle, rightY + BandHalfHeight),
               finish: (right, rightY + BandHalfHeight))
  outline.add bezierSegments(ribbon, right, left, BandHalfHeight)
  outline.add (control1: (left - Handle, leftY + BandHalfHeight), control2: (left - Handle, leftY - BandHalfHeight), finish: start)
  createPath(start, outline, closed = true)

proc drawBand(view: View, palette: Palette) =
  var band = createBand(view.ribbon)
  if band == nil: return
  defer: release band
  for layer in 1 .. 7:
    paint(0x000000, 0.04 * (1 - layer / 8)); renderTarget.drawGeometry(band, brush, float32(2 * layer))
  let hasGlass = prepareGlass(view)
  if hasGlass: renderTarget.fillGeometry(band, backdropBrush)
  paint(palette.panel, if hasGlass: 0.66 else: 1.0); renderTarget.fillGeometry(band, brush)
  paint(palette.border, 0.14); renderTarget.drawGeometry(band, brush, 1)

proc drawThread(ribbon: Ribbon) =
  ## The glowing line through the centres of the cards.
  let (left, right) = (bandLeft(ribbon) + BandHalfHeight / 2, bandRight(ribbon) - BandHalfHeight / 2)
  var thread = createPath((left, bandY(ribbon, left)), bezierSegments(ribbon, left, right), closed = false)
  if thread == nil: return
  defer: release thread
  for (width, opacity) in [(14.0, 0.10), (9.0, 0.16), (5.0, 0.30), (2.0, 1.0)]:
    threadBrush.setOpacity(opacity.float32)
    renderTarget.drawGeometry(thread, threadBrush, width.float32)

proc drawCard(view: View, palette: Palette, card: Card) =
  ## Drawn in its own coordinates around (0, 0); the transform moves and scales it.
  let app = view.apps[card.appIndex]
  let isFocused = card.appIndex == view.focused
  let opacity = card.opacity
  renderTarget.setTransform(D2D1_MATRIX_3X2_F(m11: card.scale.float32, m22: card.scale.float32, dx: card.x.float32, dy: card.y.float32))
  const (HalfWidth, HalfHeight) = (CardWidth / 2, CardHeight / 2)
  let body = rounded(-HalfWidth, -HalfHeight, HalfWidth, HalfHeight, 13)
  if isFocused:
    for layer in 1 .. 5:
      paint(Accent, 0.16 * (1 - layer / 6) * opacity); renderTarget.drawRoundedRect(body, brush, float32(3 * layer))
  paint(palette.card, (if isFocused: 1.0 else: 0.96) * opacity); renderTarget.fillRoundedRect(body, brush)
  if isFocused: paint(Accent, opacity) else: paint(palette.border, 0.12 * opacity)
  renderTarget.drawRoundedRect(body, brush, if isFocused: 1.8 else: 1)

  let iconTop = -HalfHeight + 16
  let iconBox = rect(-IconSize / 2, iconTop, IconSize / 2, iconTop + IconSize)
  let icon = icons.bitmap(renderTarget, view.iconSources[card.appIndex])
  if icon != nil: renderTarget.drawBitmap(icon, iconBox, opacity.float32)
  else:
    paint(palette.text, opacity)
    renderTarget.drawText(if app.name.len > 0: $app.name.runeAt(0) else: "?", letterFormat, iconBox, brush)
  paint(palette.text, opacity)
  renderTarget.drawText(app.name, nameFormat, rect(-HalfWidth + 3, HalfHeight - 25, HalfWidth - 3, HalfHeight - 7), brush, clip = true)
  if app.shortcut != '\0':
    paint(palette.card, opacity); renderTarget.fillRoundedRect(rounded(HalfWidth - 20, -HalfHeight + 4, HalfWidth - 4, -HalfHeight + 20, 5), brush)
    paint(Accent, 0.28 * opacity); renderTarget.fillRoundedRect(rounded(HalfWidth - 20, -HalfHeight + 4, HalfWidth - 4, -HalfHeight + 20, 5), brush)
    paint(palette.text, opacity)
    renderTarget.drawText($app.shortcut, badgeFormat, rect(HalfWidth - 20, -HalfHeight + 3, HalfWidth - 4, -HalfHeight + 19), brush)
  if view.running[card.appIndex]:
    paint(RunningColor, opacity)
    renderTarget.fillEllipse(D2D1_ELLIPSE(point: toD2D((-HalfWidth + 11, -HalfHeight + 11)), radiusX: 3.5, radiusY: 3.5), brush)
  renderTarget.setTransform(D2D1_MATRIX_3X2_F(m11: 1, m22: 1))

proc tooltipText(view: View): string =
  ## Window title of a running program, otherwise the path; the end of a path says more than its beginning.
  const MaxCharacters = 46
  if view.focused < 0: return "Keine Programme: \"apps\" ist leer"
  if view.running[view.focused]:
    let windowTitle = view.windowTitles[view.focused]
    result = if windowTitle.runeLen > MaxCharacters: windowTitle.runeSubStr(0, MaxCharacters) & "…" else: windowTitle
    return (if result.len > 0: result & "  •  " else: "") & "Aktiv"
  result = view.apps[view.focused].path
  if result.runeLen > MaxCharacters: result = "…" & result.runeSubStr(-MaxCharacters)

proc drawTooltip(view: View, palette: Palette) =
  let card = if view.focused < 0: Card(x: windowWidth(view.ribbon) / 2, y: baseline(view.ribbon), scale: 1)   # no apps: only the hint
             else: cardAt(view.ribbon, view.focused)
  let text = tooltipText(view)
  # shortcut: width estimated from the number of characters, measure with IDWriteTextLayout if titles get cut off
  let halfWidth = min(TooltipMaxWidth, text.runeLen.float * 6.8 + 28) / 2
  let centreX = clamp(card.x, halfWidth + 8, windowWidth(view.ribbon) - halfWidth - 8)
  let bottom = card.y - CardHeight * card.scale / 2 - TooltipGap
  let bubble = rounded(centreX - halfWidth, bottom - TooltipHeight, centreX + halfWidth, bottom, 9)
  for layer in 1 .. 4:
    paint(0x000000, 0.05 * (1 - layer / 5)); renderTarget.drawRoundedRect(bubble, brush, float32(2 * layer))
  paint(palette.panel, 0.95); renderTarget.fillRoundedRect(bubble, brush)
  paint(Accent, 0.55); renderTarget.drawRoundedRect(bubble, brush, 1)
  paint(palette.text)
  renderTarget.drawText(text, tooltipFormat, rect(centreX - halfWidth + 8, bottom - TooltipHeight, centreX + halfWidth - 8, bottom - 1), brush, clip = true)

proc drawArrows(ribbon: Ribbon, palette: Palette) =
  ## More cards on this side.
  proc arrow(text: string, x: float) =
    let y = bandY(ribbon, x)
    paint(palette.text, 0.8)
    renderTarget.drawText(text, arrowFormat, rect(x - 10, y - 16, x + 10, y + 12), brush)
  if ribbon.scroll > 0.5: arrow("‹", bandLeft(ribbon) + 14)
  if ribbon.scroll + ribbon.visibleCount.float < ribbon.appCount.float - 0.5: arrow("›", bandRight(ribbon) - 14)

proc draw*(hwnd: HWND, widthPx, heightPx, dpi: int32, view: View) =
  let size = (widthPx, heightPx)
  if renderTarget != nil and (size != renderTargetSize or dpi.float32 != renderTargetDpi): discardTarget()
  if renderTarget == nil:
    renderTarget = createHwndRenderTarget(factory, hwnd, widthPx, heightPx, dpi.float32, rkDefault, premultiplied = true)
    brush = createSolidBrush(renderTarget)
    var stops: seq[D2D1_GRADIENT_STOP]
    for stopIndex, color in ThreadColors:
      stops.add D2D1_GRADIENT_STOP(position: float32(stopIndex / ThreadColors.high), color: toColor(color))
    threadBrush = renderTarget.createLinearGradientBrush(toD2D((bandLeft(view.ribbon), 0.0)), toD2D((bandRight(view.ribbon), 0.0)), stops)
    (renderTargetSize, renderTargetDpi) = (size, dpi.float32)
  let palette = if view.dark: DarkPalette else: LightPalette
  renderTarget.beginDraw()
  renderTarget.setTransform(D2D1_MATRIX_3X2_F(m11: 1, m22: 1))
  renderTarget.clear(D2D1_COLOR_F())                            # transparent outside the band
  drawBand(view, palette)
  drawThread(view.ribbon)
  drawArrows(view.ribbon, palette)
  for card in calcRibbonGeometry(view.ribbon): drawCard(view, palette, card)
  drawTooltip(view, palette)
  if icons.onEndDraw(renderTarget.endDraw()): discardTarget()
