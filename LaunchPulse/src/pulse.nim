## Zones and bubble layout; usage data and score are in core/usage. Pure Nim (no Win32), deterministic, tested in tests/tpulse.nim.
import std/[algorithm, math]
import ../../core/[arrow_nav, usage]
export arrow_nav, usage

type
  Zone* = enum zoneCore, zoneActive, zoneEdge
  Bubble* = object
    entryIndex*: int
    zone*: Zone
    freshness*: float         ## recency 0..1, see decay
    x*, y*, radius*: float    ## DIPs, relative to the centre of the cluster

const
  CoreCount* = 4
  ActiveCount* = 10
  BubbleGap* = 10.0
  MinRadius* = 26.0
  ZoneMaxRadius*: array[Zone, float] = [54.0, 42.0, 32.0]
  ## Distance of the bubble centres from the middle. Four largest core bubbles fit side by side on the first ring,
  ## every further ring clears the largest bubbles of the one before.
  ZoneDistance*: array[Zone, float] = [88.0, 194.0, 278.0]

# --- Scoring -----------------------------------------------------------------------

proc visibleIndices*(entries: seq[UsageEntry], now: int64, halfLifeHours: float, maxBubbles: int): seq[int] =
  limitRanking(entries, rankedIndices(entries, now, halfLifeHours), maxBubbles)

proc assignZones*(entries: seq[UsageEntry], ranking: seq[int], now: int64, halfLifeHours: float): seq[Bubble] =
  ## Bubbles in ranking order with zone and radius, not placed yet.
  if ranking.len == 0: return
  var activeCount = 0
  var topScore = 0.0
  for entryIndex in ranking: topScore = max(topScore, score(entries[entryIndex], now, halfLifeHours))
  for rank, entryIndex in ranking:
    let entry = entries[entryIndex]
    var bubble = Bubble(entryIndex: entryIndex, freshness: decay(entry.lastUsedUnix, now, halfLifeHours))
    if rank < CoreCount: bubble.zone = zoneCore
    elif entry.pinned or (bubble.freshness >= 0.5 and activeCount < ActiveCount):
      bubble.zone = zoneActive
      inc activeCount
    else: bubble.zone = zoneEdge
    # Square root: the area, not the radius, stands for the score. Otherwise one heavily used program would
    # push all others down to the minimum size.
    let share = if topScore > 0: score(entry, now, halfLifeHours) / topScore else: 0.0
    bubble.radius = min(MinRadius + (ZoneMaxRadius[zoneCore] - MinRadius) * sqrt(share), ZoneMaxRadius[bubble.zone])
    result.add bubble

# --- Layout ------------------------------------------------------------------------

proc overlaps*(first, second: Bubble): bool =
  let (deltaX, deltaY) = (first.x - second.x, first.y - second.y)
  let minimumDistance = first.radius + second.radius + BubbleGap
  deltaX * deltaX + deltaY * deltaY < minimumDistance * minimumDistance

proc packCircles*(entries: seq[UsageEntry], unplaced: seq[Bubble]): seq[Bubble] =
  ## Every program has a home angle derived from its path. One bubble after the other gets the free spot nearest to
  ## home, further out if its ring is full, so overlaps cannot happen. The order within a zone is that of the hashes,
  ## not of the scores: small score changes do not move anything.
  var ordered = unplaced
  proc hashOf(bubble: Bubble): uint32 = pathHash(entries[bubble.entryIndex].path)
  ordered.sort(proc (first, second: Bubble): int =
    result = cmp(first.zone, second.zone)
    if result == 0: result = cmp(hashOf(first), hashOf(second)))
  for bubble in ordered.mitems:
    var homeAngle = float(hashOf(bubble) mod 360)
    var angleStep = 3.0
    if bubble.zone == zoneCore:                      # four fixed places, any other split would not fit
      homeAngle = 45 + 90 * floor(homeAngle / 90)
      angleStep = 90
    var bestCost = Inf
    var best = bubble
    var radialOffset = 0.0
    while radialOffset < bestCost:
      let distance = ZoneDistance[bubble.zone] + radialOffset
      for stepNumber in 0 .. int(360 / angleStep):   # 0, +1, -1, +2, -2 ...
        let angleOffset = float((stepNumber + 1) div 2) * angleStep * (if stepNumber mod 2 == 1: 1.0 else: -1.0)
        let cost = radialOffset + 0.4 * degToRad(abs(angleOffset)) * distance
        if cost >= bestCost: break
        var candidate = bubble
        candidate.x = distance * cos(degToRad(homeAngle + angleOffset))
        candidate.y = distance * sin(degToRad(homeAngle + angleOffset))
        var isFree = true
        for placed in result:
          if overlaps(candidate, placed): (isFree = false; break)
        if isFree: (bestCost = cost; best = candidate)
      radialOffset += 6
    result.add best
  # Tab order: from the inside out, clockwise
  result.sort(proc (first, second: Bubble): int =
    result = cmp(first.zone, second.zone)
    if result == 0: result = cmp(arctan2(first.y, first.x), arctan2(second.y, second.x)))

proc clusterRadius*(bubbles: seq[Bubble]): float =
  ## Distance from the centre to the outermost bubble edge.
  for bubble in bubbles: result = max(result, hypot(bubble.x, bubble.y) + bubble.radius)

proc bubbleAt*(bubbles: seq[Bubble], x, y: float): int =
  ## Bubble under the point (relative to the centre), -1 if none.
  for bubbleIndex, bubble in bubbles:
    let (deltaX, deltaY) = (x - bubble.x, y - bubble.y)
    if deltaX * deltaX + deltaY * deltaY <= bubble.radius * bubble.radius: return bubbleIndex
  -1
