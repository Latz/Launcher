## config.json: parsing, defaults, hotkey/colour parsing. Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os, strutils]
import gettext_i18n
import ../../core/config_util

useDomain "launchdaisy"

type
  SlotCfg* = object
    label*, target*, args*, workdir*: string
    color*: int
  Config* = object
    slots*: seq[SlotCfg]
    hotkey*: string
    animationSpeed*: float
    openAtCursor*: bool
    mouseTrigger*: int           ## 0 = off, 1 = XButton1, 2 = XButton2
    language*: string            ## "en" or a language with a catalog, anything else = display language of Windows

proc defaultJson*(): string =
  ## The labels are written in the active language.
  """{
  "hotkey": "Alt+Space",
  "animation_speed": 1.0,
  "open_at_cursor": true,
  "mouse_trigger": "",
  "language": "auto",
  "slots": [
    {"label": """" & tr"Notepad" & """", "target": "%SystemRoot%\\System32\\notepad.exe", "color": "#4C8BF5"},
    {"label": "Explorer", "target": "%SystemRoot%\\explorer.exe", "color": "#F2B134"},
    {"label": """" & tr"Calculator" & """", "target": "%SystemRoot%\\System32\\calc.exe", "color": "#6C6C80"},
    {"label": "Paint", "target": "%SystemRoot%\\System32\\mspaint.exe", "color": "#E0457B"},
    {"label": """" & tr"Command Prompt" & """", "target": "%SystemRoot%\\System32\\cmd.exe", "workdir": "%USERPROFILE%", "color": "#2E9E5B"},
    {"label": "PowerShell", "target": "%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe", "workdir": "%USERPROFILE%", "color": "#3A5BC7"},
    {"label": """" & tr"Task Manager" & """", "target": "%SystemRoot%\\System32\\Taskmgr.exe", "color": "#1BA1E2"},
    {"label": """" & tr"Settings" & """", "target": "ms-settings:", "color": "#8E7CC3"}
  ]
}
"""

proc parseColor*(s: string, fallback = 0x4C8BF5): int =
  ## "#RRGGBB" or "RRGGBB" -> 0xRRGGBB
  let c = parseHexColor(s)
  if c < 0: fallback else: c

proc parseMouseTrigger*(s: string): int =
  ## "XButton1" / "XButton2" (thumb buttons); anything else disables the mouse hook.
  case s.strip.toUpperAscii
  of "XBUTTON1": 1
  of "XBUTTON2": 2
  else: 0

export expandVars   # aus core/config_util

proc parseConfig*(text: string): Config =
  ## Raises JsonParsingError / ValueError on invalid input.
  let n = parseJson(text)
  result.hotkey = n{"hotkey"}.getStr("Alt+Space")
  result.animationSpeed = clamp(n{"animation_speed"}.getFloat(1.0), 0.25, 4.0)
  result.openAtCursor = n{"open_at_cursor"}.getBool(true)
  result.mouseTrigger = parseMouseTrigger(n{"mouse_trigger"}.getStr)
  result.language = n{"language"}.getStr("auto")
  for s in n{"slots"}.getElems:
    let target = s{"target"}.getStr
    if target.len == 0: continue
    result.slots.add SlotCfg(label: s{"label"}.getStr(target.extractFilename),
                             target: expandVars(target), args: expandVars(s{"args"}.getStr),
                             workdir: expandVars(s{"workdir"}.getStr),
                             color: parseColor(s{"color"}.getStr))
  if result.slots.len == 0: raise newException(ValueError, tr"no valid slots")

proc configPath*(): string = appDataConfigPath("LaunchDaisy")

proc loadConfig*(): tuple[cfg: Config, error: string] = loadConfigOrDefaults(configPath(), defaultJson(), parseConfig)
