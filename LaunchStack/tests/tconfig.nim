import std/os, config
import gettext_i18n

setLocale "en"
let defaults = parseConfig(defaultJson())
doAssert defaults.language == "auto" and defaults.seedItems[0].name == "Notepad"
doAssert parseConfig("{}").language == "auto" and parseConfig("""{"language": "pt-BR"}""").language == "pt-BR"
doAssert defaults.hotkey == "Win+Alt+S" and defaults.maxItems == 6 and defaults.debounceMs == 500
doAssert defaults.theme == themeAuto and defaults.warnings.len == 0 and "explorer.exe" in defaults.ignoreProcesses

# missing keys = defaults, but an empty ignore list is respected
let empty = parseConfig("{}")
doAssert empty.hotkey == "Win+Alt+S" and empty.maxItems == 6 and empty.ignoreProcesses == defaults.ignoreProcesses and empty.seedItems.len == 0
doAssert parseConfig("""{"ignoreProcesses": []}""").ignoreProcesses.len == 0

let odd = parseConfig("""{"maxItems": 99, "debounceMs": -1, "theme": "pink", "ignoreProcesses": ["FOO.exe"]}""")
doAssert odd.maxItems == 10 and odd.debounceMs == 0 and odd.theme == themeAuto and odd.warnings.len == 1
doAssert odd.ignoreProcesses == @["foo.exe"] and parseConfig("""{"maxItems": 1}""").maxItems == 3
doAssert parseConfig("""{"theme": "dark"}""").theme == themeDark

putEnv("LS_TEST", "C:\\y")
let seed = parseConfig("""{"seedItems": [{"path": "%LS_TEST%\\a.exe"}, {"name": "ohne Pfad"}]}""").seedItems
doAssert seed.len == 1 and seed[0].path == "C:\\y\\a.exe" and seed[0].name == "a"

doAssertRaises(CatchableError): discard parseConfig("{kaputt")
doAssertRaises(ValueError): discard parseConfig("[]")

# files: created on first start, a broken history is backed up and starts empty
let testDir = getTempDir() / "launchstack-test"
removeDir(testDir)
putEnv("APPDATA", testDir)
doAssert loadConfig().error == "" and fileExists(configPath())
doAssert loadHistory().len == 0
let historyFile = configPath().parentDir / "history.json"
saveHistory(seed)
doAssert loadHistory() == seed
writeFile(historyFile, "{kaputt")
doAssert loadHistory().len == 0 and fileExists(historyFile & ".broken")
writeFile(configPath(), "{kaputt")
doAssert loadConfig().error.len > 0 and readFile(configPath()) == "{kaputt"
removeDir(testDir)
echo "config ok"
