## config.json: parsing, defaults, hotkey/colour parsing. Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os, strutils]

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

proc parseColor*(s: string, fallback = 0x4C8BF5): int =
  ## "#RRGGBB" or "RRGGBB" -> 0xRRGGBB
  let h = s.strip.strip(trailing = false, chars = {'#'})
  if h.len != 6: return fallback
  try: parseHexInt(h) except ValueError: fallback

proc parseHotkey*(s: string): tuple[mods, vk: uint32] =
  ## "Ctrl+Alt+Space", "Win+F1", "Alt+X" ... ; vk = 0 if invalid.
  let parts = s.split('+')
  for i, raw in parts:
    let p = raw.strip.toUpperAscii
    if i < parts.high:
      case p
      of "ALT": result.mods = result.mods or ModAlt
      of "CTRL", "CONTROL", "STRG": result.mods = result.mods or ModControl
      of "SHIFT": result.mods = result.mods or ModShift
      of "WIN": result.mods = result.mods or ModWin
      else: return (0'u32, 0'u32)
    elif p == "SPACE" or p == "LEERTASTE": result.vk = 0x20
    elif p.len == 1 and p[0] in {'A'..'Z', '0'..'9'}: result.vk = ord(p[0]).uint32
    elif p.len in 2..3 and p[0] == 'F' and p[1..^1].allCharsInSet(Digits) and
         parseInt(p[1..^1]) in 1..24: result.vk = uint32(0x6F + parseInt(p[1..^1]))
    else: return (0'u32, 0'u32)

proc parseMouseTrigger*(s: string): int =
  ## "XButton1" / "XButton2" (thumb buttons); anything else disables the mouse hook.
  case s.strip.toUpperAscii
  of "XBUTTON1": 1
  of "XBUTTON2": 2
  else: 0

proc expandVars*(s: string): string =
  ## Expands %VAR% like ExpandEnvironmentStrings; unknown variables stay as they are.
  var i = 0
  while i < s.len:
    let j = if s[i] == '%': s.find('%', i + 1) else: -1
    if j > i + 1 and existsEnv(s[i + 1 ..< j]):
      result.add getEnv(s[i + 1 ..< j])
      i = j + 1
    else:
      result.add s[i]
      inc i

proc parseConfig*(text: string): Config =
  ## Raises JsonParsingError / ValueError on invalid input.
  let n = parseJson(text)
  result.hotkey = n{"hotkey"}.getStr("Alt+Space")
  result.animationSpeed = clamp(n{"animation_speed"}.getFloat(1.0), 0.25, 4.0)
  result.openAtCursor = n{"open_at_cursor"}.getBool(true)
  result.mouseTrigger = parseMouseTrigger(n{"mouse_trigger"}.getStr)
  for s in n{"slots"}.getElems:
    let target = s{"target"}.getStr
    if target.len == 0: continue
    result.slots.add SlotCfg(label: s{"label"}.getStr(target.extractFilename),
                             target: expandVars(target), args: expandVars(s{"args"}.getStr),
                             workdir: expandVars(s{"workdir"}.getStr),
                             color: parseColor(s{"color"}.getStr))
  if result.slots.len == 0: raise newException(ValueError, "keine gültigen Slots")

proc configPath*(): string = getEnv("APPDATA") / "LaunchWheel" / "config.json"

proc loadConfig*(): tuple[cfg: Config, error: string] =
  ## Writes the default file on first start. A broken file is never overwritten:
  ## the defaults are used and the error is returned for display.
  let path = configPath()
  if not fileExists(path):
    try:
      createDir(path.parentDir)
      writeFile(path, DefaultJson)
    except OSError, IOError:
      result.error = "Konnte " & path & " nicht anlegen: " & getCurrentExceptionMsg()
  try:
    result.cfg = parseConfig(if fileExists(path): readFile(path) else: DefaultJson)
  except CatchableError:
    result.error = path & ": " & getCurrentExceptionMsg() & "\nStandardkonfiguration wird verwendet."
    result.cfg = parseConfig(DefaultJson)
