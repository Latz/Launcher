## Skins: Aussehen und Layout als JSON-Datei, kein Code. Ohne Win32 → testbar.
## Eingebaute Skins liegen in res/skins, eigene im Ordner „skins“ neben der config.json (Dateiname = Skin-Name).
import std/[json, math, os, strutils]
import i18n
import ../../core/config_util

type
  Palette* = object
    bg*, fg*, sub*, accent*, onAccent*, edge1*, edge2*, edge3*, glass1*, glass2*: uint32
  Skin* = object
    font*: string
    colors*: array[bool, Palette]        # Index: dunkel?
    scale*: float                        # 1.0 = Kachel mit 240 DIP Kantenlänge
    outline*: seq[(float, float)]        # Umriss im 240er-Raster der Kachel
    cards*: bool
    cardW*, cardH*, distance*: float     # Abstand der Karten und Bögen von der Kachelmitte
    arcs*, sparks*, core*, glow*, chip*, title*, footer*: bool

const
  DefaultSkin* = "2044"
  Builtin = [(DefaultSkin, staticRead("../res/skins/2044.json")), ("Klassisch", staticRead("../res/skins/Klassisch.json"))]

proc bad(field: string) = raise newException(ValueError, tr(mErrSkinField, field))

proc section(j: JsonNode, name: string): JsonNode =
  result = j{name}
  if result != nil and result.kind != JObject: bad(name)

proc read(j: JsonNode, name: string, v: var float, lo, hi: float) =
  let n = j{name}
  if n == nil: return
  if n.kind notin {JInt, JFloat}: bad(name)
  v = clamp(n.getFloat, lo, hi)

proc read(j: JsonNode, name: string, v: var bool) =
  let n = j{name}
  if n == nil: return
  if n.kind != JBool: bad(name)
  v = n.getBool

proc read(j: JsonNode, name: string, v: var uint32) =
  let n = j{name}
  if n == nil: return
  let c = parseHexColor(n.getStr)
  if c < 0: bad(name)
  v = c.uint32

proc rounded(radius: float): seq[(float, float)] =
  ## Abgerundetes Quadrat als Linienzug, damit beim Zeichnen jeder Umriss gleich behandelt wird.
  const (Lo, Hi, Steps) = (2.0, 238.0, 10)
  for i, (cx, cy) in [(Hi - radius, Lo + radius), (Hi - radius, Hi - radius), (Lo + radius, Hi - radius), (Lo + radius, Lo + radius)]:
    for k in 0 .. Steps:
      let a = (i.float - 1 + k / Steps) * PI / 2
      result.add (cx + radius * cos(a), cy + radius * sin(a))

proc parseSkin*(text: string, base = Skin()): Skin =
  ## Fehlende Felder behalten den Wert aus `base`; Zahlen werden begrenzt, falsche Typen abgelehnt.
  let j = parseJson(text)
  if j.kind != JObject: bad("{}")
  result = base
  if (let f = j{"font"}; f != nil):
    if f.kind != JString or f.getStr.len == 0: bad("font")
    result.font = f.getStr
  for (name, isDark) in [("dark", true), ("light", false)]:
    let c = j.section(name)
    for field, v in result.colors[isDark].fieldPairs:
      c.read(when field == "onAccent": "on_accent" else: field, v)
  let t = j.section("tile")
  t.read("scale", result.scale, 0.6, 2.0)
  if (let o = t{"outline"}; o != nil):
    if o.kind != JArray or o.len notin 3 .. 64: bad("outline")
    result.outline.setLen(0)
    for p in o:
      if p.kind != JArray or p.len != 2 or p[0].kind notin {JInt, JFloat} or p[1].kind notin {JInt, JFloat}: bad("outline")
      result.outline.add (clamp(p[0].getFloat, 0.0, 240.0), clamp(p[1].getFloat, 0.0, 240.0))
  elif t{"radius"} != nil:
    var r = 0.0
    t.read("radius", r, 0.0, 118.0)
    result.outline = rounded(r)
  let c = j.section("cards")
  c.read("show", result.cards)
  c.read("width", result.cardW, 120.0, 320.0)
  c.read("height", result.cardH, 50.0, 100.0)
  c.read("distance", result.distance, 150.0, 500.0)
  let e = j.section("effects")
  for field, v in result.fieldPairs:
    when field in ["arcs", "sparks", "core", "glow", "chip", "title", "footer"]: e.read(field, v)

proc builtinText*(name = DefaultSkin): string =
  for (n, text) in Builtin:
    if cmpIgnoreCase(n, name) == 0: return text

proc defaultSkin*(): Skin = parseSkin(builtinText())

proc skinFile*(dir, name: string): string =
  ## Datei zu einem Skin oder "". Verglichen wird nur mit den Namen im Ordner: ein Name wird nie zum Pfad.
  for (kind, path) in walkDir(dir):
    let f = splitFile(path)
    if kind in {pcFile, pcLinkToFile} and cmpIgnoreCase(f.ext, ".json") == 0 and cmpIgnoreCase(f.name, name) == 0: return path

proc listSkins*(dir: string): seq[string] =
  ## Eingebaute Skins zuerst, dann die eigenen. Eine gleichnamige Datei ersetzt den eingebauten Skin.
  for (n, _) in Builtin: result.add n
  for (kind, path) in walkDir(dir):
    let f = splitFile(path)
    if kind in {pcFile, pcLinkToFile} and cmpIgnoreCase(f.ext, ".json") == 0 and builtinText(f.name).len == 0: result.add f.name

proc loadSkin*(dir, name: string): Skin =
  ## Wirft bei unbekanntem Namen oder ungültiger Datei.
  let path = skinFile(dir, name)
  let text = if path.len > 0: readFile(path) else: builtinText(name)
  if text.len == 0: raise newException(ValueError, tr(mErrSkinMissing))
  parseSkin(text, defaultSkin())
