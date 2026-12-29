## Direct2D drawing of the bubble cluster. Only runs while the overlay animates or after an input.
import std/[math, sequtils, strutils, times, unicode]
import winim/lean
import pulse
import ../../core/[d2d_gfx, glass, icon_cache]

const
  # Geometry in DIPs
  Margin = 8.0               # transparent rim, room for the soft shadow
  PanelPadding = 18.0        # between the outermost bubble and the edge of the disc
  MinPanelRadius = 170.0
  CardWidth = 400.0
  CardHeight = 78.0
  CardGap = 10.0
  LabelRadius = 38.0         # bubbles from this size on show their name

type
  Palette = object
    panel, bubble, border, text, dim, accent, onAccent: int
  View* = object
    entries*: seq[UsageEntry]
    bubbles*: seq[Bubble]
    selected*: int           ## index into `bubbles`
    dark*, solid*: bool
    progress*: float         ## 0 = just opening, 1 = at rest

const
  DarkPalette = Palette(panel: 0x12151B, bubble: 0x2A303C, border: 0xFFFFFF, text: 0xECEFF4, dim: 0x98A2B3,
                        accent: 0x88C0D0, onAccent: 0x12151B)
  LightPalette = Palette(panel: 0xE4E8EE, bubble: 0xFFFFFF, border: 0x000000, text: 0x1B1F27, dim: 0x5B6472,
                         accent: 0x2B6C86, onAccent: 0xFFFFFF)
  # Ring between two zones, halfway between the largest bubbles on both sides; the last zone ends at the disc edge.
  ZoneBoundary: array[pulse.Zone, float] = [147.0, 241.0, Inf]
  ZoneLabel: array[pulse.Zone, string] = ["HÄUFIG", "AKTIV", "SELTEN"]
  ZoneOpacity: array[pulse.Zone, float] = [1.0, 0.95, 0.70]

var
  factory: ptr ID2D1Factory
  dwriteFactory: ptr IDWriteFactory
  nameFormat, detailFormat, bubbleFormat, letterFormat, keyFormat, zoneFormat: ptr IDWriteTextFormat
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
  nameFormat = dwriteFactory.createTextFormat("Segoe UI", 15, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  detailFormat = dwriteFactory.createTextFormat("Segoe UI", 12, 400, DWRITE_TEXT_ALIGNMENT_CENTER)
  bubbleFormat = dwriteFactory.createTextFormat("Segoe UI", 11, 400, DWRITE_TEXT_ALIGNMENT_CENTER)
  letterFormat = dwriteFactory.createTextFormat("Segoe UI", 20, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  keyFormat = dwriteFactory.createTextFormat("Segoe UI", 11, 700, DWRITE_TEXT_ALIGNMENT_CENTER)
  zoneFormat = dwriteFactory.createTextFormat("Segoe UI", 9, 600, DWRITE_TEXT_ALIGNMENT_CENTER)

proc discardBackdropBrush() =
  release backdropBrush
  release backdropBitmap

proc discardTarget() =
  discardBackdropBrush()
  icons.invalidateBitmaps()
  release brush
  release renderTarget

proc preloadIcon*(path: string) =
  ## Extracting an icon can take 100 ms and more; done while recording, the hotkey does not have to wait for it.
  discard icons.pixels(path)

proc closeRenderer*() =
  discardTarget()
  icons.close()
  for textFormat in [nameFormat.addr, detailFormat.addr, bubbleFormat.addr, letterFormat.addr, keyFormat.addr, zoneFormat.addr]:
    release textFormat[]
  release dwriteFactory
  release factory

# --- Geometry --------------------------------------------------------------------

proc panelRadius(view: View): float = max(MinPanelRadius, clusterRadius(view.bubbles) + PanelPadding)
proc windowWidth*(view: View): float = 2 * max(panelRadius(view) + Margin, CardWidth / 2 + Margin)
proc windowHeight*(view: View): float = 2 * (panelRadius(view) + Margin) + CardGap + CardHeight
proc centre(view: View): tuple[x, y: float] = (windowWidth(view) / 2, panelRadius(view) + Margin)

proc bubbleAtPoint*(view: View, x, y: float): int =
  ## Point in window DIPs, -1 if there is no bubble.
  view.bubbles.bubbleAt(x - view.centre.x, y - view.centre.y)

proc insidePanel*(view: View, x, y: float): bool =
  let cardTop = 2 * (panelRadius(view) + Margin) + CardGap - Margin
  hypot(x - view.centre.x, y - view.centre.y) <= panelRadius(view) or
    (abs(x - view.centre.x) <= CardWidth / 2 and y >= cardTop and y <= cardTop + CardHeight)

# --- Drawing ---------------------------------------------------------------------

proc paint(color: int, alpha = 1.0) =
  brush.setColor(D2D1_COLOR_F(r: float32((color shr 16) and 0xFF) / 255, g: float32((color shr 8) and 0xFF) / 255,
                              b: float32(color and 0xFF) / 255, a: alpha.float32))

proc circle(x, y, radius: float): D2D1_ELLIPSE =
  D2D1_ELLIPSE(point: D2D1_POINT_2F(x: x.float32, y: y.float32), radiusX: radius.float32, radiusY: radius.float32)

proc rect(left, top, right, bottom: float): D2D1_RECT_F =
  D2D1_RECT_F(left: left.float32, top: top.float32, right: right.float32, bottom: bottom.float32)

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
    backdropBrush.setScale(float32(windowWidth(view) / backdrop.width.float), float32(windowHeight(view) / backdrop.height.float))
  true

proc drawGlow(x, y, radius, strength: float, palette: Palette) =
  ## Accent halo that fades outwards.
  for layer in 1 .. 6:
    let falloff = 1 - layer / 7
    paint(palette.accent, strength * falloff * falloff)
    renderTarget.drawEllipse(circle(x, y, radius + 1.5 * layer.float), brush, 2)

proc drawBubble(view: View, palette: Palette, bubbleIndex: int) =
  let bubble = view.bubbles[bubbleIndex]
  let entry = view.entries[bubble.entryIndex]
  let selected = bubbleIndex == view.selected
  let opacity = if selected: 1.0 else: ZoneOpacity[bubble.zone]
  let (x, y) = (view.centre.x + bubble.x, view.centre.y + bubble.y)
  if selected: drawGlow(x, y, bubble.radius, 0.7, palette)
  elif bubble.zone == zoneCore: drawGlow(x, y, bubble.radius, 0.28, palette)
  paint(palette.bubble, opacity)
  renderTarget.fillEllipse(circle(x, y, bubble.radius), brush)
  if selected: paint(palette.accent)
  elif bubble.zone == zoneCore: paint(palette.accent, 0.55)
  else: paint(palette.border, 0.14 * opacity)
  renderTarget.drawEllipse(circle(x, y, bubble.radius), brush, if selected: 2.5 else: 1)

  # Icon, in larger bubbles with the name below
  let hasLabel = bubble.radius >= LabelRadius
  let iconHalf = bubble.radius * (if hasLabel: 0.38 else: 0.52)
  let iconY = if hasLabel: y - bubble.radius * 0.18 else: y
  let iconBox = rect(x - iconHalf, iconY - iconHalf, x + iconHalf, iconY + iconHalf)
  let icon = icons.bitmap(renderTarget, entry.path)
  if icon != nil: renderTarget.drawBitmap(icon, iconBox, opacity.float32)
  else:
    paint(palette.text, opacity)
    renderTarget.drawText(if entry.name.len > 0: $entry.name.runeAt(0) else: "?", letterFormat, iconBox, brush)
  if hasLabel:
    paint(palette.text)
    let textTop = y + bubble.radius * 0.28
    renderTarget.drawText(shortName(entry.name, int(bubble.radius * 0.23)), bubbleFormat,
                          rect(x - bubble.radius * 0.85, textTop, x + bubble.radius * 0.85, textTop + 16), brush, clip = true)

  # Direct key on the lower right edge, pin mark on the upper right
  let badgeOffset = bubble.radius * 0.70
  if entry.customKey.len > 0:
    let keyCircle = circle(x + badgeOffset, y + badgeOffset, 9)
    paint(palette.panel); renderTarget.fillEllipse(keyCircle, brush)
    paint(if selected: palette.accent else: palette.dim, 0.8); renderTarget.drawEllipse(keyCircle, brush, 1)
    paint(palette.text)
    renderTarget.drawText(entry.customKey, keyFormat, rect(x + badgeOffset - 9, y + badgeOffset - 9.5,
                                                          x + badgeOffset + 9, y + badgeOffset + 8.5), brush)
  if entry.pinned:
    let pinCircle = circle(x + badgeOffset, y - badgeOffset, 5)
    paint(palette.accent); renderTarget.fillEllipse(pinCircle, brush)
    paint(palette.panel); renderTarget.drawEllipse(pinCircle, brush, 1.5)

proc drawCard(view: View, palette: Palette, top: float) =
  ## Details of the selected bubble; always in the same place, so it never covers other bubbles.
  let (left, right) = (view.centre.x - CardWidth / 2, view.centre.x + CardWidth / 2)
  if view.bubbles.len == 0:
    paint(palette.dim)
    renderTarget.drawText("Noch leer: Programme erscheinen hier, sobald du sie benutzt.", detailFormat,
                          rect(left, top, right, top + CardHeight), brush)
    return
  let bubble = view.bubbles[view.selected]
  let entry = view.entries[bubble.entryIndex]
  paint(palette.text)
  renderTarget.drawText(shortName(entry.name, 46), nameFormat, rect(left + 12, top + 7, right - 12, top + 29), brush, clip = true)
  var details: seq[string]
  if entry.lastUsedUnix > 0:
    details = @[$entry.launchCount & " × genutzt", "Aktualität " & $int(round(bubble.freshness * 100)) & " %",
                relativeTime(getTime().toUnix - entry.lastUsedUnix)]
  else: details.add "noch nicht genutzt"
  if entry.customKey.len > 0: details.add "Taste " & entry.customKey
  if entry.pinned: details.add "angeheftet"
  renderTarget.drawText(details.join("  ·  "), detailFormat, rect(left + 12, top + 30, right - 12, top + 48), brush)
  paint(palette.dim)
  renderTarget.drawText("Rechtsklick anheften  ·  Mittelklick neue Instanz  ·  Entf entfernen", detailFormat,
                        rect(left + 12, top + 50, right - 12, top + 70), brush)

proc labelSpot(view: View, distance: float): tuple[x, y: float] =
  ## Place for a zone name at this distance from the centre: at the top, or the nearest spot no bubble covers.
  for stepNumber in 0 .. 35:
    let angle = degToRad(-90 + float((stepNumber + 1) div 2) * 10 * (if stepNumber mod 2 == 1: 1.0 else: -1.0))
    let spot = (x: distance * cos(angle), y: distance * sin(angle))
    if view.bubbles.allIt(hypot(it.x - spot.x, it.y - spot.y) > it.radius + 22): return spot
  (0.0, -distance)

proc draw*(hwnd: HWND, widthPx, heightPx, dpi: int32, view: View) =
  ## `dpi` includes the shrinking on small screens, so everything here stays in unscaled DIPs.
  let size = (widthPx, heightPx)
  if renderTarget != nil and (size != renderTargetSize or dpi.float32 != renderTargetDpi): discardTarget()
  if renderTarget == nil:
    renderTarget = createHwndRenderTarget(factory, hwnd, widthPx, heightPx, dpi.float32, rkDefault, premultiplied = true)
    brush = createSolidBrush(renderTarget)
    (renderTargetSize, renderTargetDpi) = (size, dpi.float32)
  let palette = if view.dark: DarkPalette else: LightPalette
  let (centreX, centreY) = view.centre
  let radius = panelRadius(view)
  renderTarget.beginDraw()
  # Opening: everything grows from the centre of the disc.
  let zoom = 0.94 + 0.06 * view.progress
  renderTarget.setTransform(D2D1_MATRIX_3X2_F(m11: zoom.float32, m22: zoom.float32, dx: float32(centreX * (1 - zoom)),
                                              dy: float32(centreY * (1 - zoom))))
  renderTarget.clear(D2D1_COLOR_F())                            # transparent outside the disc and the card

  let disc = circle(centreX, centreY, radius)
  let cardTop = centreY + radius + CardGap
  let card = D2D1_ROUNDED_RECT(rect: rect(centreX - CardWidth / 2, cardTop, centreX + CardWidth / 2, cardTop + CardHeight),
                               radiusX: 14, radiusY: 14)
  for layer in 1 .. 6:
    paint(0x000000, 0.05 * (1 - layer / 7)); renderTarget.drawEllipse(circle(centreX, centreY, radius + layer.float), brush, 2)
  let hasGlass = prepareGlass(view)
  if hasGlass:
    renderTarget.fillEllipse(disc, backdropBrush)
    renderTarget.fillRoundedRect(card, backdropBrush)
  paint(palette.panel, if hasGlass: 0.80 else: 1.0)
  renderTarget.fillEllipse(disc, brush)
  renderTarget.fillRoundedRect(card, brush)
  paint(palette.border, 0.12)
  renderTarget.drawEllipse(disc, brush, 1)
  renderTarget.drawRoundedRect(card, brush, 1)

  # Zone rings with their names, only as far as the disc reaches
  for zone in pulse.Zone:
    let ringRadius = min(ZoneBoundary[zone], radius)
    if ringRadius < radius:
      paint(palette.border, 0.10)
      renderTarget.drawEllipse(circle(centreX, centreY, ringRadius), brush, 1)
    paint(palette.dim, 0.75)
    let (labelX, labelY) = labelSpot(view, ringRadius - 8)
    renderTarget.drawText(ZoneLabel[zone], zoneFormat,
                          rect(centreX + labelX - 40, centreY + labelY - 6, centreX + labelX + 40, centreY + labelY + 6), brush)
    if ringRadius == radius: break

  for bubbleIndex in 0 ..< view.bubbles.len: drawBubble(view, palette, bubbleIndex)
  drawCard(view, palette, cardTop)
  if icons.onEndDraw(renderTarget.endDraw()): discardTarget()
