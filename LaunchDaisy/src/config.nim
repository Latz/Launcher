## config.json laden/schreiben (make.md §5). Reine Logik ohne WinAPI – testbar.
import std/[json, os, strutils]

type
  Slot* = object
    label*, target*, args*, workdir*: string
    r*, g*, b*: float32
  Config* = object
    side*, hotkey*: string
    curve*, spacing*, half*, omega*: float
    slots*: seq[Slot]

const
  Palette = ["#F2BF40", "#4D4D57", "#408CF2", "#59BF73", "#E65959", "#BF66E6", "#F28C4D", "#E6D959"]
  DefaultHotkey* = "Alt+Space"

proc parseColor*(s: string, idx: int): (float32, float32, float32) =
  ## "#RRGGBB"; ungültig/leer → Palettenfarbe nach Index.
  var h = s.strip
  if not (h.len == 7 and h[0] == '#' and h[1 .. 6].allCharsInSet(HexDigits)): h = Palette[idx mod Palette.len]
  (parseHexInt(h[1 .. 2]).float32 / 255, parseHexInt(h[3 .. 4]).float32 / 255, parseHexInt(h[5 .. 6]).float32 / 255)

proc colorHex(r, g, b: float32): string =
  "#" & toHex(int(r * 255 + 0.5), 2) & toHex(int(g * 255 + 0.5), 2) & toHex(int(b * 255 + 0.5), 2)

proc parseHotkey*(s: string): (uint32, uint32) =
  ## "Alt+Space", "Ctrl+Shift+F9" → (Modifier-Maske für RegisterHotKey, Virtual-Key); (0, 0) wenn ungültig.
  ## Mindestens ein Modifier und genau eine Taste.
  var mods, vk: uint32
  for part in s.split('+'):
    let t = part.strip.toLowerAscii
    case t
    of "alt": mods = mods or 1
    of "ctrl", "strg": mods = mods or 2
    of "shift": mods = mods or 4
    of "win": mods = mods or 8
    of "space", "leertaste": (if vk != 0: return (0, 0); vk = 0x20)
    else:
      if vk != 0: return (0, 0)
      if t.len == 1 and t[0] in {'a' .. 'z', '0' .. '9'}: vk = ord(t[0].toUpperAscii).uint32
      elif t.len in 2 .. 3 and t[0] == 'f' and t[1 .. ^1].allCharsInSet(Digits) and parseInt(t[1 .. ^1]) in 1 .. 24:
        vk = 0x70'u32 + parseInt(t[1 .. ^1]).uint32 - 1
      else: return (0, 0)
  if mods == 0 or vk == 0: (0, 0) else: (mods, vk)

proc mkSlot(label, target: string, i: int, color = ""): Slot =
  let (r, g, b) = parseColor(color, i)
  Slot(label: label, target: target, r: r, g: g, b: b)

proc defaults*(): Config =
  result = Config(side: "auto", hotkey: DefaultHotkey, curve: 30, spacing: 64, half: 4.5, omega: 20)
  for (l, t) in [("Explorer", "explorer.exe"), ("Terminal", "cmd.exe"), ("Editor", "notepad.exe"),
                 ("Rechner", "calc.exe"), ("Paint", "mspaint.exe"), ("Task-Manager", "taskmgr.exe"),
                 ("Einstellungen", "ms-settings:"), ("Dienste", "services.msc")]:
    result.slots.add mkSlot(l, t, result.slots.len)

proc fromJson*(j: JsonNode): Config =
  ## Tolerant: fehlende/ungültige Werte fallen auf Standardwerte zurück; Slots ohne Ziel entfallen.
  result = defaults()
  let side = j{"side"}.getStr("auto")
  if side in ["left", "right", "auto"]: result.side = side
  let hk = j{"hotkey"}.getStr(DefaultHotkey)
  if parseHotkey(hk) != (0'u32, 0'u32): result.hotkey = hk
  result.curve = max(0.0, j{"curve_dip"}.getFloat(result.curve))
  result.spacing = max(16.0, j{"slot_spacing_dip"}.getFloat(result.spacing))
  result.half = max(1.0, j{"visible_half_slots"}.getFloat(result.half))
  result.omega = max(1.0, j{"spring_omega"}.getFloat(result.omega))
  if j{"slots"} != nil and j["slots"].kind == JArray:
    var sl: seq[Slot]
    for n in j["slots"]:
      let target = n{"target"}.getStr
      if target.len == 0: continue
      var s = mkSlot(n{"label"}.getStr(target), target, sl.len, n{"color"}.getStr)
      s.args = n{"args"}.getStr
      s.workdir = n{"workdir"}.getStr
      sl.add s
    if sl.len > 0: result.slots = sl

proc toJson*(c: Config): JsonNode =
  result = %*{"side": c.side, "hotkey": c.hotkey, "curve_dip": c.curve, "slot_spacing_dip": c.spacing,
              "visible_half_slots": c.half, "spring_omega": c.omega, "slots": []}
  for s in c.slots:
    result["slots"].add %*{"label": s.label, "target": s.target, "args": s.args, "workdir": s.workdir,
                           "color": colorHex(s.r, s.g, s.b)}

proc configPath*(): string =
  ## Neben der .exe, falls dort eine config.json liegt; sonst %APPDATA%\SideWheel\config.json.
  let local = getAppDir() / "config.json"
  if fileExists(local): local else: getEnv("APPDATA") / "SideWheel" / "config.json"

proc loadConfig*(path = configPath()): (Config, string) =
  ## Liefert (Konfiguration, Fehlertext). Legt beim ersten Start eine Standarddatei an;
  ## eine defekte Datei wird nie überschrieben.
  if not fileExists(path):
    result[0] = defaults()
    try:
      createDir(parentDir(path))
      writeFile(path, pretty(result[0].toJson) & "\n")
    except CatchableError as e: result[1] = "Standardkonfiguration nicht schreibbar: " & e.msg
    return
  try: result[0] = fromJson(parseFile(path))
  except CatchableError as e:
    result = (defaults(), path & ": " & e.msg)
