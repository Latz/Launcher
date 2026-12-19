## Skins: appearance and layout as a JSON file, no code. No Win32 -> testable.
## Built-in skins live in res/skins, custom ones in the "skins" folder next to config.json (file name = skin name).
import std/[json, math, strutils]
import i18n
import ../../core/skin_util
export skinFile

type
  Palette* = object
    bg*, fg*, sub*, accent*, onAccent*, edge1*, edge2*, edge3*, glass1*, glass2*: uint32
  Skin* = object
    font*: string
    condensed*: bool                     # condensed cut of the font, if available
    colors*: array[bool, Palette]        # Index: dunkel?
    scale*: float                        # 1.0 = tile with an edge length of 240 DIP
    outline*: seq[(float, float)]        # outline in the tile's 240 grid
    rail*: bool                          # side rail with header and footer bars (colours: edge1..3)
    console*: bool                       # metal plates (glass1/glass2) with picture tubes
    subtitle*: string                    # second header line (only with console)
    iconTint*: uint32                    # Icons einfarbig in diesem Ton; 0 = Originalfarben
    cards*: bool
    cardColors*: seq[uint32]             # one per card in turn; empty = glass
    onCard*: uint32                      # text on coloured cards
    cardW*, cardH*, distance*: float     # distance of the cards and arcs from the tile centre
    arcs*, sparks*, core*, glow*, chip*, title*, footer*: bool

const
  DefaultSkin* = "2044"
  Builtin = [(DefaultSkin, staticRead("../res/skins/2044.json")), ("Klassisch", staticRead("../res/skins/Klassisch.json")),
             ("LCARS", staticRead("../res/skins/LCARS.json")), ("Blade Runner", staticRead("../res/skins/Blade Runner.json"))]

proc rounded(radius: float): seq[(float, float)] =
  ## Rounded square as a polyline, so every outline is treated the same when drawing.
  const (Lo, Hi, Steps) = (2.0, 238.0, 10)
  for cornerIndex, (centerX, centerY) in [(Hi - radius, Lo + radius), (Hi - radius, Hi - radius), (Lo + radius, Hi - radius), (Lo + radius, Lo + radius)]:
    for step in 0 .. Steps:
      let angle = (cornerIndex.float - 1 + step / Steps) * PI / 2
      result.add (centerX + radius * cos(angle), centerY + radius * sin(angle))

proc parseSkin*(text: string, base = Skin()): Skin =
  ## Missing fields keep the value from `base`; numbers are clamped, wrong types rejected.
  let skinJson = parseJson(text)
  if skinJson.kind != JObject: badField("{}")
  result = base
  skinJson.read("font", result.font)
  skinJson.read("condensed", result.condensed)
  for (name, isDark) in [("dark", true), ("light", false)]:
    let colorSection = skinJson.section(name)
    for field, colorValue in result.colors[isDark].fieldPairs:
      colorSection.readColor(when field == "onAccent": "on_accent" else: field, colorValue)
  let tileSection = skinJson.section("tile")
  tileSection.read("scale", result.scale, 0.6, 2.0)
  if (let outlineNode = tileSection{"outline"}; outlineNode != nil):
    if outlineNode.kind != JArray or outlineNode.len notin 3 .. 64: badField("outline")
    result.outline.setLen(0)
    for pointNode in outlineNode:
      if pointNode.kind != JArray or pointNode.len != 2 or pointNode[0].kind notin {JInt, JFloat} or pointNode[1].kind notin {JInt, JFloat}: badField("outline")
      result.outline.add (clamp(pointNode[0].getFloat, 0.0, 240.0), clamp(pointNode[1].getFloat, 0.0, 240.0))
  elif tileSection{"radius"} != nil:
    var radius = 0.0
    tileSection.read("radius", radius, 0.0, 118.0)
    result.outline = rounded(radius)
  tileSection.read("rail", result.rail)
  tileSection.read("console", result.console)
  tileSection.read("subtitle", result.subtitle)
  tileSection.readColor("icon_tint", result.iconTint)
  let cardsSection = skinJson.section("cards")
  cardsSection.read("show", result.cards)
  cardsSection.read("width", result.cardW, 120.0, 320.0)
  cardsSection.read("height", result.cardH, 50.0, 100.0)
  cardsSection.read("distance", result.distance, 150.0, 500.0)
  cardsSection.readColors("colors", result.cardColors)
  cardsSection.readColor("text", result.onCard)
  let effectsSection = skinJson.section("effects")
  for field, effectEnabled in result.fieldPairs:
    when field in ["arcs", "sparks", "core", "glow", "chip", "title", "footer"]: effectsSection.read(field, effectEnabled)

proc builtinText*(name = DefaultSkin): string =
  for (skinName, text) in Builtin:
    if cmpIgnoreCase(skinName, name) == 0: return text

proc defaultSkin*(): Skin = parseSkin(builtinText())

proc listSkins*(dir: string): seq[string] =
  var names: seq[string]
  for (skinName, _) in Builtin: names.add skinName
  skin_util.listSkins(dir, names)

proc loadSkin*(dir, name: string): Skin =
  ## Raises for an unknown name or an invalid file.
  let path = skinFile(dir, name)
  let text = if path.len > 0: readFile(path) else: builtinText(name)
  if text.len == 0: raise newException(ValueError, tr(mErrSkinMissing))
  try: parseSkin(text, defaultSkin())
  except SkinFieldError as fieldError: raise newException(ValueError, tr(mErrSkinField, fieldError.msg))
