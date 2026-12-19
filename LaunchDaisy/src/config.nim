## config.json: parsing, defaults, hotkey/colour parsing. Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os, strutils]
import ../../core/config_util
import ../../core/hotkey as hkcore

type
  SlotCfg* = object
    label*, target*, args*, workdir*: string
    color*: int
  Config* = object
    slots*: seq[SlotCfg]
    hotkey*: string
    skin*: string
    animationSpeed*: float
    openAtCursor*: bool
    mouseTrigger*: int           ## 0 = off, 1 = XButton1, 2 = XButton2

const
  ModAlt* = 1'u32
  ModControl* = 2'u32
  ModShift* = 4'u32
  ModWin* = 8'u32

const DefaultJson* = """{
  "hotkey": "Alt+Space",
  "animation_speed": 1.0,
  "open_at_cursor": true,
  "mouse_trigger": "",
  "skin": "Klassisch",
  "slots": [
    {"label": "Editor", "target": "%SystemRoot%\\System32\\notepad.exe", "color": "#4C8BF5"},
    {"label": "Explorer", "target": "%SystemRoot%\\explorer.exe", "color": "#F2B134"},
    {"label": "Rechner", "target": "%SystemRoot%\\System32\\calc.exe", "color": "#6C6C80"},
    {"label": "Paint", "target": "%SystemRoot%\\System32\\mspaint.exe", "color": "#E0457B"},
    {"label": "Eingabeaufforderung", "target": "%SystemRoot%\\System32\\cmd.exe", "workdir": "%USERPROFILE%", "color": "#2E9E5B"},
    {"label": "PowerShell", "target": "%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe", "workdir": "%USERPROFILE%", "color": "#3A5BC7"},
    {"label": "Task-Manager", "target": "%SystemRoot%\\System32\\Taskmgr.exe", "color": "#1BA1E2"},
    {"label": "Einstellungen", "target": "ms-settings:", "color": "#8E7CC3"}
  ]
}
"""

proc parseColor*(colorText: string, fallback = 0x4C8BF5): int =
  ## "#RRGGBB" or "RRGGBB" -> 0xRRGGBB
  let parsedColor = parseHexColor(colorText)
  if parsedColor < 0: fallback else: parsedColor

proc parseHotkey*(hotkeyText: string): tuple[mods, vk: uint32] =
  ## "Ctrl+Alt+Space", "Win+F1", "Alt+X" ... ; (0, 0) if invalid (a modifier is required).
  let parsedHotkey = hkcore.parseHotkey(hotkeyText)
  if parsedHotkey.ok: (parsedHotkey.mods, parsedHotkey.vk) else: (0'u32, 0'u32)

proc parseMouseTrigger*(triggerText: string): int =
  ## "XButton1" / "XButton2" (thumb buttons); anything else disables the mouse hook.
  case triggerText.strip.toUpperAscii
  of "XBUTTON1": 1
  of "XBUTTON2": 2
  else: 0

export expandVars   # from core/config_util

proc parseConfig*(text: string): Config =
  ## Raises JsonParsingError / ValueError on invalid input.
  let rootNode = parseJson(text)
  result.hotkey = rootNode{"hotkey"}.getStr("Alt+Space")
  result.animationSpeed = clamp(rootNode{"animation_speed"}.getFloat(1.0), 0.25, 4.0)
  result.openAtCursor = rootNode{"open_at_cursor"}.getBool(true)
  result.skin = rootNode{"skin"}.getStr("Klassisch")
  result.mouseTrigger = parseMouseTrigger(rootNode{"mouse_trigger"}.getStr)
  for slotNode in rootNode{"slots"}.getElems:
    let target = slotNode{"target"}.getStr
    if target.len == 0: continue
    result.slots.add SlotCfg(label: slotNode{"label"}.getStr(target.extractFilename),
                             target: expandVars(target), args: expandVars(slotNode{"args"}.getStr),
                             workdir: expandVars(slotNode{"workdir"}.getStr),
                             color: parseColor(slotNode{"color"}.getStr))
  if result.slots.len == 0: raise newException(ValueError, "keine gültigen Slots")

proc withSkin*(text, name: string): string =
  ## config.json text with the new "skin"; all other entries are kept.
  let configJson = parseJson(text)
  configJson["skin"] = %name
  result = configJson.pretty & "\n"
  discard parseConfig(result)

proc configPath*(): string = appDataConfigPath("LaunchDaisy")

proc loadConfig*(): tuple[cfg: Config, error: string] =
  ## Writes the default file on first start. A broken file is never overwritten:
  ## the defaults are used and the error is returned for display.
  let path = configPath()
  let loadResult = loadConfigFile(path, DefaultJson, parseConfig, proc (): Config = parseConfig(DefaultJson))
  result.cfg = loadResult.cfg
  case loadResult.err
  of leNone: discard
  of leCreateFailed: result.error = "Konnte " & path & " nicht anlegen: " & loadResult.msg
  of leBroken: result.error = path & ": " & loadResult.msg & "\nStandardkonfiguration wird verwendet."
