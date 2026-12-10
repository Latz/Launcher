## config.json: Laden, Defaults, Hotkey-Parser und Tastensuche. Ohne Win32 → testbar.
import std/[json, os, strutils, unicode]

type
  AnimMode* = enum ripple = "ripple", lissajous = "lissajous", particles = "particles"
  Binding* = object
    key*: string          # genau ein Zeichen (UTF-8); bei case_sensitive=false klein
    label*, target*, args*: string
    color*: uint32        # 0xRRGGBB
  Config* = object
    hotkey*: string
    hotMods*, hotVk*: uint32
    animation*: AnimMode
    caseSensitive*, openAtCursor*: bool
    outroMs*: int
    bindings*: seq[Binding]

const
  ModAlt* = 1'u32
  ModCtrl* = 2'u32
  ModShift* = 4'u32
  ModWin* = 8'u32
  DefaultColor = 0x88C0D0'u32
  DefaultJson* = """{
  "hotkey": "Alt+Space",
  "animation": "ripple",
  "case_sensitive": false,
  "open_at_cursor": false,
  "outro_duration_ms": 180,
  "bindings": {
    "e": { "label": "Explorer", "target": "explorer.exe", "args": "", "color": "#5E81AC" },
    "t": { "label": "Terminal", "target": "wt.exe", "args": "", "color": "#A3BE8C" },
    "c": { "label": "Eingabeaufforderung", "target": "cmd.exe", "args": "", "color": "#4C566A" },
    "p": { "label": "PowerShell", "target": "powershell.exe", "args": "", "color": "#5E81AC" },
    "n": { "label": "Notepad", "target": "notepad.exe", "args": "", "color": "#EBCB8B" },
    "s": { "label": "Einstellungen", "target": "ms-settings:", "args": "", "color": "#88C0D0" },
    "1": { "label": "Rechner", "target": "calc.exe", "args": "", "color": "#B48EAD" }
  }
}
"""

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
      else: raise newException(ValueError, "Unbekannter Modifier im Hotkey: " & raw.strip)
    elif p.len == 1 and p[0] in {'a'..'z', '0'..'9'}:
      result.vk = p.toUpperAscii[0].uint32
    elif p.len in 2..3 and p[0] == 'f' and p[1..^1].allCharsInSet(Digits) and p[1..^1].parseInt in 1..24:
      result.vk = 0x6F'u32 + p[1..^1].parseInt.uint32
    else:
      case p
      of "space", "leertaste": result.vk = 0x20
      of "tab": result.vk = 0x09
      of "enter": result.vk = 0x0D
      else: raise newException(ValueError, "Unbekannte Taste im Hotkey: " & raw.strip)
  if result.mods == 0: raise newException(ValueError, "Hotkey braucht mindestens einen Modifier: " & s)

proc parseColor*(s: string): uint32 =
  let h = s.strip
  if h.len != 7 or h[0] != '#': raise newException(ValueError, "Farbe muss #RRGGBB sein: " & s)
  fromHex[uint32](h[1..^1])

proc norm(c: Config, s: string): string =
  if c.caseSensitive: s else: unicode.toLower(s)

proc find*(c: Config, key: string): int =
  let k = c.norm(key)
  for i, b in c.bindings:
    if b.key == k: return i
  -1

proc parseConfig*(text: string): Config =
  let j = parseJson(text)
  if j.kind != JObject: raise newException(ValueError, "config.json muss ein JSON-Objekt sein")
  result.hotkey = j{"hotkey"}.getStr("Alt+Space")
  (result.hotMods, result.hotVk) = parseHotkey(result.hotkey)
  let anim = j{"animation"}.getStr("ripple")
  try: result.animation = parseEnum[AnimMode](anim)
  except ValueError: raise newException(ValueError, "Unbekannter Animationsmodus: " & anim)
  result.caseSensitive = j{"case_sensitive"}.getBool(false)
  result.openAtCursor = j{"open_at_cursor"}.getBool(false)
  result.outroMs = clamp(j{"outro_duration_ms"}.getInt(180), 60, 2000)
  let bs = j{"bindings"}
  if bs != nil and bs.kind != JObject: raise newException(ValueError, "\"bindings\" muss ein Objekt sein")
  for key, b in (if bs == nil: newJObject() else: bs).pairs:
    if key.runeLen != 1: raise newException(ValueError, "Taste muss genau ein Zeichen sein: \"" & key & "\"")
    if result.find(key) >= 0: raise newException(ValueError, "Taste doppelt belegt: \"" & key & "\"")
    let target = b{"target"}.getStr
    if target.len == 0: raise newException(ValueError, "Taste \"" & key & "\": \"target\" fehlt")
    let col = b{"color"}.getStr
    result.bindings.add Binding(
      key: result.norm(key),
      label: b{"label"}.getStr(splitFile(target).name),
      target: target,
      args: b{"args"}.getStr,
      color: if col.len == 0: DefaultColor else: parseColor(col))

proc configPath*(): string =
  ## Portabel, wenn neben der Exe eine config.json liegt, sonst %APPDATA%\KineticLauncher.
  result = getAppDir() / "config.json"
  if not fileExists(result):
    result = getEnv("APPDATA") / "KineticLauncher" / "config.json"

proc loadConfig*(path: string): Config =
  if not fileExists(path):
    createDir(parentDir(path))
    writeFile(path, DefaultJson)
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

const Palette = ["#5E81AC", "#A3BE8C", "#EBCB8B", "#B48EAD", "#D08770", "#88C0D0", "#BF616A"]

proc withBinding*(text, key, label, target: string): string =
  ## config.json-Text um eine Belegung ergänzen (übrige Einträge bleiben erhalten).
  let j = parseJson(text)
  if j{"bindings"} == nil: j["bindings"] = newJObject()
  let n = j["bindings"].len
  j["bindings"][key] = %*{"label": label, "target": target, "args": "", "color": Palette[n mod Palette.len]}
  discard parseConfig($j)   # nichts Ungültiges speichern (z. B. doppelte Taste)
  j.pretty & "\n"

proc withAnimation*(text: string, mode: AnimMode): string =
  let j = parseJson(text)
  j["animation"] = %($mode)
  j.pretty & "\n"

proc colorHex*(c: uint32): string = "#" & toHex(c and 0xFFFFFF, 6)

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
    if bs.hasKey(b.key): raise newException(ValueError, "Taste doppelt belegt: \"" & b.key & "\"")
    bs[b.key] = %*{"label": b.label, "target": b.target, "args": b.args, "color": colorHex(b.color)}
  j["bindings"] = bs
  result = j.pretty & "\n"
  discard parseConfig(result)
