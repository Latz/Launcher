## launchribbon.json: settings and the apps on the ribbon. Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os, strutils]
import gettext_i18n
import ../../core/config_util

useDomain "launchribbon"

export Theme

type
  App* = object
    name*, path*, args*, workdir*: string
    shortcut*: char                  ## '0'..'9', 'A'..'Z'; '\0' = none left
  Config* = object
    hotkey*: string
    theme*: Theme
    language*: string       ## "en" or a language with a catalog, anything else = display language of Windows
    maxVisibleItems*: int
    liftAmount*, waveRadius*: float
    closeOnLaunch*: bool
    apps*: seq[App]
    warnings*: seq[string]

const ShortcutOrder = "1234567890ABCDEFGHIJKLMNOPQRSTUVWXYZ"

proc defaultJson*(): string =
  ## Only programs every Windows has. Names in the active language.
  """{
  "hotkey": "Alt+R",
  "theme": "auto",
  "language": "auto",
  "maxVisibleItems": 10,
  "liftAmount": 25,
  "waveRadius": 120,
  "closeOnLaunch": true,
  "apps": [
    { "name": "Edge", "path": "msedge.exe" },
    { "name": "Explorer", "path": "%SystemRoot%\\explorer.exe" },
    { "name": "PowerShell", "path": "%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe", "workdir": "%USERPROFILE%" },
    { "name": """" & tr"Notepad" & """", "path": "%SystemRoot%\\System32\\notepad.exe" },
    { "name": "Downloads", "path": "%USERPROFILE%\\Downloads" },
    { "name": """" & tr"Calculator" & """", "path": "shell:AppsFolder\\Microsoft.WindowsCalculator_8wekyb3d8bbwe!App" },
    { "name": """" & tr"Settings" & """", "path": "ms-settings:" },
    { "name": """" & tr"Task Manager" & """", "path": "%SystemRoot%\\System32\\taskmgr.exe" },
    { "name": """" & tr"Console" & """", "path": "%SystemRoot%\\System32\\cmd.exe", "workdir": "%USERPROFILE%" },
    { "name": "Paint", "path": "mspaint.exe" }
  ]
}
"""

proc parseApps(appsNode: JsonNode, warnings: var seq[string]): seq[App] =
  ## Broken entries are skipped with a warning, the others survive.
  if appsNode == nil: return
  if appsNode.kind != JArray:
    warnings.add tr("\"apps\": list expected")
    return
  var usedShortcuts: set[char]
  for position, appNode in appsNode.elems:
    let number = $(position + 1)
    if appNode.kind != JObject:
      warnings.add tr("apps, entry $1: object expected", [number]); continue
    let path = expandVars(appNode{"path"}.getStr)
    if path.len == 0:
      warnings.add tr("apps, entry $1: \"path\" is missing", [number]); continue
    var app = App(name: appNode{"name"}.getStr(path.splitFile.name), path: path, args: expandVars(appNode{"args"}.getStr),
                  workdir: expandVars(appNode{"workdir"}.getStr))
    let shortcutNode = appNode{"shortcut"}
    if shortcutNode != nil and shortcutNode.kind != JNull:
      let shortcut = (if shortcutNode.kind == JInt: $shortcutNode.getInt else: shortcutNode.getStr).toUpperAscii
      if shortcut.len != 1 or shortcut[0] notin ShortcutOrder: warnings.add tr("apps, entry $1: \"shortcut\" must be 0 to 9 or A to Z", [number])
      elif shortcut[0] in usedShortcuts: warnings.add tr("apps, entry $1: \"shortcut\" $2 is used twice", [number, shortcut])
      else:
        app.shortcut = shortcut[0]
        usedShortcuts.incl app.shortcut
    result.add app
  # Whoever has no key of their own gets the next free one.
  var nextShortcut = 0
  for app in result.mitems:
    if app.shortcut != '\0': continue
    while nextShortcut < ShortcutOrder.len and ShortcutOrder[nextShortcut] in usedShortcuts: inc nextShortcut
    if nextShortcut == ShortcutOrder.len: break
    app.shortcut = ShortcutOrder[nextShortcut]
    usedShortcuts.incl app.shortcut

proc parseConfig*(text: string): Config =
  ## Raises on invalid JSON. Missing settings get the defaults, numbers are limited to what can be drawn.
  let rootNode = parseJson(text)
  if rootNode.kind != JObject: raise newException(ValueError, tr("core", "Object expected"))
  result.hotkey = rootNode{"hotkey"}.getStr("Alt+R")
  result.theme = parseTheme(rootNode, result.warnings)
  result.language = rootNode{"language"}.getStr("auto")
  result.maxVisibleItems = clamp(rootNode{"maxVisibleItems"}.getInt(10), 3, 20)
  result.liftAmount = clamp(rootNode{"liftAmount"}.getFloat(25), 0.0, 60.0)
  result.waveRadius = clamp(rootNode{"waveRadius"}.getFloat(120), 40.0, 400.0)
  result.closeOnLaunch = rootNode{"closeOnLaunch"}.getBool(true)
  result.apps = parseApps(rootNode{"apps"}, result.warnings)

proc configPath*(): string = programConfigPath("LaunchRibbon")

proc loadConfig*(): tuple[cfg: Config, error: string] = loadConfigOrDefaults(configPath(), defaultJson(), parseConfig)
