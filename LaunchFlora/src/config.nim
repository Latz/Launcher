## launchflora.json (settings) and usage.json (what was used how often). Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os]
import gettext_i18n
import ../../core/config_util
import flora

useDomain "launchflora"

export Theme

type
  Config* = object
    hotkey*: string
    maxSprouts*: int
    halfLifeHours*: float
    passiveTracking*: bool
    debounceMs*: int
    theme*: Theme
    language*: string       ## "en" or a language with a catalog, anything else = display language of Windows
    ignoreProcesses*: seq[string]    ## lowercase file names
    seedItems*: seq[UsageEntry]      ## fills the tree while there is no usage data yet
    warnings*: seq[string]

proc defaultJson*(): string =
  ## Names in the active language. Entries without "key" get a letter of their name.
  """{
  "hotkey": "Alt+G",
  "maxSprouts": 18,
  "halfLifeHours": 168,
  "passiveTracking": true,
  "debounceMs": 800,
  "theme": "auto",
  "language": "auto",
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
    { "path": "%SystemRoot%\\System32\\cmd.exe", "name": """" & tr"Command Prompt" & """", "key": "C", "category": "dev" },
    { "path": "%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe", "name": "PowerShell", "key": "P", "category": "dev" },
    { "path": "%ProgramFiles(x86)%\\Microsoft\\Edge\\Application\\msedge.exe", "name": "Microsoft Edge", "key": "B", "category": "browser" },
    { "path": "%SystemRoot%\\System32\\notepad.exe", "name": """" & tr"Notepad" & """", "category": "docs" },
    { "path": "%ProgramFiles%\\Windows NT\\Accessories\\wordpad.exe", "name": "WordPad", "key": "W", "category": "docs" },
    { "path": "%SystemRoot%\\System32\\charmap.exe", "name": """" & tr"Character Map" & """", "category": "docs" },
    { "path": "%SystemRoot%\\System32\\mspaint.exe", "name": "Paint", "key": "M", "category": "media" },
    { "path": "%SystemRoot%\\System32\\SnippingTool.exe", "name": "Snipping Tool", "key": "S", "category": "media" },
    { "path": "%SystemRoot%\\System32\\Taskmgr.exe", "name": """" & tr"Task Manager" & """", "key": "T", "category": "system" },
    { "path": "%SystemRoot%\\System32\\mstsc.exe", "name": """" & tr"Remote Desktop" & """", "key": "R", "category": "system" },
    { "path": "%SystemRoot%\\System32\\msinfo32.exe", "name": """" & tr"System Information" & """", "key": "I", "category": "system" }
  ]
}
"""

proc parseConfig*(text: string): Config =
  ## Raises on invalid JSON. Missing keys get the defaults, numbers are clamped.
  let rootNode = parseJson(text)
  if rootNode.kind != JObject: raise newException(ValueError, tr("core", "Object expected"))
  result.hotkey = rootNode{"hotkey"}.getStr("Alt+G")
  result.maxSprouts = clamp(rootNode{"maxSprouts"}.getInt(18), 4, 40)
  result.halfLifeHours = clamp(rootNode{"halfLifeHours"}.getFloat(168), 1.0, 87_600.0)     # up to ten years
  result.passiveTracking = rootNode{"passiveTracking"}.getBool(true)
  result.debounceMs = clamp(rootNode{"debounceMs"}.getInt(800), 0, 10_000)
  result.theme = parseTheme(rootNode, result.warnings)
  result.language = rootNode{"language"}.getStr("auto")
  result.ignoreProcesses = parseIgnoreList(rootNode, defaultJson())
  result.seedItems = parseEntries(rootNode{"seedItems"})
  for seedItem in result.seedItems.mitems:
    seedItem.path = expandVars(seedItem.path)      # must equal the path observed later, otherwise it shows up twice
    seedItem.args = expandVars(seedItem.args)
    seedItem.workdir = expandVars(seedItem.workdir)

proc configPath*(): string = programConfigPath("LaunchFlora")
proc usagePath*(): string = configPath().parentDir / "usage.json"

proc loadConfig*(): tuple[cfg: Config, error: string] = loadConfigOrDefaults(configPath(), defaultJson(), parseConfig)
