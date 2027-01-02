## launchhint.json: settings and program list. Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os, strutils]
import gettext_i18n
import ../../core/config_util

useDomain "launchhint"

type
  Item* = object
    label*, exec*, args*, workdir*: string
    hint*: string             ## fixed abbreviation (two letters) or ""
  Config* = object
    hotkey*: string
    language*: string       ## "en" or a language with a catalog, anything else = display language of Windows
    columns*: int
    items*: seq[Item]
    warnings*: seq[string]

proc defaultJson*(): string =
  ## Labels in the active language.
  """{
  "settings": {
    "hotkey": "Alt+Space",
    "language": "auto",
    "columns": 3
  },
  "items": [
    { "label": "Firefox", "exec": "firefox.exe", "hint": "ff" },
    { "label": "Edge", "exec": "msedge.exe" },
    { "label": "VS Code", "exec": "%LOCALAPPDATA%\\Programs\\Microsoft VS Code\\Code.exe", "hint": "vs" },
    { "label": "Terminal", "exec": "wt.exe" },
    { "label": """" & tr"Notepad" & """", "exec": "%SystemRoot%\\System32\\notepad.exe" },
    { "label": "Explorer", "exec": "%SystemRoot%\\explorer.exe" },
    { "label": """" & tr"Calculator" & """", "exec": "%SystemRoot%\\System32\\calc.exe" },
    { "label": "Paint", "exec": "%SystemRoot%\\System32\\mspaint.exe" },
    { "label": """" & tr"Task Manager" & """", "exec": "%SystemRoot%\\System32\\Taskmgr.exe" },
    { "label": """" & tr"Command Prompt" & """", "exec": "%SystemRoot%\\System32\\cmd.exe", "workdir": "%USERPROFILE%" },
    { "label": """" & tr"Settings" & """", "exec": "ms-settings:" }
  ]
}
"""

proc parseConfig*(text: string): Config =
  ## Raises JsonParsingError/ValueError on invalid input.
  let rootNode = parseJson(text)
  let settingsNode = rootNode{"settings"}
  result.hotkey = settingsNode{"hotkey"}.getStr("Alt+Space")
  result.language = settingsNode{"language"}.getStr("auto")
  result.columns = clamp(settingsNode{"columns"}.getInt(3), 1, 6)
  for itemIndex, itemNode in rootNode{"items"}.getElems:
    let exec = itemNode{"exec"}.getStr
    if exec.len == 0:
      result.warnings.add tr("entry $1: \"exec\" is missing", [$(itemIndex + 1)]); continue
    var hint = itemNode{"hint"}.getStr.toLowerAscii
    if hint.len > 0 and (hint.len != 2 or not hint.allCharsInSet({'a' .. 'z'})):
      result.warnings.add tr("entry $1: hint \"$2\" must consist of two letters", [$(itemIndex + 1), hint])
      hint = ""
    result.items.add Item(label: itemNode{"label"}.getStr(exec.extractFilename), exec: expandVars(exec),
                          args: expandVars(itemNode{"args"}.getStr), workdir: expandVars(itemNode{"workdir"}.getStr), hint: hint)
  if result.items.len == 0: raise newException(ValueError, tr("no valid entries in \"items\""))

proc configPath*(): string = programConfigPath("LaunchHint")

proc loadConfig*(): tuple[cfg: Config, error: string] = loadConfigOrDefaults(configPath(), defaultJson(), parseConfig)
