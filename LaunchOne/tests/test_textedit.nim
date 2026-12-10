import std/unittest
import ../src/textedit

proc u(s: string): seq[uint16] =
  for c in s: result.add uint16(c)

proc text(f: TextField): string =
  for c in f.s: result.add char(c)

suite "textedit":
  test "tippen, Cursor bewegen, löschen":
    var f: TextField
    f.insert(u"hallo")
    check f.text == "hallo" and f.caret == 5
    f.moveTo(0)
    f.insert(u">")
    check f.text == ">hallo" and f.caret == 1
    f.backspace()
    check f.text == "hallo" and f.caret == 0
    f.backspace()                       # am Anfang: nichts
    f.deleteFwd()
    check f.text == "allo"

  test "Markierung wird ersetzt":
    var f: TextField
    f.setText(u"abcdef")
    f.moveTo(1)
    f.moveTo(4, extend = true)
    check f.selected == u"bcd"
    f.insert(u"X")
    check f.text == "aXef" and f.caret == 2 and not f.hasSel
    f.selectAll()
    f.backspace()
    check f.text == "" and f.caret == 0

  test "maxLen":
    var k = TextField(maxLen: 1)
    k.insert(u"a")
    k.insert(u"b")                      # Tastenfeld: ersetzt
    check k.text == "b"
    var f = TextField(maxLen: 4)
    f.insert(u"abcdef")
    check f.text == "abcd"
    f.insert(u"x")
    check f.text == "abcd"
    f.setText(u"zu lang")
    check f.text == "zu l"

  test "Scrollen hält den Cursor sichtbar":
    var f: TextField
    f.keepCaretVisible(250, 200)
    check f.scroll == 50
    f.keepCaretVisible(20, 200)
    check f.scroll == 20
