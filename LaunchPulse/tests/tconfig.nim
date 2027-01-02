import std/os, config, pulse
import gettext_i18n

setLocale "en"
let defaults = parseConfig(defaultJson())
doAssert defaults.language == "auto" and defaults.seedItems[0].name == "Notepad"
doAssert parseConfig("""{"language": "pt-BR"}""").language == "pt-BR"
doAssert defaults.hotkey == "Alt+P" and defaults.maxBubbles == 24 and defaults.halfLifeHours == 168 and defaults.debounceMs == 800
doAssert defaults.passiveTracking and defaults.theme == themeAuto and defaults.warnings.len == 0
doAssert "explorer.exe" in defaults.ignoreProcesses and defaults.seedItems.len == 3 and defaults.seedItems[1].customKey == "P"

# missing keys = defaults, but an empty ignore list is respected
var empty = parseConfig("{}")
doAssert empty.seedItems.len == 0
empty.seedItems = defaults.seedItems
doAssert empty == defaults
doAssert parseConfig("""{"ignoreProcesses": []}""").ignoreProcesses.len == 0

let odd = parseConfig("""{"maxBubbles": 99, "halfLifeHours": 0, "debounceMs": -1, "passiveTracking": false,
                          "theme": "pink", "ignoreProcesses": ["FOO.exe"]}""")
doAssert odd.maxBubbles == 40 and odd.halfLifeHours == 1 and odd.debounceMs == 0 and not odd.passiveTracking
doAssert odd.theme == themeAuto and odd.warnings.len == 1 and odd.ignoreProcesses == @["foo.exe"]
doAssert parseConfig("""{"halfLifeHours": 12.5}""").halfLifeHours == 12.5

putEnv("LP_TEST", "C:\\y")
let seed = parseConfig("""{"seedItems": [{"path": "%LP_TEST%\\a.exe", "key": "q"}, {"name": "no path"}]}""").seedItems
doAssert seed == @[UsageEntry(path: "C:\\y\\a.exe", name: "a", customKey: "Q")]

doAssertRaises(CatchableError): discard parseConfig("{broken")
doAssertRaises(ValueError): discard parseConfig("[]")

# files: created on first start, broken usage data is backed up and starts empty
let testDir = getTempDir() / "launchpulse-test"
removeDir(testDir)
putEnv("APPDATA", testDir)
doAssert loadConfig().error == "" and fileExists(configPath())
doAssert loadUsage(usagePath()).len == 0
saveUsage(usagePath(), seed)
doAssert loadUsage(usagePath()) == seed
writeFile(usagePath(), "{broken")
doAssert loadUsage(usagePath()).len == 0 and fileExists(usagePath() & ".broken")
writeFile(configPath(), "{broken")
doAssert loadConfig().error.len > 0 and readFile(configPath()) == "{broken"
removeDir(testDir)
echo "config ok"
