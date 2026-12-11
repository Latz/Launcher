import ringmath

# wrapHalf: shortest ring distance
doAssert wrapHalf(7.0, 8) == -1.0
doAssert wrapHalf(-7.0, 8) == 1.0
doAssert wrapHalf(4.0, 8) == -4.0        # half-open interval
doAssert wrapHalf(0.25, 8) == 0.25

# wheel accumulation: partial deltas, wrap-around, remainder kept
var acc, k = 0
doAssert not applyWheel(acc, k, 60, 8)
doAssert applyWheel(acc, k, 60, 8) and k == 7 and acc == 0
doAssert applyWheel(acc, k, -250, 8) and k == 1 and acc == -10

# spring settles without overshoot within ~0.7 s
var p = 0.0
var v = 0.0
var maxP = 0.0
for i in 0 ..< 40:
  springStep(p, v, 1.0, 20.0, 1/60)
  maxP = max(maxP, p)
doAssert abs(p - 1.0) < 0.0005 and abs(v) < 0.005
doAssert maxP <= 1.0 + 1e-9

doAssert focusWeight(0) == 1.0 and focusWeight(1) == 0.0
doAssert abs(focusWeight(0.5) - 0.5) < 1e-12
echo "ringmath ok"
