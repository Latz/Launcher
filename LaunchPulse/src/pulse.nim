## Usage data, scoring, zones and bubble layout. Pure Nim (no Win32), deterministic, tested in tests/tpulse.nim.
import std/[algorithm, json, math, os, strutils, unicode]

type
  UsageEntry* = object
    path*: string             ## identity: exe path, or shell:AppsFolder\<AUMID> for Store apps
    name*: string
    args*, workdir*: string   ## only known for entries that come from seedItems
    launchCount*: int
    lastUsedUnix*: int64      ## seconds, 0 = never (seed entry)
    customKey*: string        ## "A".."Z", "0".."9"; assigned automatically and then kept
    pinned*: bool             ## always shown, never in the outer zone
  Zone* = enum zoneCore, zoneActive, zoneEdge
  Bubble* = object
    entryIndex*: int
    zone*: Zone
    freshness*: float         ## recency 0..1, see decay
    x*, y*, radius*: float    ## DIPs, relative to the centre of the cluster

const
  MaxStoredEntries* = 200
  CoreCount* = 4
  ActiveCount* = 10
  BubbleGap* = 10.0
  MinRadius* = 26.0
  ZoneMaxRadius*: array[Zone, float] = [54.0, 42.0, 32.0]
  ## Distance of the bubble centres from the middle. Four largest core bubbles fit side by side on the first ring,
  ## every further ring clears the largest bubbles of the one before.
  ZoneDistance*: array[Zone, float] = [88.0, 194.0, 278.0]
  RecentBoost = 2.0           # score points for a program used this moment, gone after RecentHours
  RecentHours = 24.0

proc sameApp*(firstPath, secondPath: string): bool =
  ## Windows paths are case-insensitive.
  cmpIgnoreCase(firstPath, secondPath) == 0

# --- Scoring -----------------------------------------------------------------------

proc ageHours(lastUsedUnix, now: int64): float =
  max(0'i64, now - lastUsedUnix).float / 3600       # a clock that was set back must not blow up the score

proc decay*(lastUsedUnix, now: int64, halfLifeHours: float): float =
  ## 1 = used just now, 0.5 = one half-life ago.
  exp(-ln(2.0) * ageHours(lastUsedUnix, now) / halfLifeHours)

proc score*(entry: UsageEntry, now: int64, halfLifeHours: float): float =
  let boostForRecent = RecentBoost * max(0.0, 1 - ageHours(entry.lastUsedUnix, now) / RecentHours)
  entry.launchCount.float * 0.5 * decay(entry.lastUsedUnix, now, halfLifeHours) + boostForRecent

proc rankedIndices*(entries: seq[UsageEntry], now: int64, halfLifeHours: float): seq[int] =
  ## Highest score first; equal scores (seed entries) keep their order.
  for entryIndex in 0 ..< entries.len: result.add entryIndex
  result.sort(proc (first, second: int): int =
    cmp(score(entries[second], now, halfLifeHours), score(entries[first], now, halfLifeHours)))

proc visibleIndices*(entries: seq[UsageEntry], now: int64, halfLifeHours: float, maxBubbles: int): seq[int] =
  ## The best `maxBubbles` entries in ranking order. Pinned ones take their places first and are never left out.
  var freePlaces = maxBubbles
  for entry in entries:
    if entry.pinned: dec freePlaces
  for entryIndex in rankedIndices(entries, now, halfLifeHours):
    if entries[entryIndex].pinned: result.add entryIndex
    elif freePlaces > 0:
      result.add entryIndex
      dec freePlaces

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

proc pathHash*(path: string): uint32 =
  ## FNV-1a. Not std/hashes: its values may change with the Nim version, and with them every position.
  result = 2166136261'u32
  for character in path.toLowerAscii: result = (result xor character.uint32) * 16777619'u32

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

proc neighbour*(bubbles: seq[Bubble], current, directionX, directionY: int): int =
  ## Nearest bubble in an arrow direction; `current` if there is none. Distance squared by progress prefers near
  ## bubbles straight ahead to those far off to the side.
  result = current
  var bestCost = Inf
  for bubbleIndex, bubble in bubbles:
    let (deltaX, deltaY) = (bubble.x - bubbles[current].x, bubble.y - bubbles[current].y)
    let progress = deltaX * directionX.float + deltaY * directionY.float
    if progress <= 1: continue                       # also skips the current bubble itself
    let cost = (deltaX * deltaX + deltaY * deltaY) / progress
    if cost < bestCost: (bestCost = cost; result = bubbleIndex)

# --- Usage data --------------------------------------------------------------------

proc recordUse*(entries: var seq[UsageEntry], path, name: string, now: int64, halfLifeHours: float) =
  ## Counts one use. The list is limited: the entry with the lowest score makes room, pinned ones stay.
  for entry in entries.mitems:
    if sameApp(entry.path, path):
      inc entry.launchCount
      entry.lastUsedUnix = now
      return
  if entries.len >= MaxStoredEntries:
    let ranking = rankedIndices(entries, now, halfLifeHours)
    for rank in countdown(ranking.high, 0):
      if not entries[ranking[rank]].pinned:
        entries.delete ranking[rank]
        break
  entries.add UsageEntry(path: path, name: name, launchCount: 1, lastUsedUnix: now)

proc normalizedKey(text: string): string =
  let key = text.strip.toUpperAscii
  if key.len == 1 and key[0] in {'A' .. 'Z', '0' .. '9'}: key else: ""

proc assignKeys*(entries: var seq[UsageEntry], ranking: seq[int]): bool =
  ## Unique direct keys for the visible entries: the stored one, else a letter of the name, else any free key.
  ## true if something changed and has to be saved.
  var usedKeys: set[char]
  var withoutKey: seq[int]
  for entryIndex in ranking:
    let key = normalizedKey(entries[entryIndex].customKey)
    if key.len == 1 and key[0] notin usedKeys: usedKeys.incl key[0]
    else: withoutKey.add entryIndex
  for entryIndex in withoutKey:
    var newKey = ""
    for candidate in entries[entryIndex].name.toUpperAscii & "ABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890":
      if candidate in {'A' .. 'Z', '0' .. '9'} and candidate notin usedKeys:
        newKey = $candidate
        usedKeys.incl candidate
        break
    if entries[entryIndex].customKey != newKey: (entries[entryIndex].customKey = newKey; result = true)

proc shortName*(name: string, maxCharacters: int): string =
  if name.runeLen <= maxCharacters: name else: name.runeSubStr(0, maxCharacters - 1).strip & "…"

proc relativeTime*(elapsedSeconds: int64): string =
  if elapsedSeconds < 60: "gerade eben"
  elif elapsedSeconds < 3600: "vor " & $(elapsedSeconds div 60) & " min"
  elif elapsedSeconds < 86400: "vor " & $(elapsedSeconds div 3600) & " h"
  elif elapsedSeconds < 2 * 86400: "vor 1 Tag"
  else: "vor " & $(elapsedSeconds div 86400) & " Tagen"

# --- JSON --------------------------------------------------------------------------

proc toJsonText*(entries: seq[UsageEntry]): string = pretty(%entries)

proc parseEntries*(entryNodes: JsonNode): seq[UsageEntry] =
  ## Used for usage.json and seedItems (there the key is called "key"). Drops entries without a path and duplicates.
  for entryNode in entryNodes.getElems:
    let path = entryNode{"path"}.getStr
    var isDuplicate = false
    for existingEntry in result:
      if sameApp(existingEntry.path, path): isDuplicate = true
    if path.len == 0 or isDuplicate: continue
    result.add UsageEntry(path: path, name: entryNode{"name"}.getStr(path.splitFile.name), args: entryNode{"args"}.getStr,
                          workdir: entryNode{"workdir"}.getStr, launchCount: max(0, entryNode{"launchCount"}.getInt),
                          lastUsedUnix: max(0'i64, entryNode{"lastUsedUnix"}.getBiggestInt),
                          customKey: normalizedKey(entryNode{"customKey"}.getStr(entryNode{"key"}.getStr)),
                          pinned: entryNode{"pinned"}.getBool)

proc parseUsage*(text: string): seq[UsageEntry] =
  ## Raises on anything that is not a JSON array, so that the caller can keep a copy of the broken file.
  let rootNode = parseJson(text)
  if rootNode.kind != JArray: raise newException(ValueError, "Liste erwartet")
  parseEntries(rootNode)
