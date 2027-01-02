import std/os, config
import gettext_i18n

setLocale "en"
let defaultConfig = parseConfig(defaultJson())
doAssert defaultConfig.language == "auto" and defaultConfig.items[4].label == "Notepad"
doAssert defaultConfig.hotkey == "Alt+Space" and defaultConfig.columns == 3 and defaultConfig.warnings.len == 0
doAssert defaultConfig.items.len == 11 and defaultConfig.items[0].hint == "ff" and defaultConfig.items[1].hint == ""

let clampedConfig = parseConfig("""{"settings": {"columns": 99}, "items": [
  {"exec": "C:\\a\\b.exe", "hint": "AB"}, {"label": "leer"}, {"exec": "x", "hint": "a1"}, {"exec": "y", "hint": "abc"}]}""")
doAssert clampedConfig.columns == 6 and clampedConfig.items.len == 3 and clampedConfig.warnings.len == 3
doAssert clampedConfig.items[0].label == "b.exe" and clampedConfig.items[0].hint == "ab" and clampedConfig.items[1].hint == ""

putEnv("LH_TEST", "C:\\y")
doAssert parseConfig("""{"items": [{"exec": "%LH_TEST%\\a.exe"}]}""").items[0].exec == "C:\\y\\a.exe"

doAssertRaises(ValueError): discard parseConfig("""{"items": []}""")
doAssertRaises(CatchableError): discard parseConfig("{kaputt")
echo "config ok"
