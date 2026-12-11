## Meilenstein 1: Overlay, Direct2D-Raster, Tray, Hotkey (Alt+Leertaste).
## Direct2D/DirectWrite haben kein winim-Binding -> minimale vtable-Aufrufe.
import winim/lean
import winim/inc/shellapi
import std/os
import std/strutils
import layout, config, d2d, settings, tiledit, shell, icons, hooks, theme, shadow, popup

const
  WmTray = WM_APP + 1
  IdHotkey = 1
  IdQuit = 100
proc msgFilter(h: HWND, m: UINT, a: DWORD, p: pointer): WINBOOL
  {.stdcall, dynlib: "user32", importc: "ChangeWindowMessageFilterEx".}

template CBg: int = (if dark: 0x181A1F else: 0xF3F4F6)
template CTile: int = (if dark: 0x232730 else: 0xFFFFFF)
template CHover: int = (if dark: 0x2E3440 else: 0xE3E7EE)
template CText: int = (if dark: 0xECEFF4 else: 0x1F2328)
template CMuted: int = (if dark: 0x8F98A8 else: 0x6B7280)

const
  Palette = [0x5E81AC, 0x88C0D0, 0xA3BE8C, 0xEBCB8B, 0xD08770, 0xB48EAD, 0xBF616A, 0x81A1C1, 0x8FBCBB]


var
  hwnd: HWND
  rt, brush, fmtName, fmtBadge, fmtInit, fmtLeft: pointer
  showHelp: bool     # Tastenübersicht über den Kacheln
  lastPage, lastSlot = -1   # zuletzt gestartete Kachel (nur im Speicher)
  dragFrom = -1      # Kachel, auf der die linke Maustaste gedrückt wurde (Klick oder Umsortieren)
  moving: bool       # langer Klick erkannt: Kachel wird verschoben (Cursor = Kreuz)
  dragX, dragY, grabDx, grabDy: int   # Zeiger beim Verschieben, Griffpunkt relativ zur Kachel
  dragPage: int      # Seite der verschobenen Kachel (Ziel kann eine andere Seite sein)
  dotHover = -1      # Seitenpunkt, über dem beim Verschieben verweilt wird
  cAccent = 0x5E81AC   # Akzentfarbe aus cfg.accent (applyConfig)
  curDpi = 96
  page = 0
  focus = 0
  cfg: Config
  grid = DefaultGrid   # aus cfg abgeleitet (applyConfig)
  cfgPath: string
  hotkeyOk = true
  blurOn: bool       # Acrylic-Blur hinter dem Fenster (= Einstellung "Transparenz")
  panelA = 1'f32     # Deckkraft der Fläche ohne Blur (Remotedesktop-Ersatz für Transparenz: < 1)
  shadowWnd: HWND

proc keys(): string = keyChars(grid, cfg.numpad)

proc isMissing(path: string): bool =
  ## Ziel nicht auffindbar. URIs wie "ms-settings:" haben nie ein Icon und gelten nicht als fehlend.
  path.len > 0 and path.find(':') <= 1 and getIcon(rt, path) == nil

proc makeTarget() =
  if rt != nil: return
  let (w, h) = winSize(grid, curDpi)
  (rt, brush) = makeHwndTarget(hwnd, w, h, true)   # immer mit Alpha: weiche Ecken

proc makeFormats() =
  release fmtName; release fmtBadge; release fmtInit; release fmtLeft
  fmtName = makeFmt(float32 sc(12, curDpi), 400, true)
  fmtBadge = makeFmt(float32 sc(10, curDpi), 600, true)
  fmtInit = makeFmt(float32 sc(22, curDpi), 600, true)
  fmtLeft = makeFmt(float32 sc(12, curDpi), 400, true, 0)

proc paint() =
  makeTarget()
  if fmtName == nil: makeFormats()
  if rt == nil or fmtName == nil or fmtBadge == nil or fmtInit == nil or fmtLeft == nil: return
  let dpi = curDpi
  template s(v: int): float32 = float32 sc(v, dpi)
  proc fill(c: int, a = 1'f32) =
    var cc = col(c, a)
    setColor(brush, cc)
  var bg = col(CBg, 0)   # durchsichtig; ohne Blur deckt die abgerundete Fläche unten
  let ta = if blurOn: 0.6'f32 else: 1'f32
  proc content(pg, i: int, L, T, R, B: float32, a = 1'f32) =
    ## Icon und Name einer Kachel; a = Deckkraft (schwebende Kachel beim Verschieben).
    let tile = cfg.pages[pg].tiles[i]
    let name = tile.name
    if name.len == 0: return
    let cx = (L + R) / 2
    let iy = if cfg.hideLabels: (T + B) / 2 - s(24) else: T + s(14)   # ohne Beschriftung mittig
    var ic = RRect(rc: RectF(l: cx - s(24), t: iy, r: cx + s(24), b: iy + s(48)), rx: s(10), ry: s(10))
    let path = tile.path
    let ico = getIcon(rt, path)
    let gone = isMissing(path)
    if ico != nil: drawBitmap(rt, ico, ic.rc, a)
    elif gone:   # Ziel fehlt: grauer Platzhalter mit "!"
      fill(CHover, a); fillRR(rt, ic, brush)
      fill(CMuted, a); drawText(rt, "!", fmtInit, ic.rc, brush)
    else:   # kein Icon auffindbar (z.B. ms-settings:): farbiger Platzhalter mit Anfangsbuchstabe
      fill(Palette[(i + pg * 3) mod Palette.len], a); fillRR(rt, ic, brush)
      fill(CBg, a); drawText(rt, $name[0], fmtInit, ic.rc, brush)
    if tile.admin:   # Schild unten rechts am Icon: startet als Administrator
      let sh = getShield(rt)
      if sh != nil:
        var sr = RectF(l: ic.rc.r - s(14), t: ic.rc.b - s(14), r: ic.rc.r + s(2), b: ic.rc.b + s(2))
        drawBitmap(rt, sh, sr, a)
    if cfg.hideLabels: return
    var tr = RectF(l: L + s(4), t: B - s(28), r: R - s(4), b: B - s(6))
    fill(if gone: CMuted else: CText, a); drawText(rt, ellipsize(name), fmtName, tr, brush)
  beginDraw(rt)
  clear(rt, bg)
  let (w, h) = winSize(grid, dpi)
  var panel = RRect(rc: RectF(l: 0.5, t: 0.5, r: float32(w) - 0.5, b: float32(h) - 0.5), rx: s(10), ry: s(10))
  if not blurOn: (fill(CBg, panelA); fillRR(rt, panel, brush))
  for i in 0 ..< grid.slots:
    let r = tileRect(grid, i, dpi)
    let (L, T, R, B) = (float32 r.l, float32 r.t, float32 r.r, float32 r.b)
    var rr = RRect(rc: RectF(l: L, t: T, r: R, b: B), rx: s(8), ry: s(8))
    fill(if i == focus: CHover else: CTile, ta)
    fillRR(rt, rr, brush)
    if i == focus:
      rr.rc = RectF(l: rr.rc.l + 0.5, t: rr.rc.t + 0.5, r: rr.rc.r - 0.5, b: rr.rc.b - 0.5)
      fill(cAccent); drawRR(rt, rr, brush, s(1))
    # Tastatur-Badge 18x18 oben links
    if not cfg.hideKeys:
      var br = RRect(rc: RectF(l: L + s(6), t: T + s(6), r: L + s(24), b: T + s(24)), rx: s(4), ry: s(4))
      fill(CBg); fillRR(rt, br, brush)
      fill(CText); drawText(rt, $keys()[i], fmtBadge, br.rc, brush)
    if not (moving and i == dragFrom and page == dragPage): content(page, i, L, T, R, B)   # Herkunft bleibt beim Verschieben leer
  if cfg.glow and focus in 0 ..< grid.slots:   # weicher Akzent-Schein um die fokussierte Kachel
    let r = tileRect(grid, focus, dpi)
    for k in 1 .. 3:
      let e = s(2 * k)
      var g = RRect(rc: RectF(l: float32(r.l) - e, t: float32(r.t) - e, r: float32(r.r) + e, b: float32(r.b) + e), rx: s(8) + e, ry: s(8) + e)
      fill(cAccent, 0.32 / float32 k); drawRR(rt, g, brush, s(2))
  # Seiten-Indikator
  let n = cfg.pages.len
  let cy = float32(h - sc(BotPad, dpi) - sc(IndH, dpi) div 2)
  for k in 0 ..< n:
    fill(if k == page: cAccent else: CHover)
    fillEllipse(rt, float32(w) / 2 + (float32(k) - float32(n - 1) / 2) * s(14), cy, s(3), brush)
  block:
    var nr = RectF(l: s(16), t: cy - s(10), r: float32(w) / 2 - s(30), b: cy + s(10))
    fill(CMuted); drawText(rt, ellipsize(cfg.pages[page].name, 10), fmtLeft, nr, brush)
    if showHelp:
      var hp = RRect(rc: RectF(l: s(8), t: s(8), r: float32(w) - s(8), b: float32(h) - s(8)), rx: s(12), ry: s(12))
      fill(CBg, 0.97); fillRR(rt, hp, brush)
      var tr = RectF(l: s(28), t: s(16), r: float32(w) - s(20), b: float32(h) - s(16))
      fill(CText); drawText(rt, "Tastenkürzel\n\nTaste der Kachel – starten\nUmschalt + Taste – starten, offen lassen\nStrg + Taste – als Administrator\nPfeile, Enter – Fokus, starten\nTab, 1–4 – Seite wechseln\nF2 – Einstellungen\nRechtsklick – Kachel bearbeiten\nLang klicken + ziehen – verschieben\nStrg + Z – rückgängig\n? oder F1 – diese Hilfe\nEsc – schließen", fmtLeft, tr, brush)
  if moving and dragFrom in 0 ..< grid.slots:   # schwebende Kachel folgt dem Zeiger, zuoberst
    let r = tileRect(grid, dragFrom, dpi)
    let (L, T) = (float32(dragX - grabDx), float32(dragY - grabDy))
    let (R, B) = (L + float32(r.r - r.l), T + float32(r.b - r.t))
    var fr = RRect(rc: RectF(l: L, t: T, r: R, b: B), rx: s(8), ry: s(8))
    fill(CHover, 0.85); fillRR(rt, fr, brush)
    fill(cAccent); drawRR(rt, fr, brush, s(2))
    content(dragPage, dragFrom, L, T, R, B, 0.85)
  fill(CHover); drawRR(rt, panel, brush, 1)   # feiner Rand wie beim Einstellungsdialog
  if endDraw(rt) == RecreateTarget:
    clearIcons()   # Bitmaps gehören zum Target
    release brush; release rt

var
  keepUntil: DWORD   # Multi-Start: bis dahin Fokusverlust ignorieren und Fokus zurückholen
  inMenu: bool       # Kontextmenü offen: Fokusverlust ignorieren
  nid: NOTIFYICONDATAW
  wmTaskbar: UINT
  lastMove: LPARAM
  wasDown: bool      # Außenklick-Wache: Maustaste war beim letzten Tick schon gedrückt

var missing: seq[string]   # Kacheln, deren Ziel nicht gefunden wurde (Meldung nach Start/Neu laden)

proc notify(title, text: string) =
  ## Ballon-/Toast-Meldung über das Tray-Icon (nur wenn es schon angelegt ist).
  if nid.hWnd == 0: return
  var n = nid
  n.uFlags = NIF_INFO
  n.dwInfoFlags = NIIF_WARNING
  let (t, x) = (newWideCString(title), newWideCString(text))
  for i in 0 ..< min(t.len, 63): n.szInfoTitle[i] = WCHAR t[i]
  for i in 0 ..< min(x.len, 255): n.szInfo[i] = WCHAR x[i]
  Shell_NotifyIconW(NIM_MODIFY, addr n)

proc reportMissing() =
  if missing.len > 0: notify("LaunchGrid", "Ziel nicht gefunden: " & missing.join(", "))

proc grabFocus() =
  ## Fokus trotz Foreground-Lock per Thread-Input-Anbindung holen (nötig, wenn der Auslöser kein RegisterHotKey ist).
  if GetForegroundWindow() == hwnd: return
  let t = GetWindowThreadProcessId(GetForegroundWindow(), nil)
  AttachThreadInput(GetCurrentThreadId(), t, TRUE)
  SetForegroundWindow(hwnd)
  AttachThreadInput(GetCurrentThreadId(), t, FALSE)

proc hideOverlay() =
  keepUntil = 0
  for id in 1 .. 4: KillTimer(hwnd, UINT_PTR id)   # 1 Fokus-Rückholung, 2 Drag-Wache, 3 Nachfrist, 4 Außenklick-Wache
  ShowWindow(hwnd, SW_HIDE)
  ShowWindow(shadowWnd, SW_HIDE)
  SetProcessWorkingSetSize(GetCurrentProcess(), SIZE_T(-1), SIZE_T(-1))  # Leerlauf-RAM trimmen

proc placeShadow() =
  showShadow(shadowWnd, hwnd, sc(10, curDpi), sc(24, curDpi), sc(6, curDpi), if dark: 0.55 else: 0.25)

proc showOverlay() =
  var pt: POINT
  GetCursorPos(addr pt)
  let mon = MonitorFromPoint(pt, MONITOR_DEFAULTTONEAREST)
  var mi = MONITORINFO(cbSize: DWORD sizeof(MONITORINFO))
  GetMonitorInfoW(mon, addr mi)
  var dx, dy: UINT
  if getDpiMon(mon, 0, addr dx, addr dy) >= 0: discard else: dx = 96
  if int(dx) != curDpi or fmtName == nil:
    curDpi = int dx
    makeFormats()
  let (w, h) = winSize(grid, curDpi)
  let wa = mi.rcWork
  let (mx, my) = if cfg.openAtCursor: (int pt.x, int pt.y)
                 else: (int(wa.left + wa.right) div 2, int(wa.top + wa.bottom) div 2)
  let x = max(wa.left, min(mx - w div 2, int(wa.right) - w))
  let y = max(wa.top, min(my - h div 2, int(wa.bottom) - h))
  SetWindowPos(hwnd, HWND_TOPMOST, int32 x, int32 y, int32 w, int32 h, SWP_NOACTIVATE)
  # Acrylic deckt das ganze Rechteck: nur dann Ecken per Region abschneiden; sonst zeichnet paint sie weich
  SetWindowRgn(hwnd, if blurOn: CreateRoundRectRgn(0, 0, int32 w + 1, int32 h + 1, int32 sc(20, curDpi), int32 sc(20, curDpi)) else: 0, TRUE)
  if rt != nil: resizeRT(rt, w, h)
  showHelp = false
  if cfg.rememberLast and lastSlot in 0 ..< grid.slots and lastPage in 0 ..< cfg.pages.len: (page = lastPage; focus = lastSlot)
  ShowWindow(hwnd, SW_SHOW)
  placeShadow()
  grabFocus()
  wasDown = true   # laufender Klick (z.B. Maus-Trigger) zählt nicht als Außenklick
  SetTimer(hwnd, 4, 100, nil)
  InvalidateRect(hwnd, nil, FALSE)

proc setPage(p: int) =
  page = (p + cfg.pages.len) mod cfg.pages.len
  InvalidateRect(hwnd, nil, FALSE)

proc dotAt(x, y: int): int =
  ## Seitenpunkt unter (x, y) oder -1 (Geometrie wie in paint).
  let (w, h) = winSize(grid, curDpi)
  let n = cfg.pages.len
  let cy = h - sc(BotPad, curDpi) - sc(IndH, curDpi) div 2
  if abs(y - cy) > sc(10, curDpi): return -1
  for k in 0 ..< n:
    if abs(float(x) - (float(w) / 2 + (float(k) - float(n - 1) / 2) * float(sc(14, curDpi)))) <= float(sc(7, curDpi)): return k
  -1

proc setFocus(i: int) =
  if i != focus and i >= 0:
    focus = i
    InvalidateRect(hwnd, nil, FALSE)

proc preloadIcons() =
  ## Alle Icons einmal laden, damit das Einblenden keine Plattenzugriffe auslöst.
  makeTarget()
  missing.setLen 0
  for pg in cfg.pages:
    for t in pg.tiles:
      if isMissing(t.path): missing.add t.name

proc launch(slot: int, keepOpen, admin: bool) =
  var t = cfg.pages[page].tiles[slot]
  if t.path.len == 0: return
  (lastPage, lastSlot) = (page, slot)
  if t.path.toLowerAscii.endsWith(".lnk"):
    let r = resolveLnk(t.path)
    if r.path.len > 0:   # UWP-/Spezial-Links ohne Dateipfad gehen unverändert an die Shell
      t.path = r.path
      if t.args.len == 0: t.args = r.args
      if t.dir.len == 0: t.dir = r.dir
  if keepOpen:
    keepUntil = GetTickCount() + 2000
    SetTimer(hwnd, 1, 250, nil)
  else: hideOverlay()  # zuerst ausblenden, damit das Ziel den Fokus bekommt
  if not shellRun(if admin or t.admin: "runas" else: "open", t.path, t.args, t.dir):
    MessageBeep(MB_ICONERROR)
    if GetLastError() != ERROR_CANCELLED:   # UAC-Abbruch ist keine Störung
      notify("Start fehlgeschlagen", t.name & ": " & t.path)

proc setBlur(want: bool) =
  ## Acrylic-Blur (undokumentierte API, Win10+): Fenster ohne WS_EX_LAYERED, Zeichenfläche mit Alpha.
  # Remotedesktop-Sitzungen haben kein DWM-Blur: dort leichte Fenster-Transparenz statt durchsichtiger Kacheln
  let on = want and GetSystemMetrics(SM_REMOTESESSION) == 0
  blurOn = on
  panelA = if want and not on: 0.92 else: 1
  extendFrame(hwnd, not on)   # ohne Blur: Alpha des Render-Targets wird sichtbar (weiche Ecken)
  setAcrylic(hwnd, on)

proc applyHotkey() = hotkeyOk = installHotkey(hwnd, IdHotkey, cfg.hotkey)
proc applyHook() = installMouse(hwnd, cfg.mouseTrigger)

proc applyConfig() =
  grid = Grid(cols: cfg.cols, rows: cfg.rows, tw: cfg.tileW, th: cfg.tileH, gap: cfg.gap)
  focus = 0   # Slot-Anzahl kann sich geändert haben
  cAccent = (case cfg.accent
    of "cyan": 0x3DD6F5
    of "amber": 0xF5A524
    of "slate": 0x7B88A1
    else: 0x5E81AC)
  setBlur(cfg.translucent)
  if cfg.autostart: setAutostart(true)   # Pfad aktuell halten, falls die exe verschoben wurde
  applyHotkey(); applyHook()
  clearIcons(); release brush; release rt   # Render-Target neu (Alpha-Format hängt am Blur)
  preloadIcons()
  InvalidateRect(hwnd, nil, FALSE)

var undoPages: seq[Page]   # Kacheln vor der letzten Änderung (leer = nichts rückgängig zu machen)

proc remember() = undoPages = cfg.pages   # vor jeder Kachel-Änderung aufrufen

proc reloadConfig() =
  undoPages.setLen 0
  cfg = loadConfig(cfgPath)
  page = 0
  applyConfig()
  reportMissing()

proc saveCfg() =
  try: saveConfig(cfg, cfgPath)
  except IOError, OSError: MessageBeep(MB_ICONERROR)   # z.B. kein Schreibrecht

proc undo() =
  if undoPages.len == 0: (MessageBeep(MB_OK); return)
  cfg.pages = undoPages
  undoPages.setLen 0
  page = min(page, cfg.pages.len - 1)
  saveCfg()
  InvalidateRect(hwnd, nil, FALSE)

proc onSettingsSave(c: Config, origin: seq[int]) =
  ## Einstellungen übernehmen (inkl. Seiten aus der Dialog-Kopie).
  undoPages.setLen 0   # Seiten können sich geändert haben: alter Stand passt nicht mehr
  if cfg.autostart and not c.autostart: setAutostart(false)   # nur bei bewusster Änderung (kein fremder Run-Eintrag wird beim Start gelöscht)
  let live = cfg.pages
  cfg = c   # Seiten (Namen/Anzahl) kommen aus dem Dialog, die Kacheln aus dem laufenden Stand
  cfg.pages = mergePages(c.pages, origin, live)
  page = min(page, cfg.pages.len - 1)
  saveCfg()
  applyConfig()

var editSlot, editPage: int

proc onTileEdited(t: Tile) =
  if editPage >= cfg.pages.len: return   # Seite inzwischen gelöscht
  remember()
  var t = t
  if t.path.len > 0: t.locked = cfg.pages[editPage].tiles[editSlot].locked   # Editor kennt den Schutz nicht
  cfg.pages[editPage].tiles[editSlot] = t
  saveCfg()
  InvalidateRect(hwnd, nil, FALSE)

proc tileMenu(i: int) =
  let t = cfg.pages[page].tiles[i]
  var m: seq[MenuItem]
  let empty = t.path.len == 0
  if not empty:
    m.add item(201, "Als Administrator starten")
    m.add item(206, "Immer als Administrator", t.admin)
    m.add item(207, "Kachel schützen", t.locked)
  m.add item(204, if empty: "Kachel anlegen …" else: "Kachel bearbeiten …")
  if not empty:
    m.add item(203, "Kachel leeren")
    if cfg.pages.len > 1:
      var sub: seq[MenuItem]
      for p, pg in cfg.pages:
        if p != page: sub.add item(210 + p, if pg.name.len > 0: pg.name else: "Seite " & $(p + 1))
      m.add submenu("Auf Seite verschieben", sub)
  m.add sep()
  m.add item(205, "Konfiguration …")
  inMenu = true   # Menü darf den Fokusverlust-Hide nicht auslösen
  let cmd = popupMenu(m, cfg.translucent)
  inMenu = false
  case cmd
  of 201: launch(i, false, true)
  of 204:
    hideOverlay()
    (editSlot, editPage) = (i, page)
    openTileEdit(t, onTileEdited)
  of 203:
    remember()
    cfg.pages[page].tiles[i] = Tile()
    saveCfg()
    InvalidateRect(hwnd, nil, FALSE)
  of 205: (hideOverlay(); openSettings(cfg, onSettingsSave))   # wie F2
  of 206:   # dauerhaft umschalten; launch wertet t.admin aus
    remember()
    cfg.pages[page].tiles[i].admin = not t.admin
    saveCfg()
    InvalidateRect(hwnd, nil, FALSE)
  of 207:   # Schutz vor Überschreiben per Drop
    remember()
    cfg.pages[page].tiles[i].locked = not t.locked
    saveCfg()
    InvalidateRect(hwnd, nil, FALSE)
  of 210 .. 213:   # auf die erste freie Kachel der Zielseite
    let p = cmd - 210
    let j = firstFree(cfg.pages[p], grid.slots)
    if j < 0: MessageBeep(MB_ICONWARNING)   # Zielseite voll
    else:
      remember()
      cfg.pages[p].tiles[j] = t
      cfg.pages[page].tiles[i] = Tile()
      saveCfg()
      InvalidateRect(hwnd, nil, FALSE)
  else: discard
  if IsWindowVisible(hwnd) != 0: grabFocus()

proc themeChanged() =
  setBlur(cfg.translucent)   # Acrylic-Tönung hängt am Modus
  InvalidateRect(hwnd, nil, FALSE)
  if IsWindowVisible(hwnd) != 0: placeShadow()   # Schattenstärke hängt am Modus
  invalidateSettings()

proc trayMenu() =
  SetForegroundWindow(hwnd)  # Vordergrundrecht für das Menüfenster
  case popupMenu(@[item(103, "Einstellungen …"), item(101, "Konfigurationsdatei öffnen"), item(102, "Neu laden"),
                   item(104, "Dunkles Design", dark),   # Testschalter, nicht gespeichert
                   sep(), item(IdQuit, "Beenden")], cfg.translucent)
  of IdQuit: DestroyWindow(hwnd)
  of 101: discard shellRun("open", "notepad.exe", "\"" & cfgPath & "\"", "")
  of 102: reloadConfig()
  of 103: openSettings(cfg, onSettingsSave)
  of 104: dark = not dark; themeChanged()
  else: discard

proc wndProcImpl(h: HWND, msg: UINT, wp: WPARAM, lp: LPARAM): LRESULT =
  case msg
  of WM_HOTKEY, WmToggle:
    if IsWindowVisible(h) != 0: hideOverlay() else: showOverlay()
  of WmTray:
    if LOWORD(lp) == WM_RBUTTONUP: trayMenu()
    elif LOWORD(lp) == WM_LBUTTONUP: showOverlay()
  of WM_PAINT:
    var ps: PAINTSTRUCT
    BeginPaint(h, addr ps); paint(); EndPaint(h, addr ps)
  of WM_ERASEBKGND: return 1
  of WM_SETTINGCHANGE:
    if isThemeMsg(lp): (refreshTheme(); themeChanged())
  of WM_ACTIVATE:
    if LOWORD(wp) == WA_INACTIVE and not inMenu and GetTickCount() >= keepUntil:
      # Maustaste gedrückt = evtl. Datei-Drag aus anderem Fenster auf eine Kachel: erst nach dem Loslassen ausblenden
      if GetAsyncKeyState(VK_LBUTTON) < 0: SetTimer(h, 2, 50, nil)
      else: hideOverlay()
  of WM_TIMER:
    case int wp
    of 1:
      grabFocus()
      if GetTickCount() >= keepUntil:
        KillTimer(h, 1)
        if GetForegroundWindow() != h: hideOverlay()
    of 2:
      if GetAsyncKeyState(VK_LBUTTON) >= 0:   # losgelassen
        KillTimer(h, 2)
        var pt: POINT
        GetCursorPos(addr pt)
        # Drop ist nur über dem Overlay möglich: nur dann auf die Drop-Nachricht warten, sonst sofort schließen
        if WindowFromPoint(pt) == h: SetTimer(h, 3, 300, nil)
        elif GetForegroundWindow() != h: hideOverlay()
    of 7:   # beim Verschieben über einem Seitenpunkt verweilt: Seite wechseln
      KillTimer(h, 7)
      if moving and dotHover >= 0: setPage(dotHover)
    of 6:   # Haltezeit um: Verschiebe-Modus
      KillTimer(h, 6)
      if dragFrom >= 0 and GetAsyncKeyState(VK_LBUTTON) < 0:
        moving = true
        InvalidateRect(h, nil, FALSE)
        SetCursor(LoadCursorW(0, IDC_SIZEALL))   # bleibt bis zum Loslassen: mit Capture kommt kein WM_SETCURSOR
    of 5:   # Windows entfernt hängende LL-Hooks still: regelmäßig neu setzen
      if hooksActive():
        dropMouseHook(); applyHotkey(); applyHook()
    of 4:   # Klick außerhalb: über dieselbe Nachfrist wie beim Drag schließen (Drop auf Kachel bleibt möglich)
      let down = GetAsyncKeyState(VK_LBUTTON) < 0 or GetAsyncKeyState(VK_RBUTTON) < 0 or GetAsyncKeyState(VK_MBUTTON) < 0
      var pt: POINT
      GetCursorPos(addr pt)
      if down and not wasDown and not inMenu and WindowFromPoint(pt) != h: SetTimer(h, 2, 50, nil)
      wasDown = down
    else:
      KillTimer(h, 3)
      if GetForegroundWindow() != h: hideOverlay()
  of WM_DROPFILES:   # .exe/.lnk auf eine Kachel
    let hd = cast[HDROP](wp)
    var pt: POINT
    DragQueryPoint(hd, addr pt)
    var tiles: seq[Tile]
    for k in 0 ..< int DragQueryFileW(hd, cast[UINT](-1), nil, 0):
      var b: array[520, WCHAR]
      if DragQueryFileW(hd, UINT k, cast[LPWSTR](addr b[0]), 520) == 0: continue
      let f = wstr b
      if not (fileExists(f) or dirExists(f)): continue
      let (dir0, base0, ext) = f.splitFile
      var t = Tile(name: (if base0.len > 0: base0 else: dir0.lastPathPart), path: f)   # Ordner/Laufwerk ohne Dateinamen
      if ext.toLowerAscii == ".lnk":
        let r = resolveLnk(f)
        if r.path.len > 0: (t.path = r.path; t.args = r.args; t.dir = r.dir)
      tiles.add t
    DragFinish(hd)
    let slot = hitTest(grid, int pt.x, int pt.y, curDpi)
    KillTimer(h, 2); KillTimer(h, 3)
    if tiles.len == 0 or slot < 0: MessageBeep(MB_ICONERROR)
    elif cfg.pages[page].tiles[slot].locked:
      MessageBeep(MB_ICONWARNING)
      notify("Kachel geschützt", "„" & cfg.pages[page].tiles[slot].name & "“ wird nicht ersetzt (Rechtsklick → Kachel schützen).")
    else:
      let old = cfg.pages[page].tiles[slot]
      var ok = true
      if old.path.len > 0:
        let oldName = if old.name.len > 0: old.name else: old.path.extractFilename
        inMenu = true   # Dialog darf den Fokusverlust-Hide nicht auslösen
        ok = MessageBoxW(h, "„" & oldName & "“ durch „" & tiles[0].name & "“ ersetzen?", "LaunchGrid",
                         MB_YESNO or MB_ICONQUESTION) == IDYES
        inMenu = false
      if ok:
        remember()
        let slots = dropSlots(cfg.pages[page], slot, tiles.len, grid.slots)
        for k, s in slots: cfg.pages[page].tiles[s] = tiles[k]
        if slots.len < tiles.len: MessageBeep(MB_ICONWARNING)   # nicht genug freie Kacheln auf der Seite
        saveCfg()
        InvalidateRect(h, nil, FALSE)
    grabFocus()   # Overlay nach dem Drop sichtbar und bedienbar lassen
  of WM_RBUTTONUP:
    let i = hitTest(grid, int GET_X_LPARAM(lp), int GET_Y_LPARAM(lp), curDpi)
    if i >= 0:
      setFocus i
      tileMenu i
  of WM_MOUSEMOVE:   # nur echte Bewegung: synthetische Moves (Fenster unter ruhender Maus) würden den Tastaturfokus zurücksetzen
    if lp != lastMove:
      lastMove = lp
      setFocus hitTest(grid, int GET_X_LPARAM(lp), int GET_Y_LPARAM(lp), curDpi)
      if moving:
        (dragX, dragY) = (int GET_X_LPARAM(lp), int GET_Y_LPARAM(lp))
        let d = dotAt(dragX, dragY)
        if d != dotHover:
          dotHover = d
          if d >= 0 and d != page: SetTimer(h, 7, 400, nil) else: KillTimer(h, 7)
        InvalidateRect(h, nil, FALSE)
  of WM_LBUTTONDOWN:
    if showHelp: (showHelp = false; InvalidateRect(h, nil, FALSE))
    else:
      dragFrom = hitTest(grid, int GET_X_LPARAM(lp), int GET_Y_LPARAM(lp), curDpi)
      discard SetCapture(h)   # Loslassen außerhalb der Kachel (Umsortieren) weiter mitbekommen
      if dragFrom >= 0:
        let r = tileRect(grid, dragFrom, curDpi)
        (dragX, dragY) = (int GET_X_LPARAM(lp), int GET_Y_LPARAM(lp))
        (grabDx, grabDy) = (dragX - r.l, dragY - r.t)
        dragPage = page
        SetTimer(h, 6, 400, nil)   # langer Klick = verschieben
  of WM_CAPTURECHANGED:
    dragFrom = -1
    if moving: (SetCursor(LoadCursorW(0, IDC_ARROW)); InvalidateRect(h, nil, FALSE))
    moving = false
    dotHover = -1
    KillTimer(h, 6); KillTimer(h, 7)
  of WM_LBUTTONUP, WM_MBUTTONUP:   # Mitte: Overlay bleibt offen; Strg+Klick: als Admin
    let i = hitTest(grid, int GET_X_LPARAM(lp), int GET_Y_LPARAM(lp), curDpi)
    let down = dragFrom
    let mv = moving and msg == WM_LBUTTONUP   # vor ReleaseCapture lesen: WM_CAPTURECHANGED setzt es zurück
    if msg == WM_LBUTTONUP: (dragFrom = -1; ReleaseCapture())
    if i >= 0:
      if msg == WM_MBUTTONUP or (down == i and not mv): launch(i, msg == WM_MBUTTONUP, GetKeyState(VK_CONTROL) < 0)
      elif mv and down >= 0 and (dragPage, down) != (page, i):   # nach langem Klick auf andere Kachel (auch andere Seite): tauschen, auf leere = verschieben
        remember()
        swap(cfg.pages[dragPage].tiles[down], cfg.pages[page].tiles[i])
        focus = i
        saveCfg()
        InvalidateRect(h, nil, FALSE)
    elif msg == WM_LBUTTONUP and down < 0:   # Klick auf einen Seitenpunkt
      let d = dotAt(int GET_X_LPARAM(lp), int GET_Y_LPARAM(lp))
      if d >= 0: setPage(d)
  of WM_MOUSEWHEEL: setPage(page + (if GET_WHEEL_DELTA_WPARAM(wp) > 0: -1 else: 1))
  of WM_CHAR:
    if wp == ord('?'): (showHelp = not showHelp; InvalidateRect(h, nil, FALSE))
  of WM_KEYDOWN:
    let shift = GetKeyState(VK_SHIFT) < 0
    let ctrl = GetKeyState(VK_CONTROL) < 0
    var ch = int wp
    if ctrl and ch == ord('Z'): (undo(); return 0)   # vor den Kachel-Tasten: Strg+Taste startet sonst als Admin
    if ch in int(VK_NUMPAD0) .. int(VK_NUMPAD9): ch = ord('0') + ch - int(VK_NUMPAD0)
    let slot = if ch < 128: keys().find(char ch) else: -1
    if slot >= 0:   # 1-Tasten-Start; Umschalt = Overlay bleibt offen, Strg = als Admin
      setFocus slot
      if cfg.quickLaunch: launch(slot, shift, ctrl)   # sonst nur fokussieren, Enter startet
      return 0
    case ch
    of VK_ESCAPE: (if showHelp: (showHelp = false; InvalidateRect(h, nil, FALSE)) else: hideOverlay())
    of VK_F1: (showHelp = not showHelp; InvalidateRect(h, nil, FALSE))
    of VK_F2: (hideOverlay(); openSettings(cfg, onSettingsSave))
    of VK_RETURN: launch(focus, shift, ctrl)
    of VK_TAB: setPage(page + (if shift: -1 else: 1))
    of VK_SPACE: setPage(page + 1)
    of ord('1') .. ord('4'): (if ch - ord('1') < cfg.pages.len: setPage(ch - ord('1')))
    of VK_LEFT: setFocus(if focus mod grid.cols > 0: focus - 1 else: focus)
    of VK_RIGHT: setFocus(if focus mod grid.cols < grid.cols - 1: focus + 1 else: focus)
    of VK_UP: setFocus(if focus >= grid.cols: focus - grid.cols else: focus)
    of VK_DOWN: setFocus(if focus + grid.cols < grid.slots: focus + grid.cols else: focus)
    else: discard
  of WM_DESTROY: PostQuitMessage(0)
  else: return DefWindowProcW(h, msg, wp, lp)
  0

proc makeAppIcon(): HICON =
  ## 32x32-Icon zur Laufzeit: 3x3-Kachelraster, Mitte in Cyan (spart eine Resource-Datei).
  const N = 32
  var px: array[N * N, uint32]
  for y in 0 ..< N:
    for x in 0 ..< N:
      let (cx, cy, ix, iy) = (x div 11, y div 11, x mod 11, y mod 11)
      if cx > 2 or cy > 2 or ix > 8 or iy > 8: continue
      if ix in [0, 8] and iy in [0, 8]: continue   # Ecken abrunden
      px[y * N + x] = if cx == 1 and cy == 1: 0xFF3DD6F5'u32 else: 0xFFB8C4D9'u32
  var ii = ICONINFO(fIcon: TRUE, hbmColor: CreateBitmap(N, N, 1, 32, addr px[0]), hbmMask: CreateBitmap(N, N, 1, 1, nil))
  result = CreateIconIndirect(addr ii)
  DeleteObject(ii.hbmColor); DeleteObject(ii.hbmMask)

proc wndProc(h: HWND, msg: UINT, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  if msg == wmTaskbar:   # Explorer neu gestartet: Tray-Icon neu anlegen
    Shell_NotifyIconW(NIM_ADD, addr nid)
    return 0
  try: wndProcImpl(h, msg, wp, lp)
  except Exception: 0   # eine Ausnahme darf das residente LaunchGrid nicht beenden

proc main() =
  discard setDpiCtx(cast[pointer](-4))  # PER_MONITOR_AWARE_V2
  let mtx = CreateMutexW(nil, TRUE, "LaunchGridSingleton")
  if GetLastError() == ERROR_ALREADY_EXISTS:   # läuft schon: das vorhandene Overlay ein-/ausblenden statt still zu beenden
    PostMessageW(FindWindowW("LaunchGridWnd", nil), WmToggle, 0, 0)
    return
  if not initGfx():
    MessageBoxW(0, "Direct2D/DirectWrite nicht verfügbar", "LaunchGrid", MB_ICONERROR)
    return
  let inst = GetModuleHandleW(nil)
  var wc = WNDCLASSEXW(cbSize: UINT sizeof(WNDCLASSEXW), lpfnWndProc: wndProc, hInstance: inst,
    hCursor: LoadCursorW(0, IDC_ARROW), lpszClassName: "LaunchGridWnd")
  RegisterClassExW(addr wc)
  hwnd = CreateWindowExW(WS_EX_TOPMOST or WS_EX_TOOLWINDOW, "LaunchGridWnd",
    "LaunchGrid", WS_POPUP, 0, 0, 388, 384, 0, 0, inst, nil)
  shadowWnd = newShadow()

  wmTaskbar = RegisterWindowMessageW("TaskbarCreated")
  discard coInit(nil, 2)
  cfgPath = getConfigDir() / "LaunchGrid" / "config.json"   # %APPDATA%: schreibbar, auch wenn die exe unter Programme liegt
  try:
    createDir(cfgPath.parentDir)
    migrateConfig(getAppFilename().parentDir / "config.json", cfgPath)
  except OSError, IOError: discard   # loadConfig fällt auf Standardwerte zurück
  cfg = loadConfig(cfgPath)
  refreshTheme()
  DragAcceptFiles(hwnd, TRUE)
  discard msgFilter(hwnd, WM_DROPFILES, 1, nil)      # UIPI: auch von höher privilegierten Prozessen (Explorer als Admin)
  discard msgFilter(hwnd, 0x49, 1, nil)              # WM_COPYGLOBALDATA
  applyConfig()
  nid = NOTIFYICONDATAW(cbSize: DWORD sizeof(NOTIFYICONDATAW), hWnd: hwnd, uID: 1,
    uFlags: NIF_MESSAGE or NIF_ICON or NIF_TIP, uCallbackMessage: WmTray,
    hIcon: makeAppIcon())
  for i, c in "LaunchGrid": nid.szTip[i] = WCHAR c
  Shell_NotifyIconW(NIM_ADD, addr nid)
  SetTimer(hwnd, 5, 300_000, nil)
  reportMissing()
  if not hotkeyOk and paramCount() == 0:
    MessageBoxW(0, "Hotkey \"" & cfg.hotkey & "\" ist belegt (config.json: \"hotkey\" ändern)", "LaunchGrid", MB_ICONWARNING)
  if paramCount() > 0 and paramStr(1) == "--show": showOverlay()  # Test/Debug
  var m: MSG
  while GetMessageW(addr m, 0, 0, 0) > 0:
    if not handleMsg(m): (TranslateMessage(addr m); DispatchMessageW(addr m))
  Shell_NotifyIconW(NIM_DELETE, addr nid)
  CloseHandle(mtx)

main()
