## Meilenstein 1: Overlay, Direct2D-Raster, Tray, Hotkey (Alt+Leertaste).
## Direct2D/DirectWrite haben kein winim-Binding -> minimale vtable-Aufrufe.
import winim/lean
import winim/inc/shellapi
import std/os
import std/[strutils, tables]
import layout, config, d2d, settings, tiledit

const
  WmToggle = WM_APP + 2   # später vom WH_MOUSE_LL-Hook gepostet
  WmTray = WM_APP + 1
  IdHotkey = 1
  IdQuit = 100
proc shGetImageList(i: int32, iid: ptr GUID, o: ptr pointer): HRESULT
  {.stdcall, dynlib: "shell32", importc: "SHGetImageList".}
proc msgFilter(h: HWND, m: UINT, a: DWORD, p: pointer): WINBOOL
  {.stdcall, dynlib: "user32", importc: "ChangeWindowMessageFilterEx".}

proc getIcon(path: string): pointer   # Cache, unten
proc clearIcons()

const
  CBg = 0x181A1F
  CTile = 0x232730
  CHover = 0x2E3440
  CText = 0xECEFF4
  CMuted = 0x8F98A8
  Palette = [0x5E81AC, 0x88C0D0, 0xA3BE8C, 0xEBCB8B, 0xD08770, 0xB48EAD, 0xBF616A, 0x81A1C1, 0x8FBCBB]


var
  hwnd: HWND
  rt, brush, fmtName, fmtBadge, fmtInit, fmtLeft: pointer
  showHelp: bool     # Tastenübersicht über den Kacheln
  dragFrom = -1      # Kachel, auf der die linke Maustaste gedrückt wurde (Klick oder Umsortieren)
  cAccent = 0x5E81AC   # Akzentfarbe aus cfg.accent (applyConfig)
  curDpi = 96
  page = 0
  focus = 0
  cfg: Config
  grid = DefaultGrid   # aus cfg abgeleitet (applyConfig)
  cfgPath: string
  hotkeyOk = true
  blurOn: bool       # Acrylic-Blur hinter dem Fenster (= Einstellung "Transparenz")

proc keys(): string = keyChars(grid, cfg.numpad)

proc makeTarget() =
  if rt != nil: return
  let (w, h) = winSize(grid, curDpi)
  (rt, brush) = makeHwndTarget(hwnd, w, h, blurOn)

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
  var bg = col(CBg, if blurOn: 0'f32 else: 1'f32)   # Blur: Hintergrund durchsichtig, Kacheln leicht deckend
  let ta = if blurOn: 0.82'f32 else: 1'f32
  beginDraw(rt)
  clear(rt, bg)
  for i in 0 ..< grid.slots:
    let r = tileRect(grid, i, dpi)
    let name = cfg.pages[page].tiles[i].name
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
    if name.len == 0: continue
    # Icon-Platzhalter 48x48 (echte Icons: Meilenstein 3)
    let cx = (L + R) / 2
    let iy = if cfg.hideLabels: (T + B) / 2 - s(24) else: T + s(14)   # ohne Beschriftung mittig
    var ic = RRect(rc: RectF(l: cx - s(24), t: iy, r: cx + s(24), b: iy + s(48)), rx: s(10), ry: s(10))
    let ico = getIcon(cfg.pages[page].tiles[i].path)
    if ico != nil: drawBitmap(rt, ico, ic.rc)
    else:   # kein Icon auffindbar (z.B. ms-settings:): farbiger Platzhalter mit Anfangsbuchstabe
      fill(Palette[(i + page * 3) mod Palette.len]); fillRR(rt, ic, brush)
      fill(CBg); drawText(rt, $name[0], fmtInit, ic.rc, brush)
    if cfg.hideLabels: continue
    var tr = RectF(l: L + s(4), t: B - s(28), r: R - s(4), b: B - s(6))
    fill(CText); drawText(rt, ellipsize(name), fmtName, tr, brush)
  if cfg.glow and focus in 0 ..< grid.slots:   # weicher Akzent-Schein um die fokussierte Kachel
    let r = tileRect(grid, focus, dpi)
    for k in 1 .. 3:
      let e = s(2 * k)
      var g = RRect(rc: RectF(l: float32(r.l) - e, t: float32(r.t) - e, r: float32(r.r) + e, b: float32(r.b) + e), rx: s(8) + e, ry: s(8) + e)
      fill(cAccent, 0.32 / float32 k); drawRR(rt, g, brush, s(2))
  # Seiten-Indikator
  let (w, h) = winSize(grid, dpi)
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
      fill(CText); drawText(rt, "Tastenkürzel\n\nTaste der Kachel – starten\nUmschalt + Taste – starten, offen lassen\nStrg + Taste – als Administrator\nPfeile, Enter – Fokus, starten\nTab, 1–4 – Seite wechseln\nF2 – Einstellungen\nRechtsklick – Kachel bearbeiten\nZiehen – Kacheln tauschen\n? oder F1 – diese Hilfe\nEsc – schließen", fmtLeft, tr, brush)
  if endDraw(rt) == RecreateTarget:
    clearIcons()   # Bitmaps gehören zum Target
    release brush; release rt

var
  keepUntil: DWORD   # Multi-Start: bis dahin Fokusverlust ignorieren und Fokus zurückholen
  inMenu: bool       # Kontextmenü offen: Fokusverlust ignorieren
  hook: HHOOK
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
  if missing.len > 0: notify("SpatialLauncher", "Ziel nicht gefunden: " & missing.join(", "))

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
  SetProcessWorkingSetSize(GetCurrentProcess(), SIZE_T(-1), SIZE_T(-1))  # Leerlauf-RAM trimmen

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
  SetWindowRgn(hwnd, CreateRoundRectRgn(0, 0, int32 w + 1, int32 h + 1, int32 sc(20, curDpi), int32 sc(20, curDpi)), TRUE)
  if rt != nil: resizeRT(rt, w, h)
  showHelp = false
  ShowWindow(hwnd, SW_SHOW)
  grabFocus()
  wasDown = true   # laufender Klick (z.B. Maus-Trigger) zählt nicht als Außenklick
  SetTimer(hwnd, 4, 100, nil)
  InvalidateRect(hwnd, nil, FALSE)

proc setPage(p: int) =
  page = (p + cfg.pages.len) mod cfg.pages.len
  InvalidateRect(hwnd, nil, FALSE)

proc setFocus(i: int) =
  if i != focus and i >= 0:
    focus = i
    InvalidateRect(hwnd, nil, FALSE)

proc coInit(r: pointer, f: uint32): HRESULT {.stdcall, dynlib: "ole32", importc: "CoInitializeEx".}
proc coCreate(clsid: ptr GUID, outer: pointer, ctx: uint32, iid: ptr GUID, o: ptr pointer): HRESULT
  {.stdcall, dynlib: "ole32", importc: "CoCreateInstance".}

proc wstr(b: var array[520, WCHAR]): string = $cast[PWCHAR](addr b[0])

proc resolveLnk(lnk: string): Tile =
  ## Ziel, Argumente und Arbeitsverzeichnis einer .lnk (IShellLinkW + IPersistFile). path == "" bei Fehler.
  let z = [0xC0'u8, 0, 0, 0, 0, 0, 0, 0x46]
  var cls = guid(0x00021401, 0, 0, z)    # CLSID_ShellLink
  var iSl = guid(0x000214F9, 0, 0, z)    # IID_IShellLinkW
  var iPf = guid(0x0000010b, 0, 0, z)    # IID_IPersistFile
  var sl, pf: pointer
  if coCreate(addr cls, nil, 1, addr iSl, addr sl) < 0: return
  if cast[proc(t: pointer, i: ptr GUID, o: ptr pointer): HRESULT {.stdcall.}](vt(sl, 0))(sl, addr iPf, addr pf) >= 0:
    let w = newWideCString(lnk)
    if cast[proc(t: pointer, f: pointer, m: uint32): HRESULT {.stdcall.}](vt(pf, 5))(pf, unsafeAddr w[0], 0) >= 0:
      var a, b, c: array[520, WCHAR]
      type Get = proc(t: pointer, s: pointer, n: int32): HRESULT {.stdcall.}
      if cast[proc(t: pointer, s: pointer, n: int32, fd: pointer, fl: uint32): HRESULT {.stdcall.}](vt(sl, 3))(sl, addr a, 520, nil, 0) >= 0:
        result.path = wstr a
      discard cast[Get](vt(sl, 10))(sl, addr b, 520)   # GetArguments
      discard cast[Get](vt(sl, 8))(sl, addr c, 520)    # GetWorkingDirectory
      result.args = wstr b; result.dir = wstr c
  release pf; release sl

proc findOnPath(p: string): string =
  ## Vollständiger Pfad auch für "notepad.exe" & Co. (PATH/System32); "" wenn nicht gefunden.
  if fileExists(p) or dirExists(p): return p
  let w = newWideCString(p)
  var b: array[520, WCHAR]
  if SearchPathW(nil, cast[LPCWSTR](unsafeAddr w[0]), nil, 520, cast[LPWSTR](addr b[0]), nil) > 0: wstr b else: ""

proc isRemote(p: string): bool =
  p.startsWith("\\\\") or (p.len >= 3 and p[1] == ':' and GetDriveTypeW(newWideCString(p[0 .. 2])) == DRIVE_REMOTE)

proc loadIcon(path: string): pointer =
  ## 48x48-Icon (SHIL_EXTRALARGE) -> premultiplied ID2D1Bitmap. nil wenn nichts gefunden.
  var p = path
  if p.toLowerAscii.endsWith(".lnk") and not isRemote(p):
    let r = resolveLnk(p)
    if r.path.len > 0: p = r.path
  let remote = isRemote(p)   # Netzpfade: kein Plattenzugriff beim Start (Icon nach Endung), sonst hängt er bei Offline-Servern
  if not remote:
    p = findOnPath(p)
    if p.len == 0: return nil
  let wp = newWideCString(p)
  var fi: SHFILEINFOW
  if SHGetFileInfoW(cast[LPCWSTR](unsafeAddr wp[0]), DWORD FILE_ATTRIBUTE_NORMAL, addr fi, UINT sizeof(fi),
                    UINT(if remote: SHGFI_SYSICONINDEX or SHGFI_USEFILEATTRIBUTES else: SHGFI_SYSICONINDEX)) == 0: return nil
  var iid = guid(0x46EB5926, 0x582E, 0x4017, [0x9F'u8, 0xDF, 0xE8, 0x99, 0x8D, 0xAA, 0x09, 0x50])  # IID_IImageList
  var il: pointer
  var hic: HICON
  if shGetImageList(2, addr iid, addr il) < 0: return nil
  discard cast[proc(t: pointer, i: int32, f: uint32, h: ptr HICON): HRESULT {.stdcall.}](vt(il, 10))(il, fi.iIcon, 1, addr hic)
  release il
  if hic == 0: return nil
  var ii: ICONINFO
  if GetIconInfo(hic, addr ii) != 0:
    var bm: BITMAP
    discard GetObjectW(ii.hbmColor, int32 sizeof(BITMAP), addr bm)
    let (w, h) = (int bm.bmWidth, int bm.bmHeight)
    if w > 0 and h > 0:
      var bi: BITMAPINFO
      bi.bmiHeader.biSize = DWORD sizeof(BITMAPINFOHEADER)
      bi.bmiHeader.biWidth = LONG w
      bi.bmiHeader.biHeight = LONG(-h)   # top-down
      bi.bmiHeader.biPlanes = 1
      bi.bmiHeader.biBitCount = 32
      var px = newSeq[uint32](w * h)
      let dc = GetDC(0)
      discard GetDIBits(dc, ii.hbmColor, 0, UINT h, addr px[0], addr bi, DIB_RGB_COLORS)
      discard ReleaseDC(0, dc)
      var anyAlpha = false
      for v in px:
        if v shr 24 != 0: (anyAlpha = true; break)
      for v in px.mitems:   # straight -> premultiplied; Icons ohne Alphakanal: voll deckend (shortcut: Maske ignoriert)
        let a = if anyAlpha: v shr 24 else: 255'u32
        v = (a shl 24) or ((((v shr 16) and 255) * a div 255) shl 16) or
            ((((v shr 8) and 255) * a div 255) shl 8) or ((v and 255) * a div 255)
      var bp = BmpProps(fmt: 87, alpha: 1, dx: 96, dy: 96)   # B8G8R8A8_UNORM, premultiplied
      discard cast[proc(t: pointer, s: SizeU, d: pointer, pitch: uint32, p: ptr BmpProps, o: ptr pointer): HRESULT {.stdcall.}](
        vt(rt, 4))(rt, SizeU(w: uint32 w, h: uint32 h), addr px[0], uint32(w * 4), addr bp, addr result)
    discard DeleteObject(ii.hbmColor); discard DeleteObject(ii.hbmMask)
  discard DestroyIcon(hic)

var iconCache: Table[string, pointer]   # Pfad -> ID2D1Bitmap (nil = kein Icon)

proc clearIcons() =
  for v in iconCache.mvalues: release v
  iconCache.clear()

proc getIcon(path: string): pointer =
  if path.len == 0 or rt == nil: return nil
  if path notin iconCache: iconCache[path] = loadIcon(path)
  iconCache[path]

proc preloadIcons() =
  ## Alle Icons einmal laden, damit das Einblenden keine Plattenzugriffe auslöst.
  makeTarget()
  missing.setLen 0
  for pg in cfg.pages:
    for t in pg.tiles:
      # URIs wie "ms-settings:" haben nie ein Icon und sind kein Fehler
      if getIcon(t.path) == nil and t.path.len > 0 and t.path.find(':') <= 1: missing.add t.name

proc shellRun(verb, path, args, dir: string): bool =
  # explizite Wide-Strings statt winim-Konverter (Zeiger müssen den Aufruf überleben); leer -> nil
  let wv = newWideCString(verb)
  let wpth = newWideCString(path)
  let wa = newWideCString(args)
  let wd = newWideCString(dir)
  template p(w: WideCString, s: string): LPCWSTR = (if s.len > 0: cast[LPCWSTR](unsafeAddr w[0]) else: nil)
  cast[int](ShellExecuteW(0, p(wv, verb), p(wpth, path), p(wa, args), p(wd, dir), SW_SHOWNORMAL)) > 32

proc launch(slot: int, keepOpen, admin: bool) =
  var t = cfg.pages[page].tiles[slot]
  if t.path.len == 0: return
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

var
  kbHook: HHOOK
  hkMods, hkVk: int
  swallowUp: bool

proc kbProc(code: int32, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  ## Fallback für Hotkeys, die RegisterHotKey nicht annimmt (z.B. Win+Leertaste, vom System reserviert).
  if code == HC_ACTION:
    let vk = int cast[ptr KBDLLHOOKSTRUCT](lp).vkCode
    if vk == hkVk:
      if wp == WM_KEYDOWN or wp == WM_SYSKEYDOWN:
        let mods = (if GetAsyncKeyState(VK_MENU) < 0: 1 else: 0) or (if GetAsyncKeyState(VK_CONTROL) < 0: 2 else: 0) or
                   (if GetAsyncKeyState(VK_SHIFT) < 0: 4 else: 0) or
                   (if GetAsyncKeyState(VK_LWIN) < 0 or GetAsyncKeyState(VK_RWIN) < 0: 8 else: 0)
        if mods == hkMods:
          swallowUp = true
          PostMessageW(hwnd, WmToggle, 0, 0)
          if (hkMods and 8) != 0:   # Dummy-Taste, damit das Loslassen der Win-Taste nicht das Startmenü öffnet
            keybd_event(0xFF, 0, 0, 0); keybd_event(0xFF, 0, KEYEVENTF_KEYUP, 0)
          return 1
      elif swallowUp and (wp == WM_KEYUP or wp == WM_SYSKEYUP):
        swallowUp = false
        return 1
  CallNextHookEx(0, code, wp, lp)

proc applyHotkey() =
  UnregisterHotKey(hwnd, IdHotkey)
  if kbHook != 0: (UnhookWindowsHookEx(kbHook); kbHook = 0)
  var hk = parseHotkey(cfg.hotkey)
  if not hk.ok: hk = (true, 8, 0x20)   # ungültig -> Win+Leertaste
  hotkeyOk = RegisterHotKey(hwnd, IdHotkey, UINT(hk.mods or MOD_NOREPEAT), UINT hk.vk) != 0
  if not hotkeyOk:
    (hkMods, hkVk) = (hk.mods, hk.vk)
    kbHook = SetWindowsHookExW(WH_KEYBOARD_LL, kbProc, GetModuleHandleW(nil), 0)
    hotkeyOk = kbHook != 0

proc mouseProc(code: int32, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  ## Strikt minimal: XButton1 -> Toggle posten und schlucken (sonst löst auch "Zurück" aus).
  if code == HC_ACTION and (wp == WM_XBUTTONDOWN or wp == WM_XBUTTONUP) and
     (cast[ptr MSLLHOOKSTRUCT](lp).mouseData shr 16) == 1:
    if wp == WM_XBUTTONDOWN: PostMessageW(hwnd, WmToggle, 0, 0)
    return 1
  CallNextHookEx(0, code, wp, lp)

proc applyHook() =
  if cfg.mouseTrigger and hook == 0:
    hook = SetWindowsHookExW(WH_MOUSE_LL, mouseProc, GetModuleHandleW(nil), 0)
  elif not cfg.mouseTrigger and hook != 0:
    UnhookWindowsHookEx(hook); hook = 0

type
  AccentPolicy = object
    state, flags, color, anim: int32
  WinCompAttr = object
    attr: int32
    data: pointer
    size: csize_t

proc setWca(h: HWND, d: ptr WinCompAttr): WINBOOL {.stdcall, dynlib: "user32", importc: "SetWindowCompositionAttribute".}

proc setBlur(on: bool) =
  ## Acrylic-Blur (undokumentierte API, Win10+): Fenster ohne WS_EX_LAYERED, Zeichenfläche mit Alpha.
  blurOn = on
  var ex = GetWindowLongPtrW(hwnd, GWL_EXSTYLE)
  ex = if on: ex and not LONG_PTR WS_EX_LAYERED else: ex or LONG_PTR WS_EX_LAYERED
  SetWindowLongPtrW(hwnd, GWL_EXSTYLE, ex)
  if not on: SetLayeredWindowAttributes(hwnd, 0, 255, LWA_ALPHA)
  var ap = AccentPolicy(state: if on: 4 else: 0, color: cast[int32](0xB0181A1F'u32))   # AABBGGRR
  var d = WinCompAttr(attr: 19, data: addr ap, size: csize_t sizeof(ap))   # WCA_ACCENT_POLICY
  discard setWca(hwnd, addr d)

proc setAutostart(on: bool) =
  var k: HKEY
  if RegOpenKeyExW(HKEY_CURRENT_USER, "Software\\Microsoft\\Windows\\CurrentVersion\\Run", 0, KEY_SET_VALUE, addr k) != 0: return
  if on:
    let v = newWideCString("\"" & getAppFilename() & "\"")
    discard RegSetValueExW(k, "SpatialLauncher", 0, REG_SZ, cast[ptr BYTE](unsafeAddr v[0]), DWORD((v.len + 1) * 2))
  else: discard RegDeleteValueW(k, "SpatialLauncher")
  RegCloseKey(k)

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

proc reloadConfig() =
  cfg = loadConfig(cfgPath)
  page = 0
  applyConfig()
  reportMissing()

proc saveCfg() =
  try: saveConfig(cfg, cfgPath)
  except IOError: MessageBeep(MB_ICONERROR)   # z.B. kein Schreibrecht neben der exe

proc onSettingsSave(c: Config) =
  ## Einstellungen übernehmen; die Kacheln (pages) kommen aus dem laufenden Stand, nicht aus der Dialog-Kopie.
  let pages = cfg.pages
  if cfg.autostart and not c.autostart: setAutostart(false)   # nur bei bewusster Änderung (kein fremder Run-Eintrag wird beim Start gelöscht)
  cfg = c
  cfg.pages = pages
  saveCfg()
  applyConfig()

var editSlot, editPage: int

proc onTileEdited(t: Tile) =
  cfg.pages[editPage].tiles[editSlot] = t
  saveCfg()
  InvalidateRect(hwnd, nil, FALSE)

proc tileMenu(i: int) =
  let t = cfg.pages[page].tiles[i]
  let m = CreatePopupMenu()
  let empty = t.path.len == 0
  if not empty:
    AppendMenuW(m, MF_STRING, 201, "Als Administrator starten")
    AppendMenuW(m, MF_STRING, 202, "Dateipfad im Explorer öffnen")
  AppendMenuW(m, MF_STRING, 204, if empty: "Kachel anlegen …" else: "Kachel bearbeiten …")
  if not empty: AppendMenuW(m, MF_STRING, 203, "Kachel leeren")
  var pt: POINT
  GetCursorPos(addr pt)
  inMenu = true   # Menü darf den Fokusverlust-Hide nicht auslösen
  let cmd = TrackPopupMenu(m, TPM_RETURNCMD or TPM_RIGHTBUTTON, pt.x, pt.y, 0, hwnd, nil)
  inMenu = false
  DestroyMenu(m)
  case cmd
  of 201: launch(i, false, true)
  of 202:
    var p = t.path
    if p.toLowerAscii.endsWith(".lnk"):
      let r = resolveLnk(p)
      if r.path.len > 0: p = r.path
    p = findOnPath(p)
    hideOverlay()
    if p.len == 0 or not shellRun("open", "explorer.exe", "/select,\"" & p & "\"", ""): MessageBeep(MB_ICONERROR)
  of 204:
    hideOverlay()
    (editSlot, editPage) = (i, page)
    openTileEdit(t, onTileEdited)
  of 203:
    cfg.pages[page].tiles[i] = Tile()
    saveCfg()
    InvalidateRect(hwnd, nil, FALSE)
  else: discard
  if IsWindowVisible(hwnd) != 0: grabFocus()

proc trayMenu() =
  let m = CreatePopupMenu()
  AppendMenuW(m, MF_STRING, 103, "Einstellungen …")
  AppendMenuW(m, MF_STRING, 101, "Konfigurationsdatei öffnen")
  AppendMenuW(m, MF_STRING, 102, "Neu laden")
  AppendMenuW(m, MF_STRING, IdQuit, "Beenden")
  var pt: POINT
  GetCursorPos(addr pt)
  SetForegroundWindow(hwnd)  # sonst schließt das Menü nicht
  case TrackPopupMenu(m, TPM_RETURNCMD or TPM_RIGHTBUTTON, pt.x, pt.y, 0, hwnd, nil)
  of IdQuit: DestroyWindow(hwnd)
  of 101: discard shellRun("open", "notepad.exe", "\"" & cfgPath & "\"", "")
  of 102: reloadConfig()
  of 103: openSettings(cfg, onSettingsSave)
  else: discard
  DestroyMenu(m)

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
      if GetAsyncKeyState(VK_LBUTTON) >= 0:   # losgelassen; Drop-Nachricht noch abwarten
        KillTimer(h, 2); SetTimer(h, 3, 300, nil)
    of 5:   # Windows entfernt hängende LL-Hooks still: regelmäßig neu setzen
      if kbHook != 0 or hook != 0:
        if hook != 0: (UnhookWindowsHookEx(hook); hook = 0)
        applyHotkey(); applyHook()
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
    var b: array[520, WCHAR]
    let n = DragQueryFileW(hd, 0, cast[LPWSTR](addr b[0]), 520)
    DragFinish(hd)
    let f = wstr b
    let (dir0, base0, ext) = f.splitFile
    let base = if base0.len > 0: base0 else: dir0.lastPathPart   # Ordner/Laufwerk
    let slot = hitTest(grid, int pt.x, int pt.y, curDpi)
    KillTimer(h, 2); KillTimer(h, 3)
    if n == 0 or slot < 0 or not (fileExists(f) or dirExists(f)): MessageBeep(MB_ICONERROR)
    else:
      var t = Tile(name: base, path: f)
      if ext.toLowerAscii == ".lnk":
        let r = resolveLnk(f)
        if r.path.len > 0: (t.path = r.path; t.args = r.args; t.dir = r.dir)
      cfg.pages[page].tiles[slot] = t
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
  of WM_LBUTTONDOWN:
    if showHelp: (showHelp = false; InvalidateRect(h, nil, FALSE))
    else:
      dragFrom = hitTest(grid, int GET_X_LPARAM(lp), int GET_Y_LPARAM(lp), curDpi)
      discard SetCapture(h)   # Loslassen außerhalb der Kachel (Umsortieren) weiter mitbekommen
  of WM_CAPTURECHANGED: dragFrom = -1
  of WM_LBUTTONUP, WM_MBUTTONUP:   # Mitte: Overlay bleibt offen; Strg+Klick: als Admin
    let i = hitTest(grid, int GET_X_LPARAM(lp), int GET_Y_LPARAM(lp), curDpi)
    let down = dragFrom
    if msg == WM_LBUTTONUP: (dragFrom = -1; ReleaseCapture())
    if i >= 0:
      if msg == WM_MBUTTONUP or down == i: launch(i, msg == WM_MBUTTONUP, GetKeyState(VK_CONTROL) < 0)
      elif down >= 0:   # Kachel auf eine andere ziehen: tauschen (auch auf leere = verschieben)
        swap(cfg.pages[page].tiles[down], cfg.pages[page].tiles[i])
        focus = i
        saveCfg()
        InvalidateRect(h, nil, FALSE)
  of WM_MOUSEWHEEL: setPage(page + (if GET_WHEEL_DELTA_WPARAM(wp) > 0: -1 else: 1))
  of WM_CHAR:
    if wp == ord('?'): (showHelp = not showHelp; InvalidateRect(h, nil, FALSE))
  of WM_KEYDOWN:
    let shift = GetKeyState(VK_SHIFT) < 0
    let ctrl = GetKeyState(VK_CONTROL) < 0
    var ch = int wp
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
  except Exception: 0   # eine Ausnahme darf den residenten Launcher nicht beenden

proc main() =
  discard setDpiCtx(cast[pointer](-4))  # PER_MONITOR_AWARE_V2
  let mtx = CreateMutexW(nil, TRUE, "SpatialLauncherSingleton")
  if GetLastError() == ERROR_ALREADY_EXISTS:   # läuft schon: das vorhandene Overlay ein-/ausblenden statt still zu beenden
    PostMessageW(FindWindowW("SpatialLauncherWnd", nil), WmToggle, 0, 0)
    return
  if not initGfx():
    MessageBoxW(0, "Direct2D/DirectWrite nicht verfügbar", "SpatialLauncher", MB_ICONERROR)
    return
  let inst = GetModuleHandleW(nil)
  var wc = WNDCLASSEXW(cbSize: UINT sizeof(WNDCLASSEXW), lpfnWndProc: wndProc, hInstance: inst,
    hCursor: LoadCursorW(0, IDC_ARROW), lpszClassName: "SpatialLauncherWnd")
  RegisterClassExW(addr wc)
  hwnd = CreateWindowExW(WS_EX_TOPMOST or WS_EX_TOOLWINDOW or WS_EX_LAYERED, "SpatialLauncherWnd",
    "SpatialLauncher", WS_POPUP, 0, 0, 388, 384, 0, 0, inst, nil)

  wmTaskbar = RegisterWindowMessageW("TaskbarCreated")
  discard coInit(nil, 2)
  cfgPath = getAppFilename().parentDir / "config.json"
  cfg = loadConfig(cfgPath)
  DragAcceptFiles(hwnd, TRUE)
  discard msgFilter(hwnd, WM_DROPFILES, 1, nil)      # UIPI: auch von höher privilegierten Prozessen (Explorer als Admin)
  discard msgFilter(hwnd, 0x49, 1, nil)              # WM_COPYGLOBALDATA
  applyConfig()
  nid = NOTIFYICONDATAW(cbSize: DWORD sizeof(NOTIFYICONDATAW), hWnd: hwnd, uID: 1,
    uFlags: NIF_MESSAGE or NIF_ICON or NIF_TIP, uCallbackMessage: WmTray,
    hIcon: makeAppIcon())
  for i, c in "SpatialLauncher": nid.szTip[i] = WCHAR c
  Shell_NotifyIconW(NIM_ADD, addr nid)
  SetTimer(hwnd, 5, 300_000, nil)
  reportMissing()
  if not hotkeyOk and paramCount() == 0:
    MessageBoxW(0, "Hotkey \"" & cfg.hotkey & "\" ist belegt (config.json: \"hotkey\" ändern)", "SpatialLauncher", MB_ICONWARNING)
  if paramCount() > 0 and paramStr(1) == "--show": showOverlay()  # Test/Debug
  var m: MSG
  while GetMessageW(addr m, 0, 0, 0) > 0:
    if not handleMsg(m): (TranslateMessage(addr m); DispatchMessageW(addr m))
  Shell_NotifyIconW(NIM_DELETE, addr nid)
  CloseHandle(mtx)

main()
