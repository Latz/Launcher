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

  test "moveTo begrenzt und erweitert die Markierung rückwärts":
    var f: TextField
    f.setText(u"abc")
    f.moveTo(99)
    check f.caret == 3
    f.moveTo(-5, extend = true)
    check f.caret == 0 and f.anchor == 3 and f.selected == u"abc"

  test "deleteFwd und backspace mit Markierung":
    var f: TextField
    f.setText(u"abcdef")
    f.moveTo(2)
    f.moveTo(4, extend = true)
    f.deleteFwd()
    check f.text == "abef" and f.caret == 2
    f.moveTo(4)
    f.moveTo(3, extend = true)
    f.backspace()
    check f.text == "abe" and f.caret == 3
    f.moveTo(3)
    f.deleteFwd()                       # am Ende: nichts
    check f.text == "abe"

  test "insert mit maxLen ersetzt Markierung innerhalb der Grenze":
    var f = TextField(maxLen: 5)
    f.setText(u"abcde")
    f.moveTo(1)
    f.moveTo(3, extend = true)
    f.insert(u"XYZ")                    # 2 markiert → Platz für 2
    check f.text == "aXYde" and f.caret == 3

  test "leeres insert und setText":
    var f = TextField(maxLen: 1)
    f.insert(u"")
    check f.text == "" and f.caret == 0
    f.scroll = 30
    f.setText(u"q")
    check f.scroll == 0 and f.caret == 1 and not f.hasSel
