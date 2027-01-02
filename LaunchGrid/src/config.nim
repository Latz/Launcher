## config.json: Laden/Speichern, Standardwerte, Hotkey-Parser (ohne Win32-Abhängigkeit).
import std/[json, os]
import gettext_i18n
import language
import ../../core/hotkey as hkcore
import ../../core/config_util

useDomain "launchgrid"

const
  MaxSlots* = 15   # größtes Preset (5x3); so gehen beim Wechsel des Rasters keine Kacheln verloren
  Presets* = [(3, 3), (4, 3), (5, 3), (6, 2)]
  Accents* = ["blue", "cyan", "amber", "slate"]

type
  Tile* = object
    name*, path*, args*, dir*: string
    admin*: bool
    locked*: bool   # geschützt: Drop einer Datei ersetzt die Kachel nicht
  Page* = object
    name*: string
    tiles*: array[MaxSlots, Tile]
  Config* = object
    hotkey*: string
    openAtCursor*, numpad*, mouseTrigger*: bool
    hideLabels*, hideKeys*, translucent*, quickLaunch*, glow*, autostart*, rememberLast*: bool   # Namen ausblenden, leicht durchsichtig, Taste startet sofort
    accent*: string   # blue | cyan | amber | slate
    language*: string   # one of languages(); auto = display language of Windows
    cols*, rows*, tileW*, tileH*, gap*: int   # Raster (nur Presets), Kachelgröße und Abstand bei 96 DPI
    pages*: seq[Page]   # 1..4

proc page(name: string, t: openArray[(string, string)]): Page =
  result.name = name
  for i, (n, p) in t: result.tiles[i] = Tile(name: n, path: p)

proc defaultConfig*(): Config =
  Config(hotkey: "Alt+Space", cols: 3, rows: 3, tileW: 112, tileH: 104, gap: 10,
         translucent: true, quickLaunch: true, glow: true, accent: "blue", language: "auto", pages: @[
    page(tr"Everyday", {"Explorer": "explorer.exe", "Notepad": "notepad.exe", tr"Calculator": "calc.exe",
      "Terminal": "wt.exe", tr"Settings": "ms-settings:", "Paint": "mspaint.exe",
      tr"Task Manager": "taskmgr.exe", tr"Services": "services.msc", tr"System Info": "msinfo32.exe"}),
    page("Dev", {tr"Command Prompt": "cmd.exe", "PowerShell": "powershell.exe", "Registry": "regedit.exe"}),
    page("System", {tr"Device Manager": "devmgmt.msc", tr"Disks": "diskmgmt.msc", tr"Events": "eventvwr.msc"})])

proc toJson*(c: Config): JsonNode =
  result = %*{"hotkey": c.hotkey, "open_at_cursor": c.openAtCursor, "mouse_trigger": c.mouseTrigger,
              "keys": (if c.numpad: "numpad" else: "qwertz"),
              "grid": $c.cols & "x" & $c.rows, "hide_labels": c.hideLabels, "hide_keys": c.hideKeys, "translucent": c.translucent,
              "quick_launch": c.quickLaunch, "glow": c.glow, "autostart": c.autostart, "remember_last": c.rememberLast, "accent": c.accent, "language": c.language, "tile_w": c.tileW, "tile_h": c.tileH, "gap": c.gap, "pages": []}
  for p in c.pages:
    var last = c.cols * c.rows - 1   # mindestens das sichtbare Raster, dahinter nur bis zur letzten belegten Kachel
    for i, t in p.tiles:
      if t.path.len > 0: last = max(last, i)
    var tiles = newJArray()
    for t in p.tiles[0 .. last]:
      var o = newJObject()
      if t.path.len > 0:
        o["name"] = %t.name; o["path"] = %t.path
        if t.args.len > 0: o["args"] = %t.args
        if t.dir.len > 0: o["dir"] = %t.dir
        if t.admin: o["admin"] = %true
        if t.locked: o["locked"] = %true
      tiles.add o
    result["pages"].add %*{"name": p.name, "tiles": tiles}

proc fromJson*(n: JsonNode): Config =
  let d = defaultConfig()
  let language = sanitizeLocale(n{"language"}.getStr)   # "pt-BR" is stored as "pt_BR", like the catalogs
  result = Config(hotkey: n{"hotkey"}.getStr(d.hotkey), openAtCursor: n{"open_at_cursor"}.getBool(false),
                  mouseTrigger: n{"mouse_trigger"}.getBool(false), numpad: n{"keys"}.getStr("qwertz") == "numpad",
                  cols: d.cols, rows: d.rows, hideLabels: n{"hide_labels"}.getBool(false), hideKeys: n{"hide_keys"}.getBool(false),
                  translucent: n{"translucent"}.getBool(true), quickLaunch: n{"quick_launch"}.getBool(true), glow: n{"glow"}.getBool(true), autostart: n{"autostart"}.getBool(false), rememberLast: n{"remember_last"}.getBool(false),
                  accent: (if n{"accent"}.getStr in Accents: n{"accent"}.getStr else: d.accent),
                  language: (if language in languages(): language else: d.language),
                  tileW: clamp(n{"tile_w"}.getInt(d.tileW), 80, 200),   # Icon + Badge brauchen Platz
                  tileH: clamp(n{"tile_h"}.getInt(d.tileH), 80, 200),
                  gap: clamp(n{"gap"}.getInt(d.gap), 0, 32))
  for (c, r) in Presets:
    if n{"grid"}.getStr == $c & "x" & $r: (result.cols = c; result.rows = r)   # sonst 3x3
  for p in n{"pages"}.getElems:
    if result.pages.len == 4: break
    var pg = Page(name: p{"name"}.getStr)
    for i, t in p{"tiles"}.getElems:
      if i >= MaxSlots: break
      pg.tiles[i] = Tile(name: t{"name"}.getStr, path: t{"path"}.getStr, args: t{"args"}.getStr,
                         dir: t{"dir"}.getStr, admin: t{"admin"}.getBool, locked: t{"locked"}.getBool)
    result.pages.add pg
  if result.pages.len == 0: result.pages = d.pages

proc saveConfig*(c: Config, path: string) =
  ## Atomar (Temp-Datei + Umbenennen); die vorige Fassung bleibt als .bak erhalten (z.B. händische Änderungen).
  saveTextAtomic(path, c.toJson.pretty & "\n", keepBackup = true)

proc loadConfig*(path: string): Config =
  ## Fehlt die Datei, wird die Beispiel-Konfiguration angelegt (kein Schreibrecht ist egal). Eine kaputte Datei
  ## wird NICHT überschrieben (Nutzerdaten, Kopie als .broken), es gelten die Standardwerte.
  loadConfigFile(path, defaultConfig().toJson.pretty & "\n", proc (t: string): Config = fromJson(parseJson(t)),
                 defaultConfig, backupBroken = true).cfg

proc parseHotkey*(s: string): tuple[ok: bool, mods, vk: int] =
  ## "Alt+Space", "Ctrl+Shift+F5", "Win+Q" -> Win32-Modifier (1=Alt 2=Ctrl 4=Shift 8=Win) + VK.
  let h = hkcore.parseHotkey(s)
  if h.ok and h.vk <= 0x7B: (true, h.mods.int, h.vk.int) else: (false, 0, 0)   # Grid bietet nur F1..F12 an

proc addPage*(c: var Config) =
  if c.pages.len < 4: c.pages.add Page(name: tr("Page $1", [$(c.pages.len + 1)]))

proc removePage*(c: var Config, i: int) =
  if c.pages.len > 1 and i in 0 ..< c.pages.len: c.pages.delete i

proc mergePages*(draft: seq[Page], origin: seq[int], live: seq[Page]): seq[Page] =
  ## Dialog-Seiten (Namen/Anzahl) mit den aktuellen Kacheln verbinden: origin[i] = Index der Seite in `live`
  ## beim Öffnen des Dialogs (-1 = neu). So gehen Kachel-Änderungen bei offenem Dialog nicht verloren.
  result = draft
  for i in 0 ..< result.len:
    if i < origin.len and origin[i] in 0 ..< live.len: result[i].tiles = live[origin[i]].tiles

proc dropSlots*(p: Page, start, n, slots: int): seq[int] =
  ## Ziel-Slots für n abgelegte Dateien: die Kachel unter dem Zeiger, dann die freien danach (ringsum).
  ## Weniger als n Einträge = nicht genug Platz.
  result = @[start]
  for k in 1 ..< slots:
    if result.len >= n: break
    let i = (start + k) mod slots
    if p.tiles[i].path.len == 0: result.add i

proc firstFree*(p: Page, slots: int): int =
  ## Erste leere Kachel im sichtbaren Raster, -1 wenn voll.
  for i in 0 ..< slots:
    if p.tiles[i].path.len == 0: return i
  -1

proc migrateConfig*(oldPath, newPath: string) =
  ## Einmalig: config.json von neben der exe in den Benutzerordner kopieren (Original bleibt liegen).
  if fileExists(newPath) or not fileExists(oldPath): return
  createDir(newPath.parentDir)
  copyFile(oldPath, newPath)

proc resetSettings*(c: var Config) =
  ## Alle Einstellungen auf Standard, die Kacheln (pages) bleiben.
  let pages = c.pages
  c = defaultConfig()
  c.pages = pages
