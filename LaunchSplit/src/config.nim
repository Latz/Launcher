## config.json: items, keys, hotkey. Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os, sequtils, strutils]
import ../../core/config_util
export expandVars

type
  Item* = object
    label*, target*, args*, workdir*: string
  Config* = object
    items*: seq[Item]
    hotkey*: string
    left*, right*, back*: seq[uint32]   ## Virtual-Keys
    filter*: bool
    warnings*: seq[string]              ## invalid key names (discarded)

const DefaultJson* = """{
  "hotkey": "Alt+Space",
  "keys_left": ["Left", "1", "F", "J"],
  "keys_right": ["Right", "2", "L", "K"],
  "keys_back": ["Back", "Up"],
  "filter": false,
  "items": [
    {"label": "Editor", "target": "%SystemRoot%\\System32\\notepad.exe"},
    {"label": "Explorer", "target": "%SystemRoot%\\explorer.exe"},
    {"label": "Rechner", "target": "%SystemRoot%\\System32\\calc.exe"},
    {"label": "Paint", "target": "%SystemRoot%\\System32\\mspaint.exe"},
    {"label": "Eingabeaufforderung", "target": "%SystemRoot%\\System32\\cmd.exe", "workdir": "%USERPROFILE%"},
    {"label": "Task-Manager", "target": "%SystemRoot%\\System32\\Taskmgr.exe"},
    {"label": "Einstellungen", "target": "ms-settings:"}
  ]
}
"""

proc parseKey*(name: string): uint32 =
  ## Taste -> Virtual-Key; 0 = unbekannt.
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
    if virtualKey == 0: warnings.add key & ": unbekannte Taste \"" & keyName & "\""
    else: result.add virtualKey

proc parseConfig*(text: string): Config =
  ## Raises JsonParsingError/ValueError on invalid input.
  let rootNode = parseJson(text)
  result.hotkey = rootNode{"hotkey"}.getStr("Alt+Space")
  result.filter = rootNode{"filter"}.getBool(false)
  result.left = keyList(rootNode, "keys_left", ["Left", "1", "F", "J"], result.warnings)
  result.right = keyList(rootNode, "keys_right", ["Right", "2", "L", "K"], result.warnings)
  result.back = keyList(rootNode, "keys_back", ["Back", "Up"], result.warnings)
  for itemNode in rootNode{"items"}.getElems:
    let target = itemNode{"target"}.getStr
    if target.len == 0: continue
    result.items.add Item(label: itemNode{"label"}.getStr(target.extractFilename), target: expandVars(target),
                          args: expandVars(itemNode{"args"}.getStr), workdir: expandVars(itemNode{"workdir"}.getStr))
  if result.items.len == 0: raise newException(ValueError, "keine gültigen Items")

proc configPath*(): string = appDataConfigPath("LaunchSplit")

proc loadConfig*(): tuple[cfg: Config, error: string] =
  ## Writes the default file on first start; a broken file is left untouched (defaults + error text).
  let path = configPath()
  let loadResult = loadConfigFile(path, DefaultJson, parseConfig, proc (): Config = parseConfig(DefaultJson))
  result.cfg = loadResult.cfg
  case loadResult.err
  of leNone: discard
  of leCreateFailed: result.error = "Konnte " & path & " nicht anlegen: " & loadResult.msg
  of leBroken: result.error = path & ": " & loadResult.msg & "\nStandardkonfiguration wird verwendet."
