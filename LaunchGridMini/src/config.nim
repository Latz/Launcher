## launchgridmini.json: settings and the nine slots. Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os, strutils]
import ../../core/config_util
import numpad

type
  Theme* = enum themeAuto = "auto", themeLight = "light", themeDark = "dark"
  Config* = object
    hotkey*: string
    theme*: Theme
    showSubtitles*: bool
    closeOnLaunch*: bool
    slots*: SlotSet
    warnings*: seq[string]

# Only programs every Windows has; the order in the file follows the keys on the numpad.
const DefaultJson* = """{
  "hotkey": "Alt+N",
  "theme": "auto",
  "showSubtitles": true,
  "closeOnLaunch": true,
  "slots": {
    "7": { "name": "Edge", "subtitle": "Browser", "path": "msedge.exe" },
    "8": { "name": "Explorer", "subtitle": "Dateien", "path": "%SystemRoot%\\explorer.exe" },
    "9": { "name": "PowerShell", "subtitle": "Konsole", "path": "%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe", "workdir": "%USERPROFILE%" },
    "4": { "name": "Editor", "subtitle": "Text", "path": "%SystemRoot%\\System32\\notepad.exe" },
    "5": { "name": "Downloads", "subtitle": "Ordner", "path": "%USERPROFILE%\\Downloads" },
    "6": { "name": "Rechner", "subtitle": "Werkzeug", "path": "shell:AppsFolder\\Microsoft.WindowsCalculator_8wekyb3d8bbwe!App" },
    "1": { "name": "Einstellungen", "subtitle": "System", "path": "ms-settings:" },
    "2": { "name": "Task-Manager", "subtitle": "System", "path": "%SystemRoot%\\System32\\taskmgr.exe" },
    "3": { "name": "Eingabeaufforderung", "subtitle": "cmd", "path": "%SystemRoot%\\System32\\cmd.exe", "workdir": "%USERPROFILE%" }
  }
}
"""

proc parseSlots(slotsNode: JsonNode, warnings: var seq[string]): SlotSet =
  ## Whatever is missing or invalid stays an empty slot.
  if slotsNode == nil: return
  if slotsNode.kind != JObject:
    warnings.add "\"slots\": Objekt erwartet"
    return
  for key, slotNode in slotsNode.pairs:
    if key.len != 1 or key[0] notin {'1' .. '9'}:
      warnings.add "slots \"" & key & "\": nur die Tasten 1 bis 9 sind möglich"; continue
    if slotNode.kind == JNull: continue
    if slotNode.kind != JObject:
      warnings.add "slots \"" & key & "\": Objekt erwartet"; continue
    if slotNode.len == 0: continue
    let path = expandVars(slotNode{"path"}.getStr)
    if path.len == 0:
      warnings.add "slots \"" & key & "\": \"path\" fehlt"; continue
    result[parseInt(key)] = Slot(name: slotNode{"name"}.getStr(path.splitFile.name), subtitle: slotNode{"subtitle"}.getStr, path: path,
                                 args: expandVars(slotNode{"args"}.getStr), workdir: expandVars(slotNode{"workdir"}.getStr),
                                 icon: expandVars(slotNode{"icon"}.getStr))

proc parseConfig*(text: string): Config =
  ## Raises on invalid JSON. Missing settings get the defaults, missing slots stay empty.
  let rootNode = parseJson(text)
  if rootNode.kind != JObject: raise newException(ValueError, "Objekt erwartet")
  result.hotkey = rootNode{"hotkey"}.getStr("Alt+N")
  let themeName = rootNode{"theme"}.getStr("auto")
  try: result.theme = parseEnum[Theme](themeName)
  except ValueError: result.warnings.add "theme \"" & themeName & "\" ist unbekannt (auto, light, dark)"
  result.showSubtitles = rootNode{"showSubtitles"}.getBool(true)
  result.closeOnLaunch = rootNode{"closeOnLaunch"}.getBool(true)
  result.slots = parseSlots(rootNode{"slots"}, result.warnings)

proc configPath*(): string = appDataConfigPath("LaunchGridMini").parentDir / "launchgridmini.json"

proc loadConfig*(): tuple[cfg: Config, error: string] =
  ## Writes the defaults on first start; a broken file is left untouched (defaults + error text).
  let path = configPath()
  let loadResult = loadConfigFile(path, DefaultJson, parseConfig, proc (): Config = parseConfig(DefaultJson))
  result.cfg = loadResult.cfg
  case loadResult.err
  of leNone: discard
  of leCreateFailed: result.error = "Konnte " & path & " nicht anlegen: " & loadResult.msg
  of leBroken: result.error = path & ": " & loadResult.msg & "\nStandardwerte werden verwendet."
