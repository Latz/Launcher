## Reine Geometrie (Basiswerte bei 96 DPI), ohne Win32-Abhängigkeit.
import std/unicode

type
  Grid* = object
    cols*, rows*, tw*, th*, gap*: int
    margin*: int   # Platz für das Leuchten außerhalb des Rahmens (Skin)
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
  (2 * (sc(g.margin, dpi) + sc(Pad, dpi)) + sc(g.cols * g.tw + (g.cols - 1) * g.gap, dpi),
   2 * sc(g.margin, dpi) + sc(Pad, dpi) + sc(g.rows * g.th + (g.rows - 1) * g.gap, dpi) + sc(IndH, dpi) + sc(BotPad, dpi))

proc tileRect*(g: Grid, i, dpi: int): Rect =
  let l = sc(g.margin, dpi) + sc(Pad, dpi) + (i mod g.cols) * sc(g.tw + g.gap, dpi)
  let t = sc(g.margin, dpi) + sc(Pad, dpi) + (i div g.cols) * sc(g.th + g.gap, dpi)
  (l, t, l + sc(g.tw, dpi), t + sc(g.th, dpi))

proc dotsY*(g: Grid, dpi: int): int =
  ## Mitte der Zeile mit Seitenname und Seitenpunkten.
  g.winSize(dpi)[1] - sc(g.margin, dpi) - sc(BotPad, dpi) - sc(IndH, dpi) div 2

proc cutOutline*(l, t, r, b, corner, notch: float32): seq[(float32, float32)] =
  ## Umriss mit abgeschrägten Ecken; die Mitte jeder Seite ist um `notch` eingerückt. Im Uhrzeigersinn ab oben links.
  let (w, h) = (r - l, b - t)
  let c = min(corner, min(w, h) / 3)
  let (x1, x2, y1, y2) = (l + w * 0.34, r - w * 0.34, t + h * 0.34, b - h * 0.34)
  let n = notch
  @[(l + c, t), (x1, t), (x1 + n, t + n), (x2 - n, t + n), (x2, t), (r - c, t),
    (r, t + c), (r, y1), (r - n, y1 + n), (r - n, y2 - n), (r, y2), (r, b - c),
    (r - c, b), (x2, b), (x2 - n, b - n), (x1 + n, b - n), (x1, b), (l + c, b),
    (l, b - c), (l, y2), (l + n, y2 - n), (l + n, y1 + n), (l, y1), (l, t + c)]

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

proc mixColor*(a, b: int, t: float32): int =
  ## Lineare Mischung zweier 0xRRGGBB-Farben (t = 0 -> a, 1 -> b).
  for sh in [16, 8, 0]:
    let (x, y) = ((a shr sh) and 255, (b shr sh) and 255)
    result = result or (int(float32(x) + float32(y - x) * t + 0.5) shl sh)

proc approach*(v, target: float32): float32 =
  ## Ein Animationsschritt (~15 ms): weich ein (~120 ms), etwas langsamer aus (~250 ms); rastet am Ziel ein.
  let k = if target > v: 0.3'f32 else: 0.16'f32
  result = v + (target - v) * k
  if abs(target - result) < 0.02: result = target

proc fadeCurve*(t: float32, showing: bool): float32 =
  ## Deckkraft beim Ein-/Ausblenden, t = Fortschritt 0..1: ein ease-out, aus ease-in.
  let p = clamp(t, 0, 1)
  if showing: 1 - (1 - p) * (1 - p) * (1 - p) else: 1 - p * p
