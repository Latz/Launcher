## Reine Mathematik des Seiten-Rads (make.md §3) ohne Win32-Abhängigkeit – testbar.
import std/[math, algorithm]
import ../../core/spring

type
  Params* = object
    spacing*: float   ## Slot-Abstand Δy in DIPs
    curve*: float     ## Bogenwölbung B in DIPs
    half*: float      ## halber Sichtbarkeitsbereich K in Slots
    sBase*, dScale*, aMin*: float
  SlotView* = object
    idx*: int
    d*, w*: float                ## Ring-Abstand zum Fokus, Fokus-Gewicht
    dy*, bulge*: float           ## y-Versatz zur Fokuslinie, Auslenkung c_i·B zum Rand hin (immer ≥ 0)
    scale*, alpha*: float

const
  WheelDelta* = 120
  BaseRadius* = 28.0   ## r_base in DIPs
  Anchor* = 36.0       ## x_anchor: Slot-Mitte am Rand in DIPs
  LabelH* = 40.0       ## Beschriftungsleiste unter dem Rad in DIPs

proc defaultParams*(): Params =
  Params(spacing: 64, curve: 30, half: 4.5, sBase: 0.86, dScale: 0.34, aMin: 0.55)

proc wrapN*(x, n: float): float =
  ## Kürzeste Ring-Distanz in [-n/2, n/2).
  wrapDelta(x.float32, n.int).float

export spring.ringIndex

proc wheelSteps*(acc: var int, delta: int): int = accumulateWheel(acc, delta)

proc springStep*(pvis, v: var float, goal, omega, dt: float) =
  ## Kritisch gedämpfte Feder (ζ = 1), siehe core/spring.
  var sp = Spring1D(pos: pvis.float32, vel: v.float32, target: goal.float32, omega: omega.float32)
  discard stepSpring(sp, dt.float32)
  pvis = sp.pos.float
  v = sp.vel.float

proc settled*(pvis, goal, v: float): bool =
  isSettled(Spring1D(pos: pvis.float32, vel: v.float32, target: goal.float32))

proc slotView*(i: int, pvis: float, n: int, p: Params): (bool, SlotView) =
  ## (sichtbar, Ansicht) für Slot i.
  let d = wrapN(i.float - pvis, n.float)
  let ad = abs(d)
  let u = min(ad / p.half, 1.0)
  let w = if ad < 1: 0.5 * (1 + cos(PI * d)) else: 0.0
  let fade = 0.5 * (1 + cos(PI * u))
  let alpha = fade * (p.aMin + (1 - p.aMin) * w)
  let v = SlotView(idx: i, d: d, w: w, dy: d * p.spacing, bulge: p.curve * cos(u * PI / 2),
                   scale: p.sBase + p.dScale * w, alpha: alpha)
  (ad < p.half and alpha > 0.01, v)

proc visibleSlots*(pvis: float, n: int, p: Params): seq[SlotView] =
  ## Sichtbare Slots in Zeichenreihenfolge: stärkster Fokus zuletzt.
  for i in 0 ..< n:
    let (vis, s) = slotView(i, pvis, n, p)
    if vis: result.add s
  result.sort(proc(a, b: SlotView): int =
    if a.w != b.w: cmp(a.w, b.w) else: cmp(abs(b.d), abs(a.d)))

proc winWidthDip*(p: Params): float = Anchor + p.curve + BaseRadius * (p.sBase + p.dScale) + 6.0
proc winHeightDip*(p: Params): float = 2 * p.half * p.spacing + 2 * LabelH

proc hitTest*(x, y: float, pvis: float, n: int, p: Params, yFocus: float): int =
  ## Slot unter (x, y) in "Links-Geometrie" (am rechten Rand vorher spiegeln), sonst -1.
  ## Sichtbare Slots (alpha ≥ 0.15) in umgekehrter Zeichenreihenfolge: stärkster Fokus zuerst.
  let vis = visibleSlots(pvis, n, p)
  for k in countdown(vis.high, 0):
    let s = vis[k]
    if s.alpha < 0.15: continue
    let r = BaseRadius * s.scale * 1.1
    let dx = x - (Anchor + s.bulge)
    let dy = y - (yFocus + s.dy)
    if dx * dx + dy * dy <= r * r: return s.idx
  -1
