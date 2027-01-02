## Direct2D drawing of the bubble cluster. Only runs while the overlay animates or after an input.
import std/[math, sequtils, strutils, times, unicode]
import winim/lean
import gettext_i18n
import pulse
import ../../core/overlay_renderer

useDomain "launchpulse"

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
  ZoneOpacity: array[pulse.Zone, float] = [1.0, 0.95, 0.70]

var
  nameFormat, detailFormat, bubbleFormat, letterFormat, keyFormat, zoneFormat: ptr IDWriteTextFormat

proc initRenderer*() =
  initGraphics()
  nameFormat = textFormat(15, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  detailFormat = textFormat(12, 400, DWRITE_TEXT_ALIGNMENT_CENTER)
  bubbleFormat = textFormat(11, 400, DWRITE_TEXT_ALIGNMENT_CENTER)
  letterFormat = textFormat(20, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  keyFormat = textFormat(11, 700, DWRITE_TEXT_ALIGNMENT_CENTER)
  zoneFormat = textFormat(9, 600, DWRITE_TEXT_ALIGNMENT_CENTER)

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

proc zoneLabel(zone: pulse.Zone): string =
  ## Not a constant: the language can change while the program runs.
  case zone
  of zoneCore: tr"FREQUENT"
  of zoneActive: tr"ACTIVE"
  of zoneEdge: tr"RARE"

# --- Drawing ---------------------------------------------------------------------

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
    renderTarget.drawText(tr"Still empty: programs appear here as soon as you use them.", detailFormat,
                          rect(left, top, right, top + CardHeight), brush)
    return
  let bubble = view.bubbles[view.selected]
  let entry = view.entries[bubble.entryIndex]
  paint(palette.text)
  renderTarget.drawText(shortName(entry.name, 46), nameFormat, rect(left + 12, top + 7, right - 12, top + 29), brush, clip = true)
  var details: seq[string]
  if entry.lastUsedUnix > 0:
    details = @[trn("used $1 time", "used $1 times", entry.launchCount, entry.launchCount),
                tr("recency $1 %", [$int(round(bubble.freshness * 100))]),
                relativeTime(getTime().toUnix - entry.lastUsedUnix)]
  else: details.add tr"not used yet"
  if entry.customKey.len > 0: details.add tr("key $1", [entry.customKey])
  if entry.pinned: details.add tr"pinned"
  renderTarget.drawText(details.join("  ·  "), detailFormat, rect(left + 12, top + 30, right - 12, top + 48), brush)
  paint(palette.dim)
  renderTarget.drawText(tr"Right click pin  ·  Middle click new instance  ·  Del remove", detailFormat,
                        rect(left + 12, top + 50, right - 12, top + 70), brush)

proc labelSpot(view: View, distance: float): tuple[x, y: float] =
  ## Place for a zone name at this distance from the centre: at the top, or the nearest spot no bubble covers.
  for stepNumber in 0 .. 35:
    let angle = degToRad(-90 + float((stepNumber + 1) div 2) * 10 * (if stepNumber mod 2 == 1: 1.0 else: -1.0))
    let spot = (x: distance * cos(angle), y: distance * sin(angle))
    if view.bubbles.allIt(hypot(it.x - spot.x, it.y - spot.y) > it.radius + 22): return spot
  (0.0, -distance)

proc draw*(hwnd: HWND, dpi: int32, view: View) =
  ## `dpi` includes the shrinking on small screens, so everything here stays in unscaled DIPs.
  let palette = if view.dark: DarkPalette else: LightPalette
  let (centreX, centreY) = view.centre
  let radius = panelRadius(view)
  beginFrame(hwnd, dpi)
  # Opening: everything grows from the centre of the disc.
  let zoom = 0.94 + 0.06 * view.progress
  renderTarget.setTransform(D2D1_MATRIX_3X2_F(m11: zoom.float32, m22: zoom.float32, dx: float32(centreX * (1 - zoom)),
                                              dy: float32(centreY * (1 - zoom))))

  let disc = circle(centreX, centreY, radius)
  let cardTop = centreY + radius + CardGap
  let card = rounded(centreX - CardWidth / 2, cardTop, centreX + CardWidth / 2, cardTop + CardHeight, 14)
  for layer in 1 .. 6:
    paint(0x000000, 0.05 * (1 - layer / 7)); renderTarget.drawEllipse(circle(centreX, centreY, radius + layer.float), brush, 2)
  let hasGlass = not view.solid and prepareGlass(windowWidth(view), windowHeight(view))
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
    renderTarget.drawText(zoneLabel(zone), zoneFormat,
                          rect(centreX + labelX - 40, centreY + labelY - 6, centreX + labelX + 40, centreY + labelY + 6), brush)
    if ringRadius == radius: break

  for bubbleIndex in 0 ..< view.bubbles.len: drawBubble(view, palette, bubbleIndex)
  drawCard(view, palette, cardTop)
  endFrame()
