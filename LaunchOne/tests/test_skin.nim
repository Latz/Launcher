import std/[unittest, os, strutils]
import ../src/skin

let base = defaultSkin()
let dir = getTempDir() / "launchone_test_skins"
removeDir(dir)
createDir(dir)

suite "Skins":
  test "eingebaute Skins sind gültig":
    check base.font == "Bahnschrift" and base.outline.len == 24 and base.cards
    check base.colors[true].bg == 0x05070D'u32 and base.colors[false].onAccent == 0xFFFFFF'u32
    let k = loadSkin(dir, "klassisch")
    check not k.cards and not k.glow and k.outline.len == 44
    check listSkins(dir) == @["2044", "Klassisch"]

  test "fehlende Felder erben von 2044":
    check parseSkin("{}", base) == base
    let s = parseSkin("""{"dark": {"accent": "#FF0000"}, "effects": {"arcs": false}}""", base)
    check s.colors[true].accent == 0xFF0000'u32 and s.colors[true].bg == base.colors[true].bg
    check s.colors[false] == base.colors[false]
    check not s.arcs and s.sparks

  test "falsche Werte werden abgelehnt":
    for t in ["[]", "{", """{"dark": 1}""", """{"dark": {"bg": "rot"}}""", """{"dark": {"bg": 5}}""", """{"font": ""}""",
              """{"tile": {"scale": "1"}}""", """{"tile": {"outline": [[1,2],[3,4]]}}""", """{"tile": {"outline": [[1,2],[3],[5,6]]}}""",
              """{"cards": {"show": 1}}""", """{"effects": []}"""]:
      checkpoint t
      expect ValueError: discard parseSkin(t, base)

  test "Zahlen werden begrenzt, radius ergibt einen Umriss im Raster":
    let s = parseSkin("""{"tile": {"scale": 99, "radius": 999}, "cards": {"width": 1, "distance": -5}}""", base)
    check s.scale == 2.0 and s.cardW == 120.0 and s.distance == 150.0
    for (x, y) in s.outline: check x in 1.99 .. 238.01 and y in 1.99 .. 238.01
    check parseSkin("""{"tile": {"outline": [[-5,0],[900,0],[0,240]]}}""", base).outline == @[(0.0, 0.0), (240.0, 0.0), (0.0, 240.0)]

  test "eigene Dateien: finden, ersetzen, kein Ausbruch aus dem Ordner":
    writeFile(dir / "Rot.json", """{"dark": {"accent": "#FF0000"}}""")
    writeFile(dir / "klassisch.json", """{"font": "Arial"}""")
    writeFile(dir / "notiz.txt", "x")
    writeFile(dir.parentDir / "launchone_geheim.json", "{}")
    check listSkins(dir) == @["2044", "Klassisch", "Rot"]
    check loadSkin(dir, "Rot").colors[true].accent == 0xFF0000'u32
    check loadSkin(dir, "Klassisch").font == "Arial"
    for n in ["..\\launchone_geheim", "../launchone_geheim", dir / "Rot", "fehlt", ""]:
      check skinFile(dir, n) == ""
      expect ValueError: discard loadSkin(dir, n)
    removeFile(dir.parentDir / "launchone_geheim.json")

  test "Ordner fehlt":
    check listSkins(dir / "nix") == @["2044", "Klassisch"]

removeDir(dir)
