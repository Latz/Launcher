## Skins: Aussehen als JSON-Datei, kein Code. Ohne Win32 → testbar.
## Eingebaute Skins liegen in res/skins, eigene im Ordner „skins“ neben der config.json (Dateiname = Skin-Name).
import std/[json, strutils]
import ../../core/skin_util
export skinFile

type
  Palette* = object
    bg*, menu*, dialog*, tile*, row*, hover*, raised*, high*, text*, muted*: uint32
    control*, controlHover*, onControl*: uint32
    edge1*, edge2*, edge3*, glass1*, glass2*: uint32
    blue*, cyan*, amber*, slate*: uint32   # Farbtöne der Akzent-Einstellung
  Skin* = object
    font*: string
    colors*: array[bool, Palette]          # Index: dunkel?
    margin*, corner*, notch*: float        # Platz außerhalb des Rahmens, Eckenmaß, Einrückung der Seitenmitten (nur mit cut)
    cut*, shadow*: bool                    # cut: abgeschrägte statt runder Ecken
    tileRadius*, tileOpacity*: float
    tileBorder*: bool
    neon*, lines*, core*, title*, brackets*, sparks*: bool

const
  DefaultSkin* = "Klassisch"
  Builtin = [(DefaultSkin, staticRead("../res/skins/Klassisch.json")), ("2044", staticRead("../res/skins/2044.json"))]

proc parseSkin*(text: string, base = Skin()): Skin =
  ## Fehlende Felder behalten den Wert aus `base`; Zahlen werden begrenzt, falsche Typen abgelehnt.
  let j = parseJson(text)
  if j.kind != JObject: badField("{}")
  result = base
  j.read("font", result.font)
  for (name, isDark) in [("dark", true), ("light", false)]:
    let c = j.section(name)
    for field, v in result.colors[isDark].fieldPairs:
      c.readColor(when field == "controlHover": "control_hover" elif field == "onControl": "on_control" else: field, v)
  let f = j.section("frame")
  f.read("margin", result.margin, 0, 24)
  f.read("corner", result.corner, 0, 40)
  f.read("notch", result.notch, 0, 10)
  f.read("cut", result.cut)
  f.read("shadow", result.shadow)
  let t = j.section("tiles")
  t.read("radius", result.tileRadius, 0, 40)
  t.read("opacity", result.tileOpacity, 0, 1)
  t.read("border", result.tileBorder)
  let e = j.section("effects")
  for field, v in result.fieldPairs:
    when field in ["neon", "lines", "core", "title", "brackets", "sparks"]: e.read(field, v)

proc builtinText*(name = DefaultSkin): string =
  for (n, text) in Builtin:
    if cmpIgnoreCase(n, name) == 0: return text

proc defaultSkin*(): Skin = parseSkin(builtinText())

proc listSkins*(dir: string): seq[string] =
  var names: seq[string]
  for (n, _) in Builtin: names.add n
  skin_util.listSkins(dir, names)

proc loadSkin*(dir, name: string): Skin =
  ## Wirft (mit deutscher Meldung) bei unbekanntem Namen oder ungültiger Datei.
  let path = skinFile(dir, name)
  let text = if path.len > 0: readFile(path) else: builtinText(name)
  if text.len == 0: raise newException(ValueError, "Es gibt keinen Skin mit diesem Namen.")
  try: parseSkin(text, defaultSkin())
  except SkinFieldError as e: raise newException(ValueError, "Ungültiger Wert für \"" & e.msg & "\"")
