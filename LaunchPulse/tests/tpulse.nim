import std/[math, sets], pulse
import gettext_i18n

const
  Now = 1_800_000_000'i64
  Hour = 3600'i64
  HalfLife = 168.0

proc app(path: string, launchCount = 1, hoursAgo = 0'i64, pinned = false): UsageEntry =
  UsageEntry(path: path, name: path, launchCount: launchCount, lastUsedUnix: Now - hoursAgo * Hour, pinned: pinned)

proc layoutOf(entries: seq[UsageEntry], maxBubbles = 24): seq[Bubble] =
  packCircles(entries, assignZones(entries, visibleIndices(entries, Now, HalfLife, maxBubbles), Now, HalfLife))

# decay: halves with every half-life, a clock set back counts as "now"
doAssert decay(Now, Now, HalfLife) == 1.0 and decay(Now + 999, Now, HalfLife) == 1.0
doAssert almostEqual(decay(Now - 168 * Hour, Now, HalfLife), 0.5) and almostEqual(decay(Now - 336 * Hour, Now, HalfLife), 0.25)
doAssert decay(0, Now, HalfLife) < 1e-9

# score: frequency, recency and the boost of the first day
doAssert almostEqual(score(app("a", 10, 168), Now, HalfLife), 2.5)
doAssert almostEqual(score(app("a", 10, 0), Now, HalfLife), 7.0)
doAssert score(app("a", 5, 1), Now, HalfLife) > score(app("b", 4, 1), Now, HalfLife)
doAssert score(app("a", 5, 1), Now, HalfLife) > score(app("b", 5, 100), Now, HalfLife)

# zones: the best four inside, then the fresh ones, the rest outside; the bubble size follows the score
var entries: seq[UsageEntry]
for number in 1 .. 20: entries.add app("app" & $number & ".exe", 100 - number, if number <= 8: 1 else: 400)
let zoned = assignZones(entries, visibleIndices(entries, Now, HalfLife, 24), Now, HalfLife)
for rank, bubble in zoned:
  doAssert bubble.zone == (if rank < 4: zoneCore elif rank < 8: zoneActive else: zoneEdge)
  doAssert bubble.radius >= MinRadius and bubble.radius <= ZoneMaxRadius[bubble.zone]
  if rank > 0: doAssert bubble.radius <= zoned[rank - 1].radius
doAssert zoned[0].radius == 54.0
var allFresh: seq[UsageEntry]
for number in 1 .. 30: allFresh.add app("fresh" & $number, number)
var activeCount = 0
for bubble in assignZones(allFresh, visibleIndices(allFresh, Now, HalfLife, 30), Now, HalfLife):
  if bubble.zone == zoneActive: inc activeCount
doAssert activeCount == ActiveCount

# limit: the best ones stay; pinned ones always, and never in the outer zone
doAssert visibleIndices(entries, Now, HalfLife, 5) == @[0, 1, 2, 3, 4]
entries[19].pinned = true
let limited = visibleIndices(entries, Now, HalfLife, 5)
doAssert limited == @[0, 1, 2, 3, 19]
doAssert assignZones(entries, limited, Now, HalfLife)[4].zone == zoneActive
doAssert layoutOf(@[]).len == 0 and layoutOf(@[UsageEntry(path: "seed")]).len == 1

# packing: never an overlap, deterministic, whatever the paths and scores are
for bubbleCount in 1 .. 40:
  for variant in 1 .. 8:
    var cluster: seq[UsageEntry]
    for number in 1 .. bubbleCount:
      cluster.add app("C:\\v" & $variant & "\\" & $number & ".exe", if variant < 3: 7 else: number * variant,
                      int64(number * variant * 9 mod 500), pinned = variant == 8)
    let bubbles = layoutOf(cluster, 40)
    doAssert bubbles.len == bubbleCount and bubbles == layoutOf(cluster, 40)
    for first in 0 ..< bubbles.len:
      for second in first + 1 ..< bubbles.len: doAssert not overlaps(bubbles[first], bubbles[second])

# a slightly different score leaves every position alone
var changed = entries
inc changed[2].launchCount
let (before, after) = (layoutOf(entries), layoutOf(changed))
for bubbleIndex in 0 ..< before.len:
  doAssert before[bubbleIndex].entryIndex == after[bubbleIndex].entryIndex
  doAssert hypot(before[bubbleIndex].x - after[bubbleIndex].x, before[bubbleIndex].y - after[bubbleIndex].y) < 1

# hit test: exact circle; neighbours
let cross = @[Bubble(radius: 30), Bubble(x: 100, radius: 30), Bubble(x: 300, radius: 30), Bubble(y: -100, radius: 30)]
doAssert cross.bubbleAt(30, 0) == 0 and cross.bubbleAt(30.1, 0) == -1 and cross.bubbleAt(22, 22) == -1
doAssert cross.neighbour(0, 1, 0) == 1 and cross.neighbour(1, 1, 0) == 2 and cross.neighbour(0, 0, -1) == 3
doAssert cross.neighbour(2, 1, 0) == 2 and cross.neighbour(1, -1, 0) == 0

# recording: counts, ignores case, keeps the arguments, limits the list
var used = @[UsageEntry(path: "x.exe", name: "X", args: "-a")]
used.recordUse("X.EXE", "other", Now, HalfLife)
used.recordUse("y.exe", "Y", Now, HalfLife)
doAssert used.len == 2 and used[0].launchCount == 1 and used[0].args == "-a" and used[0].name == "X"
var full: seq[UsageEntry]
for number in 1 .. MaxStoredEntries: full.add app($number, number, 500, pinned = number == 1)
full.recordUse("new", "new", Now, HalfLife)
doAssert full.len == MaxStoredEntries and full[0].path == "1" and full[1].path == "3" and full[^1].path == "new"

# keys: stored ones stay, conflicts go to the better rank, everything visible is unique
var keyed = @[UsageEntry(name: "Vivaldi", customKey: "V"), UsageEntry(name: "VLC", customKey: "V"), UsageEntry(name: "Ö")]
doAssert keyed.assignKeys(@[0, 1, 2]) and keyed[0].customKey == "V" and keyed[1].customKey == "L" and keyed[2].customKey == "A"
doAssert not keyed.assignKeys(@[0, 1, 2])
var many: seq[UsageEntry]
var everyIndex: seq[int]
for number in 0 ..< 40: (many.add app("same"); everyIndex.add number)
discard many.assignKeys(everyIndex)
var seenKeys: HashSet[string]
for entry in many:
  if entry.customKey.len > 0: doAssert not seenKeys.containsOrIncl(entry.customKey)
doAssert seenKeys.len == 36                          # there are no more keys; the rest is reachable by mouse and arrows

doAssert shortName("Editor", 10) == "Editor" and shortName("Übergrößenträger", 6) == "Überg…"
setLocale "de"
doAssert relativeTime(59) == "gerade eben" and relativeTime(7200) == "vor 2 h" and relativeTime(3 * 86400) == "vor 3 Tagen"

# JSON round trip
let saved = @[UsageEntry(path: "C:\\ä\\b.exe", name: "B \"q\"", args: "-x", workdir: "C:\\", launchCount: 3,
                         lastUsedUnix: Now, customKey: "B", pinned: true)]
doAssert parseUsage(toJsonText(saved)) == saved and parseUsage("[]").len == 0
doAssert parseUsage("""[{"path": "C:\\b.exe", "key": "x", "launchCount": -4}, {"name": "n"}, 5, {"path": "c:\\B.exe"}]""") ==
         @[UsageEntry(path: "C:\\b.exe", name: "b", customKey: "X")]
doAssertRaises(ValueError): discard parseUsage("{}")
echo "pulse ok"
