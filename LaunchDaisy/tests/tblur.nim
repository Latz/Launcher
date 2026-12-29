import ../../core/glass

# uniform image stays uniform (and becomes opaque)
var u = newSeq[uint32](12 * 7)
for p in u.mitems: p = 0x00336699'u32
boxBlur(u, 12, 7, 2)
for p in u: doAssert p == 0xFF336699'u32

# a single white pixel spreads symmetrically and loses its peak
var d = newSeq[uint32](9 * 9)
d[4 * 9 + 4] = 0x00FFFFFF'u32
boxBlur(d, 9, 9, 1, passes = 1)
doAssert (d[4 * 9 + 4] and 0xFF) == 255 div 9
doAssert d[3 * 9 + 3] == d[5 * 9 + 5] and d[3 * 9 + 5] == d[5 * 9 + 3]
doAssert (d[0] and 0xFF) == 0
echo "blur ok"
