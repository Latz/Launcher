## Pure geometry (base values at 96 DPI), no Win32 dependency.
import std/unicode

from ../../core/skin_util import elbow, mixColor, tintPixel
export elbow, mixColor, tintPixel   # the skins of the other launchers use them as well

type
  Grid* = object
    cols*, rows*, tw*, th*, gap*: int
    margin*: int   # room for the glow outside the frame (skin)
    left*, top*: int   # extra room for the side rail and header bar (skin)
  Rect* = tuple[l, t, r, b: int]

const
  DefaultGrid* = Grid(cols: 3, rows: 3, tw: 112, th: 104, gap: 10)
  Pad* = 16
  IndH* = 28   # height of the page indicator row
  BotPad* = 8
  RailLeft* = 84     # Grid.left / Grid.top for skins with a side rail
  RailTop* = 40      # also used for the console header
  RailW* = 74        # width of the rail
  HeadH* = 32        # height of the header and footer bars
  FootH* = 18
  RailGap* = 3       # gap between the segments
  RailSegY = 64      # oberstes Seiten-Segment
  RailSegH = 26
  KeyRows = ["QWERTZ", "ASDFGH", "YXCVBN"]   # QWERTZ; the first `cols` keys of each row

proc sc*(baseValue, dpi: int): int = (baseValue * dpi + 48) div 96  # wie MulDiv(baseValue, dpi, 96)

proc slots*(grid: Grid): int = grid.cols * grid.rows

proc winSize*(grid: Grid, dpi: int): (int, int) =
  (sc(grid.left, dpi) + 2 * (sc(grid.margin, dpi) + sc(Pad, dpi)) + sc(grid.cols * grid.tw + (grid.cols - 1) * grid.gap, dpi),
   sc(grid.top, dpi) + 2 * sc(grid.margin, dpi) + sc(Pad, dpi) + sc(grid.rows * grid.th + (grid.rows - 1) * grid.gap, dpi) + sc(IndH, dpi) + sc(BotPad, dpi))

proc tileRect*(grid: Grid, tileIndex, dpi: int): Rect =
  let tileLeft = sc(grid.left, dpi) + sc(grid.margin, dpi) + sc(Pad, dpi) + (tileIndex mod grid.cols) * sc(grid.tw + grid.gap, dpi)
  let tileTop = sc(grid.top, dpi) + sc(grid.margin, dpi) + sc(Pad, dpi) + (tileIndex div grid.cols) * sc(grid.th + grid.gap, dpi)
  (tileLeft, tileTop, tileLeft + sc(grid.tw, dpi), tileTop + sc(grid.th, dpi))

proc dotsY*(grid: Grid, dpi: int): int =
  ## Centre of the row with the page name and page dots.
  grid.winSize(dpi)[1] - sc(grid.margin, dpi) - sc(BotPad, dpi) - sc(IndH, dpi) div 2

proc railSeg*(grid: Grid, pageIndex, dpi: int): Rect =
  ## Segment of the pageIndex-th page in the side rail.
  let segmentLeft = sc(grid.margin + BotPad, dpi)
  let segmentTop = sc(grid.margin + RailSegY + pageIndex * (RailSegH + RailGap), dpi)
  (segmentLeft, segmentTop, segmentLeft + sc(RailW, dpi), segmentTop + sc(RailSegH, dpi))

proc cutOutline*(left, top, right, bottom, corner, notch: float32): seq[(float32, float32)] =
  ## Outline with cut corners; the middle of each side is indented by `notch`. Clockwise from the top left.
  let (width, height) = (right - left, bottom - top)
  let cornerSize = min(corner, min(width, height) / 3)
  let (innerLeftX, innerRightX, innerTopY, innerBottomY) = (left + width * 0.34, right - width * 0.34, top + height * 0.34, bottom - height * 0.34)
  let notchSize = notch
  @[(left + cornerSize, top), (innerLeftX, top), (innerLeftX + notchSize, top + notchSize), (innerRightX - notchSize, top + notchSize), (innerRightX, top), (right - cornerSize, top),
    (right, top + cornerSize), (right, innerTopY), (right - notchSize, innerTopY + notchSize), (right - notchSize, innerBottomY - notchSize), (right, innerBottomY), (right, bottom - cornerSize),
    (right - cornerSize, bottom), (innerRightX, bottom), (innerRightX - notchSize, bottom - notchSize), (innerLeftX + notchSize, bottom - notchSize), (innerLeftX, bottom), (left + cornerSize, bottom),
    (left, bottom - cornerSize), (left, innerBottomY), (left + notchSize, innerBottomY - notchSize), (left + notchSize, innerTopY + notchSize), (left, innerTopY), (left, top + cornerSize)]

proc hitTest*(grid: Grid, x, y, dpi: int): int =
  ## Index of the tile under (x,y) or -1 (also in the gaps).
  for tileIndex in 0 ..< grid.slots:
    let tileBounds = grid.tileRect(tileIndex, dpi)
    if x >= tileBounds.l and x < tileBounds.r and y >= tileBounds.t and y < tileBounds.b: return tileIndex
  -1

proc keyChars*(grid: Grid, numpad: bool): string =
  ## Key per tile (row by row). The numpad layout only exists for 3x3.
  if numpad and grid.cols == 3 and grid.rows == 3: return "789456123"
  for rowIndex in 0  ..< grid.rows: result.add KeyRows[rowIndex][0 ..< grid.cols]

proc ellipsize*(text: string, maxLength = 14): string =
  let runes = text.toRunes
  if runes.len <= maxLength: text else: $runes[0 ..< maxLength - 1] & "…"

proc approach*(current, target: float32): float32 =
  ## One animation step (~15 ms): eases in (~120 ms), a little slower out (~250 ms); snaps to the target.
  let stepFactor = if target > current: 0.3'f32 else: 0.16'f32
  result = current + (target - current) * stepFactor
  if abs(target - result) < 0.02: result = target

proc fadeCurve*(progress: float32, showing: bool): float32 =
  ## Opacity while fading in/out, progress = 0..1: ease-out when showing, ease-in when hiding.
  let clampedProgress = clamp(progress, 0, 1)
  if showing: 1 - (1 - clampedProgress) * (1 - clampedProgress) * (1 - clampedProgress) else: 1 - clampedProgress * clampedProgress
