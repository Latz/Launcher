## config.json laden/schreiben (make.md §5). Reine Logik ohne WinAPI – testbar.
import std/[json, os, strutils]
import gettext_i18n
import ../../core/config_util
import ../../core/hotkey as hkcore

useDomain "launchwheel"

type
  Slot* = object
    label*, target*, args*, workdir*: string
    r*, g*, b*: float32
  Config* = object
    side*, hotkey*: string
    language*: string   ## "en" or a language with a catalog, anything else = display language of Windows
    curve*, spacing*, half*, omega*: float
    slots*: seq[Slot]

const
  Palette = ["#F2BF40", "#4D4D57", "#408CF2", "#59BF73", "#E65959", "#BF66E6", "#F28C4D", "#E6D959"]
  DefaultHotkey* = "Alt+Space"

proc parseColor*(s: string, idx: int): (float32, float32, float32) =
  ## "#RRGGBB"; ungültig/leer → Palettenfarbe nach Index.
  var c = parseHexColor(s)
  if c < 0: c = parseHexColor(Palette[idx mod Palette.len])
  (((c shr 16) and 255).float32 / 255, ((c shr 8) and 255).float32 / 255, (c and 255).float32 / 255)

proc colorHex(r, g, b: float32): string =
  "#" & toHex(int(r * 255 + 0.5), 2) & toHex(int(g * 255 + 0.5), 2) & toHex(int(b * 255 + 0.5), 2)

proc parseHotkey*(s: string): (uint32, uint32) =
  ## "Alt+Space", "Ctrl+Shift+F9" → (Modifier-Maske für RegisterHotKey, Virtual-Key); (0, 0) wenn ungültig.
  let h = hkcore.parseHotkey(s)
  if h.ok: (h.mods, h.vk) else: (0'u32, 0'u32)

proc mkSlot(label, target: string, i: int, color = ""): Slot =
  let (r, g, b) = parseColor(color, i)
  Slot(label: label, target: target, r: r, g: g, b: b)

proc defaults*(): Config =
  ## The labels are in the active language.
  result = Config(side: "auto", hotkey: DefaultHotkey, language: "auto", curve: 30, spacing: 64, half: 4.5, omega: 20)
  for (l, t) in [("Explorer", "explorer.exe"), ("Terminal", "cmd.exe"), (tr"Notepad", "notepad.exe"),
                 (tr"Calculator", "calc.exe"), ("Paint", "mspaint.exe"), (tr"Task Manager", "taskmgr.exe"),
                 (tr"Settings", "ms-settings:"), (tr"Services", "services.msc")]:
    result.slots.add mkSlot(l, t, result.slots.len)

proc fromJson*(j: JsonNode): Config =
  ## Tolerant: fehlende/ungültige Werte fallen auf Standardwerte zurück; Slots ohne Ziel entfallen.
  result = defaults()
  let side = j{"side"}.getStr("auto")
  if side in ["left", "right", "auto"]: result.side = side
  let hk = j{"hotkey"}.getStr(DefaultHotkey)
  if parseHotkey(hk) != (0'u32, 0'u32): result.hotkey = hk
  result.language = j{"language"}.getStr("auto")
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
  result = %*{"side": c.side, "hotkey": c.hotkey, "language": c.language, "curve_dip": c.curve, "slot_spacing_dip": c.spacing,
              "visible_half_slots": c.half, "spring_omega": c.omega, "slots": []}
  for s in c.slots:
    result["slots"].add %*{"label": s.label, "target": s.target, "args": s.args, "workdir": s.workdir,
                           "color": colorHex(s.r, s.g, s.b)}

proc configPath*(): string =
  ## Neben der .exe, falls dort eine config.json liegt; sonst %APPDATA%\SideWheel\config.json.
  portableConfigPath("SideWheel")

proc loadConfig*(path = configPath()): (Config, string) =
  ## Liefert (Konfiguration, Fehlertext). Legt beim ersten Start eine Standarddatei an;
  ## eine defekte Datei wird nie überschrieben.
  let r = loadConfigFile(path, pretty(defaults().toJson) & "\n", proc (t: string): Config = fromJson(parseJson(t)), defaults)
  case r.err
  of leNone: (r.cfg, "")
  of leCreateFailed: (r.cfg, tr("The default configuration could not be written: $1", [r.msg]))
  of leBroken: (r.cfg, path & ": " & r.msg)
