## launchflora.json (settings) and usage.json (what was used how often). Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os, strutils]
import ../../core/config_util
import flora

type
  Theme* = enum themeAuto = "auto", themeLight = "light", themeDark = "dark"
  Config* = object
    hotkey*: string
    maxSprouts*: int
    halfLifeHours*: float
    passiveTracking*: bool
    debounceMs*: int
    theme*: Theme
    ignoreProcesses*: seq[string]    ## lowercase file names
    seedItems*: seq[UsageEntry]      ## fills the tree while there is no usage data yet
    warnings*: seq[string]

const DefaultJson* = """{
  "hotkey": "Alt+G",
  "maxSprouts": 18,
  "halfLifeHours": 168,
  "passiveTracking": true,
  "debounceMs": 800,
  "theme": "auto",
  "ignoreProcesses": [
    "launchflora.exe",
    "explorer.exe",
    "searchhost.exe",
    "searchapp.exe",
    "startmenuexperiencehost.exe",
    "shellexperiencehost.exe",
    "applicationframehost.exe",
    "textinputhost.exe",
    "lockapp.exe"
  ],
  "seedItems": [
    { "path": "%SystemRoot%\\System32\\cmd.exe", "name": "Eingabeaufforderung", "key": "C", "category": "dev" },
    { "path": "%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe", "name": "PowerShell", "key": "P", "category": "dev" },
    { "path": "%ProgramFiles(x86)%\\Microsoft\\Edge\\Application\\msedge.exe", "name": "Microsoft Edge", "key": "B", "category": "browser" },
    { "path": "%SystemRoot%\\System32\\notepad.exe", "name": "Editor", "key": "E", "category": "docs" },
    { "path": "%ProgramFiles%\\Windows NT\\Accessories\\wordpad.exe", "name": "WordPad", "key": "W", "category": "docs" },
    { "path": "%SystemRoot%\\System32\\charmap.exe", "name": "Zeichentabelle", "key": "Z", "category": "docs" },
    { "path": "%SystemRoot%\\System32\\mspaint.exe", "name": "Paint", "key": "M", "category": "media" },
    { "path": "%SystemRoot%\\System32\\SnippingTool.exe", "name": "Snipping Tool", "key": "S", "category": "media" },
    { "path": "%SystemRoot%\\System32\\Taskmgr.exe", "name": "Task-Manager", "key": "T", "category": "system" },
    { "path": "%SystemRoot%\\System32\\mstsc.exe", "name": "Remotedesktop", "key": "R", "category": "system" },
    { "path": "%SystemRoot%\\System32\\msinfo32.exe", "name": "Systeminformationen", "key": "I", "category": "system" }
  ]
}
"""

proc parseConfig*(text: string): Config =
  ## Raises on invalid JSON. Missing keys get the defaults, numbers are clamped.
  let rootNode = parseJson(text)
  if rootNode.kind != JObject: raise newException(ValueError, "Objekt erwartet")
  result.hotkey = rootNode{"hotkey"}.getStr("Alt+G")
  result.maxSprouts = clamp(rootNode{"maxSprouts"}.getInt(18), 4, 40)
  result.halfLifeHours = clamp(rootNode{"halfLifeHours"}.getFloat(168), 1.0, 87_600.0)     # up to ten years
  result.passiveTracking = rootNode{"passiveTracking"}.getBool(true)
  result.debounceMs = clamp(rootNode{"debounceMs"}.getInt(800), 0, 10_000)
  let themeName = rootNode{"theme"}.getStr("auto")
  try: result.theme = parseEnum[Theme](themeName)
  except ValueError: result.warnings.add "theme \"" & themeName & "\" ist unbekannt (auto, light, dark)"
  let ignoreNode = if rootNode.hasKey("ignoreProcesses"): rootNode["ignoreProcesses"]
                   else: parseJson(DefaultJson)["ignoreProcesses"]
  for processNode in ignoreNode.getElems: result.ignoreProcesses.add processNode.getStr.toLowerAscii
  result.seedItems = parseEntries(rootNode{"seedItems"})
  for seedItem in result.seedItems.mitems:
    seedItem.path = expandVars(seedItem.path)      # must equal the path observed later, otherwise it shows up twice
    seedItem.args = expandVars(seedItem.args)
    seedItem.workdir = expandVars(seedItem.workdir)

proc configPath*(): string = appDataConfigPath("LaunchFlora").parentDir / "launchflora.json"
proc usagePath*(): string = configPath().parentDir / "usage.json"

proc loadConfig*(): tuple[cfg: Config, error: string] =
  ## Writes the defaults on first start; a broken file is left untouched (defaults + error text).
  let path = configPath()
  let loadResult = loadConfigFile(path, DefaultJson, parseConfig, proc (): Config = parseConfig(DefaultJson))
  result.cfg = loadResult.cfg
  case loadResult.err
  of leNone: discard
  of leCreateFailed: result.error = "Konnte " & path & " nicht anlegen: " & loadResult.msg
  of leBroken: result.error = path & ": " & loadResult.msg & "\nStandardwerte werden verwendet."

proc loadUsage*(): seq[UsageEntry] =
  ## Broken usage data is no reason to bother the user: start empty, keep a copy as usage.json.broken.
  loadConfigFile(usagePath(), "[]", parseUsage, proc (): seq[UsageEntry] = @[], backupBroken = true).cfg

proc saveUsage*(entries: seq[UsageEntry]) =
  ## Losing one update (disk full, file locked) must not end the program; the next change writes again.
  try: saveTextAtomic(usagePath(), toJsonText(entries))
  except CatchableError: discard
