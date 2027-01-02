import std/[os, strutils], config
import gettext_i18n

setLocale "en"
let defaults = parseConfig(defaultJson())
doAssert defaults.language == "auto" and defaults.apps[3].name == "Notepad"
doAssert defaults.hotkey == "Alt+R" and defaults.theme == themeAuto and defaults.closeOnLaunch and defaults.warnings.len == 0
doAssert defaults.maxVisibleItems == 10 and defaults.liftAmount == 25 and defaults.waveRadius == 120
var shortcuts: string
for app in defaults.apps:
  doAssert app.path.len > 0 and app.name.len > 0
  shortcuts.add app.shortcut
doAssert shortcuts == "1234567890"

# missing keys = defaults, no apps
let empty = parseConfig("{}")
doAssert empty.hotkey == "Alt+R" and empty.maxVisibleItems == 10 and empty.closeOnLaunch and empty.apps.len == 0 and empty.warnings.len == 0

putEnv("LR_TEST", "C:\\y")
let partial = parseConfig("""{"theme": "dark", "maxVisibleItems": 500, "liftAmount": -5, "waveRadius": 0, "closeOnLaunch": false, "apps": [
  {"path": "%LR_TEST%\\a.exe", "args": "-x \"%LR_TEST%\"", "workdir": "%LR_TEST%"}, {"path": "b.exe", "shortcut": 1},
  {"path": "c.exe", "shortcut": "v"}, {"path": "d.exe"}]}""")
doAssert partial.theme == themeDark and not partial.closeOnLaunch and partial.warnings.len == 0
doAssert partial.maxVisibleItems == 20 and partial.liftAmount == 0 and partial.waveRadius == 40      # radius 0 would divide by zero
doAssert partial.apps[0] == App(name: "a", path: "C:\\y\\a.exe", args: "-x \"C:\\y\"", workdir: "C:\\y", shortcut: '2')   # 1 is taken
doAssert partial.apps[1].shortcut == '1' and partial.apps[2].shortcut == 'V' and partial.apps[3].shortcut == '3'

# broken entries are reported, the others survive
let odd = parseConfig("""{"theme": "pink", "apps": [1, {"name": "ohne Pfad"}, {"path": "a", "shortcut": "F1"}, {"path": "b", "shortcut": "x"},
  {"path": "c", "shortcut": "X"}]}""")
doAssert odd.theme == themeAuto and odd.warnings.len == 5 and odd.apps.len == 3
doAssert odd.apps[0].shortcut == '1' and odd.apps[1].shortcut == 'X' and odd.apps[2].shortcut == '2'
doAssert parseConfig("""{"apps": {}}""").warnings.len == 1

# more apps than keys
let crowded = parseConfig("""{"apps": [""" & repeat("""{"path": "a"},""", 39) & """{"path": "a"}]}""")
doAssert crowded.apps[35].shortcut == 'Z' and crowded.apps[36].shortcut == '\0'

doAssertRaises(CatchableError): discard parseConfig("{kaputt")
doAssertRaises(ValueError): discard parseConfig("[]")

# files: created on first start, a broken one is left alone
let testDir = getTempDir() / "launchribbon-test"
removeDir(testDir)
putEnv("APPDATA", testDir)
doAssert loadConfig().error == "" and readFile(configPath()) == defaultJson()
writeFile(configPath(), "{kaputt")
let broken = loadConfig()
doAssert broken.error.len > 0 and broken.cfg.apps == defaults.apps and readFile(configPath()) == "{kaputt"
removeDir(testDir)
echo "config ok"
