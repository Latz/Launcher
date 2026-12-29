import std/math, winim/lean, ribbon
import ../../core/dpi_window

proc newRibbon(appCount = 10, visibleCount = 10, waveX = 0.0, liftAmount = 25.0, waveRadius = 120.0): Ribbon =
  Ribbon(appCount: appCount, visibleCount: visibleCount, liftAmount: liftAmount, waveRadius: waveRadius, waveX: waveX, swell: 1)
proc near(a, b: float, tolerance = 1e-6): bool = abs(a - b) <= tolerance

# deformation: full lift at the cursor, symmetrical, 1/e at the radius, nothing far away
let middle = windowWidth(newRibbon()) / 2
let lifted = newRibbon(waveX = middle)
var resting = lifted
resting.swell = 0
proc liftAt(x: float): float = bandY(resting, x) - bandY(lifted, x)
doAssert near(liftAt(middle), 25) and near(liftAt(middle + 120), 25 / E) and liftAt(middle + 480) < 0.01
for distance in [10.0, 60, 200]: doAssert near(liftAt(middle - distance), liftAt(middle + distance)) and liftAt(middle + distance) < 25

# the Béziers hit the curve at their ends and stay close to it in between, in both directions
for (fromX, toX) in [(bandLeft(lifted), bandRight(lifted)), (bandRight(lifted), bandLeft(lifted))]:
  var start: CurvePoint = (fromX, bandY(lifted, fromX) + 5)
  for segment in bezierSegments(lifted, fromX, toX, 5):
    let halfway = (start.y + 3 * segment.control1.y + 3 * segment.control2.y + segment.finish.y) / 8
    doAssert near(halfway, bandY(lifted, (start.x + segment.finish.x) / 2) + 5, 0.1)
    doAssert near(segment.finish.y, bandY(lifted, segment.finish.x) + 5)
    start = segment.finish
  doAssert near(start.x, toX)

# cards: focus is largest, they never overlap and never leave the window, whatever the wave looks like
for appCount in [1, 2, 3, 10, 20]:
  for waveRadius in [40.0, 120, 400]:
    for liftAmount in [0.0, 60]:
      for focused in 0 ..< appCount:
        var ribbon = newRibbon(appCount, appCount, 0, liftAmount, waveRadius)
        ribbon.waveX = nodeX(ribbon, focused)
        let cards = calcRibbonGeometry(ribbon)
        doAssert cards.len == appCount and near(cards[focused].scale, FocusScale)
        for index, card in cards:
          doAssert card.scale >= RimScale and card.scale <= FocusScale and card.opacity == 1
          doAssert card.x - CardWidth * card.scale / 2 >= 0 and card.x + CardWidth * card.scale / 2 <= windowWidth(ribbon)
          doAssert card.y - CardHeight * card.scale / 2 - TooltipGap - TooltipHeight >= 0
          doAssert card.y + CardHeight * card.scale / 2 <= windowHeight(ribbon)
          if index > 0: doAssert card.x - cards[index - 1].x > CardWidth * (card.scale + cards[index - 1].scale) / 2
          # hit test: centre and corners of the lifted card, and the resting line the cursor came from
          doAssert nodeAtPoint(ribbon, card.x, card.y) == index
          doAssert nodeAtPoint(ribbon, card.x + CardWidth * card.scale / 2 - 0.1, card.y - CardHeight * card.scale / 2 + 0.1) == index
          doAssert nodeAtPoint(ribbon, card.x, baseline(ribbon)) == index
          doAssert nodeAtPoint(ribbon, card.x, card.y - CardHeight * card.scale / 2 - 2) == -1
doAssert not insideBand(lifted, 1, baseline(lifted)) and not insideBand(lifted, middle, 5) and nodeAtPoint(lifted, 1, 1) == -1
doAssert insideBand(lifted, bandLeft(lifted) + 5, baseline(lifted)) and nodeAtPoint(lifted, bandLeft(lifted) + 5, baseline(lifted)) == -1   # end cap

# no apps
let empty = newRibbon(0, 0)
doAssert calcRibbonGeometry(empty).len == 0 and nearestNode(empty, 50) == -1 and nodeAtPoint(empty, 50, 50) == -1

# density: as many cards as fit
doAssert fitVisibleCount(15, 10, 1920) == 10 and fitVisibleCount(4, 10, 1920) == 4 and fitVisibleCount(0, 10, 1920) == 0
doAssert fitVisibleCount(15, 10, 50) == 1
for width in [500.0, 800, 1024, 1366]:
  let visibleCount = fitVisibleCount(20, 20, width)
  doAssert windowWidth(newRibbon(20, visibleCount)) <= width and windowWidth(newRibbon(20, visibleCount + 1)) > width

# rolling: only as far as needed, never past the ends
var rolling = newRibbon(15, 10)
doAssert scrollToShow(rolling, 9) == 0 and scrollToShow(rolling, 10) == 1 and scrollToShow(rolling, 14) == 5
rolling.scroll = 5
doAssert scrollToShow(rolling, 5) == 5 and scrollToShow(rolling, 4) == 4 and scrollToShow(rolling, 0) == 0
doAssert nearestNode(rolling, -100) == 5 and nearestNode(rolling, 5000) == 14
doAssert calcRibbonGeometry(rolling).len == 10
rolling.scroll = 2.25
let between = calcRibbonGeometry(rolling)
doAssert between[0].appIndex == 2 and near(between[0].opacity, 0.5) and between[^1].appIndex == 11

# edges of the screen: the window always stays inside, in the open the resting line is exactly at the cursor
let work = RECT(left: -1920, top: 0, right: 0, bottom: 1040)
let (width, height, line) = (windowWidth(lifted).int32, windowHeight(lifted).int32, baseline(lifted).int32)
for x in [-1920'i32, -1900, -960, -1]:
  for y in [0'i32, 20, 500, 1039]:
    let position = clampRectToWork(x - width div 2, y - line, width, height, work)
    doAssert position.x >= work.left and position.x + width <= work.right and position.y >= work.top and position.y + height <= work.bottom
    if x == -960 and y == 500: doAssert position == POINT(x: x - width div 2, y: y - line)
echo "ribbon ok"
