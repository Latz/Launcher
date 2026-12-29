## launchpulse.json (settings) and usage.json (what was used how often). Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os, strutils]
import ../../core/config_util
import pulse

type
  Theme* = enum themeAuto = "auto", themeLight = "light", themeDark = "dark"
  Config* = object
    hotkey*: string
    maxBubbles*: int
    halfLifeHours*: float
    passiveTracking*: bool
    debounceMs*: int
    theme*: Theme
    ignoreProcesses*: seq[string]    ## lowercase file names
    seedItems*: seq[UsageEntry]      ## fills the cluster while there is no usage data yet
    warnings*: seq[string]

const DefaultJson* = """{
  "hotkey": "Alt+P",
  "maxBubbles": 24,
  "halfLifeHours": 168,
  "passiveTracking": true,
  "debounceMs": 800,
  "theme": "auto",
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
    { "path": "%SystemRoot%\\System32\\notepad.exe", "name": "Editor", "key": "E" },
    { "path": "%SystemRoot%\\System32\\mspaint.exe", "name": "Paint", "key": "P" },
    { "path": "%SystemRoot%\\System32\\cmd.exe", "name": "Eingabeaufforderung", "key": "C" }
  ]
}
"""

proc parseConfig*(text: string): Config =
  ## Raises on invalid JSON. Missing keys get the defaults, numbers are clamped.
  let rootNode = parseJson(text)
  if rootNode.kind != JObject: raise newException(ValueError, "Objekt erwartet")
  result.hotkey = rootNode{"hotkey"}.getStr("Alt+P")
  result.maxBubbles = clamp(rootNode{"maxBubbles"}.getInt(24), 4, 40)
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

proc configPath*(): string = appDataConfigPath("LaunchPulse").parentDir / "launchpulse.json"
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
