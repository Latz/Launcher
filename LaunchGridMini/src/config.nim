## launchgridmini.json: settings and the nine slots. Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os, strutils]
import gettext_i18n
import ../../core/config_util
import numpad

useDomain "launchgridmini"

export Theme

type
  Config* = object
    hotkey*: string
    theme*: Theme
    language*: string       ## "en" or a language with a catalog, anything else = display language of Windows
    showSubtitles*: bool
    closeOnLaunch*: bool
    slots*: SlotSet
    warnings*: seq[string]

proc defaultJson*(): string =
  ## Only programs every Windows has; the order in the file follows the keys on the numpad. Names in the active language.
  """{
  "hotkey": "Alt+N",
  "theme": "auto",
  "language": "auto",
  "showSubtitles": true,
  "closeOnLaunch": true,
  "slots": {
    "7": { "name": "Edge", "subtitle": "Browser", "path": "msedge.exe" },
    "8": { "name": "Explorer", "subtitle": """" & tr"Files" & """", "path": "%SystemRoot%\\explorer.exe" },
    "9": { "name": "PowerShell", "subtitle": """" & tr"Console" & """", "path": "%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe", "workdir": "%USERPROFILE%" },
    "4": { "name": """" & tr"Notepad" & """", "subtitle": "Text", "path": "%SystemRoot%\\System32\\notepad.exe" },
    "5": { "name": "Downloads", "subtitle": """" & tr"Folder" & """", "path": "%USERPROFILE%\\Downloads" },
    "6": { "name": """" & tr"Calculator" & """", "subtitle": """" & tr"Tool" & """", "path": "shell:AppsFolder\\Microsoft.WindowsCalculator_8wekyb3d8bbwe!App" },
    "1": { "name": """" & tr"Settings" & """", "subtitle": "System", "path": "ms-settings:" },
    "2": { "name": """" & tr"Task Manager" & """", "subtitle": "System", "path": "%SystemRoot%\\System32\\taskmgr.exe" },
    "3": { "name": """" & tr"Command Prompt" & """", "subtitle": "cmd", "path": "%SystemRoot%\\System32\\cmd.exe", "workdir": "%USERPROFILE%" }
  }
}
"""

proc parseSlots(slotsNode: JsonNode, warnings: var seq[string]): SlotSet =
  ## Whatever is missing or invalid stays an empty slot.
  if slotsNode == nil: return
  if slotsNode.kind != JObject:
    warnings.add tr("\"slots\": object expected")
    return
  for key, slotNode in slotsNode.pairs:
    if key.len != 1 or key[0] notin {'1' .. '9'}:
      warnings.add tr("slots \"$1\": only the keys 1 to 9 are possible", [key]); continue
    if slotNode.kind == JNull: continue
    if slotNode.kind != JObject:
      warnings.add tr("slots \"$1\": object expected", [key]); continue
    if slotNode.len == 0: continue
    let path = expandVars(slotNode{"path"}.getStr)
    if path.len == 0:
      warnings.add tr("slots \"$1\": \"path\" is missing", [key]); continue
    result[parseInt(key)] = Slot(name: slotNode{"name"}.getStr(path.splitFile.name), subtitle: slotNode{"subtitle"}.getStr, path: path,
                                 args: expandVars(slotNode{"args"}.getStr), workdir: expandVars(slotNode{"workdir"}.getStr),
                                 icon: expandVars(slotNode{"icon"}.getStr))

proc parseConfig*(text: string): Config =
  ## Raises on invalid JSON. Missing settings get the defaults, missing slots stay empty.
  let rootNode = parseJson(text)
  if rootNode.kind != JObject: raise newException(ValueError, tr("core", "Object expected"))
  result.hotkey = rootNode{"hotkey"}.getStr("Alt+N")
  result.theme = parseTheme(rootNode, result.warnings)
  result.language = rootNode{"language"}.getStr("auto")
  result.showSubtitles = rootNode{"showSubtitles"}.getBool(true)
  result.closeOnLaunch = rootNode{"closeOnLaunch"}.getBool(true)
  result.slots = parseSlots(rootNode{"slots"}, result.warnings)

proc configPath*(): string = programConfigPath("LaunchGridMini")

proc loadConfig*(): tuple[cfg: Config, error: string] = loadConfigOrDefaults(configPath(), defaultJson(), parseConfig)
