## Bisektions-Logik: aktiver Bereich [lo, hi), History-Stack, Filter. Kein Win32.
import std/strutils

type
  Side* = enum sLeft, sRight
  Bisect* = object
    count*, lo*, hi*: int
    stack: seq[(int, int)]

proc initBisect*(count: int): Bisect = Bisect(count: count, hi: count)

proc splitMid*(lo, hi: int): int =
  ## First index of the right half. With 3 entries the first one stands alone on the left.
  let entryCount = hi - lo
  if entryCount == 3: lo + 1 else: lo + (entryCount + 1) div 2

proc leftRange*(bisect: Bisect): (int, int) = (bisect.lo, splitMid(bisect.lo, bisect.hi))
proc rightRange*(bisect: Bisect): (int, int) = (splitMid(bisect.lo, bisect.hi), bisect.hi)
proc depth*(bisect: Bisect): int = bisect.stack.len

proc choose*(bisect: var Bisect, side: Side): int =
  ## Auto-launch: index of the only entry of the chosen side, otherwise -1 (range narrowed, the old one on the stack).
  if bisect.hi - bisect.lo < 2: return -1
  let (rangeStart, rangeEnd) = if side == sLeft: bisect.leftRange else: bisect.rightRange
  if rangeEnd - rangeStart == 1: return rangeStart
  bisect.stack.add (bisect.lo, bisect.hi)
  (bisect.lo, bisect.hi) = (rangeStart, rangeEnd)
  -1

proc back*(bisect: var Bisect): bool =
  if bisect.stack.len == 0: return false
  (bisect.lo, bisect.hi) = bisect.stack.pop
  true

proc reset*(bisect: var Bisect) =
  bisect.stack.setLen 0
  (bisect.lo, bisect.hi) = (0, bisect.count)

proc filterItems*(labels: openArray[string], query: string): seq[int] =
  let lowerQuery = query.toLowerAscii
  for labelIndex, label in labels:
    if lowerQuery in label.toLowerAscii: result.add labelIndex
