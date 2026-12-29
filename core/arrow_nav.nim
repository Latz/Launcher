## Arrow keys for freely placed items: anything with x and y. Tested in LaunchPulse/tests/tpulse.nim.

proc neighbour*[Spot](spots: seq[Spot], current, directionX, directionY: int): int =
  ## Nearest spot in an arrow direction; `current` if there is none. Distance squared by progress prefers near
  ## spots straight ahead to those far off to the side.
  result = current
  var bestCost = Inf
  for spotIndex, spot in spots:
    let (deltaX, deltaY) = (spot.x - spots[current].x, spot.y - spots[current].y)
    let progress = deltaX * directionX.float + deltaY * directionY.float
    if progress <= 1: continue                       # also skips the current spot itself
    let cost = (deltaX * deltaX + deltaY * deltaY) / progress
    if cost < bestCost: (bestCost = cost; result = spotIndex)
