## Reine Animations- und Layout-Mathematik ohne Win32-Abhängigkeit (testbar).
import std/math

proc scale*(v, dpi: int): int =
  ## Wie MulDiv(v, dpi, 96) für positive Werte.
  (v * dpi + 48) div 96

proc centerIn*(w, h: int, l, t, r, b: int): (int, int) =
  (l + (r - l - w) div 2, t + (b - t - h) div 2)

proc easeOutCubic*(x: float): float =
  let x = clamp(x, 0.0, 1.0)
  1 - (1 - x) ^ 3

proc breath*(t, period: float): float =
  ## Weicher Puls 0..1..0 mit Periode `period` Sekunden.
  0.5 - 0.5 * cos(2 * PI * t / period)

proc fadeIn*(t, dur, start: float): float =
  ## Deckkraft start..1 über `dur` Sekunden.
  start + (1 - start) * easeOutCubic(t / dur)

proc easeInQuad*(x: float): float =
  let x = clamp(x, 0.0, 1.0)
  x * x

proc clampInto*(x, y, w, h: int, l, t, r, b: int): (int, int) =
  ## Rechteck (x, y, w, h) vollständig in den Arbeitsbereich schieben.
  (clamp(x, l, max(l, r - w)), clamp(y, t, max(t, b - h)))

proc shake*(t, dur, amp: float): float =
  ## Gedämpfte horizontale Schwingung, 3 Perioden über `dur`; 0 außerhalb.
  if t <= 0 or t >= dur: return 0
  amp * sin(2 * PI * 3 * t / dur) * (1 - t / dur)

type Particle* = object
  x*, y*, vx*, vy*: float
  life*, maxLife*: float   # maxLife <= 0: dauerhafter Schwebepunkt (Idle)
  size*: float

proc step*(p: var Particle, dt, drag, lo, hi: float) =
  ## Bewegung mit Luftwiderstand; dauerhafte Punkte prallen an [lo, hi] ab.
  p.x += p.vx * dt
  p.y += p.vy * dt
  let k = exp(-drag * dt)
  p.vx *= k
  p.vy *= k
  if p.maxLife > 0:
    p.life += dt
  else:
    if p.x < lo or p.x > hi: p.vx = -p.vx
    if p.y < lo or p.y > hi: p.vy = -p.vy
    p.x = clamp(p.x, lo, hi)
    p.y = clamp(p.y, lo, hi)

proc alive*(p: Particle): bool = p.maxLife <= 0 or p.life < p.maxLife
