## launchhint.json: settings and program list. Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os, strutils]
import ../../core/config_util

type
  Item* = object
    label*, exec*, args*, workdir*: string
    hint*: string             ## fixed abbreviation (two letters) or ""
  Config* = object
    hotkey*: string
    columns*: int
    items*: seq[Item]
    warnings*: seq[string]

const DefaultJson* = """{
  "settings": {
    "hotkey": "Alt+Space",
    "columns": 3
  },
  "items": [
    { "label": "Firefox", "exec": "firefox.exe", "hint": "ff" },
    { "label": "Edge", "exec": "msedge.exe" },
    { "label": "VS Code", "exec": "code", "hint": "vs" },
    { "label": "Terminal", "exec": "wt.exe" },
    { "label": "Editor", "exec": "%SystemRoot%\\System32\\notepad.exe" },
    { "label": "Explorer", "exec": "%SystemRoot%\\explorer.exe" },
    { "label": "Rechner", "exec": "%SystemRoot%\\System32\\calc.exe" },
    { "label": "Paint", "exec": "%SystemRoot%\\System32\\mspaint.exe" },
    { "label": "Task-Manager", "exec": "%SystemRoot%\\System32\\Taskmgr.exe" },
    { "label": "Eingabeaufforderung", "exec": "%SystemRoot%\\System32\\cmd.exe", "workdir": "%USERPROFILE%" },
    { "label": "Einstellungen", "exec": "ms-settings:" }
  ]
}
"""

proc parseConfig*(text: string): Config =
  ## Raises JsonParsingError/ValueError on invalid input.
  let rootNode = parseJson(text)
  let settingsNode = rootNode{"settings"}
  result.hotkey = settingsNode{"hotkey"}.getStr("Alt+Space")
  result.columns = clamp(settingsNode{"columns"}.getInt(3), 1, 6)
  for itemIndex, itemNode in rootNode{"items"}.getElems:
    let exec = itemNode{"exec"}.getStr
    if exec.len == 0:
      result.warnings.add "Eintrag " & $(itemIndex + 1) & ": exec fehlt"; continue
    var hint = itemNode{"hint"}.getStr.toLowerAscii
    if hint.len > 0 and (hint.len != 2 or not hint.allCharsInSet({'a' .. 'z'})):
      result.warnings.add "Eintrag " & $(itemIndex + 1) & ": hint \"" & hint & "\" muss aus zwei Buchstaben bestehen"
      hint = ""
    result.items.add Item(label: itemNode{"label"}.getStr(exec.extractFilename), exec: expandVars(exec),
                          args: expandVars(itemNode{"args"}.getStr), workdir: expandVars(itemNode{"workdir"}.getStr), hint: hint)
  if result.items.len == 0: raise newException(ValueError, "keine gültigen Einträge in \"items\"")

proc configPath*(): string = appDataConfigPath("LaunchHint").parentDir / "launchhint.json"

proc loadConfig*(): tuple[cfg: Config, error: string] =
  ## Writes the sample file on first start; a broken file is left untouched (defaults + error text).
  let path = configPath()
  let loadResult = loadConfigFile(path, DefaultJson, parseConfig, proc (): Config = parseConfig(DefaultJson))
  result.cfg = loadResult.cfg
  case loadResult.err
  of leNone: discard
  of leCreateFailed: result.error = "Konnte " & path & " nicht anlegen: " & loadResult.msg
  of leBroken: result.error = path & ": " & loadResult.msg & "\nBeispielkonfiguration wird verwendet."
