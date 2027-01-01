import std/unittest
import std/[os, strutils]
import gettext_i18n
import ../src/[config, language]

suite "config":
  test "Default-Konfiguration ist gültig":
    let c = parseConfig(defaultJson())
    check c.hotMods == ModAlt
    check c.hotVk == 0x20
    check c.outroMs == 180
    check c.bindings[0].key == "e"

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
    check parseConfig("""{"bindings": {"a": {"target": "x", "color": "red"}}}""").bindings.len == 1   # alte Farbe: ignoriert
    expect ValueError: discard parseConfig("""{"bindings": {"a": {"target": "x"}, "A": {"target": "y"}}}""")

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

  test "renderConfig schreibt alles und behält Unbekanntes":
    var c = parseConfig(defaultJson())
    c.hotkey = "Ctrl+Alt+K"
    c.openAtCursor = true
    c.bindings.del(0)
    c.bindings.add Binding(key: "ä", label: "Ä-Tool", target: "a.exe")
    let t = renderConfig("""{"eigenes": 42, "hotkey": "Alt+Space"}""", c)
    let r = parseConfig(t)
    check r.hotVk == 0x4B and r.openAtCursor
    check r.bindings[^1].key == "ä"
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
    check c.hotkey == "Alt+Space" and c.outroMs == 180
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
    saveText(path, "neu")
    check readFile(path) == "neu"
    check not fileExists(path & ".tmp")              # Zwischendatei ist ersetzt, nicht liegen geblieben

  test "renderConfig: Rundreise erhält alles":
    let a = parseConfig(defaultJson())
    let b = parseConfig(renderConfig(defaultJson(), a))
    proc plain(c: Config): Config =      # raw ist ein JSON-Verweis: nur der Inhalt zählt
      result = c
      for x in result.bindings.mitems: x.raw = nil
    check plain(b) == plain(a)

  test "renderConfig: case_sensitive erlaubt t und T":
    var c = parseConfig("""{"case_sensitive": true}""")
    c.bindings.add Binding(key: "t", label: "a", target: "a.exe")
    c.bindings.add Binding(key: "T", label: "b", target: "b.exe")
    check parseConfig(renderConfig("{}", c)).bindings.len == 2

  test "Standardbelegung in beiden Sprachen gültig und übersetzt":
    let old = getLocale()
    defer: applyLanguage(old)
    applyLanguage("en")
    let e = parseConfig(defaultJson())
    applyLanguage("de")
    let d = parseConfig(defaultJson())
    check e.bindings.len == d.bindings.len
    check e.bindings[e.find("1")].label == "Calculator"
    check d.bindings[d.find("1")].label == "Rechner"
    check e.bindings[e.find("c")].target == d.bindings[d.find("c")].target

  test "Fehlermeldungen folgen der Sprache":
    let old = getLocale()
    defer: applyLanguage(old)
    for (l, expected) in {"en": "Key assigned twice", "de": "Taste doppelt belegt"}:
      applyLanguage(l)
      try:
        discard parseConfig("""{"bindings": {"a": {"target": "x"}, "A": {"target": "y"}}}""")
        check false
      except ValueError as e:
        check expected in e.msg

  test "theme: Standard system, withTheme schreibt, Unsinn wird abgelehnt":
    check parseConfig("{}").theme == tmSystem
    check parseConfig(defaultJson()).theme == tmSystem
    let t = withTheme(defaultJson(), tmLight)
    check parseConfig(t).theme == tmLight
    check parseConfig(t).bindings.len == parseConfig(defaultJson()).bindings.len
    expect ValueError: discard parseConfig("""{"theme": "pink"}""")

  test "language: auto by default, saved by the settings window, nonsense is rejected":
    check parseConfig("{}").language == "auto"
    check parseConfig(defaultJson()).language == "auto"
    var c = parseConfig("{}")
    c.language = "de"
    check parseConfig(renderConfig("{}", c)).language == "de"
    expect ValueError: discard parseConfig("""{"language": "xx"}""")

  test "renderConfig lässt theme unverändert":
    let base = withTheme(defaultJson(), tmDark)
    var c = parseConfig(base)
    c.theme = tmSystem                     # Einstellungsfenster kennt das Feld nicht
    check parseConfig(renderConfig(base, c)).theme == tmDark

  test "altes \"animation\" wird ignoriert und beim Speichern entfernt":
    let base = """{"animation": "lissajous"}"""
    let c = parseConfig(base)
    check "animation" notin renderConfig(base, c)

  const Spec = """{
    "animation": "ripple",
    "bindings": {
      "b": { "type": "single", "label": "Browser", "target": "C:\\V\\vivaldi.exe", "args": "", "workdir": "D:\\W",
             "color": "#5E81AC", "focus_or_launch": true, "match_process": "vivaldi.exe", "match_title": "" },
      "t": { "label": "Terminal", "target": "wt.exe", "color": "#A3BE8C", "focus_or_launch": false },
      "w": { "type": "macro", "label": "Work Setup", "color": "#EBCB8B", "stagger_ms": 140, "close_after_ms": 220,
             "steps": [
               { "label": "Browser", "target": "C:\\V\\vivaldi.exe", "focus_or_launch": true, "match_process": "vivaldi.exe" },
               { "label": "Editor", "target": "code.exe", "args": "D:\\Projekte", "focus_or_launch": true,
                 "match_process": "Code.exe", "match_title": "Projekte" },
               { "target": "wt.exe" } ] } } }"""

  test "Focus-or-Launch- und Makro-Felder werden gelesen":
    let c = parseConfig(Spec)
    let b = c.bindings[c.find("b")]
    check b.kind == bkSingle and b.focusOrLaunch and b.matchProcess == "vivaldi.exe" and b.workdir == r"D:\W"
    let t = c.bindings[c.find("t")]
    check t.kind == bkSingle and not t.focusOrLaunch and t.matchProcess == ""   # type fehlt → single
    let w = c.bindings[c.find("w")]
    check w.kind == bkMacro and w.label == "Work Setup" and w.staggerMs == 140 and w.closeAfterMs == 220
    check w.steps.len == 3
    check w.steps[1].args == r"D:\Projekte" and w.steps[1].matchTitle == "Projekte"
    check w.steps[2].label == "wt" and not w.steps[2].focusOrLaunch                # Label aus dem Dateinamen
    let d = parseConfig("""{"outro_duration_ms": 300, "bindings": {"m": {"type": "macro", "steps": [{"target": "a.exe"}]}}}""")
    check d.bindings[0].staggerMs == 130 and d.bindings[0].closeAfterMs == 300 and d.bindings[0].label == "m"

  test "Makro-Fehler werden mit Taste und Schritt gemeldet":
    applyLanguage("de")
    for (text, expected) in [
        ("""{"bindings": {"x": {"type": "multi", "target": "a.exe"}}}""", "unbekannter Typ \"multi\""),
        ("""{"bindings": {"x": {"type": "macro"}}}""", "Liste \"steps\""),
        ("""{"bindings": {"x": {"type": "macro", "steps": []}}}""", "Liste \"steps\""),
        ("""{"bindings": {"x": {"type": "macro", "steps": [{"target": "a.exe"}, {"label": "b"}]}}}""", "Schritt 2"),
        ("""{"bindings": {"x": {"type": "macro", "steps": ["a.exe"]}}}""", "Schritt 1"),
        ("""{"bindings": {"x": {"type": "macro", "steps": [""" & repeat("""{"target": "a.exe"},""", 255) & """{"target": "a.exe"}]}}}""", "1–255")]:
      try:
        discard parseConfig(text)
        check false
      except ValueError as e:
        check expected in e.msg

  test "Speichern aus dem Einstellungsfenster verliert keine Makros und Fokus-Felder":
    var c = parseConfig(Spec)
    c.bindings[c.find("b")].label = "Vivaldi"       # wie im Fenster bearbeitet
    c.bindings[c.find("w")].key = "x"               # auch nach Umbenennen der Taste
    c.bindings.add Binding(key: "n", label: "Neu", target: "n.exe")
    let r = parseConfig(renderConfig(Spec, c))
    check r.bindings[r.find("b")].label == "Vivaldi" and r.bindings[r.find("b")].focusOrLaunch
    check r.bindings[r.find("b")].workdir == r"D:\W"
    check r.find("w") == -1
    let w = r.bindings[r.find("x")]
    check w.kind == bkMacro and w.steps.len == 3 and w.staggerMs == 140 and w.steps[1].matchTitle == "Projekte"
    check r.bindings[r.find("n")].target == "n.exe"

  test "neues Ziel verwirft alte Fokus-Felder, leere Bezeichnung wird Standard":
    var c = parseConfig(Spec)
    c.bindings[c.find("b")].target = "C:\\N\\notepad.exe"   # Vivaldi -> Notepad im Fenster
    c.bindings[c.find("b")].label = ""
    c.bindings[c.find("w")].label = ""
    let r = parseConfig(renderConfig(Spec, c))
    let b = r.bindings[r.find("b")]
    check b.focusOrLaunch and b.matchProcess == "" and b.workdir == ""
    check b.label == "notepad" and r.bindings[r.find("w")].label == "w"
    let same = parseConfig(renderConfig(Spec, parseConfig(Spec)))   # Ziel unverändert: Felder bleiben
    check same.bindings[same.find("b")].matchProcess == "vivaldi.exe"

  test "Kästchen focus_or_launch wird gespeichert und wieder entfernt":
    var c = parseConfig(Spec)
    c.bindings[c.find("t")].focusOrLaunch = true
    c.bindings[c.find("b")].focusOrLaunch = false
    let text = renderConfig(Spec, c)
    let r = parseConfig(text)
    check r.bindings[r.find("t")].focusOrLaunch and not r.bindings[r.find("b")].focusOrLaunch
    check r.bindings[r.find("w")].steps[0].focusOrLaunch                 # Makro-Schritte unberührt
