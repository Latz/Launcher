import std/os, config, numpad
import gettext_i18n

setLocale "en"
let defaults = parseConfig(defaultJson())
doAssert defaults.language == "auto" and defaults.slots[4].name == "Notepad" and defaults.slots[6].subtitle == "Tool"
doAssert parseConfig("""{"language": "pt-BR"}""").language == "pt-BR"
doAssert defaults.hotkey == "Alt+N" and defaults.theme == themeAuto and defaults.showSubtitles and defaults.closeOnLaunch
doAssert defaults.warnings.len == 0
for slot in defaults.slots: doAssert slot.path.len > 0 and slot.name.len > 0

# missing keys = defaults, missing slots = empty
let empty = parseConfig("{}")
doAssert empty.hotkey == "Alt+N" and empty.showSubtitles and empty.closeOnLaunch and empty.warnings.len == 0
for slot in empty.slots: doAssert slot == Slot()

putEnv("LGM_TEST", "C:\\y")
let partial = parseConfig("""{"theme": "dark", "showSubtitles": false, "closeOnLaunch": false, "slots": {
  "7": {"path": "%LGM_TEST%\\a.exe", "args": "-x \"%LGM_TEST%\"", "workdir": "%LGM_TEST%", "icon": "%LGM_TEST%\\a.ico", "subtitle": "S"},
  "5": {}, "4": null}}""")
doAssert partial.theme == themeDark and not partial.showSubtitles and not partial.closeOnLaunch and partial.warnings.len == 0
doAssert partial.slots[7] == Slot(name: "a", subtitle: "S", path: "C:\\y\\a.exe", args: "-x \"C:\\y\"", workdir: "C:\\y", icon: "C:\\y\\a.ico")
doAssert partial.slots[5].path == "" and partial.slots[4].path == ""

# broken slots are reported and stay empty, the others survive
let odd = parseConfig("""{"theme": "pink", "slots": {"0": {"path": "a"}, "10": {"path": "a"}, "x": 1, "1": "text", "2": {"name": "ohne Pfad"},
  "3": {"path": "ok.exe"}}}""")
doAssert odd.theme == themeAuto and odd.warnings.len == 6 and odd.slots[3].path == "ok.exe" and odd.slots[1] == Slot() and odd.slots[2] == Slot()
doAssert parseConfig("""{"slots": []}""").warnings == @["\"slots\": object expected"]
doAssert "slots \"2\": \"path\" is missing" in odd.warnings and "slots \"0\": only the keys 1 to 9 are possible" in odd.warnings

doAssertRaises(CatchableError): discard parseConfig("{kaputt")
doAssertRaises(ValueError): discard parseConfig("[]")

# files: created on first start, a broken one is left alone
let testDir = getTempDir() / "launchgridmini-test"
removeDir(testDir)
putEnv("APPDATA", testDir)
doAssert loadConfig().error == "" and readFile(configPath()) == defaultJson()
writeFile(configPath(), "{kaputt")
let broken = loadConfig()
doAssert broken.error.len > 0 and broken.cfg.slots == defaults.slots and readFile(configPath()) == "{kaputt"
removeDir(testDir)
echo "config ok"
