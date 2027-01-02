## launchpulse.json (settings) and usage.json (what was used how often). Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os]
import gettext_i18n
import ../../core/config_util
import pulse

useDomain "launchpulse"

export Theme

type
  Config* = object
    hotkey*: string
    maxBubbles*: int
    halfLifeHours*: float
    passiveTracking*: bool
    debounceMs*: int
    theme*: Theme
    language*: string                ## "en" or a language with a catalog, anything else = display language of Windows
    ignoreProcesses*: seq[string]    ## lowercase file names
    seedItems*: seq[UsageEntry]      ## fills the cluster while there is no usage data yet
    warnings*: seq[string]

proc defaultJson*(): string =
  ## The names of the sample programs are written in the active language; without "key" the first letter is used.
  """{
  "hotkey": "Alt+P",
  "maxBubbles": 24,
  "halfLifeHours": 168,
  "passiveTracking": true,
  "debounceMs": 800,
  "theme": "auto",
  "language": "auto",
  "ignoreProcesses": [
    "launchpulse.exe",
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
    { "path": "%SystemRoot%\\System32\\notepad.exe", "name": """" & tr"Notepad" & """" },
    { "path": "%SystemRoot%\\System32\\mspaint.exe", "name": "Paint", "key": "P" },
    { "path": "%SystemRoot%\\System32\\cmd.exe", "name": """" & tr"Command Prompt" & """", "key": "C" }
  ]
}
"""

proc parseConfig*(text: string): Config =
  ## Raises on invalid JSON. Missing keys get the defaults, numbers are clamped.
  let rootNode = parseJson(text)
  if rootNode.kind != JObject: raise newException(ValueError, tr("core", "Object expected"))
  result.hotkey = rootNode{"hotkey"}.getStr("Alt+P")
  result.maxBubbles = clamp(rootNode{"maxBubbles"}.getInt(24), 4, 40)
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

proc configPath*(): string = programConfigPath("LaunchPulse")
proc usagePath*(): string = configPath().parentDir / "usage.json"

proc loadConfig*(): tuple[cfg: Config, error: string] = loadConfigOrDefaults(configPath(), defaultJson(), parseConfig)
