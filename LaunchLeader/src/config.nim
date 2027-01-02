## launchleader.json: settings and key tree. Pure Nim (no Win32), tested in tests/tconfig.nim.
import std/[json, os, sequtils, strutils]
import gettext_i18n
import ../../core/config_util

useDomain "launchleader"

type
  Node* = ref object
    key*: char                ## 'a'..'z', '0'..'9'
    label*: string
    exec*, args*, workdir*: string
    children*: seq[Node]      ## not empty = group
  Config* = object
    hotkey*: string
    language*: string       ## "en" or a language with a catalog, anything else = display language of Windows
    delayMs*: int
    columns*: int
    root*: Node
    warnings*: seq[string]

proc defaultJson*(): string =
  ## Labels in the active language.
  """{
  "settings": {
    "hotkey": "Alt+Space",
    "language": "auto",
    "delay_ms": 400,
    "columns": 4
  },
  "tree": {
    "d": {
      "label": """" & tr"Coding" & """",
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
        "n": { "label": """" & tr"Notepad" & """", "exec": "notepad.exe" },
        "c": { "label": """" & tr"Calculator" & """", "exec": "calc.exe" },
        "t": { "label": """" & tr"Task Manager" & """", "exec": "taskmgr.exe" },
        "e": { "label": """" & tr"Settings" & """", "exec": "ms-settings:" },
        "k": { "label": """" & tr"Console" & """", "exec": "cmd.exe", "workdir": "%USERPROFILE%" }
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
      warnings.add tr("$1: the key must be a letter or a digit", [keyPath]); continue
    if result.anyIt(it.key == lowerKey[0]):
      warnings.add tr("$1: key used twice", [keyPath]); continue
    if entryNode.kind != JObject:
      warnings.add tr("$1: object expected", [keyPath]); continue
    let node = Node(key: lowerKey[0], label: entryNode{"label"}.getStr, exec: expandVars(entryNode{"exec"}.getStr),
                    args: expandVars(entryNode{"args"}.getStr), workdir: expandVars(entryNode{"workdir"}.getStr))
    if entryNode{"children"} != nil and entryNode["children"].kind == JObject:
      node.children = parseChildren(entryNode["children"], keyPath & " > ", warnings)
      if node.children.len == 0:
        warnings.add tr("$1: empty group", [keyPath]); continue
    elif node.exec.len == 0:
      warnings.add tr("$1: neither \"exec\" nor \"children\"", [keyPath]); continue
    if node.label.len == 0: node.label = node.exec
    result.add node

proc parseConfig*(text: string): Config =
  ## Raises JsonParsingError/ValueError on invalid input.
  let rootNode = parseJson(text)
  let settingsNode = rootNode{"settings"}
  result.hotkey = settingsNode{"hotkey"}.getStr("Alt+Space")
  result.language = settingsNode{"language"}.getStr("auto")
  result.delayMs = max(0, settingsNode{"delay_ms"}.getInt(400))
  result.columns = clamp(settingsNode{"columns"}.getInt(4), 1, 6)
  if rootNode{"tree"} == nil or rootNode["tree"].kind != JObject: raise newException(ValueError, tr("\"tree\" is missing"))
  result.root = Node(label: "LEADER", children: parseChildren(rootNode["tree"], "", result.warnings))
  if result.root.children.len == 0: raise newException(ValueError, tr("no valid entries in \"tree\""))

proc configPath*(): string = programConfigPath("LaunchLeader")

proc loadConfig*(): tuple[cfg: Config, error: string] = loadConfigOrDefaults(configPath(), defaultJson(), parseConfig)
