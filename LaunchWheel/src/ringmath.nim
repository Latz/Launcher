## Pure ring math (no Win32), unit-tested in tests/tring.nim.
import std/math
import ../../core/spring

const WheelDelta* = 120

proc wrapHalf*(d, n: float): float =
  ## Folds d onto [-n/2, n/2).
  wrapDelta(d.float32, n.int).float

proc applyWheel*(accum, k: var int, delta, n: int): bool =
  ## Accumulates a wheel delta; returns true if k changed.
  let steps = accumulateWheel(accum, delta)
  if steps != 0:
    k = ringIndex(k, steps, n)
    result = true

proc springStep*(p, v: var float, goal, omega, dt: float) =
  ## Critically damped spring (zeta = 1), see core/spring.
  var sp = Spring1D(pos: p.float32, vel: v.float32, target: goal.float32, omega: omega.float32)
  discard stepSpring(sp, dt.float32)
  p = sp.pos.float
  v = sp.vel.float

proc focusWeight*(ds: float): float =
  if abs(ds) < 1: 0.5 * (1 + cos(PI * ds)) else: 0.0
