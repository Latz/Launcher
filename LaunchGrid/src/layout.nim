## Reine Geometrie (Basiswerte bei 96 DPI), ohne Win32-Abhängigkeit.
import std/unicode

type
  Grid* = object
    cols*, rows*, tw*, th*, gap*: int
  Rect* = tuple[l, t, r, b: int]

const
  DefaultGrid* = Grid(cols: 3, rows: 3, tw: 112, th: 104, gap: 10)
  Pad* = 16
  IndH* = 28   # Höhe der Seiten-Indikator-Zeile
  BotPad* = 8
  KeyRows = ["QWERTZ", "ASDFGH", "YXCVBN"]   # QWERTZ; je Zeile die ersten `cols` Tasten

proc sc*(v, dpi: int): int = (v * dpi + 48) div 96  # wie MulDiv(v, dpi, 96)

proc slots*(g: Grid): int = g.cols * g.rows

proc winSize*(g: Grid, dpi: int): (int, int) =
  (2 * sc(Pad, dpi) + sc(g.cols * g.tw + (g.cols - 1) * g.gap, dpi),
   sc(Pad, dpi) + sc(g.rows * g.th + (g.rows - 1) * g.gap, dpi) + sc(IndH, dpi) + sc(BotPad, dpi))

proc tileRect*(g: Grid, i, dpi: int): Rect =
  let l = sc(Pad, dpi) + (i mod g.cols) * sc(g.tw + g.gap, dpi)
  let t = sc(Pad, dpi) + (i div g.cols) * sc(g.th + g.gap, dpi)
  (l, t, l + sc(g.tw, dpi), t + sc(g.th, dpi))

proc hitTest*(g: Grid, x, y, dpi: int): int =
  ## Index der Kachel unter (x,y) oder -1 (auch in den Lücken).
  for i in 0 ..< g.slots:
    let r = g.tileRect(i, dpi)
    if x >= r.l and x < r.r and y >= r.t and y < r.b: return i
  -1

proc keyChars*(g: Grid, numpad: bool): string =
  ## Taste je Kachel (zeilenweise). Ziffernblock-Belegung gibt es nur für 3x3.
  if numpad and g.cols == 3 and g.rows == 3: return "789456123"
  for r in 0  ..< g.rows: result.add KeyRows[r][0 ..< g.cols]

proc ellipsize*(s: string, n = 14): string =
  let rs = s.toRunes
  if rs.len <= n: s else: $rs[0 ..< n - 1] & "…"
