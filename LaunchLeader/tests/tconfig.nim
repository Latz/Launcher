import std/os, config
import gettext_i18n

setLocale "en"
let defaultConfig = parseConfig(defaultJson())
doAssert defaultConfig.language == "auto" and defaultConfig.root.children[2].children[0].label == "Notepad"
doAssert defaultConfig.hotkey == "Alt+Space" and defaultConfig.delayMs == 400 and defaultConfig.columns == 4 and defaultConfig.warnings.len == 0
doAssert defaultConfig.root.children.len == 4 and defaultConfig.root.children[0].key == 'd' and defaultConfig.root.children[0].children.len == 4
doAssert defaultConfig.root.children[3].exec == "explorer.exe"

# faulty entries are skipped, the order is kept, the key is case-insensitive
let skippedConfig = parseConfig("""{"tree": {
  "X": {"exec": "x.exe"}, "x": {"exec": "dup.exe"}, "ab": {"exec": "a"}, "!": {"exec": "a"},
  "g": {"label": "G", "children": {}}, "n": {"label": "nichts"}, "1": {"exec": "%LL_TEST%\\a.exe"}}}""")
doAssert skippedConfig.root.children.len == 2 and skippedConfig.root.children[0].key == 'x' and skippedConfig.root.children[0].label == "x.exe"
doAssert skippedConfig.warnings.len == 5, $skippedConfig.warnings
doAssert skippedConfig.delayMs == 400 and skippedConfig.columns == 4

putEnv("LL_TEST", "C:\\y")
doAssert parseConfig("""{"tree": {"1": {"exec": "%LL_TEST%\\a.exe"}}}""").root.children[0].exec == "C:\\y\\a.exe"
doAssert parseConfig("""{"settings": {"columns": 99, "delay_ms": -5}, "tree": {"a": {"exec": "a"}}}""").columns == 6

doAssertRaises(ValueError): discard parseConfig("""{"tree": {}}""")
doAssertRaises(ValueError): discard parseConfig("""{"settings": {}}""")
doAssertRaises(CatchableError): discard parseConfig("{kaputt")
echo "config ok"
