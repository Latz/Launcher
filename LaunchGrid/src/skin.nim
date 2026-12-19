## Skins: appearance as a JSON file, no code. No Win32 -> testable.
## Built-in skins live in res/skins, custom ones in the "skins" folder next to config.json (file name = skin name).
import std/[json, strutils]
import ../../core/skin_util
export skinFile

type
  Palette* = object
    bg*, menu*, dialog*, tile*, row*, hover*, raised*, high*, text*, muted*: uint32
    control*, controlHover*, onControl*: uint32
    edge1*, edge2*, edge3*, glass1*, glass2*: uint32
    blue*, cyan*, amber*, slate*: uint32   # hues of the accent setting
  Skin* = object
    font*: string
    condensed*: bool                       # condensed cut of the font, if available
    colors*: array[bool, Palette]          # Index: dunkel?
    margin*, corner*, notch*: float        # room outside the frame, corner size, indentation of the side centres (only with cut)
    cut*, shadow*: bool                    # cut: bevelled instead of round corners
    rail*: bool                            # side rail with the pages, header and footer bars (colours: edge1..3)
    console*: bool                         # metal plates (glass1/glass2) with header and footer line, tiles as picture tubes
    subtitle*: string                      # header text before the hotkey (only with console)
    tileRadius*, tileOpacity*: float
    tileBorder*: bool
    tileColors*: seq[uint32]               # one per tile in turn; empty = `tile` for all
    onTile*: uint32                        # text on coloured tiles or on the bright picture tube
    iconTint*: uint32                      # Icons einfarbig in diesem Ton; 0 = Originalfarben
    neon*, lines*, core*, title*, brackets*, sparks*: bool

const
  DefaultSkin* = "Klassisch"
  Builtin = [(DefaultSkin, staticRead("../res/skins/Klassisch.json")), ("2044", staticRead("../res/skins/2044.json")),
             ("LCARS", staticRead("../res/skins/LCARS.json")),
             ("Blade Runner", staticRead("../res/skins/Blade Runner.json"))]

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
      colorSection.readColor(when field == "controlHover": "control_hover" elif field == "onControl": "on_control" else: field, colorValue)
  let frameSection = skinJson.section("frame")
  frameSection.read("margin", result.margin, 0, 24)
  frameSection.read("corner", result.corner, 0, 40)
  frameSection.read("notch", result.notch, 0, 10)
  frameSection.read("cut", result.cut)
  frameSection.read("shadow", result.shadow)
  frameSection.read("rail", result.rail)
  frameSection.read("console", result.console)
  frameSection.read("subtitle", result.subtitle)
  let tilesSection = skinJson.section("tiles")
  tilesSection.read("radius", result.tileRadius, 0, 40)
  tilesSection.read("opacity", result.tileOpacity, 0, 1)
  tilesSection.read("border", result.tileBorder)
  tilesSection.readColor("text", result.onTile)
  tilesSection.readColor("icon_tint", result.iconTint)
  tilesSection.readColors("colors", result.tileColors)
  let effectsSection = skinJson.section("effects")
  for field, colorValue in result.fieldPairs:
    when field in ["neon", "lines", "core", "title", "brackets", "sparks"]: effectsSection.read(field, colorValue)

proc builtinText*(name = DefaultSkin): string =
  for (skinName, text) in Builtin:
    if cmpIgnoreCase(skinName, name) == 0: return text

proc defaultSkin*(): Skin = parseSkin(builtinText())

proc listSkins*(dir: string): seq[string] =
  var names: seq[string]
  for (skinName, _) in Builtin: names.add skinName
  skin_util.listSkins(dir, names)

proc loadSkin*(dir, name: string): Skin =
  ## Raises (with a German message) for an unknown name or an invalid file.
  let path = skinFile(dir, name)
  let text = if path.len > 0: readFile(path) else: builtinText(name)
  if text.len == 0: raise newException(ValueError, "Es gibt keinen Skin mit diesem Namen.")
  try: parseSkin(text, defaultSkin())
  except SkinFieldError as fieldError: raise newException(ValueError, "Ungültiger Wert für \"" & fieldError.msg & "\"")
