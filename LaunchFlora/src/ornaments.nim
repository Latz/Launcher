## Tendrils, ferns and small leaves without a program. They only fill gaps: nothing here touches a leaf or a name.
## Pure Nim (no Win32), deterministic, tested in tests/tflora.nim.
import std/math
import flora

type
  Blade* = tuple[centre, direction: TreePoint, radius: float]
  Ornaments* = object
    lines*: seq[seq[Curve]]        ## stems and tendrils
    blades*: seq[Blade]

proc walk(start: TreePoint, heading, stepLength, turn, tightening: float, stepCount: int): seq[TreePoint] =
  ## Points of a line that bends more and more, and so ends in a curl.
  var (position, angle) = (start, heading)
  result.add position
  for stepNumber in 1 .. stepCount:
    angle += turn + (if turn < 0: -tightening else: tightening) * stepNumber.float
    position = (position.x + cos(angle) * stepLength, position.y + sin(angle) * stepLength)
    result.add position

proc toCurves(points: seq[TreePoint]): seq[Curve] =
  for pointIndex in 1 .. points.high:
    result.add Curve(start: points[pointIndex - 1], control1: points[pointIndex - 1], control2: points[pointIndex], finish: points[pointIndex])

proc allClear(leaves: seq[Leaf], points: seq[TreePoint], distance: float): bool =
  for point in points:
    if point.y > 0 or not leaves.isClear(point.x, point.y, distance): return false
  true

proc isFree(ornaments: Ornaments, points: seq[TreePoint], distance: float): bool =
  ## The first points are skipped: they leave the same bough.
  for line in ornaments.lines:
    for curve in line:
      for pointIndex in min(3, points.high) .. points.high:
        if hypot(curve.finish.x - points[pointIndex].x, curve.finish.y - points[pointIndex].y) < distance: return false
  for blade in ornaments.blades:
    for point in points:
      if hypot(blade.centre.x - point.x, blade.centre.y - point.y) < distance + blade.radius: return false
  true

proc addSprout(ornaments: var Ornaments, leaves: seq[Leaf], start: TreePoint, heading, radius: float) =
  let direction: TreePoint = (cos(heading), sin(heading))
  let stem: TreePoint = (start.x + direction.x * 12, start.y + direction.y * 12)
  let centre: TreePoint = (stem.x + direction.x * radius, stem.y + direction.y * radius)
  if not leaves.isClear(centre.x, centre.y, radius + 4) or not ornaments.isFree(@[centre], radius): return
  ornaments.lines.add toCurves(@[start, stem])
  ornaments.blades.add (centre, direction, radius)

proc addFern(ornaments: var Ornaments, leaves: seq[Leaf], start: TreePoint, heading, turn: float, stepCount: int) =
  let points = walk(start, heading, 5, turn, 0.0035, stepCount)
  if not leaves.allClear(points, 14): return
  ornaments.lines.add toCurves(points)
  for pointIndex in countup(4, stepCount - 3, 2):
    let along = arctan2(points[pointIndex + 1].y - points[pointIndex].y, points[pointIndex + 1].x - points[pointIndex].x)
    let radius = 7.5 * (1 - 0.75 * pointIndex.float / stepCount.float)
    for side in [-1.1, 1.1]:
      let direction: TreePoint = (cos(along + side), sin(along + side))
      ornaments.blades.add ((points[pointIndex].x + direction.x * radius, points[pointIndex].y + direction.y * radius), direction, radius)

proc growOrnaments*(leaves: seq[Leaf]): Ornaments =
  for side in [-1.0, 1.0]:
    template heading(degreesFromUp: float): float = degToRad(-90 + side * degreesFromUp)
    result.addFern(leaves, (side * 24, -36.0), heading(38), side * 0.012, 26)
    result.addFern(leaves, (side * 20, -84.0), heading(52), side * -0.01, 22)
    result.addFern(leaves, (side * 34, -14.0), heading(66), side * -0.008, 24)
  for boughIndex in 0 .. Boughs.len:
    let isTrunk = boughIndex == Boughs.len
    let bough = if isTrunk: Trunk else: Boughs[boughIndex]
    let length = if isTrunk: 1.0 else: boughLength(leaves, boughIndex) - 0.04
    for spotNumber in 0 .. 9:
      let share = 0.34 + 0.07 * spotNumber.float
      if share > length: break
      let part = bough.upTo(share)
      let along = arctan2(part.finish.y - part.control2.y, part.finish.x - part.control2.x)
      for side in [-1.0, 1.0]:
        let variety = (spotNumber * 7 + boughIndex * 3 + (if side > 0: 4 else: 0)) mod 6
        if variety in [1, 4]:                       # curls, large and small
          let curl = walk(part.finish, along + side * 0.7, if variety == 1: 4.6 else: 3.0, side * 0.02, 0.013, 34)
          if leaves.allClear(curl, 5) and result.isFree(curl, 8): result.lines.add toCurves(curl)
        elif variety == 2: result.addSprout(leaves, part.finish, along + side * 0.8, 12 + float((spotNumber * 5 + boughIndex * 3) mod 9))
