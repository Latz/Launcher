import std/[json, os]
import ../src/config

let d = defaultConfig()
doAssert d.pages.len == 3 and d.pages[0].tiles[0].path == "explorer.exe"
doAssert fromJson(d.toJson) == d                       # Roundtrip
doAssert fromJson(parseJson("{}")).pages.len == 3      # fehlende Felder -> Defaults
doAssert fromJson(parseJson("""{"mouse_trigger": true}""")).mouseTrigger and not d.mouseTrigger
doAssert fromJson(parseJson("""{"pages": 5, "keys": "numpad"}""")).numpad
var five = %*{"pages": [{}, {}, {}, {}, {}]}
doAssert fromJson(five).pages.len == 4                 # max. 4 Seiten
doAssert parseHotkey("Alt+Space") == (true, 1, 0x20)
doAssert parseHotkey("ctrl+Shift+F5") == (true, 6, 0x74)
doAssert parseHotkey("Win+q") == (true, 8, ord('Q'))
doAssert not parseHotkey("Space").ok and not parseHotkey("Alt+Foo").ok and not parseHotkey("Alt+F13").ok
let f = getTempDir() / "sl_test_config.json"
removeFile f
doAssert loadConfig(f) == d and fileExists(f)          # Erststart legt Datei an
writeFile(f, "{kaputt"); doAssert loadConfig(f) == d and readFile(f) == "{kaputt"
removeFile f
