import std/unittest
import ../src/config

suite "config":
  test "Default-Konfiguration ist gültig":
    let c = parseConfig(DefaultJson)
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
    let t = withBinding(DefaultJson, "x", "Tool", r"C:\Tools\tool.exe")
    let c = parseConfig(t)
    check c.bindings.len == 8
    check c.bindings[^1].key == "x"
    check c.bindings[^1].target == r"C:\Tools\tool.exe"
    check c.bindings[0].key == "e"                       # bestehende Reihenfolge bleibt
    expect ValueError: discard withBinding(DefaultJson, "E", "Doppelt", "x.exe")
    check parseConfig(withBinding("{}", "ö", "A", "a.exe")).bindings[0].key == "ö"

  test "withAnimation":
    check parseConfig(withAnimation(DefaultJson, particles)).animation == particles
