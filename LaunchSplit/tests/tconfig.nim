import std/os, config
import gettext_i18n

setLocale "en"
doAssert parseKey("F") == uint32(ord('F')) and parseKey("1") == uint32(ord('1'))
doAssert parseKey("Left") == 0x25 and parseKey("backspace") == 0x08 and parseKey("F12") == 0x7B
doAssert parseKey("F25") == 0 and parseKey("Hyper") == 0 and parseKey("") == 0

let defaultConfig = parseConfig(defaultJson())
doAssert defaultConfig.language == "auto" and defaultConfig.items[0].label == "Notepad"
doAssert defaultConfig.items.len == 7 and defaultConfig.hotkey == "Alt+Space" and not defaultConfig.filter and defaultConfig.warnings.len == 0
doAssert defaultConfig.left.len == 4 and defaultConfig.right.len == 4 and defaultConfig.back.len == 2

let customConfig = parseConfig("""{"keys_left": ["A", "Bogus"], "filter": true, "items": [{"target": "C:\\a\\b.exe"}, {"label": "x"}]}""")
doAssert customConfig.items.len == 1 and customConfig.items[0].label == "b.exe" and customConfig.filter
doAssert customConfig.left == @[uint32(ord('A'))] and customConfig.warnings.len == 1 and customConfig.right.len == 4

putEnv("LS_TEST", "C:\\defaultConfig")
doAssert parseConfig("""{"items": [{"target": "%LS_TEST%\\a.exe"}]}""").items[0].target == "C:\\defaultConfig\\a.exe"

doAssertRaises(ValueError): discard parseConfig("""{"items": []}""")
doAssertRaises(CatchableError): discard parseConfig("{kaputt")
echo "config ok"
