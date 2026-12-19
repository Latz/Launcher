import std/[unittest, os, strutils]
import ../src/skin
from ../../core/skin_util import tintPremultiplied

let base = defaultSkin()
let dir = getTempDir() / "launchone_test_skins"
removeDir(dir)
createDir(dir)

suite "Skins":
  test "eingebaute Skins sind gültig":
    check base.font == "Bahnschrift" and base.outline.len == 24 and base.cards
    check base.colors[true].bg == 0x05070D'u32 and base.colors[false].onAccent == 0xFFFFFF'u32
    let classicSkin = loadSkin(dir, "klassisch")
    check not classicSkin.cards and not classicSkin.glow and classicSkin.outline.len == 44
    check listSkins(dir) == @["2044", "Klassisch", "LCARS", "Blade Runner"]
    let lcarsSkin = loadSkin(dir, "lcars")
    check lcarsSkin.rail and lcarsSkin.condensed and lcarsSkin.cardColors.len == 5 and lcarsSkin.onCard == 0 and not lcarsSkin.console
    let bladeRunnerSkin = loadSkin(dir, "blade runner")
    check bladeRunnerSkin.console and bladeRunnerSkin.iconTint == 0xFF9E3D'u32 and bladeRunnerSkin.subtitle.len > 0 and bladeRunnerSkin.cardColors.len == 0
    check not base.rail and not base.console and base.iconTint == 0

  test "einfarbige Icons mit vormultipliziertem Alpha":
    check tintPremultiplied(0, 0xFF9E3D, 0x2A1204) == 0
    check tintPremultiplied(0xFFFFFFFF'u32, 0xFF9E3D, 0x2A1204) == 0xFFFF9E3D'u32
    let half = tintPremultiplied(0x80808080'u32, 0xFF9E3D, 0x2A1204)   # white, half opaque
    check half shr 24 == 0x80 and ((half shr 16) and 255) <= 0x80

  test "fehlende Felder erben von 2044":
    check parseSkin("{}", base) == base
    let overriddenSkin = parseSkin("""{"dark": {"accent": "#FF0000"}, "effects": {"arcs": false}}""", base)
    check overriddenSkin.colors[true].accent == 0xFF0000'u32 and overriddenSkin.colors[true].bg == base.colors[true].bg
    check overriddenSkin.colors[false] == base.colors[false]
    check not overriddenSkin.arcs and overriddenSkin.sparks

  test "falsche Werte werden abgelehnt":
    for invalidText in ["[]", "{", """{"dark": 1}""", """{"dark": {"bg": "rot"}}""", """{"dark": {"bg": 5}}""", """{"font": ""}""",
              """{"tile": {"scale": "1"}}""", """{"tile": {"outline": [[1,2],[3,4]]}}""", """{"tile": {"outline": [[1,2],[3],[5,6]]}}""",
              """{"cards": {"show": 1}}""", """{"effects": []}"""]:
      checkpoint invalidText
      expect ValueError: discard parseSkin(invalidText, base)

  test "Zahlen werden begrenzt, radius ergibt einen Umriss im Raster":
    let clampedSkin = parseSkin("""{"tile": {"scale": 99, "radius": 999}, "cards": {"width": 1, "distance": -5}}""", base)
    check clampedSkin.scale == 2.0 and clampedSkin.cardW == 120.0 and clampedSkin.distance == 150.0
    for (x, y) in clampedSkin.outline: check x in 1.99 .. 238.01 and y in 1.99 .. 238.01
    check parseSkin("""{"tile": {"outline": [[-5,0],[900,0],[0,240]]}}""", base).outline == @[(0.0, 0.0), (240.0, 0.0), (0.0, 240.0)]

  test "eigene Dateien: finden, ersetzen, kein Ausbruch aus dem Ordner":
    writeFile(dir / "Rot.json", """{"dark": {"accent": "#FF0000"}}""")
    writeFile(dir / "klassisch.json", """{"font": "Arial"}""")
    writeFile(dir / "notiz.txt", "x")
    writeFile(dir.parentDir / "launchone_geheim.json", "{}")
    check listSkins(dir) == @["2044", "Klassisch", "LCARS", "Blade Runner", "Rot"]
    check loadSkin(dir, "Rot").colors[true].accent == 0xFF0000'u32
    check loadSkin(dir, "Klassisch").font == "Arial"
    for outsideName in ["..\\launchone_geheim", "../launchone_geheim", dir / "Rot", "fehlt", ""]:
      check skinFile(dir, outsideName) == ""
      expect ValueError: discard loadSkin(dir, outsideName)
    removeFile(dir.parentDir / "launchone_geheim.json")

  test "Ordner fehlt":
    check listSkins(dir / "nix") == @["2044", "Klassisch", "LCARS", "Blade Runner"]

removeDir(dir)
