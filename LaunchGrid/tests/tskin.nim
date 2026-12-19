import std/os
import ../src/skin

let base = defaultSkin()
let dir = getTempDir() / "launchgrid_tskin"
removeDir dir; createDir dir

# Klassisch = the look before skins existed
doAssert base.font == "Segoe UI" and base.margin == 0 and base.corner == 14 and base.shadow and not base.cut and not base.neon
doAssert base.tileRadius == 8 and base.tileOpacity == 1
doAssert base.colors[true].bg == 0x181A1F and base.colors[true].tile == 0x232730 and base.colors[false].hover == 0xE3E7EE
doAssert base.colors[false].raised == 0xE5E8EE and base.colors[true].controlHover == 0x6FE3F8 and base.colors[false].onControl == 0xFFFFFF
doAssert base.colors[true].blue == 0x5E81AC and base.colors[false].amber == 0xF5A524

let neon = loadSkin(dir, "2044")
doAssert neon.neon and neon.cut and neon.sparks and not neon.shadow and neon.font == "Bahnschrift"
let lcars = loadSkin(dir, "LCARS")
doAssert lcars.rail and lcars.condensed and lcars.tileColors.len == 5 and lcars.tileColors[0] == 0xDDB05F and lcars.onTile == 0
doAssert not base.rail and not neon.rail and base.tileColors.len == 0
let blade = loadSkin(dir, "blade runner")
doAssert blade.console and not blade.rail and blade.iconTint == 0xFF9E3D and blade.subtitle.len > 0 and blade.font == "Consolas"
doAssert not base.console and base.iconTint == 0 and base.subtitle == "" and not lcars.console
doAssert parseSkin("""{"tiles": {"colors": []}}""", lcars).tileColors.len == 0
doAssert listSkins(dir) == @["Klassisch", "2044", "LCARS", "Blade Runner"] and listSkins(dir / "nix") == @["Klassisch", "2044", "LCARS", "Blade Runner"]

# Vererbung, Grenzen, Fehler
doAssert parseSkin("{}", base) == base
let parsedSkin = parseSkin("""{"dark": {"control_hover": "#FF0000"}, "frame": {"margin": 99, "corner": -3}, "effects": {"lines": true}}""", base)
doAssert parsedSkin.colors[true].controlHover == 0xFF0000 and parsedSkin.colors[true].bg == base.colors[true].bg and parsedSkin.colors[false] == base.colors[false]
doAssert parsedSkin.margin == 24 and parsedSkin.corner == 0 and parsedSkin.lines and not parsedSkin.neon
for invalidText in ["[]", "{", """{"dark": 1}""", """{"dark": {"bg": "rot"}}""", """{"font": 3}""", """{"frame": {"cut": 1}}""",
          """{"tiles": {"radius": "8"}}""", """{"effects": []}""",
          """{"tiles": {"colors": "#FF0000"}}""", """{"tiles": {"colors": ["rot"]}}"""]:
  var failed = false
  try: discard parseSkin(invalidText, base)
  except ValueError: failed = true
  doAssert failed, invalidText

# custom files; a name never becomes a path
writeFile(dir / "Rot.json", """{"dark": {"blue": "#FF0000"}}""")
writeFile(dir / "klassisch.json", """{"font": "Arial"}""")
writeFile(dir / "notiz.txt", "x")
writeFile(dir / "Kaputt.json", """{"frame": {"corner": true}}""")
writeFile(dir.parentDir / "launchgrid_geheim.json", "{}")
doAssert "Rot" in listSkins(dir) and "notiz" notin listSkins(dir) and "klassisch" notin listSkins(dir)
doAssert loadSkin(dir, "rot").colors[true].blue == 0xFF0000 and loadSkin(dir, "Klassisch").font == "Arial"
for invalidName in ["..\\launchgrid_geheim", "../launchgrid_geheim", dir / "Rot", "fehlt", ""]:
  doAssert skinFile(dir, invalidName) == ""
  var failed = false
  try: discard loadSkin(dir, invalidName)
  except ValueError: failed = true
  doAssert failed, invalidName
try: (discard loadSkin(dir, "Kaputt"); doAssert false)
except ValueError as e: doAssert e.msg == "Ungültiger Wert für \"corner\""
removeFile dir.parentDir / "launchgrid_geheim.json"
removeDir dir
echo "tskin ok"
