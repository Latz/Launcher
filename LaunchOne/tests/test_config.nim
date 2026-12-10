import std/unittest
import std/[os, strutils]
import ../src/[config, i18n]

suite "config":
  test "Default-Konfiguration ist gültig":
    let c = parseConfig(defaultJson())
    check c.hotMods == ModAlt
    check c.hotVk == 0x20
    check c.animation == ripple
    check c.outroMs == 180
    check c.bindings[0].key == "e"
    check c.bindings[0].color == 0x5E81AC'u32

  test "Hotkey-Parser":
    check parseHotkey("Ctrl+Shift+K") == (ModCtrl or ModShift, 0x4B'u32)
    check parseHotkey("win + f12") == (ModWin, 0x7B'u32)
    check parseHotkey("Alt+1") == (ModAlt, 0x31'u32)
    expect ValueError: discard parseHotkey("Space")
    expect ValueError: discard parseHotkey("Hyper+K")
    expect ValueError: discard parseHotkey("Alt+F25")

  test "fehlerhafte Bindings":
    expect ValueError: discard parseConfig("""{"bindings": {"ab": {"target": "x.exe"}}}""")
    expect ValueError: discard parseConfig("""{"bindings": {"a": {"label": "x"}}}""")
    expect ValueError: discard parseConfig("""{"bindings": {"a": {"target": "x", "color": "red"}}}""")
    expect ValueError: discard parseConfig("""{"bindings": {"a": {"target": "x"}, "A": {"target": "y"}}}""")
    expect ValueError: discard parseConfig("""{"animation": "fancy"}""")

  test "fehlende Felder bekommen Defaults":
    let c = parseConfig("""{"bindings": {"Ä": {"target": "C:\\Tools\\foo.exe"}}}""")
    check c.bindings[0].key == "ä"
    check c.bindings[0].label == "foo"
    check c.hotkey == "Alt+Space"

  test "lookup ohne Groß-/Kleinschreibung":
    let c = parseConfig("""{"bindings": {"t": {"target": "t"}, "1": {"target": "one"}, "?": {"target": "q"}}}""")
    check c.lookup("t", "t", false) == (0, false)
    check c.lookup("T", "t", true) == (0, true)      # Umschalt = offen lassen
    check c.lookup("!", "1", true) == (1, true)      # "!" unbelegt → Grundzeichen der Taste
    check c.lookup("x", "x", false) == (-1, false)
    check c.lookup("?", "ß", true) == (2, false)     # Umschalt wurde für "?" gebraucht

  test "lookup mit Groß-/Kleinschreibung":
    let c = parseConfig("""{"case_sensitive": true, "bindings": {"t": {"target": "a"}, "T": {"target": "b"}, "n": {"target": "c"}}}""")
    check c.lookup("T", "t", true) == (1, false)
    check c.lookup("t", "t", false) == (0, false)
    check c.lookup("N", "n", true) == (2, true)
    check c.displayKey(c.bindings[0]) == "t"

  test "withBinding ergänzt und prüft":
    let t = withBinding(defaultJson(), "x", "Tool", r"C:\Tools\tool.exe")
    let c = parseConfig(t)
    check c.bindings.len == 8
    check c.bindings[^1].key == "x"
    check c.bindings[^1].target == r"C:\Tools\tool.exe"
    check c.bindings[0].key == "e"                       # bestehende Reihenfolge bleibt
    expect ValueError: discard withBinding(defaultJson(), "E", "Doppelt", "x.exe")
    check parseConfig(withBinding("{}", "ö", "A", "a.exe")).bindings[0].key == "ö"

  test "withAnimation":
    check parseConfig(withAnimation(defaultJson(), particles)).animation == particles

  test "renderConfig schreibt alles und behält Unbekanntes":
    var c = parseConfig(defaultJson())
    c.hotkey = "Ctrl+Alt+K"
    c.animation = lissajous
    c.openAtCursor = true
    c.bindings.del(0)
    c.bindings.add Binding(key: "ä", label: "Ä-Tool", target: "a.exe", color: 0xABCDEF)
    let t = renderConfig("""{"eigenes": 42, "hotkey": "Alt+Space"}""", c)
    let r = parseConfig(t)
    check r.hotVk == 0x4B and r.animation == lissajous and r.openAtCursor
    check r.bindings[^1].key == "ä" and r.bindings[^1].color == 0xABCDEF'u32
    check r.find("e") == -1
    check "\"eigenes\": 42" in t
    check renderConfig("kaputt{", c).len > 0         # kaputte Basis → frisch schreiben

  test "renderConfig lehnt Ungültiges ab":
    var c = parseConfig(defaultJson())
    c.bindings.add Binding(key: "", label: "leer", target: "x.exe")
    expect ValueError: discard renderConfig(defaultJson(), c)
    c.bindings[^1].key = "E"                        # doppelt (ohne Groß-/Kleinschreibung)
    expect ValueError: discard renderConfig(defaultJson(), c)
    c.bindings.setLen(c.bindings.len - 1)
    c.hotkey = "K"
    expect ValueError: discard renderConfig(defaultJson(), c)

  test "parseColor":
    check parseColor("#000000") == 0
    check parseColor("#ffFFff") == 0xFFFFFF'u32
    check parseColor("  #5E81AC ") == 0x5E81AC'u32
    for bad in ["5E81AC", "#5E81A", "#5E81ACC", "#GGGGGG", ""]:
      expect ValueError: discard parseColor(bad)

  test "colorHex ist Umkehrung von parseColor":
    for c in [0'u32, 0x5E81AC, 0xFFFFFF, 0x0000FF]:
      check parseColor(colorHex(c)) == c
    check colorHex(0xAB) == "#0000AB"

  test "Hotkey-Parser: Schreibweisen und Grenzen":
    check parseHotkey("strg+alt+space") == (ModCtrl or ModAlt, 0x20'u32)
    check parseHotkey(" Control + Leertaste ") == (ModCtrl, 0x20'u32)
    check parseHotkey("Alt+F1") == (ModAlt, 0x70'u32)
    check parseHotkey("Alt+F24") == (ModAlt, 0x87'u32)
    check parseHotkey("Shift+Tab") == (ModShift, 0x09'u32)
    check parseHotkey("Win+Enter") == (ModWin, 0x0D'u32)
    check parseHotkey("Ctrl+Alt+Shift+Win+Z") == (ModCtrl or ModAlt or ModShift or ModWin, 0x5A'u32)
    for bad in ["Alt+", "Alt+F0", "Alt+ä", "Alt+Space+K", "Alt+Esc", ""]:
      expect ValueError: discard parseHotkey(bad)

  test "Ausklingdauer wird begrenzt":
    check parseConfig("""{"outro_duration_ms": 5}""").outroMs == 60
    check parseConfig("""{"outro_duration_ms": 99999}""").outroMs == 2000

  test "ungültige Strukturen":
    expect ValueError: discard parseConfig("[]")
    expect ValueError: discard parseConfig("""{"bindings": []}""")
    expect ValueError: discard parseConfig("""{"bindings": {"a": "notepad.exe"}}""")   # Wert ist kein Objekt
    expect CatchableError: discard parseConfig("{kaputt")

  test "leere Konfiguration nutzt Defaults":
    let c = parseConfig("{}")
    check c.hotkey == "Alt+Space" and c.animation == ripple and c.outroMs == 180
    check c.bindings.len == 0 and not c.caseSensitive and not c.openAtCursor

  test "Umlaute und Sonderzeichen als Tasten":
    let c = parseConfig("""{"bindings": {"Ü": {"target": "u"}, "ß": {"target": "s"}, "#": {"target": "h"}}}""")
    check c.find("ü") == 0 and c.find("Ü") == 0
    check c.find("ß") == 1
    check c.find("#") == 2
    check c.displayKey(c.bindings[0]) == "Ü"
    check c.lookup("Ü", "ü", true) == (0, true)

  test "lookup: Umschalt ohne passende Grundtaste":
    let c = parseConfig("""{"bindings": {"a": {"target": "a"}}}""")
    check c.lookup("!", "1", true) == (-1, false)
    check c.lookup("A", "", true) == (0, false)      # Grundzeichen unbekannt: Umschalt zählt nicht als "offen lassen"

  test "loadConfig legt fehlende Datei mit Defaults an":
    let dir = getTempDir() / "launchone_test_" & $getCurrentProcessId()
    let path = dir / "sub" / "config.json"
    defer: removeDir(dir)
    let c = loadConfig(path)
    check fileExists(path)
    check readFile(path) == defaultJson()
    check c.bindings.len == parseConfig(defaultJson()).bindings.len
    writeFile(path, """{"bindings": {"q": {"target": "x.exe"}}}""")
    check loadConfig(path).bindings[0].key == "q"     # vorhandene Datei bleibt unangetastet

  test "renderConfig: Rundreise erhält alles":
    let a = parseConfig(defaultJson())
    let b = parseConfig(renderConfig(defaultJson(), a))
    check b == a

  test "renderConfig: case_sensitive erlaubt t und T":
    var c = parseConfig("""{"case_sensitive": true}""")
    c.bindings.add Binding(key: "t", label: "a", target: "a.exe")
    c.bindings.add Binding(key: "T", label: "b", target: "b.exe")
    check parseConfig(renderConfig("{}", c)).bindings.len == 2

  test "withBinding: Farben reihum":
    var t = "{}"
    for k in ["a", "b", "c", "d", "e", "f", "g", "h"]:
      t = withBinding(t, k, k, k & ".exe")
    let c = parseConfig(t)
    check c.bindings[0].color == 0x5E81AC'u32
    check c.bindings[7].color == c.bindings[0].color     # nach 7 Farben wieder von vorn
    check c.bindings[1].color != c.bindings[0].color

  test "Standardbelegung in beiden Sprachen gültig und übersetzt":
    let old = lang
    defer: lang = old
    lang = en
    let e = parseConfig(defaultJson())
    lang = de
    let d = parseConfig(defaultJson())
    check e.bindings.len == d.bindings.len
    check e.bindings[e.find("1")].label == "Calculator"
    check d.bindings[d.find("1")].label == "Rechner"
    check e.bindings[e.find("c")].target == d.bindings[d.find("c")].target

  test "Fehlermeldungen folgen der Sprache":
    let old = lang
    defer: lang = old
    for l, expected in [en: "Key assigned twice", de: "Taste doppelt belegt"]:
      lang = l
      try:
        discard parseConfig("""{"bindings": {"a": {"target": "x"}, "A": {"target": "y"}}}""")
        check false
      except ValueError as e:
        check expected in e.msg
