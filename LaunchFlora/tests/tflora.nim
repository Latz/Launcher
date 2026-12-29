import std/math, flora, ornaments

const
  Now = 1_800_000_000'i64
  Hour = 3600'i64
  HalfLife = 168.0

proc app(path: string, launchCount = 1, hoursAgo = 0'i64, category = ""): UsageEntry =
  UsageEntry(path: path, name: path, launchCount: launchCount, lastUsedUnix: Now - hoursAgo * Hour, category: category)

proc layoutOf(entries: seq[UsageEntry], maxSprouts = 40): seq[Leaf] =
  generateTreeLayout(entries, visibleIndices(entries, Now, HalfLife, maxSprouts), Now, HalfLife)

# vitality: log2(1 + n) / 4, halves with every half-life, stays within 0.12 .. 1
doAssert almostEqual(calcVitality(3, Now, Now, HalfLife), 0.5) and calcVitality(15, Now, Now, HalfLife) == 1.0
doAssert almostEqual(calcVitality(7, Now - 168 * Hour, Now, HalfLife), 0.375)
doAssert calcVitality(5000, Now, Now, HalfLife) == 1.0 and calcVitality(5000, 0, Now, HalfLife) == MinVitality
doAssert calcVitality(0, 0, Now, HalfLife) == 0.25 and calcVitality(1, Now, Now, HalfLife) == 0.25   # seed = first use
doAssert assignBranchLevel(0.5) == levelPrime and assignBranchLevel(0.49) == levelSide
doAssert assignBranchLevel(0.2) == levelSide and assignBranchLevel(0.19) == levelDormant

# ranking: vitality first, the score among equals; pinned ones always
var entries = @[app("old", 90, 5000), app("few", 4), app("most", 500), app("many", 50), app("older", 2, 5000)]
doAssert visibleIndices(entries, Now, HalfLife, 5) == @[2, 3, 1, 0, 4]
entries[4].pinned = true
doAssert visibleIndices(entries, Now, HalfLife, 2) == @[2, 4]
doAssert layoutOf(@[]).len == 0

# layout: never an overlap, deterministic, above the ground, whatever the paths, counts and ages are
for leafCount in [1, 2, 5, 10, 18, 40]:
  for variant in 1 .. 6:
    var garden: seq[UsageEntry]
    for number in 1 .. leafCount:
      let hoursAgo = if variant == 1: 0 elif variant == 2: 5000 else: number * variant * 29 mod 900
      garden.add app("C:\\v" & $variant & "\\" & $number & ".exe", number * variant, hoursAgo.int64,
                     if variant == 6: "dev" else: "")
    let leaves = layoutOf(garden)
    doAssert leaves.len == leafCount and leaves == layoutOf(garden)
    let extent = treeExtent(leaves)
    for first in 0 ..< leaves.len:
      let leaf = leaves[first]
      doAssert leaf.y + leaf.radius < 0 and abs(leaf.x) + leaf.radius <= extent.halfWidth and leaf.radius - leaf.y <= extent.height
      doAssert leaves.leafAt(leaf.x, leaf.y) == first
      doAssert leaf.radius <= levelRadius(leaf.level) + 1e-9 and almostEqual(hypot(leaf.direction.x, leaf.direction.y), 1.0)
      for second in first + 1 ..< leaves.len:
        let (label, otherLabel) = (leaf.labelBox, leaves[second].labelBox)
        doAssert label.left >= otherLabel.right or otherLabel.left >= label.right or label.top >= otherLabel.bottom or
                 otherLabel.top >= label.bottom
        doAssert leaves.leafAt((label.left + label.right) / 2, leaf.y) == first                     # no leaf over a name
        doAssert hypot(leaf.x - leaves[second].x, leaf.y - leaves[second].y) >= leaf.radius + leaves[second].radius + LeafGap - 1e-9

# the default number of leaves keeps vital ones above dormant ones and fits a laptop screen
var mixed: seq[UsageEntry]
for number in 1 .. 18: mixed.add app("mixed" & $number, 20, if number <= 6: 1 elif number <= 12: 250 else: 900)
let mixedLeaves = layoutOf(mixed)
var lowestPrime = -Inf
var highestDormant = Inf
for leaf in mixedLeaves:
  if leaf.level == levelPrime: lowestPrime = max(lowestPrime, leaf.y)
  if leaf.level == levelDormant: highestDormant = min(highestDormant, leaf.y)
doAssert lowestPrime < highestDormant and treeExtent(mixedLeaves).halfWidth < 760 and treeExtent(mixedLeaves).height < 800

# ornaments keep clear of leaves and names
let decoration = growOrnaments(mixedLeaves)
doAssert decoration == growOrnaments(mixedLeaves) and decoration.lines.len > 0 and decoration.blades.len > 0
for line in decoration.lines:
  for curve in line: doAssert mixedLeaves.isClear(curve.finish.x, curve.finish.y, 4)

# one more use within the same level leaves every position alone
var used = mixed
inc used[0].launchCount
let after = layoutOf(used)
for leafIndex, leaf in mixedLeaves:
  doAssert (leaf.entryIndex, leaf.x, leaf.y) == (after[leafIndex].entryIndex, after[leafIndex].x, after[leafIndex].y)

# categories: development on the left, browser and documents on the right, unknown ones stay together
doAssert homeColumn(app("a", category = "dev")) == 1 and homeColumn(app("b", category = "browser")) == 3
doAssert homeColumn(app("c", category = "docs")) == 4
doAssert homeColumn(app("d", category = "games")) == homeColumn(app("e", category = "games"))
for leaf in layoutOf(@[app("a", 9, 1, "dev"), app("b", 9, 1, "dev")]): doAssert leaf.x < 0
for leaf in layoutOf(@[app("a", 9, 1, "docs"), app("b", 9, 1, "browser")]): doAssert leaf.x > 0

# curves
doAssert Trunk.upTo(1.0) == Trunk and Trunk.upTo(0.0).finish == Trunk.start

# hit test: follows the leaf shape, not its circle; the selected leaf is larger; the name counts too
let upright = @[Leaf(radius: 100, direction: (0.0, -1.0)), Leaf(x: 400, radius: 100, direction: (1.0, 0.0))]
let widest = halfWidthAt(-0.4) * 100
doAssert widest > 60 and widest < 72
doAssert upright.leafAt(0, 0) == 0 and upright.leafAt(0, -99) == 0 and upright.leafAt(0, 99) == 0     # tip and stem
doAssert upright.leafAt(0, -101) == -1 and upright.leafAt(0, -101, selected = 0) == 0
doAssert upright.leafAt(widest - 1, 40) == 0 and upright.leafAt(1 - widest, 40) == 0 and upright.leafAt(widest + 1, 40) == -1
doAssert upright.leafAt(25, -80) == -1 and upright.leafAt(499, 0) == 1 and upright.leafAt(400, 70) == -1
doAssert upright.leafAt(150, 0) == 0 and upright.leafAt(150, 25) == -1 and upright.leafAt(550, 10) == 1
doAssert not upright.isClear(0, 100, 5) and not upright.isClear(150, 0, 5) and upright.isClear(0, 200, 50)
let edge = leafOutline((0.0, 0.0), (0.6, -0.8), 100)[0]
let tilted = @[Leaf(radius: 100, direction: (0.6, -0.8))]
for stepNumber in 1 .. 9:                            # just inside and just outside the drawn curve
  let point = edge.upTo(stepNumber / 10).finish
  doAssert tilted.leafAt(point.x * 0.98, point.y * 0.98) == 0 and tilted.leafAt(point.x * 1.02, point.y * 1.02) == -1
echo "flora ok"
