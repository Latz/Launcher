import ../src/layout

let defaultGrid = DefaultGrid
doAssert sc(112, 96) == 112 and sc(112, 144) == 168 and sc(10, 120) == 13
doAssert winSize(defaultGrid, 96) == (388, 384)
doAssert tileRect(defaultGrid, 0, 96) == (16, 16, 128, 120)
doAssert tileRect(defaultGrid, 4, 96) == (138, 130, 250, 234)
doAssert hitTest(defaultGrid, 20, 20, 96) == 0
doAssert hitTest(defaultGrid, 250, 234, 96) == -1   # exklusive Kante
doAssert hitTest(defaultGrid, 132, 20, 96) == -1    # gap
doAssert hitTest(defaultGrid, 240, 230, 96) == 4
doAssert hitTest(defaultGrid, 370, 370, 96) == -1
doAssert hitTest(defaultGrid, 140, 300, 96) == 7
# 4x3 as in the mockup: wider, same height; 6x2: lower
let grid4x3 = Grid(cols: 4, rows: 3, tw: 112, th: 104, gap: 10)
doAssert winSize(grid4x3, 96) == (510, 384) and grid4x3.slots == 12
doAssert tileRect(grid4x3, 11, 96) == (16 + 3 * 122, 16 + 2 * 114, 16 + 3 * 122 + 112, 16 + 2 * 114 + 104)
doAssert hitTest(grid4x3, 16 + 3 * 122 + 5, 16 + 2 * 114 + 5, 96) == 11
let grid6x2 = Grid(cols: 6, rows: 2, tw: 88, th: 88, gap: 12)
doAssert winSize(grid6x2, 96) == (2 * 16 + 6 * 88 + 5 * 12, 16 + 2 * 88 + 12 + 28 + 8)
doAssert hitTest(grid6x2, 16 + 5 * 100 + 1, 16 + 100 + 1, 96) == 11
# margin (skin): the window grows all around, tiles and hit test move along
var gridWithMargin = defaultGrid; gridWithMargin.margin = 12
doAssert winSize(gridWithMargin, 96) == (388 + 24, 384 + 24)
doAssert tileRect(gridWithMargin, 0, 96) == (28, 28, 140, 132) and hitTest(gridWithMargin, 20, 20, 96) == -1 and hitTest(gridWithMargin, 30, 30, 96) == 0
doAssert dotsY(defaultGrid, 96) == 384 - 8 - 14 and dotsY(gridWithMargin, 96) == dotsY(defaultGrid, 96) + 12
# side rail (skin): tiles shift to the bottom right, all 4 page segments also fit into the smallest grid
var gridWithRail = Grid(cols: 6, rows: 2, tw: 80, th: 80, gap: 0, left: RailLeft, top: RailTop)
doAssert winSize(gridWithRail, 96) == (RailLeft + 32 + 480, RailTop + 16 + 160 + 36)
doAssert tileRect(gridWithRail, 0, 96) == (100, 56, 180, 136) and hitTest(gridWithRail, 20, 70, 96) == -1 and hitTest(gridWithRail, 101, 57, 96) == 0
doAssert railSeg(gridWithRail, 0, 96).r < tileRect(gridWithRail, 0, 96).l and railSeg(gridWithRail, 1, 96).t > railSeg(gridWithRail, 0, 96).b
doAssert railSeg(gridWithRail, 4, 96).b < winSize(gridWithRail, 96)[1] - BotPad - FootH
for (elbowTop, elbowBottom) in [(8'f32, 60'f32), (200'f32, 150'f32)]:   # top left and mirrored bottom left
  for (x, y) in elbow(8, elbowTop, 94, elbowBottom, 74, 32, 22, 12): doAssert x in 8'f32 .. 94.01'f32 and y in min(elbowTop, elbowBottom) .. max(elbowTop, elbowBottom)
# outline: closed within the rectangle, tiles keep clear of corners and indentation
let outline = cutOutline(12, 12, 400, 396, 22, 6)
doAssert outline.len == 24
for (x, y) in outline: doAssert x >= 12 and x <= 400 and y >= 12 and y <= 396
doAssert outline[0] == (34'f32, 12'f32) and outline[2][1] == 18'f32
for (x, y) in cutOutline(0, 0, 30, 30, 40, 0): doAssert x in 0'f32 .. 30'f32 and y in 0'f32 .. 30'f32   # corner larger than the area
# Tasten
doAssert keyChars(defaultGrid, false) == "QWEASDYXC" and keyChars(defaultGrid, true) == "789456123"
doAssert keyChars(grid4x3, false) == "QWERASDFYXCV"
doAssert keyChars(grid4x3, true) == "QWERASDFYXCV"     # numpad only for 3x3
doAssert keyChars(grid6x2, false) == "QWERTZASDFGH"
doAssert ellipsize("Explorer") == "Explorer"
doAssert ellipsize("Windows-Terminal-X") == "Windows-Termi…"
doAssert ellipsize("Ärzteverzeichnis!!") == "Ärzteverzeich…"

# colour mixing and animation step (tile highlight)
doAssert mixColor(0x000000, 0xFFFFFF, 0) == 0x000000 and mixColor(0x000000, 0xFFFFFF, 1) == 0xFFFFFF
doAssert mixColor(0x102030, 0x304050, 0.5) == 0x203040
# monochrome icons: alpha stays, bright = tint, black stays visible; inverse flips that
doAssert tintPixel(0x80FFFFFF'u32, 0xFF9E3D, 0x2A1204, false) == 0x80FF9E3D'u32
doAssert tintPixel(0xFFFFFFFF'u32, 0xFF9E3D, 0x2A1204, true) == 0xFF2A1204'u32
doAssert ((tintPixel(0xFF000000'u32, 0xFF9E3D, 0x2A1204, false) shr 16) and 255) > 0x50
doAssert tintPixel(0xFF000000'u32, 0xFF9E3D, 0x2A1204, true) != 0xFF2A1204'u32
var animatedValue = 0'f32
for _ in 0 ..< 30: animatedValue = approach(animatedValue, 1)
doAssert animatedValue == 1                         # snaps into place, the timer may stop
doAssert 1 - approach(1, 0) < approach(0, 1)   # out is slower than in

# Ein-/Ausblendkurve
doAssert fadeCurve(0, true) == 0 and fadeCurve(1, true) == 1
doAssert fadeCurve(0, false) == 1 and fadeCurve(1, false) == 0
doAssert fadeCurve(0.5, true) > 0.5      # in: quickly visible
doAssert fadeCurve(2, true) == 1         # clamped beyond the end
