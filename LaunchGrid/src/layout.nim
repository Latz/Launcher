## Reine Geometrie (Basiswerte bei 96 DPI), ohne Win32-Abhängigkeit.
import std/unicode

const
  Cols* = 3
  Rows* = 3
  TileW* = 112
  TileH* = 104
  Gap* = 10
  Pad* = 16
  IndH* = 28   # Höhe der Seiten-Indikator-Zeile
  BotPad* = 8
  KeysQwertz* = "QWEASDYXC"
  KeysNumpad* = "789456123"

type Rect* = tuple[l, t, r, b: int]

proc sc*(v, dpi: int): int = (v * dpi + 48) div 96  # wie MulDiv(v, dpi, 96)

proc gridH(dpi: int): int = sc(Rows * TileH + (Rows - 1) * Gap, dpi)

proc winSize*(dpi: int): (int, int) =
  (2 * sc(Pad, dpi) + sc(Cols * TileW + (Cols - 1) * Gap, dpi),
   sc(Pad, dpi) + gridH(dpi) + sc(IndH, dpi) + sc(BotPad, dpi))

proc tileRect*(i, dpi: int): Rect =
  let l = sc(Pad, dpi) + (i mod Cols) * sc(TileW + Gap, dpi)
  let t = sc(Pad, dpi) + (i div Cols) * sc(TileH + Gap, dpi)
  (l, t, l + sc(TileW, dpi), t + sc(TileH, dpi))

proc hitTest*(x, y, dpi: int): int =
  ## Index der Kachel unter (x,y) oder -1 (auch in den Lücken).
  for i in 0 ..< Cols * Rows:
    let r = tileRect(i, dpi)
    if x >= r.l and x < r.r and y >= r.t and y < r.b: return i
  -1

proc ellipsize*(s: string, n = 14): string =
  let rs = s.toRunes
  if rs.len <= n: s else: $rs[0 ..< n - 1] & "…"
