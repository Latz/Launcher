import ../src/layout

let g = DefaultGrid
doAssert sc(112, 96) == 112 and sc(112, 144) == 168 and sc(10, 120) == 13
doAssert winSize(g, 96) == (388, 384)
doAssert tileRect(g, 0, 96) == (16, 16, 128, 120)
doAssert tileRect(g, 4, 96) == (138, 130, 250, 234)
doAssert hitTest(g, 20, 20, 96) == 0
doAssert hitTest(g, 250, 234, 96) == -1   # exklusive Kante
doAssert hitTest(g, 132, 20, 96) == -1    # Lücke
doAssert hitTest(g, 240, 230, 96) == 4
doAssert hitTest(g, 370, 370, 96) == -1
doAssert hitTest(g, 140, 300, 96) == 7
# 4x3 wie im Mockup: breiter, gleiche Höhe; 6x2: niedriger
let g43 = Grid(cols: 4, rows: 3, tw: 112, th: 104, gap: 10)
doAssert winSize(g43, 96) == (510, 384) and g43.slots == 12
doAssert tileRect(g43, 11, 96) == (16 + 3 * 122, 16 + 2 * 114, 16 + 3 * 122 + 112, 16 + 2 * 114 + 104)
doAssert hitTest(g43, 16 + 3 * 122 + 5, 16 + 2 * 114 + 5, 96) == 11
let g62 = Grid(cols: 6, rows: 2, tw: 88, th: 88, gap: 12)
doAssert winSize(g62, 96) == (2 * 16 + 6 * 88 + 5 * 12, 16 + 2 * 88 + 12 + 28 + 8)
doAssert hitTest(g62, 16 + 5 * 100 + 1, 16 + 100 + 1, 96) == 11
# Rand (Skin): Fenster wächst ringsum, Kacheln und Treffertest wandern mit
var gm = g; gm.margin = 12
doAssert winSize(gm, 96) == (388 + 24, 384 + 24)
doAssert tileRect(gm, 0, 96) == (28, 28, 140, 132) and hitTest(gm, 20, 20, 96) == -1 and hitTest(gm, 30, 30, 96) == 0
doAssert dotsY(g, 96) == 384 - 8 - 14 and dotsY(gm, 96) == dotsY(g, 96) + 12
# Umriss: geschlossen im Rechteck, Kacheln liegen frei von Ecken und Einrückung
let o = cutOutline(12, 12, 400, 396, 22, 6)
doAssert o.len == 24
for (x, y) in o: doAssert x >= 12 and x <= 400 and y >= 12 and y <= 396
doAssert o[0] == (34'f32, 12'f32) and o[2][1] == 18'f32
for (x, y) in cutOutline(0, 0, 30, 30, 40, 0): doAssert x in 0'f32 .. 30'f32 and y in 0'f32 .. 30'f32   # Ecke größer als die Fläche
# Tasten
doAssert keyChars(g, false) == "QWEASDYXC" and keyChars(g, true) == "789456123"
doAssert keyChars(g43, false) == "QWERASDFYXCV"
doAssert keyChars(g43, true) == "QWERASDFYXCV"     # Numpad nur bei 3x3
doAssert keyChars(g62, false) == "QWERTZASDFGH"
doAssert ellipsize("Explorer") == "Explorer"
doAssert ellipsize("Windows-Terminal-X") == "Windows-Termi…"
doAssert ellipsize("Ärzteverzeichnis!!") == "Ärzteverzeich…"

# Farbmischung und Animationsschritt (Kachel-Hervorhebung)
doAssert mixColor(0x000000, 0xFFFFFF, 0) == 0x000000 and mixColor(0x000000, 0xFFFFFF, 1) == 0xFFFFFF
doAssert mixColor(0x102030, 0x304050, 0.5) == 0x203040
var v = 0'f32
for _ in 0 ..< 30: v = approach(v, 1)
doAssert v == 1                         # rastet ein, Timer kann stoppen
doAssert 1 - approach(1, 0) < approach(0, 1)   # aus langsamer als ein

# Ein-/Ausblendkurve
doAssert fadeCurve(0, true) == 0 and fadeCurve(1, true) == 1
doAssert fadeCurve(0, false) == 1 and fadeCurve(1, false) == 0
doAssert fadeCurve(0.5, true) > 0.5      # ein: schnell sichtbar
doAssert fadeCurve(2, true) == 1         # über das Ende hinaus begrenzt
