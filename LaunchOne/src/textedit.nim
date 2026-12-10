## Einzeiliges Textfeld (UTF-16, wie DirectWrite es zählt) ohne Win32 → testbar.
import std/sequtils

type TextField* = object
  s*: seq[uint16]
  caret*, anchor*: int     # anchor = anderes Ende der Markierung
  maxLen*: int             # 0 = unbegrenzt
  scroll*: float32         # horizontale Verschiebung beim Zeichnen

proc selRange*(f: TextField): (int, int) = (min(f.caret, f.anchor), max(f.caret, f.anchor))
proc hasSel*(f: TextField): bool = f.caret != f.anchor

proc setText*(f: var TextField, s: seq[uint16]) =
  f.s = s
  if f.maxLen > 0 and f.s.len > f.maxLen: f.s.setLen(f.maxLen)
  f.caret = f.s.len
  f.anchor = f.caret
  f.scroll = 0

proc moveTo*(f: var TextField, pos: int, extend = false) =
  f.caret = clamp(pos, 0, f.s.len)
  if not extend: f.anchor = f.caret

proc selectAll*(f: var TextField) =
  f.anchor = 0
  f.caret = f.s.len

proc selected*(f: TextField): seq[uint16] =
  let (a, b) = f.selRange
  f.s[a ..< b]

proc deleteSel*(f: var TextField) =
  let (a, b) = f.selRange
  if a < b: f.s.delete(a ..< b)
  f.moveTo(a)

proc insert*(f: var TextField, chars: openArray[uint16]) =
  ## Ersetzt die Markierung. Bei maxLen = 1 ersetzt Tippen einfach den Inhalt (Tastenfeld).
  if f.maxLen == 1 and chars.len > 0: f.selectAll()
  f.deleteSel()
  var n = chars.len
  if f.maxLen > 0: n = min(n, f.maxLen - f.s.len)
  for i in 0 ..< n: f.s.insert(chars[i], f.caret + i)
  f.moveTo(f.caret + max(n, 0))

proc backspace*(f: var TextField) =
  if f.hasSel: f.deleteSel()
  elif f.caret > 0:
    f.s.delete(f.caret - 1)
    f.moveTo(f.caret - 1)

proc deleteFwd*(f: var TextField) =
  if f.hasSel: f.deleteSel()
  elif f.caret < f.s.len: f.s.delete(f.caret)

proc keepCaretVisible*(f: var TextField, caretX, width: float32) =
  if caretX - f.scroll > width: f.scroll = caretX - width
  if caretX - f.scroll < 0: f.scroll = caretX
