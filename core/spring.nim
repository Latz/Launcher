## Kritisch gedämpfte Feder (zeta = 1, analytisch) und Ring-Wrap-Mathematik. Kein Win32.
import std/math

const MaxDt* = 0.05'f32

type Spring1D* = object
  pos*, vel*, target*, omega*: float32

proc wrapDelta*(delta: float32; count: int): float32 =
  ## Kürzester Weg auf einem Ring mit `count` Plätzen, Ergebnis in [-N/2, +N/2).
  let n = count.float32
  if n <= 0: return 0
  floorMod(delta + n / 2, n) - n / 2

proc stepSpring*(s: var Spring1D; dt: float32): float32 =
  ## Ein Schritt; dt wird auf MaxDt geklemmt. Liefert die neue Position.
  let dt = clamp(dt, 0'f32, MaxDt)
  let x0 = s.pos - s.target
  let c = s.vel + s.omega * x0
  let e = exp(-s.omega * dt)
  s.pos = s.target + (x0 + c * dt) * e
  s.vel = (s.vel - s.omega * c * dt) * e
  s.pos

proc isSettled*(s: Spring1D; posEps = 0.0005'f32; velEps = 0.005'f32): bool =
  abs(s.pos - s.target) < posEps and abs(s.vel) < velEps

# --- Ring-Helfer (Slot-Ring mit N Plätzen, Mausrad) ---------------------------

const WheelDelta* = 120

proc ringIndex*(k, steps, n: int): int = floorMod(k - steps, n)

proc accumulateWheel*(acc: var int; delta: int): int =
  ## Sammelt Rad-Deltas; liefert ganze Raststufen (zur 0 hin abgeschnitten), der Rest bleibt in `acc`.
  acc += delta
  result = acc div WheelDelta
  acc -= result * WheelDelta

proc stepRingSpring*(s: var Spring1D; n: int; dt: float32): bool =
  ## Feder auf einem Ring: läuft den kürzesten Weg zu `s.target` (Index), hält pos in [0, n).
  ## true, sobald angekommen (pos/vel sind dann exakt auf Ziel/0 gesetzt).
  var w = s
  w.target = s.pos + wrapDelta(s.target - s.pos, n)
  discard stepSpring(w, dt)
  s.pos = floorMod(w.pos, n.float32)
  s.vel = w.vel
  if abs(wrapDelta(s.target - s.pos, n)) < 0.0005'f32 and abs(s.vel) < 0.005'f32:
    s.pos = s.target
    s.vel = 0
    return true
