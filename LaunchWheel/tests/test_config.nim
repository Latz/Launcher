import std/[json, os]
import ../src/config

# Hotkey-Parser
assert parseHotkey("Alt+Space") == (1'u32, 0x20'u32)
assert parseHotkey("ctrl + shift + F9") == (6'u32, 0x78'u32)
assert parseHotkey("Win+a") == (8'u32, ord('A').uint32)
assert parseHotkey("Space") == (0'u32, 0'u32)          # Modifier fehlt
assert parseHotkey("Alt+A+B") == (0'u32, 0'u32)        # zwei Tasten
assert parseHotkey("Alt+Banane") == (0'u32, 0'u32)

# Farben
assert parseColor("#FF0000", 0) == (1'f32, 0'f32, 0'f32)
assert parseColor("kaputt", 0) == parseColor("", 0)    # Fallback auf Palette

# Tolerantes Laden: ungültige Werte → Standard, Slots ohne Ziel entfallen
let c = fromJson(parseJson("""{"side":"mitte","hotkey":"x","curve_dip":-5,"slots":[{"label":"A","target":"a.exe"},{"label":"B"}]}"""))
assert c.side == "auto" and c.hotkey == "Alt+Space" and c.curve == 0
assert c.slots.len == 1 and c.slots[0].target == "a.exe"
assert fromJson(parseJson("{}")).slots.len == defaults().slots.len

# Roundtrip + Erststart-Datei + defekte Datei bleibt unangetastet
let dir = getTempDir() / "wheeltest"
createDir(dir)
let f = dir / "config.json"
removeFile f
let (c1, e1) = loadConfig(f)
assert e1 == "" and fileExists(f) and c1.slots.len == defaults().slots.len
assert fromJson(parseFile(f)).slots[2].target == c1.slots[2].target
writeFile(f, "{ kaputt")
let (c2, e2) = loadConfig(f)
assert e2 != "" and c2.slots.len > 0 and readFile(f) == "{ kaputt"
removeDir dir
echo "test_config: ok"
