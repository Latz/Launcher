## launchleader.json: settings and key tree. Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os, sequtils, strutils]
import ../../core/config_util

type
  Node* = ref object
    key*: char                ## 'a'..'z', '0'..'9'
    label*: string
    exec*, args*, workdir*: string
    children*: seq[Node]      ## not empty = group
  Config* = object
    hotkey*: string
    delayMs*: int
    columns*: int
    root*: Node
    warnings*: seq[string]

const DefaultJson* = """{
  "settings": {
    "hotkey": "Alt+Space",
    "delay_ms": 400,
    "columns": 4
  },
  "tree": {
    "d": {
      "label": "Entwicklung",
      "children": {
        "c": { "label": "VS Code", "exec": "code" },
        "t": { "label": "Terminal", "exec": "wt.exe" },
        "g": { "label": "Git / Fork", "exec": "fork.exe" },
        "n": { "label": "Neovim", "exec": "nvim-qt.exe" }
      }
    },
    "b": {
      "label": "Browser",
      "children": {
        "e": { "label": "Edge", "exec": "msedge.exe" },
        "c": { "label": "Chrome", "exec": "chrome.exe" },
        "f": { "label": "Firefox", "exec": "firefox.exe" }
      }
    },
    "s": {
      "label": "System",
      "children": {
        "n": { "label": "Editor", "exec": "notepad.exe" },
        "c": { "label": "Rechner", "exec": "calc.exe" },
        "t": { "label": "Task-Manager", "exec": "taskmgr.exe" },
        "e": { "label": "Einstellungen", "exec": "ms-settings:" },
        "k": { "label": "Eingabeaufforderung", "exec": "cmd.exe", "workdir": "%USERPROFILE%" }
      }
    },
    "f": { "label": "Explorer", "exec": "explorer.exe" }
  }
}
"""

proc parseChildren(obj: JsonNode, path: string, warnings: var seq[string]): seq[Node] =
  ## Invalid entries are skipped with a warning; with a duplicate key the first wins.
  for key, entryNode in obj.pairs:
    let keyPath = path & key
    let lowerKey = key.toLowerAscii
    if lowerKey.len != 1 or lowerKey[0] notin {'a' .. 'z', '0' .. '9'}:
      warnings.add keyPath & ": Taste muss ein Buchstabe oder eine Ziffer sein"; continue
    if result.anyIt(it.key == lowerKey[0]):
      warnings.add keyPath & ": Taste doppelt"; continue
    if entryNode.kind != JObject:
      warnings.add keyPath & ": Objekt erwartet"; continue
    let node = Node(key: lowerKey[0], label: entryNode{"label"}.getStr, exec: expandVars(entryNode{"exec"}.getStr),
                    args: expandVars(entryNode{"args"}.getStr), workdir: expandVars(entryNode{"workdir"}.getStr))
    if entryNode{"children"} != nil and entryNode["children"].kind == JObject:
      node.children = parseChildren(entryNode["children"], keyPath & " > ", warnings)
      if node.children.len == 0:
        warnings.add keyPath & ": leere Gruppe"; continue
    elif node.exec.len == 0:
      warnings.add keyPath & ": weder exec noch children"; continue
    if node.label.len == 0: node.label = node.exec
    result.add node

proc parseConfig*(text: string): Config =
  ## Raises JsonParsingError/ValueError on invalid input.
  let rootNode = parseJson(text)
  let settingsNode = rootNode{"settings"}
  result.hotkey = settingsNode{"hotkey"}.getStr("Alt+Space")
  result.delayMs = max(0, settingsNode{"delay_ms"}.getInt(400))
  result.columns = clamp(settingsNode{"columns"}.getInt(4), 1, 6)
  if rootNode{"tree"} == nil or rootNode["tree"].kind != JObject: raise newException(ValueError, "\"tree\" fehlt")
  result.root = Node(label: "LEADER", children: parseChildren(rootNode["tree"], "", result.warnings))
  if result.root.children.len == 0: raise newException(ValueError, "keine gültigen Einträge in \"tree\"")

proc configPath*(): string = appDataConfigPath("LaunchLeader").parentDir / "launchleader.json"

proc loadConfig*(): tuple[cfg: Config, error: string] =
  ## Writes the sample file on first start; a broken file is left untouched (defaults + error text).
  let path = configPath()
  let loadResult = loadConfigFile(path, DefaultJson, parseConfig, proc (): Config = parseConfig(DefaultJson))
  result.cfg = loadResult.cfg
  case loadResult.err
  of leNone: discard
  of leCreateFailed: result.error = "Konnte " & path & " nicht anlegen: " & loadResult.msg
  of leBroken: result.error = path & ": " & loadResult.msg & "\nBeispielkonfiguration wird verwendet."
