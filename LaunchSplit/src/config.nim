## config.json: items, keys, hotkey. Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os, sequtils, strutils]
import gettext_i18n
import ../../core/config_util
export expandVars

useDomain "launchsplit"

type
  Item* = object
    label*, target*, args*, workdir*: string
  Config* = object
    items*: seq[Item]
    hotkey*: string
    language*: string       ## "en" or a language with a catalog, anything else = display language of Windows
    left*, right*, back*: seq[uint32]   ## virtual keys
    filter*: bool
    warnings*: seq[string]              ## invalid key names (discarded)

proc defaultJson*(): string =
  ## Labels in the active language.
  """{
  "hotkey": "Alt+Space",
  "language": "auto",
  "keys_left": ["Left", "1", "F", "J"],
  "keys_right": ["Right", "2", "L", "K"],
  "keys_back": ["Back", "Up"],
  "filter": false,
  "items": [
    {"label": """" & tr"Notepad" & """", "target": "%SystemRoot%\\System32\\notepad.exe"},
    {"label": "Explorer", "target": "%SystemRoot%\\explorer.exe"},
    {"label": """" & tr"Calculator" & """", "target": "%SystemRoot%\\System32\\calc.exe"},
    {"label": "Paint", "target": "%SystemRoot%\\System32\\mspaint.exe"},
    {"label": """" & tr"Command Prompt" & """", "target": "%SystemRoot%\\System32\\cmd.exe", "workdir": "%USERPROFILE%"},
    {"label": """" & tr"Task Manager" & """", "target": "%SystemRoot%\\System32\\Taskmgr.exe"},
    {"label": """" & tr"Settings" & """", "target": "ms-settings:"}
  ]
}
"""

proc parseKey*(name: string): uint32 =
  ## Key name -> virtual key; 0 = unknown.
  let keyName = name.strip.toLowerAscii
  if keyName.len == 1 and keyName[0] in {'a' .. 'z', '0' .. '9'}: return ord(keyName[0].toUpperAscii).uint32
  if keyName.len in 2 .. 3 and keyName[0] == 'f' and keyName[1 .. ^1].allCharsInSet(Digits) and parseInt(keyName[1 .. ^1]) in 1 .. 24:
    return 0x6F'u32 + parseInt(keyName[1 .. ^1]).uint32
  case keyName
  of "left": 0x25
  of "up": 0x26
  of "right": 0x27
  of "down": 0x28
  of "back", "backspace": 0x08
  of "escape", "esc": 0x1B
  of "enter": 0x0D
  of "space": 0x20
  else: 0

proc keyList(rootNode: JsonNode, key: string, defaultNames: openArray[string], warnings: var seq[string]): seq[uint32] =
  var names = @defaultNames
  if rootNode.hasKey(key) and rootNode[key].kind == JArray: names = rootNode[key].getElems.mapIt(it.getStr)
  for keyName in names:
    let virtualKey = parseKey(keyName)
    if virtualKey == 0: warnings.add tr("$1: unknown key \"$2\"", [key, keyName])
    else: result.add virtualKey

proc parseConfig*(text: string): Config =
  ## Raises JsonParsingError/ValueError on invalid input.
  let rootNode = parseJson(text)
  result.hotkey = rootNode{"hotkey"}.getStr("Alt+Space")
  result.language = rootNode{"language"}.getStr("auto")
  result.filter = rootNode{"filter"}.getBool(false)
  result.left = keyList(rootNode, "keys_left", ["Left", "1", "F", "J"], result.warnings)
  result.right = keyList(rootNode, "keys_right", ["Right", "2", "L", "K"], result.warnings)
  result.back = keyList(rootNode, "keys_back", ["Back", "Up"], result.warnings)
  for itemNode in rootNode{"items"}.getElems:
    let target = itemNode{"target"}.getStr
    if target.len == 0: continue
    result.items.add Item(label: itemNode{"label"}.getStr(target.extractFilename), target: expandVars(target),
                          args: expandVars(itemNode{"args"}.getStr), workdir: expandVars(itemNode{"workdir"}.getStr))
  if result.items.len == 0: raise newException(ValueError, tr("no valid entries in \"items\""))

proc configPath*(): string = appDataConfigPath("LaunchSplit")

proc loadConfig*(): tuple[cfg: Config, error: string] = loadConfigOrDefaults(configPath(), defaultJson(), parseConfig)
