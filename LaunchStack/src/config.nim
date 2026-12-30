## launchstack.json (settings) and history.json (the stack). Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os]
import ../../core/config_util
import stack

export Theme

type
  Config* = object
    hotkey*: string
    maxItems*: int
    debounceMs*: int
    theme*: Theme
    ignoreProcesses*: seq[string]    ## lowercase file names
    seedItems*: seq[StackEntry]      ## fills the stack while there is no history yet
    warnings*: seq[string]

const DefaultJson* = """{
  "hotkey": "Win+Alt+S",
  "maxItems": 6,
  "debounceMs": 500,
  "theme": "auto",
  "ignoreProcesses": [
    "launchstack.exe",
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
    { "path": "%SystemRoot%\\System32\\notepad.exe", "name": "Editor" }
  ]
}
"""

proc parseConfig*(text: string): Config =
  ## Raises on invalid JSON. Missing keys get the defaults, numbers are clamped.
  let rootNode = parseJson(text)
  if rootNode.kind != JObject: raise newException(ValueError, "Objekt erwartet")
  result.hotkey = rootNode{"hotkey"}.getStr("Win+Alt+S")
  result.maxItems = clamp(rootNode{"maxItems"}.getInt(6), 3, 10)
  result.debounceMs = clamp(rootNode{"debounceMs"}.getInt(500), 0, 10_000)
  result.theme = parseTheme(rootNode, result.warnings)
  result.ignoreProcesses = parseIgnoreList(rootNode, DefaultJson)
  result.seedItems = parseEntries(rootNode{"seedItems"})
  for seedItem in result.seedItems.mitems:
    seedItem.path = expandVars(seedItem.path)      # must equal the path observed later, otherwise it shows up twice
    seedItem.args = expandVars(seedItem.args)
    seedItem.workdir = expandVars(seedItem.workdir)

proc configPath*(): string = programConfigPath("LaunchStack")
proc historyPath(): string = configPath().parentDir / "history.json"

proc loadConfig*(): tuple[cfg: Config, error: string] = loadConfigOrDefaults(configPath(), DefaultJson, parseConfig)

proc loadHistory*(): seq[StackEntry] =
  ## A broken history is no reason to bother the user: start empty, keep a copy as history.json.broken.
  loadConfigFile(historyPath(), "[]", parseHistory, proc (): seq[StackEntry] = @[], backupBroken = true).cfg

proc saveHistory*(entries: seq[StackEntry]) =
  ## Losing one update (disk full, file locked) must not end the program; the next change writes again.
  try: saveTextAtomic(historyPath(), toJsonText(entries))
  except CatchableError: discard
