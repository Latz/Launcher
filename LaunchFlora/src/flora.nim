## Vitality of the programs and the shape of the tree. Pure Nim (no Win32), deterministic, tested in tests/tflora.nim.
import std/[algorithm, math]
import ../../core/[arrow_nav, usage]
export arrow_nav, usage

type
  BranchLevel* = enum levelPrime = "Prime Branch", levelSide = "Side Sprout", levelDormant = "Dormant"
  TreePoint* = tuple[x, y: float]
  Curve* = object                  ## cubic Bézier
    start*, control1*, control2*, finish*: TreePoint
  Leaf* = object
    entryIndex*: int
    level*: BranchLevel
    vitality*: float
    x*, y*, radius*: float         ## DIPs, relative to the foot of the trunk; y is negative upwards
    direction*: TreePoint              ## unit vector from the stem to the tip
    branch*: int                   ## index into Boughs, Boughs.len = trunk
    branchShare*: float            ## where on it the twig starts, 0 .. 1
    twig*: Curve                   ## from a bough or the trunk to the stem of the leaf

const
  MinVitality* = 0.12
  HoverScale* = 1.12
  LeafGap* = 12.0                  # leaves room for the hover scale of both neighbours
  LabelWidth* = 112.0              # name beside the leaf, on the side away from the trunk
  LabelHeight* = 42.0
  LabelGap* = 6.0
  MinRadius = 24.0
  GrowthRadius = 48.0              # added at full vitality
  LevelThreshold: array[BranchLevel, float] = [0.5, 0.2, 0.0]
  ## Height of the leaf centres above the ground: (highest, lowest)
  LevelBand: array[BranchLevel, TreePoint] = [(-610.0, -430.0), (-400.0, -260.0), (-210.0, -90.0)]
  CrownHalfWidth = 430.0
  ColumnCount = 5
  ColumnSpacing = 190.0
  TrunkHalfWidth = 40.0
  TrunkHeight = 230.0
  Trunk* = Curve(start: (0.0, 0.0), control1: (-26.0, -70.0), control2: (22.0, -140.0), finish: (0.0, -TrunkHeight))
  ## All of them start on the trunk: a low, a middle and a high pair and the top.
  Boughs*: array[7, Curve] = [
    Curve(start: (0.0, -100.0), control1: (-70.0, -215.0), control2: (-210.0, -150.0), finish: (-400.0, -185.0)),
    Curve(start: (0.0, -100.0), control1: (80.0, -205.0), control2: (220.0, -145.0), finish: (400.0, -190.0)),
    Curve(start: (0.0, -170.0), control1: (-50.0, -300.0), control2: (-190.0, -250.0), finish: (-400.0, -370.0)),
    Curve(start: (0.0, -170.0), control1: (60.0, -290.0), control2: (200.0, -260.0), finish: (405.0, -380.0)),
    Curve(start: (0.0, -TrunkHeight), control1: (-15.0, -350.0), control2: (-130.0, -390.0), finish: (-215.0, -570.0)),
    Curve(start: (0.0, -TrunkHeight), control1: (35.0, -340.0), control2: (130.0, -400.0), finish: (225.0, -580.0)),
    Curve(start: (0.0, -TrunkHeight), control1: (-5.0, -340.0), control2: (45.0, -440.0), finish: (10.0, -620.0))]
  CategoryColumn = {"system": 0, "dev": 1, "media": 2, "browser": 3, "docs": 4}   # from left to right

# --- Vitality ----------------------------------------------------------------------

proc calcVitality*(launchCount: int, lastUsedUnix, now: int64, halfLifeHours: float): float =
  ## A program that was never used (seed entry) counts like one started just now: a tree of nothing but buds would be
  ## a poor start, and the first real use must not make a leaf shrink.
  if launchCount == 0: return 0.25
  clamp(log2(1.0 + launchCount.float) * 0.25 * decay(lastUsedUnix, now, halfLifeHours), MinVitality, 1.0)

proc vitalityOf(entry: UsageEntry, now: int64, halfLifeHours: float): float =
  calcVitality(entry.launchCount, entry.lastUsedUnix, now, halfLifeHours)

proc assignBranchLevel*(vitality: float): BranchLevel =
  for level in BranchLevel:
    if vitality >= LevelThreshold[level]: return level

proc visibleIndices*(entries: seq[UsageEntry], now: int64, halfLifeHours: float, maxSprouts: int): seq[int] =
  ## Highest vitality first. The sort is stable, so the score decides between leaves at the same limit of the clamp.
  var ranking = rankedIndices(entries, now, halfLifeHours)
  ranking.sort(proc (first, second: int): int =
    cmp(vitalityOf(entries[second], now, halfLifeHours), vitalityOf(entries[first], now, halfLifeHours)))
  limitRanking(entries, ranking, maxSprouts)

# --- Curves ------------------------------------------------------------------------

proc mix(first, second: TreePoint, share: float): TreePoint =
  (first.x + (second.x - first.x) * share, first.y + (second.y - first.y) * share)

proc upTo*(curve: Curve, share: float): Curve =
  ## The first part of the curve (de Casteljau); used for growing branches.
  let (a, b, c) = (mix(curve.start, curve.control1, share), mix(curve.control1, curve.control2, share),
                   mix(curve.control2, curve.finish, share))
  let (d, e) = (mix(a, b, share), mix(b, c, share))
  Curve(start: curve.start, control1: a, control2: d, finish: mix(d, e, share))

proc unit(x, y: float): TreePoint =
  let length = hypot(x, y)
  if length < 1e-6: (0.0, -1.0) else: (x / length, y / length)

const
  ## Rounded near the stem, long pointed tip; along the axis from -1 to 1, half the width across.
  LeafEdge = Curve(start: (-1.0, 0.0), control1: (-0.85, 1.25), control2: (0.2, 0.45), finish: (1.0, 0.0))

proc leafOutline*(centre: TreePoint, direction: TreePoint, radius: float): array[2, Curve] =
  ## Both edges, stem to tip and tip to stem. The leaf stays inside the circle of `radius`.
  proc place(point: TreePoint, side: float): TreePoint =
    (centre.x + (direction.x * point.x - direction.y * point.y * side) * radius,
     centre.y + (direction.y * point.x + direction.x * point.y * side) * radius)
  [Curve(start: place(LeafEdge.start, 1), control1: place(LeafEdge.control1, 1),
         control2: place(LeafEdge.control2, 1), finish: place(LeafEdge.finish, 1)),
   Curve(start: place(LeafEdge.finish, -1), control1: place(LeafEdge.control2, -1),
         control2: place(LeafEdge.control1, -1), finish: place(LeafEdge.start, -1))]

proc growTwig(leaf: var Leaf) =
  ## Joins the leaf to the best spot on the tree: near, and rather below than above the leaf.
  var bestCost = Inf
  var attachment, growth: TreePoint
  for branchNumber in 0 .. Boughs.len:
    let branch = if branchNumber < Boughs.len: Boughs[branchNumber] else: Trunk
    for stepNumber in 4 .. 20:
      let part = branch.upTo(stepNumber / 20)
      let cost = hypot(leaf.x - part.finish.x, leaf.y - part.finish.y) + 2 * max(0.0, leaf.y + leaf.radius - part.finish.y)
      if cost < bestCost:
        bestCost = cost
        attachment = part.finish
        (leaf.branch, leaf.branchShare) = (branchNumber, stepNumber / 20)
        growth = unit(part.finish.x - part.control2.x, part.finish.y - part.control2.y)
  let away = unit(leaf.x - attachment.x, leaf.y - attachment.y)
  leaf.direction = unit(away.x + leaf.x / 700, away.y - 0.15)   # outwards and to the light
  let stem: TreePoint = (leaf.x - leaf.direction.x * leaf.radius, leaf.y - leaf.direction.y * leaf.radius)
  let bend = 0.4 * hypot(stem.x - attachment.x, stem.y - attachment.y)
  leaf.twig = Curve(start: attachment, control1: (attachment.x + growth.x * bend, attachment.y + growth.y * bend),
                    control2: (stem.x - leaf.direction.x * bend, stem.y - leaf.direction.y * bend), finish: stem)

# --- Layout ------------------------------------------------------------------------

proc radiusAt(vitality: float): float =
  MinRadius + GrowthRadius * pow((vitality - MinVitality) / (1 - MinVitality), 0.8)

proc levelRadius*(level: BranchLevel): float =
  ## Largest leaf of a level.
  if level == levelPrime: radiusAt(1.0) else: radiusAt(LevelThreshold[pred(level)])

proc homeColumn*(entry: UsageEntry): int =
  ## Same category, same part of the crown; without a category the path decides.
  for (category, column) in CategoryColumn:
    if entry.category == category: return column
  int(pathHash(if entry.category.len > 0: entry.category else: entry.path) mod ColumnCount)

proc homeOf(entry: UsageEntry, level: BranchLevel): TreePoint =
  let hash = pathHash(entry.path)
  let (top, bottom) = LevelBand[level]
  result.x = float(homeColumn(entry) - 2) * ColumnSpacing + float((hash shr 8) mod 101) - 50
  result.y = top + (bottom - top) * float((hash shr 16) mod 101) / 100
  if level == levelPrime: result.y += 70 * (result.x / 380) ^ 2       # round crown

type Box* = tuple[left, top, right, bottom: float]

proc labelBox*(x, y, radius: float): Box =
  ## Place of the name of a leaf.
  let left = if x < 0: x - radius - LabelGap - LabelWidth else: x + radius + LabelGap
  (left, y - LabelHeight / 2, left + LabelWidth, y + LabelHeight / 2)

proc labelBox*(leaf: Leaf): Box =
  ## Next to the blade itself: most leaves are much narrower than their circle.
  let side = if leaf.x < 0: -1.0 else: 1.0
  var reach = 0.0
  for edge in leafOutline((leaf.x, leaf.y), leaf.direction, leaf.radius):
    for stepNumber in 0 .. 20:
      let point = edge.upTo(stepNumber / 20).finish
      if abs(point.y - leaf.y) < LabelHeight / 2 + 4: reach = max(reach, side * (point.x - leaf.x))
  labelBox(leaf.x, leaf.y, min(leaf.radius, reach + 0.05 * leaf.radius))

proc circleHits(x, y, radius: float, box: Box): bool =
  hypot(x - clamp(x, box.left, box.right), y - clamp(y, box.top, box.bottom)) < radius

proc boxesHit(first, second: Box): bool =
  first.left < second.right and second.left < first.right and first.top < second.bottom and second.top < first.bottom

proc collides(x, y, radius, otherX, otherY, otherRadius: float): bool =
  ## Two leaves with their names. A smaller leaf keeps its name closer, still within the space reserved for the largest.
  let clearance = radius + otherRadius + LeafGap
  if abs(y - otherY) >= clearance: return false                # names are lower than leaves; settles most cases
  if hypot(x - otherX, y - otherY) < clearance: return true
  proc reservedLabel(x, y, radius: float): Box =
    result = labelBox(x, y, radius)
    if x < 0: result.right = x else: result.left = x
  let (label, otherLabel) = (reservedLabel(x, y, radius), reservedLabel(otherX, otherY, otherRadius))
  boxesHit(label, otherLabel) or circleHits(x, y, radius + LeafGap / 2, otherLabel) or
    circleHits(otherX, otherY, otherRadius + LeafGap / 2, label)

proc isClear*(leaves: seq[Leaf], x, y, radius: float): bool =
  ## true if neither a leaf nor a name is within `radius`: free for ornaments.
  for leaf in leaves:
    let distance = hypot(x - leaf.x, y - leaf.y)
    if distance > radius + leaf.radius + LabelGap + LabelWidth + LabelHeight: continue    # working out the label is slow
    if distance < radius + leaf.radius or circleHits(x, y, radius, leaf.labelBox): return false
  true

proc generateTreeLayout*(entries: seq[UsageEntry], ranking: seq[int], now: int64, halfLifeHours: float): seq[Leaf] =
  ## Every program has a home on the tree derived from category, path and level. One leaf after the other takes the free
  ## spot nearest to it. Space is reserved for the largest leaf of the level and the order within a level is that of
  ## the hashes: vitality changes within a level do not move anything.
  const GridStep = 8.0
  for entryIndex in ranking:
    let vitality = vitalityOf(entries[entryIndex], now, halfLifeHours)
    result.add Leaf(entryIndex: entryIndex, vitality: vitality, level: assignBranchLevel(vitality), radius: radiusAt(vitality))
  proc hashOf(leaf: Leaf): uint32 = pathHash(entries[leaf.entryIndex].path)
  result.sort(proc (first, second: Leaf): int =
    result = cmp(first.level, second.level)
    if result == 0: result = cmp(hashOf(first), hashOf(second)))
  # Tall and wide enough for any number of leaves; the penalties below keep the tree compact.
  let columns = 60 + 2 * result.len
  let rows = 80 + 3 * result.len
  for leafIndex in 0 ..< result.len:
    let level = result[leafIndex].level
    let reserved = levelRadius(level)
    let home = homeOf(entries[result[leafIndex].entryIndex], level)
    let (top, bottom) = LevelBand[level]
    var bestCost = Inf
    for columnNumber in 0 .. 2 * columns:                    # from home outwards: a good spot early rules out most others
      let column = int(home.x / GridStep) + (columnNumber + 1) div 2 * (if columnNumber mod 2 == 1: 1 else: -1)
      let x = column.float * GridStep
      if abs(x - home.x) >= bestCost + GridStep: break
      for row in 0 .. rows:
        let y = -reserved - LeafGap - row.float * GridStep
        if y > -TrunkHeight and abs(x) < reserved + TrunkHalfWidth: continue
        let cost = hypot(x - home.x, y - home.y) + 3 * max(0.0, max(top - y, y - bottom)) + 3 * max(0.0, abs(x) - CrownHalfWidth)
        if cost >= bestCost: continue
        var isFree = true
        for placedIndex in 0 ..< leafIndex:
          let placed = result[placedIndex]
          if collides(x, y, reserved, placed.x, placed.y, levelRadius(placed.level)): (isFree = false; break)
        if isFree: (bestCost = cost; result[leafIndex].x = x; result[leafIndex].y = y)
    growTwig(result[leafIndex])
  # Tab order: level by level from the crown down, left to right
  result.sort(proc (first, second: Leaf): int =
    result = cmp(first.level, second.level)
    if result == 0: result = cmp(first.x, second.x)
    if result == 0: result = cmp(first.y, second.y))

proc boughLength*(leaves: seq[Leaf], boughIndex: int): float =
  ## Share of the bough that has grown: up to its last leaf, so no bare branches reach into an empty crown.
  result = 0.5
  for leaf in leaves:
    if leaf.branch == boughIndex: result = max(result, leaf.branchShare)

proc treeExtent*(leaves: seq[Leaf]): tuple[halfWidth, height: float] =
  ## Space the tree needs on both sides of and above the foot of the trunk.
  for boughIndex, bough in Boughs:
    let tip = bough.upTo(boughLength(leaves, boughIndex)).finish
    result.halfWidth = max(result.halfWidth, abs(tip.x))
    result.height = max(result.height, -tip.y)
  for leaf in leaves:
    result.halfWidth = max(result.halfWidth, abs(leaf.x) + leaf.radius + LabelGap + LabelWidth)
    result.height = max(result.height, -leaf.y + leaf.radius * HoverScale)

# --- Leaf shape --------------------------------------------------------------------

proc halfWidthAt*(along: float): float =
  ## Half the width of a leaf of radius 1. `x` only grows along the edge, so bisection finds the place.
  var (low, high) = (0.0, 1.0)
  for _ in 1 .. 20:
    let middle = (low + high) / 2
    if LeafEdge.upTo(middle).finish.x < along: low = middle else: high = middle
  LeafEdge.upTo(low).finish.y

proc contains*(leaf: Leaf, x, y: float, scale = 1.0): bool =
  ## Exact test against the curve that is drawn.
  let (deltaX, deltaY) = ((x - leaf.x) / (leaf.radius * scale), (y - leaf.y) / (leaf.radius * scale))
  let along = deltaX * leaf.direction.x + deltaY * leaf.direction.y
  abs(along) <= 1 and abs(deltaY * leaf.direction.x - deltaX * leaf.direction.y) <= halfWidthAt(along) + 1e-4

proc leafAt*(leaves: seq[Leaf], x, y: float, selected = -1): int =
  ## Leaf whose blade or name is under the point, -1 if none. The selected one is drawn larger and therefore hit larger:
  ## no flicker at its edge.
  if selected in 0 ..< leaves.len and leaves[selected].contains(x, y, HoverScale): return selected
  for leafIndex, leaf in leaves:
    if leafIndex != selected and leaf.contains(x, y): return leafIndex
  for leafIndex, leaf in leaves:
    if circleHits(x, y, 1e-6, leaf.labelBox): return leafIndex
  -1
