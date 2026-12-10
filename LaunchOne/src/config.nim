## config.json: Laden, Defaults, Hotkey-Parser und Tastensuche. Ohne Win32 → testbar.
import std/[json, os, strutils, unicode]
import i18n

type
  AnimMode* = enum ripple = "ripple", lissajous = "lissajous", particles = "particles"
  ThemeMode* = enum tmSystem = "system", tmDark = "dark", tmLight = "light"
  Binding* = object
    key*: string          # genau ein Zeichen (UTF-8); bei case_sensitive=false klein
    label*, target*, args*: string
  Config* = object
    hotkey*: string
    hotMods*, hotVk*: uint32
    animation*: AnimMode
    theme*: ThemeMode     # nur über withTheme geschrieben, renderConfig lässt den Wert in Ruhe
    caseSensitive*, openAtCursor*: bool
    outroMs*: int
    bindings*: seq[Binding]

const
  ModAlt* = 1'u32
  ModCtrl* = 2'u32
  ModShift* = 4'u32
  ModWin* = 8'u32

proc defaultJson*(): string =
  ## Erstbelegung in der aktuellen Sprache.
  """{
  "hotkey": "Alt+Space",
  "animation": "ripple",
  "theme": "system",
  "case_sensitive": false,
  "open_at_cursor": false,
  "outro_duration_ms": 180,
  "bindings": {
    "e": { "label": "Explorer", "target": "explorer.exe", "args": "" },
    "t": { "label": "Terminal", "target": "wt.exe", "args": "" },
    "c": { "label": "$1", "target": "cmd.exe", "args": "" },
    "p": { "label": "PowerShell", "target": "powershell.exe", "args": "" },
    "n": { "label": "Notepad", "target": "notepad.exe", "args": "" },
    "s": { "label": "$2", "target": "ms-settings:", "args": "" },
    "1": { "label": "$3", "target": "calc.exe", "args": "" }
  }
}
""" % [tr(mDefCmd), tr(mDefSettings), tr(mDefCalc)]

proc parseHotkey*(s: string): tuple[mods, vk: uint32] =
  ## "Alt+Space", "Ctrl+Shift+K", "Win+F2" → RegisterHotKey-Modifier + virtueller Tastencode.
  let parts = s.split('+')
  for i, raw in parts:
    let p = raw.strip.toLowerAscii
    if i < parts.high:
      case p
      of "alt": result.mods = result.mods or ModAlt
      of "ctrl", "control", "strg": result.mods = result.mods or ModCtrl
      of "shift": result.mods = result.mods or ModShift
      of "win": result.mods = result.mods or ModWin
      else: raise newException(ValueError, tr(mErrModifier, raw.strip))
    elif p.len == 1 and p[0] in {'a'..'z', '0'..'9'}:
      result.vk = p.toUpperAscii[0].uint32
    elif p.len in 2..3 and p[0] == 'f' and p[1..^1].allCharsInSet(Digits) and p[1..^1].parseInt in 1..24:
      result.vk = 0x6F'u32 + p[1..^1].parseInt.uint32
    else:
      case p
      of "space", "leertaste": result.vk = 0x20
      of "tab": result.vk = 0x09
      of "enter": result.vk = 0x0D
      else: raise newException(ValueError, tr(mErrHotkeyKey, raw.strip))
  if result.mods == 0: raise newException(ValueError, tr(mErrNoModifier, s))

proc norm(c: Config, s: string): string =
  if c.caseSensitive: s else: unicode.toLower(s)

proc find*(c: Config, key: string): int =
  let k = c.norm(key)
  for i, b in c.bindings:
    if b.key == k: return i
  -1

proc parseConfig*(text: string): Config =
  let j = parseJson(text)
  if j.kind != JObject: raise newException(ValueError, tr(mErrNotObject))
  result.hotkey = j{"hotkey"}.getStr("Alt+Space")
  (result.hotMods, result.hotVk) = parseHotkey(result.hotkey)
  let anim = j{"animation"}.getStr("ripple")
  try: result.animation = parseEnum[AnimMode](anim)
  except ValueError: raise newException(ValueError, tr(mErrAnim, anim))
  let th = j{"theme"}.getStr("system")
  try: result.theme = parseEnum[ThemeMode](th)
  except ValueError: raise newException(ValueError, tr(mErrTheme, th))
  result.caseSensitive = j{"case_sensitive"}.getBool(false)
  result.openAtCursor = j{"open_at_cursor"}.getBool(false)
  result.outroMs = clamp(j{"outro_duration_ms"}.getInt(180), 60, 2000)
  let bs = j{"bindings"}
  if bs != nil and bs.kind != JObject: raise newException(ValueError, tr(mErrBindingsObj))
  for key, b in (if bs == nil: newJObject() else: bs).pairs:
    if key.runeLen != 1: raise newException(ValueError, tr(mErrKeyLen, key))
    if result.find(key) >= 0: raise newException(ValueError, tr(mErrKeyDup, key))
    let target = b{"target"}.getStr
    if target.len == 0: raise newException(ValueError, tr(mErrNoTarget, key))
    result.bindings.add Binding(
      key: result.norm(key),
      label: b{"label"}.getStr(splitFile(target).name),
      target: target,
      args: b{"args"}.getStr)   # ein altes "color" wird ignoriert

proc configPath*(): string =
  ## Portabel, wenn neben der Exe eine config.json liegt, sonst %APPDATA%\KineticLauncher.
  result = getAppDir() / "config.json"
  if not fileExists(result):
    result = getEnv("APPDATA") / "KineticLauncher" / "config.json"

proc loadConfig*(path: string): Config =
  if not fileExists(path):
    createDir(parentDir(path))
    writeFile(path, defaultJson())
  parseConfig(readFile(path))

proc lookup*(c: Config, full, base: string, shift: bool): tuple[idx: int, keepOpen: bool] =
  ## `full` = getipptes Zeichen, `base` = dieselbe Taste ohne Umschalt.
  ## Umschalt bedeutet "offen lassen", sofern es nicht schon für das Zeichen selbst gebraucht wurde
  ## (z. B. "T" bei case_sensitive oder "!" auf Umschalt+1).
  let i = c.find(full)
  if i >= 0: return (i, shift and c.norm(full) == c.norm(base))
  if shift and base.len > 0:
    let j = c.find(base)
    if j >= 0: return (j, true)
  (-1, false)

proc displayKey*(c: Config, b: Binding): string =
  if c.caseSensitive: b.key else: unicode.toUpper(b.key)


proc withBinding*(text, key, label, target: string): string =
  ## config.json-Text um eine Belegung ergänzen (übrige Einträge bleiben erhalten).
  let j = parseJson(text)
  if j{"bindings"} == nil: j["bindings"] = newJObject()
  j["bindings"][key] = %*{"label": label, "target": target, "args": ""}
  discard parseConfig($j)   # nichts Ungültiges speichern (z. B. doppelte Taste)
  j.pretty & "\n"

proc withTheme*(text: string, m: ThemeMode): string =
  ## config.json-Text mit neuem "theme" (übrige Einträge bleiben erhalten).
  let j = parseJson(text)
  j["theme"] = %($m)
  result = j.pretty & "\n"
  discard parseConfig(result)

proc renderConfig*(base: string, c: Config): string =
  ## Ganze Konfiguration als config.json-Text; unbekannte Felder aus `base` bleiben erhalten.
  ## Wirft ValueError (deutsche Meldung), wenn das Ergebnis ungültig wäre.
  var j = try: parseJson(base) except CatchableError: newJObject()
  if j.kind != JObject: j = newJObject()
  j["hotkey"] = %c.hotkey
  j["animation"] = %($c.animation)
  j["case_sensitive"] = %c.caseSensitive
  j["open_at_cursor"] = %c.openAtCursor
  j["outro_duration_ms"] = %c.outroMs
  let bs = newJObject()
  for b in c.bindings:
    if bs.hasKey(b.key): raise newException(ValueError, tr(mErrKeyDup, b.key))
    bs[b.key] = %*{"label": b.label, "target": b.target, "args": b.args}
  j["bindings"] = bs
  result = j.pretty & "\n"
  discard parseConfig(result)
