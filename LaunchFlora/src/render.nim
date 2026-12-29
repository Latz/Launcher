## Direct2D drawing of the tree. Only runs while the overlay animates or after an input.
import std/[math, sequtils, times, unicode]
import winim/lean
import flora, ornaments
import ../../core/[d2d_gfx, glass, icon_cache]

const
  # Geometry in DIPs
  HeaderHeight = 150.0       # title above the crown
  FooterHeight = 48.0        # hints below the roots
  CrownGap = 14.0
  SideMargin = 24.0
  FooterWidth = 640.0
  CardWidth = 176.0          # details beside the selected leaf
  CardHeight = 100.0
  CardGap = 12.0
  BadgeSize = 18.0
  BadgeInsideRadius = 56.0   # leaves from this size on carry their key themselves
  RecentSeconds = 2 * 3600   # used so recently that the leaf is amber

type
  Palette = object
    wash, text, dim, card, title, selected: int
    woodFoot, woodTop, woodEdge: int
    dormant, side, prime, recent: int
    highlight: int           ## towards this colour rims and veins stand out
    washOpacity: float
  View* = object
    entries*: seq[UsageEntry]
    leaves*: seq[Leaf]
    ornaments*: Ornaments
    selected*: int           ## index into `leaves`
    hotkey*: string
    width*, height*: float   ## window in DIPs
    dark*, solid*: bool
    progress*: float         ## 0 = just opening, 1 = at rest

const
  DarkPalette = Palette(wash: 0x050C16, text: 0xF2F8F5, dim: 0xA9BDB9, card: 0x1B2C33, title: 0xA9E8A0, selected: 0x62DFF5,
                        woodFoot: 0x0F2A2C, woodTop: 0x3F8458, woodEdge: 0x8FE39A,
                        dormant: 0x5F8F8A, side: 0x4FC4A4, prime: 0x7BE08A, recent: 0xF59A5B, highlight: 0xFFFFFF, washOpacity: 0.68)
  LightPalette = Palette(wash: 0xEFF6F1, text: 0x13231D, dim: 0x47605A, card: 0xFFFFFF, title: 0x1F7A45, selected: 0x0B86A8,
                         woodFoot: 0x7FA08C, woodTop: 0x9CCB9F, woodEdge: 0x3B8A55,
                         dormant: 0x7D9A96, side: 0x239C80, prime: 0x2FA04A, recent: 0xD96A20, highlight: 0x0A3A28, washOpacity: 0.88)

var
  factory: ptr ID2D1Factory
  dwriteFactory: ptr IDWriteFactory
  titleFormat, centredFormat, letterFormat, keyFormat, cardNameFormat, cardFormat: ptr IDWriteTextFormat
  nameFormat, detailFormat: array[2, ptr IDWriteTextFormat]    # [names right of a leaf, names left of a leaf]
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
  proc textFormat(size: float32, weight, alignment: uint32): ptr IDWriteTextFormat =
    result = dwriteFactory.createTextFormat("Segoe UI", size, weight, alignment)
    dwriteFactory.trimWithEllipsis(result)
  titleFormat = textFormat(32, 700, DWRITE_TEXT_ALIGNMENT_CENTER)
  centredFormat = textFormat(12, 400, DWRITE_TEXT_ALIGNMENT_CENTER)
  letterFormat = textFormat(20, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  keyFormat = textFormat(11, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  cardNameFormat = textFormat(13, 600, DWRITE_TEXT_ALIGNMENT_LEADING)
  cardFormat = textFormat(12, 400, DWRITE_TEXT_ALIGNMENT_LEADING)
  for formatIndex, alignment in [DWRITE_TEXT_ALIGNMENT_LEADING, DWRITE_TEXT_ALIGNMENT_TRAILING]:
    nameFormat[formatIndex] = textFormat(14, 600, alignment)
    detailFormat[formatIndex] = textFormat(11, 400, alignment)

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
  for textFormat in [titleFormat.addr, centredFormat.addr, letterFormat.addr, keyFormat.addr, cardNameFormat.addr, cardFormat.addr,
                     nameFormat[0].addr, nameFormat[1].addr, detailFormat[0].addr, detailFormat[1].addr]: release textFormat[]
  release dwriteFactory
  release factory

# --- Geometry --------------------------------------------------------------------

proc neededWidth*(view: View): float = max(FooterWidth, 2 * treeExtent(view.leaves).halfWidth) + 2 * SideMargin
proc neededHeight*(view: View): float = HeaderHeight + CrownGap + treeExtent(view.leaves).height + FooterHeight

proc trunkFoot(view: View): TreePoint = (view.width / 2, (view.height + neededHeight(view)) / 2 - FooterHeight)

proc leafAtPoint*(view: View, x, y: float): int =
  ## Point in window DIPs, -1 if there is no leaf.
  view.leaves.leafAt(x - view.trunkFoot.x, y - view.trunkFoot.y, view.selected)

# --- Drawing ---------------------------------------------------------------------

proc paint(color: int, alpha = 1.0) =
  brush.setColor(D2D1_COLOR_F(r: float32((color shr 16) and 0xFF) / 255, g: float32((color shr 8) and 0xFF) / 255,
                              b: float32(color and 0xFF) / 255, a: alpha.float32))

proc blend(first, second: int, share: float): int =
  for shift in [16, 8, 0]:
    let (firstPart, secondPart) = (float((first shr shift) and 0xFF), float((second shr shift) and 0xFF))
    result = result or int(firstPart + (secondPart - firstPart) * share) shl shift

proc toD2D(point: TreePoint): D2D1_POINT_2F = D2D1_POINT_2F(x: point.x.float32, y: point.y.float32)

proc toD2D(curve: Curve): D2D1_BEZIER_SEGMENT =
  D2D1_BEZIER_SEGMENT(point1: curve.control1.toD2D, point2: curve.control2.toD2D, point3: curve.finish.toD2D)

proc straight(start, finish: TreePoint): Curve = Curve(start: start, control1: start, control2: finish, finish: finish)

proc rect(left, top, right, bottom: float): D2D1_RECT_F =
  D2D1_RECT_F(left: left.float32, top: top.float32, right: right.float32, bottom: bottom.float32)

proc circle(x, y, radius: float): D2D1_ELLIPSE =
  D2D1_ELLIPSE(point: (x, y).TreePoint.toD2D, radiusX: radius.float32, radiusY: radius.float32)

proc withPath(curves: openArray[Curve], closed: bool, action: proc (path: ptr ID2D1PathGeometry)) =
  var segments: seq[D2D1_BEZIER_SEGMENT]
  for curve in curves: segments.add curve.toD2D
  var path = createBezierPath(factory, curves[0].start.toD2D, segments, closed)
  if path == nil: return
  action(path)
  release path

proc fillPath(curves: openArray[Curve]) =
  withPath(curves, true, proc (path: ptr ID2D1PathGeometry) = renderTarget.fillGeometry(path, brush))

proc strokePath(curves: openArray[Curve], closed: bool, width: float) =
  withPath(curves, closed, proc (path: ptr ID2D1PathGeometry) = renderTarget.drawGeometry(path, brush, width.float32))

proc captureGlass*(x, y, widthPx, heightPx: int32) =
  ## Remember what is behind the window; it is drawn blurred below the tree.
  backdrop = captureBlurred(x, y, widthPx, heightPx, radius = 1)
  discardBackdropBrush()

proc releaseGlass*() =
  ## The copy of the screen is of no use while the overlay is hidden.
  backdrop.pixels = @[]
  discardBackdropBrush()

proc prepareGlass(view: View): bool =
  ## false = no backdrop: transparency switched off in Windows, or capture failed. The background is then opaque.
  if view.solid or backdrop.pixels.len == 0: return false
  if backdropBrush == nil:
    try:
      backdropBitmap = renderTarget.createBitmap(backdrop.width, backdrop.height, backdrop.pixels[0].addr)
      backdropBrush = renderTarget.createBitmapBrush(backdropBitmap)
    except OSError: discard
    if backdropBrush == nil: return false
    backdropBrush.setScale(float32(view.width / backdrop.width.float), float32(view.height / backdrop.height.float))
  true

proc moved(curve: Curve, offset: TreePoint): Curve =
  proc add(point: TreePoint): TreePoint = (point.x + offset.x, point.y + offset.y)
  Curve(start: add(curve.start), control1: add(curve.control1), control2: add(curve.control2), finish: add(curve.finish))

proc fillGradient(curves: openArray[Curve], start, finish: TreePoint, startColor, finishColor: int, startOpacity, finishOpacity: float) =
  proc stop(position: float32, color: int, opacity: float): D2D1_GRADIENT_STOP =
    D2D1_GRADIENT_STOP(position: position, color: D2D1_COLOR_F(r: float32((color shr 16) and 0xFF) / 255,
      g: float32((color shr 8) and 0xFF) / 255, b: float32(color and 0xFF) / 255, a: opacity.float32))
  var gradient = renderTarget.createLinearGradientBrush(start.toD2D, finish.toD2D,
    [stop(0, startColor, startOpacity), stop(1, finishColor, finishOpacity)])
  withPath(curves, true, proc (path: ptr ID2D1PathGeometry) = renderTarget.fillGeometry(path, gradient))
  release gradient

proc drawTextShaded(text: string, format: ptr IDWriteTextFormat, box: D2D1_RECT_F, color: int, palette: Palette, opacity = 1.0) =
  ## Halo in the background colour: readable whatever the desktop shows behind it.
  for (offsetX, offsetY) in [(-1.0, 0.0), (1.0, 0.0), (0.0, -1.0), (0.0, 1.5)]:
    paint(palette.wash, 0.6 * opacity)
    renderTarget.drawText(text, format, rect(box.left + offsetX, box.top + offsetY, box.right + offsetX, box.bottom + offsetY), brush, clip = true)
  paint(color, opacity)
  renderTarget.drawText(text, format, box, brush, clip = true)

proc rounded(box: D2D1_RECT_F, corner: float): D2D1_ROUNDED_RECT =
  D2D1_ROUNDED_RECT(rect: box, radiusX: corner.float32, radiusY: corner.float32)

# --- Wood ------------------------------------------------------------------------

const BoughEndWidth = 7.0

type Branch = tuple[curve: Curve, startWidth, endWidth: float]

proc shifted(branch: Branch, side: float): Curve =
  ## The curve moved sideways by `side` halves of the width at each place: -1 and 1 are the two edges.
  let points = [branch.curve.start, branch.curve.control1, branch.curve.control2, branch.curve.finish]
  var moved: array[4, TreePoint]
  for pointIndex, point in points:
    let (before, after) = (points[max(0, pointIndex - 1)], points[min(3, pointIndex + 1)])
    let length = max(1e-6, hypot(after.x - before.x, after.y - before.y))
    let distance = side * (branch.startWidth + (branch.endWidth - branch.startWidth) * pointIndex.float / 3) / 2
    moved[pointIndex] = (point.x - (after.y - before.y) / length * distance, point.y + (after.x - before.x) / length * distance)
  Curve(start: moved[0], control1: moved[1], control2: moved[2], finish: moved[3])

proc outline(branch: Branch): array[3, Curve] =
  let (left, right) = (branch.shifted(1), branch.shifted(-1))
  [left, straight(left.finish, right.finish),
   Curve(start: right.finish, control1: right.control2, control2: right.control1, finish: right.start)]

proc drawWood(view: View, palette: Palette) =
  ## Grows with the opening animation, trunk first. All edges are drawn before all surfaces: where branches meet, the
  ## surfaces cover the edges inside and the tree looks like one piece.
  let trunkShare = clamp(view.progress / 0.4, 0.01, 1.0)
  let boughShare = clamp((view.progress - 0.2) / 0.6, 0.0, 1.0)
  let twigShare = clamp((view.progress - 0.4) / 0.6, 0.0, 1.0)
  let foot = view.trunkFoot
  var branches: seq[Branch]
  if twigShare > 0:
    for leaf in view.leaves:
      # At the end of a bough the twig carries on with the same width.
      let atEnd = leaf.branch < Boughs.len and leaf.branchShare == boughLength(view.leaves, leaf.branch)
      branches.add (leaf.twig.upTo(twigShare).moved(foot), if atEnd: BoughEndWidth else: 5 + leaf.radius * 0.08, 2 + leaf.radius * 0.03)
  if boughShare > 0:
    for boughIndex, bough in Boughs:
      let length = boughLength(view.leaves, boughIndex)
      let goesOn = view.leaves.anyIt(it.branch == boughIndex and it.branchShare == length)
      branches.add (bough.upTo(boughShare * length).moved(foot), if boughIndex < 2: 20.0 else: 27.0, if goesOn: BoughEndWidth else: 1.0)
  for side in [-1.0, 1.0]:                          # roots
    for (height, reach, width) in [(-80.0, 88.0, 24.0), (-50.0, 50.0, 26.0)]:
      branches.add (Curve(start: (side * 10, height), control1: (side * 20, height / 2), control2: (side * reach * 0.5, -8.0),
                          finish: (side * reach, 0.0)).moved(foot), width, 1.0)
  branches.add (Trunk.upTo(trunkShare).moved(foot), 62.0, 34.0)

  for branch in branches:
    for (width, opacity) in [(14.0, 0.05), (9.0, 0.08), (5.0, 0.14)]:
      paint(palette.woodEdge, opacity)
      strokePath(branch.outline, true, width)
  paint(blend(palette.woodFoot, palette.woodEdge, 0.8))
  for branch in branches: strokePath(branch.outline, true, 2.6)
  let top: TreePoint = (foot.x, foot.y - 480)
  for branch in branches: fillGradient(branch.outline, foot, top, palette.woodFoot, palette.woodTop, 1, 1)
  for branch in branches:                           # fibres
    for side in [-0.6, -0.25, 0.15, 0.55]:
      if branch.startWidth < 16 and side != 0.15: continue
      paint(palette.woodEdge, if side == 0.15: 0.34 else: 0.20)
      strokePath([branch.shifted(side)], false, 1.1)

proc drawBlade(blade: Blade, foot: TreePoint, color: int, palette: Palette, opacity: float) =
  let centre: TreePoint = (blade.centre.x + foot.x, blade.centre.y + foot.y)
  let edges = leafOutline(centre, blade.direction, blade.radius)
  paint(blend(palette.wash, color, 0.45), 0.85 * opacity)
  fillPath(edges)
  paint(color, 0.8 * opacity)
  strokePath(edges, true, 1)
  renderTarget.drawLine(edges[0].start.toD2D, edges[0].finish.toD2D, brush, 0.7)

proc drawOrnaments(view: View, palette: Palette) =
  let opacity = clamp((view.progress - 0.6) / 0.4, 0.0, 1.0)
  if opacity == 0: return
  let color = blend(palette.woodTop, palette.woodEdge, 0.5)
  for line in view.ornaments.lines:
    var curves: seq[Curve]
    for curve in line: curves.add curve.moved(view.trunkFoot)
    paint(color, 0.14 * opacity); strokePath(curves, false, 5)
    paint(color, 0.75 * opacity); strokePath(curves, false, 1.6)
  for blade in view.ornaments.blades: drawBlade(blade, view.trunkFoot, color, palette, 0.8 * opacity)

# --- Leaves ----------------------------------------------------------------------

proc leafColor(palette: Palette, leaf: Leaf, entry: UsageEntry, now: int64): int =
  ## Amber marks programs in use right now, otherwise the colour follows the vitality.
  if entry.lastUsedUnix > 0 and now - entry.lastUsedUnix < RecentSeconds: palette.recent
  elif leaf.level == levelPrime: blend(palette.side, palette.prime, 2 * leaf.vitality - 1)
  else: blend(palette.dormant, palette.side, min(1.0, (leaf.vitality - MinVitality) * 3))

proc drawBadge(key: string, x, y: float, color: int, palette: Palette) =
  let badge = rounded(rect(x - BadgeSize / 2, y - BadgeSize / 2, x + BadgeSize / 2, y + BadgeSize / 2), 4)
  paint(palette.wash, 0.7); renderTarget.fillRoundedRect(badge, brush)
  paint(color, 0.8); renderTarget.drawRoundedRect(badge, brush, 1)
  paint(palette.text)
  renderTarget.drawText(key, keyFormat, rect(x - BadgeSize / 2, y - BadgeSize / 2 - 0.5, x + BadgeSize / 2, y + BadgeSize / 2 - 0.5), brush)

proc drawSparks(centre: TreePoint, radius: float, seed: uint32, color: int, palette: Palette) =
  ## Pollen around the selected leaf; the path decides where, so it does not jump between two frames.
  var state = seed or 1
  proc next(limit: uint32): float =
    state = state xor (state shl 13); state = state xor (state shr 17); state = state xor (state shl 5)
    float(state mod limit) / limit.float
  for _ in 1 .. 34:
    let (angle, distance) = (next(1000) * 2 * PI, radius * (0.75 + 0.75 * next(1000)))
    let (x, y, size) = (centre.x + cos(angle) * distance, centre.y + sin(angle) * distance, 0.6 + 1.3 * next(1000))
    let opacity = 0.35 + 0.6 * next(1000)
    paint(color, 0.18 * opacity); renderTarget.fillEllipse(circle(x, y, size * 2.6), brush)
    paint(blend(color, palette.highlight, 0.5), opacity); renderTarget.fillEllipse(circle(x, y, size), brush)

proc drawLeaf(view: View, palette: Palette, leafIndex: int, now: int64) =
  let leaf = view.leaves[leafIndex]
  let entry = view.entries[leaf.entryIndex]
  let selected = leafIndex == view.selected
  # Leaves near the ground open first; at progress 1 all of them are fully open.
  let unfolded = clamp((view.progress - 0.2 - 0.4 * -leaf.y / treeExtent(view.leaves).height) / 0.4, 0.0, 1.0)
  if unfolded <= 0.02: return
  let radius = leaf.radius * unfolded * (if selected: HoverScale else: 1.0)
  # At rest around its centre, while unfolding out of the stem.
  let foot = view.trunkFoot
  let centre: TreePoint = (foot.x + leaf.x - leaf.direction.x * leaf.radius * (1 - unfolded),
                           foot.y + leaf.y - leaf.direction.y * leaf.radius * (1 - unfolded))
  let edges = leafOutline(centre, leaf.direction, radius)
  proc at(along, across: float): TreePoint =
    (centre.x + (leaf.direction.x * along - leaf.direction.y * across) * radius,
     centre.y + (leaf.direction.y * along + leaf.direction.x * across) * radius)
  let color = if selected: palette.selected else: leafColor(palette, leaf, entry, now)

  # Glow, glassy blade, lit rim
  let strength = if selected: 0.36 else: 0.08 + 0.20 * leaf.vitality
  for layer in 1 .. 6:
    paint(color, strength * (1 - layer / 7) ^ 2)
    strokePath(edges, true, (if selected: 6.0 else: 4.0) * layer.float)
  fillGradient(edges, at(-1, 0), at(1, 0), blend(palette.wash, color, 0.34), blend(palette.wash, color, 0.78), 0.92, 0.80)
  let innerEdges = leafOutline(at(-0.02, 0), leaf.direction, radius * 0.93)
  paint(color, 0.22); strokePath(innerEdges, true, radius * 0.07)
  # Veins, bent towards the tip
  paint(blend(color, palette.highlight, 0.25), 0.50)
  strokePath([straight(at(-1, 0), at(0.95, 0))], false, 1.4)
  paint(blend(color, palette.highlight, 0.25), 0.36)
  for along in [-0.82, -0.6, -0.36, -0.1, 0.18, 0.45]:
    let tipAlong = along + 0.36 * (1 - 0.35 * along)
    if tipAlong > 0.95: continue
    let tipAcross = halfWidthAt(tipAlong) * 0.92
    for side in [-1.0, 1.0]:
      strokePath([Curve(start: at(along, 0), control1: at(along + 0.10, side * tipAcross * 0.5),
                        control2: at(tipAlong - 0.12, side * tipAcross * 0.85), finish: at(tipAlong, side * tipAcross))], false, 0.9)
  paint(blend(color, palette.highlight, if selected: 0.35 else: 0.10), if leaf.level == levelDormant and not selected: 0.7 else: 0.95)
  strokePath(edges, true, if selected: 2.2 else: 1.5)
  if selected and unfolded == 1: drawSparks(centre, radius, pathHash(entry.path), color, palette)

  # Icon in the widest part, upright whatever the leaf does; large leaves carry the key below it
  let badgeInside = leaf.radius >= BadgeInsideRadius
  let iconHalf = radius * 0.36
  let middle = at(-0.30, 0)
  let iconY = if badgeInside: middle.y - 8 * unfolded else: middle.y
  let iconBox = rect(middle.x - iconHalf, iconY - iconHalf, middle.x + iconHalf, iconY + iconHalf)
  let icon = icons.bitmap(renderTarget, entry.path)
  if icon != nil: renderTarget.drawBitmap(icon, iconBox, if leaf.level == levelDormant and not selected: 0.8 else: 1)
  else:
    paint(palette.text)
    renderTarget.drawText(if entry.name.len > 0: $entry.name.runeAt(0) else: "?", letterFormat, iconBox, brush)
  if badgeInside and entry.customKey.len > 0 and unfolded == 1:
    drawBadge(entry.customKey, middle.x, iconY + iconHalf + BadgeSize / 2 + 2, color, palette)

  # Name on the side away from the trunk, below it the number of starts or the key. The details of the selected leaf
  # say the same and may need the space.
  if selected and view.progress == 1: return
  let label = leaf.labelBox
  let onLeft = leaf.x < 0
  let (left, right, top) = (foot.x + label.left, foot.x + label.right, foot.y + label.top)
  let formatIndex = if onLeft: 1 else: 0
  drawTextShaded(entry.name, nameFormat[formatIndex], rect(left, top, right, top + 21),
                 if leaf.level == levelDormant and not selected: palette.dim else: palette.text, palette, unfolded)
  if badgeInside:
    drawTextShaded($entry.launchCount & "× Blooms", detailFormat[formatIndex], rect(left, top + 21, right, top + 38), palette.dim, palette, unfolded)
  elif entry.customKey.len > 0 and unfolded == 1:
    drawBadge(entry.customKey, if onLeft: right - BadgeSize / 2 else: left + BadgeSize / 2, top + 32, color, palette)

proc cardPlace(view: View): TreePoint =
  ## Upper left corner of the details: beside the selected leaf where they cover the least.
  let selected = view.leaves[view.selected]
  let distance = selected.radius * HoverScale + CardGap
  let foot = view.trunkFoot
  var bestCost = Inf
  for (x, y) in [(-CardWidth / 2, distance), (-CardWidth / 2, -distance - CardHeight), (-CardWidth, distance), (0.0, distance),
                 (-CardWidth, -distance - CardHeight), (0.0, -distance - CardHeight), (distance, -CardHeight / 2), (-distance - CardWidth, -CardHeight / 2)]:
    let place: TreePoint = (clamp(foot.x + selected.x + x, 4.0, max(4.0, view.width - CardWidth - 4)),
                            clamp(foot.y + selected.y + y, 4.0, max(4.0, view.height - CardHeight - 4)))
    let card: Box = (place.x - foot.x, place.y - foot.y, place.x - foot.x + CardWidth, place.y - foot.y + CardHeight)
    proc covered(box: Box): float =
      max(0.0, min(card.right, box.right) - max(card.left, box.left)) * max(0.0, min(card.bottom, box.bottom) - max(card.top, box.top))
    let titleTop = FooterHeight - neededHeight(view)
    var cost = covered((-215.0, titleTop, 215.0, titleTop + HeaderHeight))
    for leafIndex, leaf in view.leaves:
      if leafIndex != view.selected: cost += covered(leaf.labelBox)
      cost += covered((leaf.x - leaf.radius, leaf.y - leaf.radius, leaf.x + leaf.radius, leaf.y + leaf.radius))
    if cost < bestCost: (bestCost = cost; result = place)

proc drawCard(view: View, palette: Palette, now: int64) =
  let leaf = view.leaves[view.selected]
  let entry = view.entries[leaf.entryIndex]
  let (left, top) = view.cardPlace
  let card = rounded(rect(left, top, left + CardWidth, top + CardHeight), 8)
  paint(palette.card, 0.93); renderTarget.fillRoundedRect(card, brush)
  paint(palette.selected, 0.45); renderTarget.drawRoundedRect(card, brush, 1)
  paint(palette.text)
  renderTarget.drawText(entry.name, cardNameFormat, rect(left + 12, top + 7, left + CardWidth - 10, top + 27), brush, clip = true)
  let lastUse = if entry.lastUsedUnix > 0: relativeTime(now - entry.lastUsedUnix) else: "noch nie"
  for lineIndex, line in ["• " & $leaf.level, "• " & $int(round(leaf.vitality * 100)) & " % Vitality", "• " & $entry.launchCount & " Blooms, " & lastUse,
                          if entry.customKey.len > 0: "[" & entry.customKey & "] zum Öffnen" else: "[Enter] zum Öffnen"]:
    paint(if lineIndex == 3: palette.selected else: palette.dim)
    let lineTop = top + 27 + 16 * lineIndex.float
    renderTarget.drawText(line, cardFormat, rect(left + 12, lineTop, left + CardWidth - 10, lineTop + 16), brush, clip = true)

# --- Title and hints -------------------------------------------------------------

proc drawPill(text: string, x, y, halfWidth, halfHeight, corner: float, palette: Palette) =
  let box = rect(x - halfWidth, y - halfHeight, x + halfWidth, y + halfHeight)
  paint(palette.card, 0.80); renderTarget.fillRoundedRect(rounded(box, corner), brush)
  paint(palette.title, 0.35); renderTarget.drawRoundedRect(rounded(box, corner), brush, 1)
  paint(palette.text, 0.9); renderTarget.drawText(text, centredFormat, box, brush)

proc drawTitle(view: View, palette: Palette) =
  let foot = view.trunkFoot
  let (x, top) = (foot.x, foot.y + FooterHeight - neededHeight(view))
  for side in [-1.0, 1.0]:                          # a sprig on both sides, half of the crest above
    let sprig = Curve(start: (x + side * 214, top + 70), control1: (x + side * 198, top + 62), control2: (x + side * 160, top + 84), finish: (x + side * 142, top + 64))
    let crest = Curve(start: (x, top + 40), control1: (x + side * 20, top + 26), control2: (x + side * 45, top + 44), finish: (x + side * 82, top + 37))
    paint(palette.title, 0.8)
    strokePath([sprig], false, 1.3)
    strokePath([crest], false, 1.3)
    for (curve, share, turn, radius) in [(sprig, 0.98, 0.3, 8.0), (sprig, 0.7, -0.9, 7.0), (sprig, 0.55, 0.9, 7.0), (sprig, 0.3, -0.9, 6.0),
                                         (crest, 0.45, -0.8, 6.0), (crest, 0.75, 0.8, 5.0), (crest, 0.98, 0.0, 5.0)]:
      let part = curve.upTo(share)
      let angle = arctan2(part.finish.y - part.control2.y, part.finish.x - part.control2.x) + side * turn
      let direction: TreePoint = (cos(angle), sin(angle))
      drawBlade(((part.finish.x + direction.x * radius, part.finish.y + direction.y * radius), direction, radius), (0.0, 0.0), palette.title, palette, 1)
    drawBlade(((x + side * 9, top + 24.0), (side * 0.6, -0.8), 9.0), (0.0, 0.0), palette.title, palette, 1)
  drawBlade(((x, top + 14.0), (0.0, -1.0), 11.0), (0.0, 0.0), palette.title, palette, 1)
  drawTextShaded("LAUNCHFLORA", titleFormat, rect(x - 150, top + 44, x + 150, top + 84), palette.title, palette)
  drawTextShaded("Wachstums- und Vitalitätsbaum · " & view.hotkey, centredFormat, rect(x - 200, top + 84, x + 200, top + 102), palette.dim, palette)
  drawPill($view.leaves.len & (if view.leaves.len == 1: " AKTIVER TRIEB" else: " AKTIVE TRIEBE"), x, top + 119, 64, 10.5, 10.5, palette)

proc draw*(hwnd: HWND, widthPx, heightPx, dpi: int32, view: View) =
  ## `dpi` includes the shrinking on small screens, so everything here stays in unscaled DIPs.
  let size = (widthPx, heightPx)
  if renderTarget != nil and (size != renderTargetSize or dpi.float32 != renderTargetDpi): discardTarget()
  if renderTarget == nil:
    renderTarget = createHwndRenderTarget(factory, hwnd, widthPx, heightPx, dpi.float32, rkDefault)
    brush = createSolidBrush(renderTarget)
    (renderTargetSize, renderTargetDpi) = (size, dpi.float32)
  let palette = if view.dark: DarkPalette else: LightPalette
  let now = getTime().toUnix
  let foot = view.trunkFoot
  renderTarget.beginDraw()
  let everything = rounded(rect(0, 0, view.width + 1, view.height + 1), 0)
  let hasGlass = prepareGlass(view)
  if hasGlass: renderTarget.fillRoundedRect(everything, backdropBrush)
  paint(palette.wash, if hasGlass: palette.washOpacity else: 1.0)
  renderTarget.fillRoundedRect(everything, brush)

  drawOrnaments(view, palette)
  drawWood(view, palette)
  for leafIndex in 0 ..< view.leaves.len:
    if leafIndex != view.selected: drawLeaf(view, palette, leafIndex, now)
  drawTitle(view, palette)
  drawPill("Blattgröße und Höhe = Vitalität  ·  [Umschalt] Neue Instanz  ·  [Entf] Beschneiden  ·  [Esc] Schließen",
           foot.x, foot.y + FooterHeight / 2 - 4, FooterWidth / 2, 14, 7, palette)
  if view.leaves.len > 0:                           # last: glow and details lie on top
    drawLeaf(view, palette, view.selected, now)
    if view.progress == 1: drawCard(view, palette, now)
  else:
    drawTextShaded("Noch kahl: Programme wachsen hier, sobald du sie benutzt.", centredFormat,
                   rect(foot.x - 200, foot.y - 300, foot.x + 200, foot.y - 280), palette.text, palette)
  if icons.onEndDraw(renderTarget.endDraw()): discardTarget()
