## The ribbon: a shallow sine wave that swells below the cursor, the cards on it, and which card is under a point.
## Pure Nim (no Win32), all lengths in DIPs relative to the window. Tested in tests/tribbon.nim.
import std/math

type
  CurvePoint* = tuple[x, y: float]
  Bezier* = tuple[control1, control2, finish: CurvePoint]   ## cubic segment; starts where the previous one ends
  Ribbon* = object
    appCount*, visibleCount*: int
    liftAmount*, waveRadius*: float
    waveX*: float                    ## where the curve swells
    scroll*: float                   ## index of the leftmost visible card; fractional while rolling
    swell*: float                    ## 0 = resting wave, 1 = fully lifted
  Card* = object
    appIndex*: int
    x*, y*: float                    ## centre
    scale*, opacity*: float

const
  NodeSpacing* = 96.0
  CardWidth* = 74.0                  # times FocusScale still below NodeSpacing: cards never overlap
  CardHeight* = 84.0
  FocusScale* = 1.25
  RimScale* = 0.85
  BandHalfHeight* = 32.0
  TooltipHeight* = 30.0
  TooltipGap* = 10.0
  WaveAmplitude = 8.0
  Margin = 12.0                      # transparent rim, room for the soft shadow
  EndPadding = 30.0                  # band beyond the outermost cards
  MinWindowWidth = 400.0             # room for the tooltip when there are only a few cards

# --- Size --------------------------------------------------------------------------

proc fitVisibleCount*(appCount, maxVisibleItems: int, availableWidth: float): int =
  ## As many cards as wanted, but no more than fit on the monitor.
  let fitting = int((availableWidth - 2 * (Margin + EndPadding)) / NodeSpacing)
  min(appCount, clamp(fitting, 1, maxVisibleItems))

proc bandWidth(ribbon: Ribbon): float = ribbon.visibleCount.float * NodeSpacing + 2 * EndPadding
proc windowWidth*(ribbon: Ribbon): float = max(MinWindowWidth, bandWidth(ribbon) + 2 * Margin)
proc bandLeft*(ribbon: Ribbon): float = (windowWidth(ribbon) - bandWidth(ribbon)) / 2
proc bandRight*(ribbon: Ribbon): float = bandLeft(ribbon) + bandWidth(ribbon)

proc baseline*(ribbon: Ribbon): float =
  ## Below the highest possible card and its tooltip.
  Margin + TooltipHeight + TooltipGap + CardHeight * FocusScale / 2 + ribbon.liftAmount + WaveAmplitude

proc windowHeight*(ribbon: Ribbon): float =
  baseline(ribbon) + WaveAmplitude + CardHeight * FocusScale / 2 + Margin

# --- Curve ---------------------------------------------------------------------------

proc swellAt(ribbon: Ribbon, x: float): float =
  ## Bell curve: 1 at the cursor, falling to 0 on both sides.
  ribbon.swell * exp(-(((x - ribbon.waveX) / ribbon.waveRadius) ^ 2))   # outer brackets: unary minus binds tighter than ^

proc phaseAt(ribbon: Ribbon, x: float): float = 2 * PI * (x - bandLeft(ribbon)) / bandWidth(ribbon)
proc restingY(ribbon: Ribbon, x: float): float = baseline(ribbon) + WaveAmplitude * sin(phaseAt(ribbon, x))
proc bandY*(ribbon: Ribbon, x: float): float = restingY(ribbon, x) - ribbon.liftAmount * swellAt(ribbon, x)

proc bandSlope(ribbon: Ribbon, x: float): float =
  ## Derivative of bandY.
  WaveAmplitude * cos(phaseAt(ribbon, x)) * 2 * PI / bandWidth(ribbon) +
    ribbon.liftAmount * swellAt(ribbon, x) * 2 * (x - ribbon.waveX) / ribbon.waveRadius ^ 2

proc bezierSegments*(ribbon: Ribbon, fromX, toX: float, offsetY = 0.0): seq[Bezier] =
  ## The curve shifted by `offsetY`, running from `fromX` to `toX` (also right to left).
  let segmentCount = max(1, int(ceil(abs(toX - fromX) / 32)))
  let step = (toX - fromX) / segmentCount.float
  for segment in 0 ..< segmentCount:
    let startX = fromX + segment.float * step
    let endX = startX + step
    result.add (control1: (startX + step / 3, bandY(ribbon, startX) + offsetY + bandSlope(ribbon, startX) * step / 3),
                control2: (endX - step / 3, bandY(ribbon, endX) + offsetY - bandSlope(ribbon, endX) * step / 3),
                finish: (endX, bandY(ribbon, endX) + offsetY))

# --- Cards -----------------------------------------------------------------------------

proc nodeX*(ribbon: Ribbon, appIndex: int): float =
  bandLeft(ribbon) + EndPadding + (appIndex.float - ribbon.scroll + 0.5) * NodeSpacing

proc cardAt*(ribbon: Ribbon, appIndex: int): Card =
  let x = nodeX(ribbon, appIndex)
  let slot = appIndex.float - ribbon.scroll
  let beyondEdge = max(-slot, slot - float(ribbon.visibleCount - 1))    # cards rolling out fade within half a slot
  Card(appIndex: appIndex, x: x, y: bandY(ribbon, x), scale: RimScale + (FocusScale - RimScale) * swellAt(ribbon, x),
       opacity: clamp(1 - 2 * beyondEdge, 0.0, 1.0))

proc calcRibbonGeometry*(ribbon: Ribbon): seq[Card] =
  ## All cards that can be seen, from left to right.
  for appIndex in 0 ..< ribbon.appCount:
    let card = cardAt(ribbon, appIndex)
    if card.opacity > 0: result.add card

proc maxScroll(ribbon: Ribbon): int = max(0, ribbon.appCount - ribbon.visibleCount)

proc scrollToShow*(ribbon: Ribbon, appIndex: int): float =
  ## Smallest roll that makes the card visible.
  clamp(ribbon.scroll, float(appIndex - ribbon.visibleCount + 1), appIndex.float).clamp(0.0, maxScroll(ribbon).float)

# --- Hit test --------------------------------------------------------------------------

proc nearestNode*(ribbon: Ribbon, x: float): int =
  ## Visible card closest to `x`; -1 without apps.
  if ribbon.appCount == 0: return -1
  let firstVisible = int(round(ribbon.scroll))
  let slot = floor((x - bandLeft(ribbon) - EndPadding) / NodeSpacing + ribbon.scroll)
  int(clamp(slot, firstVisible.float, float(firstVisible + ribbon.visibleCount - 1)))

proc insideBand*(ribbon: Ribbon, x, y: float): bool =
  ## Reaches from the lifted curve down to the resting one: the band must not flee from a cursor that lifts it.
  x >= bandLeft(ribbon) and x <= bandRight(ribbon) and
    y >= bandY(ribbon, x) - BandHalfHeight and y <= restingY(ribbon, x) + BandHalfHeight

proc nodeAtPoint*(ribbon: Ribbon, x, y: float): int =
  ## Card at this point: on the card itself or on the piece of band that belongs to it. -1 = none.
  let appIndex = nearestNode(ribbon, x)
  if appIndex < 0: return -1
  let card = cardAt(ribbon, appIndex)
  let onCard = abs(x - card.x) <= CardWidth * card.scale / 2 and abs(y - card.y) <= CardHeight * card.scale / 2
  if onCard or (abs(x - card.x) <= NodeSpacing / 2 and insideBand(ribbon, x, y)): appIndex else: -1
