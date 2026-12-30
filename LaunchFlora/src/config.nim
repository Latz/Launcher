## launchflora.json (settings) and usage.json (what was used how often). Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os]
import ../../core/config_util
import flora

export Theme

type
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
  result.theme = parseTheme(rootNode, result.warnings)
  result.ignoreProcesses = parseIgnoreList(rootNode, DefaultJson)
  result.seedItems = parseEntries(rootNode{"seedItems"})
  for seedItem in result.seedItems.mitems:
    seedItem.path = expandVars(seedItem.path)      # must equal the path observed later, otherwise it shows up twice
    seedItem.args = expandVars(seedItem.args)
    seedItem.workdir = expandVars(seedItem.workdir)

proc configPath*(): string = programConfigPath("LaunchFlora")
proc usagePath*(): string = configPath().parentDir / "usage.json"

proc loadConfig*(): tuple[cfg: Config, error: string] = loadConfigOrDefaults(configPath(), DefaultJson, parseConfig)
