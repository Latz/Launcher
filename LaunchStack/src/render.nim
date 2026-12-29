## Direct2D drawing of the card stack. Only runs while the overlay animates or after an input.
import std/[strutils, times, unicode]
import winim/lean
import stack
import ../../core/[d2d_gfx, icon_cache]

const
  # Geometry in DIPs
  WindowWidth* = 600.0
  Margin = 18.0              # transparent rim around the panel, room for its shadow and the slide
  PanelPadding = 12.0
  FooterHeight = 26.0
  CardHeight = 58.0
  CardStep = 52.0            # less than CardHeight: every card covers the upper edge of the next one
  CardLeft = Margin + PanelPadding
  CardRight = WindowWidth - Margin - PanelPadding
  SlideDistance = 8.0

type
  Palette = object
    panel, card, cardTop, border, text, dim, accent, onAccent: int
  View* = object
    entries*: seq[StackEntry]
    selected*: int
    step*: float             ## distance between cards, see fitStep
    dark*, solid*: bool
    progress*: float         ## 0 = just opening, 1 = at rest

const
  DarkPalette = Palette(panel: 0x12151B, card: 0x222731, cardTop: 0x2A303C, border: 0xFFFFFF, text: 0xECEFF4,
                        dim: 0x98A2B3, accent: 0x88C0D0, onAccent: 0x12151B)
  LightPalette = Palette(panel: 0xE4E8EE, card: 0xF7F8FA, cardTop: 0xFFFFFF, border: 0x000000, text: 0x1B1F27,
                         dim: 0x5B6472, accent: 0x2B6C86, onAccent: 0xFFFFFF)

var
  factory: ptr ID2D1Factory
  dwriteFactory: ptr IDWriteFactory
  nameFormat, detailFormat, numberFormat, timeFormat, keyFormat, badgeFormat, messageFormat: ptr IDWriteTextFormat
  renderTarget: ptr ID2D1HwndRenderTarget
  brush: ptr ID2D1SolidColorBrush
  renderTargetSize: (int32, int32)
  renderTargetDpi: float32
  icons: IconCache

proc initRenderer*() =
  icons = initIconCache()
  factory = createD2DFactory()
  dwriteFactory = createDWriteFactory()
  nameFormat = dwriteFactory.createTextFormat("Segoe UI", 15, 600, DWRITE_TEXT_ALIGNMENT_LEADING)
  detailFormat = dwriteFactory.createTextFormat("Segoe UI", 12, 400, DWRITE_TEXT_ALIGNMENT_LEADING)
  numberFormat = dwriteFactory.createTextFormat("Consolas", 14, 400, DWRITE_TEXT_ALIGNMENT_CENTER)
  timeFormat = dwriteFactory.createTextFormat("Segoe UI", 12, 400, DWRITE_TEXT_ALIGNMENT_TRAILING)
  keyFormat = dwriteFactory.createTextFormat("Segoe UI", 13, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  badgeFormat = dwriteFactory.createTextFormat("Segoe UI", 10, 700, DWRITE_TEXT_ALIGNMENT_CENTER)
  messageFormat = dwriteFactory.createTextFormat("Segoe UI", 12, 400, DWRITE_TEXT_ALIGNMENT_CENTER)

proc discardTarget() =
  icons.invalidateBitmaps()
  release brush
  release renderTarget

proc preloadIcon*(path: string) =
  ## Extracting an icon can take 100 ms and more; done while recording, the hotkey does not have to wait for it.
  discard icons.pixels(path)

proc closeRenderer*() =
  discardTarget()
  icons.close()
  release nameFormat
  release detailFormat
  release numberFormat
  release timeFormat
  release keyFormat
  release badgeFormat
  release messageFormat
  release dwriteFactory
  release factory

# --- Geometry --------------------------------------------------------------------

proc windowHeight*(entryCount: int, step: float): float =
  ## An empty stack keeps the height of one card for its message.
  2 * (Margin + PanelPadding) + CardHeight + max(0, entryCount - 1).float * step + FooterHeight

proc fitStep*(entryCount: int, availableHeight: float): float =
  ## Usual distance between cards, or less if the stack would not fit on the screen.
  if entryCount < 2: return CardStep
  min(CardStep, (availableHeight - windowHeight(1, 0)) / float(entryCount - 1))

proc cardTopEdge(entryIndex: int, step: float): float = Margin + PanelPadding + entryIndex.float * step

proc cardAt*(view: View, x, y: float): int =
  ## Entry under the point (DIPs), -1 if none. Same order as drawn: the selected card lies in front, then from the top.
  if x < CardLeft or x > CardRight: return -1
  proc hits(entryIndex: int): bool =
    let topEdge = cardTopEdge(entryIndex, view.step)
    y >= topEdge and y < topEdge + CardHeight
  if view.selected < view.entries.len and hits(view.selected): return view.selected
  for entryIndex in 0 ..< view.entries.len:
    if hits(entryIndex): return entryIndex
  -1

proc insidePanel*(view: View, x, y: float): bool =
  x >= Margin and x <= WindowWidth - Margin and y >= Margin and y <= windowHeight(view.entries.len, view.step) - Margin

# --- Drawing ---------------------------------------------------------------------

proc paint(color: int, alpha = 1.0) =
  brush.setColor(D2D1_COLOR_F(r: float32((color shr 16) and 0xFF) / 255, g: float32((color shr 8) and 0xFF) / 255,
                              b: float32(color and 0xFF) / 255, a: alpha.float32))

proc rect(left, top, right, bottom: float): D2D1_RECT_F =
  D2D1_RECT_F(left: left.float32, top: top.float32, right: right.float32, bottom: bottom.float32)

proc rounded(left, top, right, bottom, radius: float): D2D1_ROUNDED_RECT =
  D2D1_ROUNDED_RECT(rect: rect(left, top, right, bottom), radiusX: radius.float32, radiusY: radius.float32)

proc softShadow(left, top, right, bottom, radius: float, layers: int, alpha: float) =
  ## Stacked translucent outlines, each one DIP larger and all shifted down a little.
  for layer in 1 .. layers:
    let spread = layer.float
    paint(0x000000, alpha)
    renderTarget.fillRoundedRect(rounded(left - spread, top - spread + 2, right + spread, bottom + spread + 2, radius + spread), brush)

proc drawCard(view: View, palette: Palette, entryIndex: int, now: int64) =
  let entry = view.entries[entryIndex]
  let selected = entryIndex == view.selected
  let top = cardTopEdge(entryIndex, view.step)
  let bottom = top + CardHeight
  let card = rounded(CardLeft, top, CardRight, bottom, 9)
  softShadow(CardLeft, top, CardRight, bottom, 9, 3, if view.dark: 0.10 else: 0.04)
  # Opaque on purpose: the text of the card underneath must not shine through.
  paint(if entryIndex == 0 or selected: palette.cardTop else: palette.card)
  renderTarget.fillRoundedRect(card, brush)
  if selected: paint(palette.accent)
  elif entryIndex == 0: paint(palette.accent, 0.45)
  else: paint(palette.border, 0.09)
  renderTarget.drawRoundedRect(card, brush, if selected: 2 else: 1)

  # Left: position and icon
  paint(palette.dim)
  renderTarget.drawText(align($(entryIndex + 1), 2, '0'), numberFormat, rect(CardLeft + 6, top, CardLeft + 38, bottom), brush)
  let iconBox = rect(CardLeft + 42, top + 13, CardLeft + 74, top + 45)
  let icon = icons.bitmap(renderTarget, entry.path)
  if icon != nil: renderTarget.drawBitmap(icon, iconBox, 1)
  else:
    paint(palette.accent, 0.3)
    renderTarget.fillRoundedRect(D2D1_ROUNDED_RECT(rect: iconBox, radiusX: 6, radiusY: 6), brush)
    paint(palette.text)
    renderTarget.drawText(if entry.name.len > 0: $entry.name.runeAt(0) else: "?", keyFormat, iconBox, brush)

  # Right: key hint and time, on the top card also the badge
  let keyBox = rounded(CardRight - 38, top + 17, CardRight - 14, top + 41, 5)
  paint(palette.border, 0.08)
  renderTarget.fillRoundedRect(keyBox, brush)
  paint(palette.text)
  renderTarget.drawText($((entryIndex + 1) mod 10), keyFormat, keyBox.rect, brush)
  var textRight = CardRight - 50
  if entry.lastUsed > 0:
    paint(palette.dim)
    renderTarget.drawText(relativeTime(now - entry.lastUsed), timeFormat, rect(textRight - 90, top, textRight, bottom), brush)
  textRight -= 98
  if entryIndex == 0:
    paint(palette.accent)
    renderTarget.fillRoundedRect(rounded(textRight - 34, top + 21, textRight, top + 37, 4), brush)
    paint(palette.onAccent)
    renderTarget.drawText("TOP", badgeFormat, rect(textRight - 34, top + 21, textRight, top + 37), brush)
    textRight -= 42

  # Middle: name and window title; without a title the name is centred
  let textLeft = CardLeft + 86
  let hasDetail = entry.title.len > 0 and entry.title != entry.name
  paint(palette.text)
  renderTarget.drawText(entry.name, nameFormat, rect(textLeft, top + 8, textRight, if hasDetail: top + 32 else: bottom - 8), brush, clip = true)
  if hasDetail:
    paint(palette.dim)
    renderTarget.drawText(entry.title, detailFormat, rect(textLeft, top + 31, textRight, top + 50), brush, clip = true)

proc draw*(hwnd: HWND, dpi: int, view: View) =
  let totalHeight = windowHeight(view.entries.len, view.step)
  let size = (int32(WindowWidth * dpi.float / 96 + 0.5), int32(totalHeight * dpi.float / 96 + 0.5))
  if renderTarget != nil and (size != renderTargetSize or dpi.float32 != renderTargetDpi): discardTarget()
  if renderTarget == nil:
    renderTarget = createHwndRenderTarget(factory, hwnd, size[0], size[1], dpi.float32, rkDefault, premultiplied = true)
    brush = createSolidBrush(renderTarget)
    (renderTargetSize, renderTargetDpi) = (size, dpi.float32)
  let palette = if view.dark: DarkPalette else: LightPalette
  renderTarget.beginDraw()
  renderTarget.setTransform(D2D1_MATRIX_3X2_F(m11: 1, m22: 1, dy: float32(-SlideDistance * (1 - view.progress))))
  renderTarget.clear(D2D1_COLOR_F())                            # transparent: only the panel is visible
  let panelBottom = totalHeight - Margin
  softShadow(Margin, Margin, WindowWidth - Margin, panelBottom, 14, 8, 0.025)
  let panel = rounded(Margin, Margin, WindowWidth - Margin, panelBottom, 14)
  paint(palette.panel, if view.solid: 1.0 else: 0.80); renderTarget.fillRoundedRect(panel, brush)
  paint(palette.border, 0.12); renderTarget.drawRoundedRect(panel, brush, 1)

  # Bottom card first, so that newer cards lie on older ones; the selected card in front of all.
  let now = getTime().toUnix
  for entryIndex in countdown(view.entries.high, 0):
    if entryIndex != view.selected: drawCard(view, palette, entryIndex, now)
  if view.selected < view.entries.len: drawCard(view, palette, view.selected, now)

  paint(palette.dim)
  if view.entries.len == 0:
    renderTarget.drawText("Noch leer: Programme erscheinen hier, sobald du sie benutzt.", messageFormat,
                          rect(CardLeft, CardLeft, CardRight, CardLeft + CardHeight), brush)
  renderTarget.drawText("Enter öffnen   ·   Umschalt+Enter neue Instanz   ·   Entf entfernen   ·   Esc schließen", messageFormat,
                        rect(CardLeft, panelBottom - FooterHeight - 5, CardRight, panelBottom - 3), brush)
  if icons.onEndDraw(renderTarget.endDraw()): discardTarget()
