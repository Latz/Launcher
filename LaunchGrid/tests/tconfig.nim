import std/[json, os]
import gettext_i18n
import ../src/config

setLocale "en"   # names of the sample pages do not depend on the system

let d = defaultConfig()
doAssert d.pages.len == 3 and d.pages[0].tiles[0].path == "explorer.exe"
doAssert fromJson(d.toJson) == d                       # Roundtrip
var lk = d
lk.pages[0].tiles[0].locked = true
doAssert fromJson(lk.toJson).pages[0].tiles[0].locked    # Schutz bleibt gespeichert
doAssert d.toJson["grid"].getStr == "3x3"
doAssert fromJson(parseJson("{}")).pages.len == 3      # fehlende Felder -> Defaults
doAssert fromJson(parseJson("""{"mouse_trigger": true}""")).mouseTrigger and not d.mouseTrigger
doAssert fromJson(parseJson("""{"pages": 5, "keys": "numpad"}""")).numpad
var five = %*{"pages": [{}, {}, {}, {}, {}]}
doAssert fromJson(five).pages.len == 4                 # max. 4 Seiten
doAssert parseHotkey("Alt+Space") == (true, 1, 0x20)
doAssert parseHotkey("ctrl+Shift+F5") == (true, 6, 0x74)
doAssert parseHotkey("Win+q") == (true, 8, ord('Q'))
doAssert not parseHotkey("Space").ok and not parseHotkey("Alt+Foo").ok and not parseHotkey("Alt+F13").ok
let f = getTempDir() / "sl_test_config.json"
removeFile f
doAssert loadConfig(f) == d and fileExists(f)          # Erststart legt Datei an
writeFile(f, "{kaputt"); doAssert loadConfig(f) == d and readFile(f) == "{kaputt"
doAssert readFile(f & ".broken") == "{kaputt"          # Kopie, falls danach gespeichert wird
saveConfig(d, f); doAssert readFile(f & ".bak") == "{kaputt" and loadConfig(f) == d   # atomar + .bak, Überschreiben klappt
doAssert not fileExists(f & ".tmp")
removeFile f; removeFile f & ".bak"; removeFile f & ".broken"

# Raster-Presets, Maße (geklemmt), Slots über das sichtbare Raster hinaus bleiben erhalten
let c43 = fromJson(parseJson("""{"grid": "4x3", "tile_w": 88, "tile_h": 5000, "gap": -3}"""))
doAssert (c43.cols, c43.rows, c43.tileW, c43.tileH, c43.gap) == (4, 3, 88, 200, 0)
doAssert fromJson(parseJson("""{"grid": "7x7"}""")).cols == 3 and fromJson(parseJson("""{"grid": "6x2"}""")).rows == 2
var big = defaultConfig(); big.cols = 5; big.pages[0].tiles[14] = Tile(name: "x", path: "x.exe")
doAssert fromJson(big.toJson) == big and big.toJson["pages"][0]["tiles"].len == 15
doAssert defaultConfig().toJson["pages"][0]["tiles"].len == 9

# Darstellung/Verhalten: Defaults, Validierung, Reset behält Kacheln
doAssert d.translucent and d.quickLaunch and not d.hideLabels and d.accent == "blue"
let ca = fromJson(parseJson("""{"hide_labels": true, "translucent": false, "quick_launch": false, "accent": "amber"}"""))
doAssert d.glow and not d.autostart and not fromJson(parseJson("""{"glow": false}""")).glow and fromJson(parseJson("""{"autostart": true}""")).autostart
doAssert not d.hideKeys and fromJson(parseJson("""{"hide_keys": true}""")).hideKeys
doAssert ca.hideLabels and not ca.translucent and not ca.quickLaunch and ca.accent == "amber"
doAssert fromJson(parseJson("""{"accent": "pink"}""")).accent == "blue"
doAssert fromJson(ca.toJson) == ca
doAssert d.language == "auto" and fromJson(parseJson("""{"language": "xx"}""")).language == "auto"
let german = fromJson(parseJson("""{"language": "de"}"""))
doAssert german.language == "de" and fromJson(german.toJson) == german
var rs = ca; rs.cols = 5; rs.hotkey = "Ctrl+F1"; rs.pages[0].tiles[0] = Tile(name: "A", path: "a.exe")
resetSettings(rs)
doAssert rs.cols == 3 and rs.hotkey == "Alt+Space" and rs.accent == "blue" and rs.pages[0].tiles[0].name == "A"

# Seitenverwaltung + "Zuletzt gestartet"
var pc = defaultConfig()
addPage(pc); doAssert pc.pages.len == 4 and pc.pages[3].name == "Page 4"
addPage(pc); doAssert pc.pages.len == 4                  # max. 4 Seiten
removePage(pc, 0); doAssert pc.pages.len == 3 and pc.pages[0].name == "Dev"
removePage(pc, 9); doAssert pc.pages.len == 3            # ungültiger Index
removePage(pc, 0); removePage(pc, 0); removePage(pc, 0); doAssert pc.pages.len == 1   # letzte Seite bleibt
doAssert not d.rememberLast and fromJson(parseJson("""{"remember_last": true}""")).rememberLast
doAssert fromJson(pc.toJson) == pc

# mergePages: Dialog-Seiten + Kacheln aus dem laufenden Stand
var live = defaultConfig().pages
var dr = live                                            # Kopie beim Öffnen des Dialogs
live[1].tiles[5] = Tile(name: "Neu", path: "neu.exe")    # Kachel ändert sich bei offenem Dialog
dr[1].name = "Umbenannt"; dr.add Page(name: "Leer")      # Dialog: Seite 2 umbenannt, Seite 4 neu
let mg = mergePages(dr, @[0, 1, 2, -1], live)
doAssert mg[1].name == "Umbenannt" and mg[1].tiles[5].name == "Neu" and mg[3].tiles[0].path == ""
dr.delete 0                                              # erste Seite gelöscht -> origin verschiebt sich
let mg2 = mergePages(dr, @[1, 2, -1], live)
doAssert mg2.len == 3 and mg2[0].name == "Umbenannt" and mg2[0].tiles[5].name == "Neu"

# dropSlots: Zeiger-Kachel, dann freie Kacheln danach (ringsum, nur sichtbares Raster)
let p0 = defaultConfig().pages[0]                        # Slots 0..8 belegt
doAssert dropSlots(p0, 4, 3, 9) == @[4]                  # kein Platz für weitere
var p1 = defaultConfig().pages[1]                        # Slots 0..2 belegt
doAssert dropSlots(p1, 1, 3, 9) == @[1, 3, 4]
doAssert dropSlots(p1, 7, 4, 9) == @[7, 8, 3, 4]         # ringsum, belegte übersprungen
doAssert dropSlots(p1, 0, 1, 9) == @[0]

# migrateConfig: alte Datei neben der exe -> Benutzerordner, nur einmal
let md = getTempDir() / "lg_migrate"
removeDir md; createDir md
let (oldF, newF) = (md / "config.json", md / "sub" / "config.json")
migrateConfig(oldF, newF); doAssert not fileExists(newF)          # nichts zu migrieren
writeFile(oldF, "alt"); migrateConfig(oldF, newF)
doAssert readFile(newF) == "alt" and fileExists(oldF)
writeFile(oldF, "neuer"); migrateConfig(oldF, newF); doAssert readFile(newF) == "alt"   # vorhandene bleibt
removeDir md

# firstFree: erste leere Kachel im sichtbaren Raster
doAssert firstFree(defaultConfig().pages[0], 9) == -1
doAssert firstFree(defaultConfig().pages[1], 9) == 3
doAssert firstFree(defaultConfig().pages[1], 2) == -1
