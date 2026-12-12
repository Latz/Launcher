import ../src/wheel

proc near(a, b: float, eps = 1e-9): bool = abs(a - b) < eps

# wrapN: kürzester Ring-Abstand
assert near(wrapN(0, 12), 0)
assert near(wrapN(7, 12), -5)
assert near(wrapN(-7, 12), 5)
assert near(wrapN(13.5, 12), 1.5)
assert near(wrapN(6, 12), -6)          # Rand liegt bei -n/2

# Rad-Akkumulation und Ring-Index
var acc = 0
assert wheelSteps(acc, 60) == 0 and acc == 60
assert wheelSteps(acc, 60) == 1 and acc == 0
assert wheelSteps(acc, -240) == -2 and acc == 0
assert wheelSteps(acc, -119) == 0 and acc == -119
assert ringIndex(0, 1, 12) == 11       # Rad hoch: k_target - 1, umlaufend
assert ringIndex(11, -1, 12) == 0

# Feder: konvergiert ohne Überschwingen zum Ziel und rastet ein
var p, v = 0.0
var t = 0
while not settled(p, 3.0, v) and t < 1000:
  springStep(p, v, 3.0, 20.0, 1.0 / 60)
  assert p <= 3.0 + 1e-9               # kritisch gedämpft: kein Überschwingen
  inc t
assert t < 200 and settled(p, 3.0, v)

# dt wird auf 0.05 s begrenzt
var p2, v2 = 0.0
var p3, v3 = 0.0
springStep(p2, v2, 1.0, 20.0, 5.0)
springStep(p3, v3, 1.0, 20.0, 0.05)
assert near(p2, p3) and near(v2, v3)

# Layout im Ruhezustand: Fokus-Slot voll sichtbar, mittig, am weitesten ausgelenkt
let prm = defaultParams()
let vis = visibleSlots(3.0, 12, prm)
let focus = vis[^1]                    # stärkster Fokus zuletzt
assert focus.idx == 3
assert near(focus.dy, 0) and near(focus.bulge, prm.curve) and near(focus.scale, prm.sBase + prm.dScale)
assert near(focus.alpha, 1)
for s in vis[0 ..< ^1]: assert s.bulge < focus.bulge and s.alpha < 1

# Symmetrie: Nachbarn ober-/unterhalb des Fokus sind spiegelbildlich
let (_, up) = slotView(2, 3.0, 12, prm)
let (_, dn) = slotView(4, 3.0, 12, prm)
assert near(up.dy, -dn.dy) and near(up.alpha, dn.alpha) and near(up.bulge, dn.bulge)

# Slots jenseits von K werden ausgelassen
let (farVis, _) = slotView(9, 3.0, 12, prm)   # d = -6 (halbe Ringlänge)
assert not farVis
echo "test_wheel: ok"

# Hit-Test: Fokus-Slot trifft, Leere und Slots außerhalb nicht
let yF = 300.0
assert hitTest(Anchor + prm.curve, yF, 3.0, 12, prm, yF) == 3
assert hitTest(Anchor + prm.curve + 40, yF, 3.0, 12, prm, yF) == -1     # rechts neben dem Fokus-Slot
assert hitTest(Anchor + prm.curve - 2, yF + prm.spacing, 3.0, 12, prm, yF) == 4
assert hitTest(500, 500, 3.0, 12, prm, yF) == -1
echo "test_wheel hit: ok"
