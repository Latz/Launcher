import std/os, config

doAssert parseColor("#FF8000") == 0xFF8000
doAssert parseColor("00ff00") == 0x00FF00
doAssert parseColor("#XYZ", 7) == 7
doAssert parseColor("", 7) == 7

doAssert parseHotkey("Alt+Space") == (ModAlt, 0x20'u32)
doAssert parseHotkey("ctrl + shift + x") == (ModControl or ModShift, uint32(ord('X')))
doAssert parseHotkey("Win+F12") == (ModWin, 0x7B'u32)
doAssert parseHotkey("Alt+F25").vk == 0
doAssert parseHotkey("Hyper+Space").vk == 0
doAssert parseHotkey("").vk == 0

doAssert parseMouseTrigger("XButton1") == 1 and parseMouseTrigger(" xbutton2 ") == 2
doAssert parseMouseTrigger("") == 0 and parseMouseTrigger("Middle") == 0
doAssert parseConfig("""{"mouse_trigger": "XButton2", "slots": [{"target": "a.exe"}]}""").mouseTrigger == 2

putEnv("LW_TEST", "C:\\x")
doAssert expandVars("%LW_TEST%\\a.exe") == "C:\\x\\a.exe"
doAssert expandVars("%NOPE_LW%\\a") == "%NOPE_LW%\\a"
doAssert expandVars("100%") == "100%"

let d = parseConfig(DefaultJson)
doAssert d.slots.len == 8 and d.hotkey == "Alt+Space" and d.openAtCursor
doAssert d.slots[0].color == 0x4C8BF5

# missing fields fall back to defaults, empty targets are skipped
let c = parseConfig("""{"animation_speed": 99, "slots": [{"target": "C:\\a\\b.exe"}, {"label": "x"}]}""")
doAssert c.slots.len == 1 and c.slots[0].label == "b.exe" and c.animationSpeed == 4.0

doAssertRaises(ValueError): discard parseConfig("""{"slots": []}""")
doAssertRaises(CatchableError): discard parseConfig("{kaputt")
echo "config ok"
