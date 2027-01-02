## Einstellungsfenster im Glas-Look: Acrylic-Hintergrund (SetWindowCompositionAttribute),
## komplett mit Direct2D gezeichnet (native Edit-Controls würden auf Glas durchsichtig).
## Aufbau "immediate mode": paint() zeichnet und merkt sich Klickzonen, die Maus-Events nutzen.
import std/[math, os, strutils], winim/lean, winim/inc/commdlg
import ../../core/dpi_window
from ../../core/tray import showMenu
from ../../core/state_machine import trimWorkingSet
import gettext_i18n
import d2d, anim, config, textedit, theme, msgbox, language

useDomain "launchone"

const
  W = 760.0                 # Fenstergröße in DIP
  H = 580.0
  TitleH = 44.0
  RowH = 44.0
  EX = 332.0                # linker Rand des Editors
  ER = W - 36               # rechter Rand des Editors
  CaretTimer = 1
  WM_DPICHANGED = 0x02E0
  WCA_ACCENT_POLICY = 19'i32
  ACCENT_ENABLE_BLURBEHIND = 3'i32
  ACCENT_ENABLE_ACRYLICBLURBEHIND = 4'i32

type
  ZoneKind = enum zNone, zClose, zTab, zSave, zCancel, zAdd, zDelete, zBrowse, zRow, zField,
                  zCase, zCursor, zHotkey, zSlider, zFocus, zLanguage
  Zone = object
    r: D2D1_RECT_F
    kind: ZoneKind
    idx: int
  BindEdit = object
    f: array[4, TextField]  # Taste, Bezeichnung, Ziel, Argumente
    orig: Binding           # Makro-Schritte, Fokus-Felder usw., die das Fenster nicht bearbeitet
    focus: bool             # focus_or_launch
  AccentPolicy = object
    state, flags: int32
    color: uint32
    anim: int32
  WinCompAttrData = object
    attrib: int32
    data: pointer
    size: SIZE_T
  Ui = object
    hwnd: HWND
    dpi: int
    pw, ph: int32
    glass: bool
    memDc: HDC
    dib: HBITMAP
    oldBmp: HGDIOBJ
    d2f: ptr ID2D1Factory
    dwf: ptr IDWriteFactory
    rt: ptr ID2D1DCRenderTarget
    brush: ptr ID2D1SolidColorBrush
    titleFmt, bodyFmt, smallFmt, centerFmt, badgeFmt: ptr IDWriteTextFormat
    zones: seq[Zone]
    hoverKind: ZoneKind
    hoverIdx: int
    dragging: ZoneKind
    tab: int
    binds: seq[BindEdit]
    sel, focus: int
    caretOn: bool
    listScroll: float
    hotkey: string
    capturing: bool
    caseSens, atCursor: bool
    outroMs: int
    language: string
    error: string
    snapshot: string        # renderConfig beim Laden; Abweichung = ungespeicherte Änderungen
    cfgPath: string
    onSaved: proc()
    onCapture: proc(active: bool)

var ui: Ui


# --- kleine Helfer --------------------------------------------------------------

proc rgb(hex: uint32, a = 1.0): D2D1_COLOR_F =
  D2D1_COLOR_F(r: float32((hex shr 16) and 0xFF) / 255, g: float32((hex shr 8) and 0xFF) / 255,
               b: float32(hex and 0xFF) / 255, a: a.float32)

proc rect(l, t, r, b: float): D2D1_RECT_F = D2D1_RECT_F(left: l, top: t, right: r, bottom: b)
proc pt(x, y: float): D2D1_POINT_2F = D2D1_POINT_2F(x: x, y: y)
proc inside(r: D2D1_RECT_F, p: D2D1_POINT_2F): bool =
  p.x >= r.left and p.x < r.right and p.y >= r.top and p.y < r.bottom

proc toWs(s: seq[uint16]): wstring =
  result = newWString(s.len)
  for i, c in s: result[i] = WCHAR(c)

proc toStr(s: seq[uint16]): string = $toWs(s)

proc toU16(s: string): seq[uint16] =
  let w = +$s
  for i in 0 ..< w.len: result.add uint16(w[i])

proc fill(r: D2D1_RECT_F, c: D2D1_COLOR_F, radius = 0.0) =
  setColor(ui.brush, c)
  fillRoundedRect(ui.rt, D2D1_ROUNDED_RECT(rect: r, radiusX: radius, radiusY: radius), ui.brush)

proc stroke(r: D2D1_RECT_F, c: D2D1_COLOR_F, radius = 0.0, w = 1.0) =
  setColor(ui.brush, c)
  let r = rect(r.left + 0.5, r.top + 0.5, r.right - 0.5, r.bottom - 0.5)
  drawRoundedRect(ui.rt, D2D1_ROUNDED_RECT(rect: r, radiusX: radius, radiusY: radius), ui.brush, w)

proc label(s: string, r: D2D1_RECT_F, fmt: ptr IDWriteTextFormat, c: D2D1_COLOR_F) =
  setColor(ui.brush, c)
  drawText(ui.rt, +$s, fmt, r, ui.brush)

proc zone(r: D2D1_RECT_F, k: ZoneKind, idx = 0) = ui.zones.add Zone(r: r, kind: k, idx: idx)
proc hovered(k: ZoneKind, idx = 0): bool = ui.hoverKind == k and ui.hoverIdx == idx

proc zoneAt(p: D2D1_POINT_2F): Zone =
  for i in countdown(ui.zones.high, 0):   # zuletzt gezeichnet liegt oben
    if ui.zones[i].r.inside(p): return ui.zones[i]

proc invalidate() = InvalidateRect(ui.hwnd, nil, FALSE)

proc toDip(lp: LPARAM): D2D1_POINT_2F =
  let x = cast[int16](LOWORD(lp)).float
  let y = cast[int16](HIWORD(lp)).float
  pt(x * 96 / ui.dpi.float, y * 96 / ui.dpi.float)

# --- Modell <-> config.json -----------------------------------------------------

proc newBind(b: Binding): BindEdit =
  result.orig = b
  result.focus = b.focusOrLaunch
  result.f[0].maxLen = 1
  result.f[0].setText(toU16(b.key))
  result.f[1].setText(toU16(b.label))
  result.f[2].setText(toU16(if b.kind == bkMacro: tr("Macro · $1 steps (edit in config.json)", [$b.steps.len]) else: b.target))
  result.f[3].setText(toU16(b.args))

proc isMacro(): bool = ui.sel >= 0 and ui.binds[ui.sel].orig.kind == bkMacro   # Ziel/Argumente gesperrt

proc loadModel() =
  var c: Config
  try:
    c = loadConfig(ui.cfgPath)
    ui.error = ""
  except CatchableError as e:
    c = parseConfig(defaultJson())
    ui.error = tr("config.json is invalid ($1). Saving will overwrite it.", [e.msg])
  ui.binds.setLen(0)
  for b in c.bindings: ui.binds.add newBind(b)
  ui.sel = if ui.binds.len > 0: 0 else: -1
  ui.focus = -1
  ui.hotkey = c.hotkey
  ui.caseSens = c.caseSensitive
  ui.atCursor = c.openAtCursor
  ui.outroMs = c.outroMs
  ui.language = c.language

proc model(): Config =
  result = Config(hotkey: ui.hotkey, caseSensitive: ui.caseSens,
                  openAtCursor: ui.atCursor, outroMs: ui.outroMs, language: ui.language)
  for b in ui.binds:
    let target = toStr(b.f[2].s).strip
    let lbl = toStr(b.f[1].s).strip
    var nb = b.orig
    (nb.key, nb.label, nb.target, nb.args) = (toStr(b.f[0].s), lbl, target, toStr(b.f[3].s))
    nb.focusOrLaunch = b.focus
    result.bindings.add nb

proc baseText(): string = (try: readFile(ui.cfgPath) except IOError: "")

proc rendered(): string =
  ## Stand des Fensters als Text, unabhängig von der Datei (Tray-Hell/Dunkel ändert sie nebenher);
  ## "" wenn ungültig (z. B. Taste doppelt).
  try: renderConfig("", model()) except CatchableError: ""

proc tryClose() =
  ## Schließen; bei ungespeicherten Änderungen erst nachfragen.
  let cur = rendered()
  if (cur.len == 0 or cur != ui.snapshot) and
     not glassConfirm(ui.hwnd, "LaunchOne", tr"Discard unsaved changes?", tr"Discard", tr"Cancel", danger = true): return
  DestroyWindow(ui.hwnd)

proc save() =
  let c = model()
  try:
    let text = renderConfig(baseText(), c)
    saveText(ui.cfgPath, text)
  except CatchableError as e:   # Validierung (übersetzte Meldung) oder Schreibfehler: Fenster bleibt offen
    ui.error = e.msg
    invalidate()
    return
  ui.onSaved()
  DestroyWindow(ui.hwnd)

# --- Zeichnen -------------------------------------------------------------------

proc button(r: D2D1_RECT_F, text: string, k: ZoneKind, idx = 0, primary = false, danger = false) =
  let h = hovered(k, idx)
  if primary: fill(r, rgb(Accent, if h: 1.0 else: 0.85), 8)
  else: fill(r, rgb(Fg, if h: 0.14 else: 0.07), 8)
  stroke(r, rgb(Fg, 0.12), 8)
  let tc = if primary: rgb(OnAccent) elif danger: rgb(Warn) else: rgb(Fg)
  label(text, r, ui.centerFmt, tc)
  zone(r, k, idx)

proc panel(r: D2D1_RECT_F) =
  fill(r, rgb(Fg, 0.04), 10)
  stroke(r, rgb(Fg, 0.08), 10)

proc textField(i: int, r: D2D1_RECT_F) =
  let focused = ui.focus == i
  fill(r, rgb(Well, WellAlpha), 6)
  stroke(r, if focused: rgb(Accent, 0.9) elif hovered(zField, i): rgb(Fg, 0.22) else: rgb(Fg, 0.12), 6)
  zone(r, zField, i)
  let f = ui.binds[ui.sel].f[i].addr
  let inner = rect(r.left + 10, r.top, r.right - 10, r.bottom)
  var lay = createTextLayout(ui.dwf, toWs(f.s), ui.bodyFmt, 10000, r.bottom - r.top)
  defer: release(lay)
  let cx = lay.caretX(f.caret)
  if focused: f[].keepCaretVisible(cx, inner.right - inner.left - 2)
  pushClip(ui.rt, inner)
  let ox = inner.left - f.scroll
  if focused and f[].hasSel:
    let (a, b) = f[].selRange
    fill(rect(ox + lay.caretX(a), r.top + 8, ox + lay.caretX(b), r.bottom - 8), rgb(Accent, 0.35))
  setColor(ui.brush, rgb(Fg))
  drawTextLayout(ui.rt, pt(ox, r.top), lay, ui.brush)
  if focused and ui.caretOn and not f[].hasSel:
    fill(rect(ox + cx, r.top + 9, ox + cx + 1.2, r.bottom - 9), rgb(Fg))
  popClip(ui.rt)

proc fieldRect(i: int): D2D1_RECT_F =
  case i
  of 0: rect(EX, 128, EX + 64, 164)
  of 1: rect(EX, 196, ER, 232)
  of 2: rect(EX, 264, ER - 122, 300)
  else: rect(EX, 332, ER, 368)

proc switch(on: bool, y: float, text: string, k: ZoneKind, x = 40.0, right = W - 40) =
  let row = rect(x, y, right, y + 36)
  if hovered(k): fill(row, rgb(Fg, 0.04), 8)
  let track = rect(x + 12, y + 8, x + 52, y + 28)
  fill(track, if on: rgb(Accent, 0.9) else: rgb(Fg, 0.16), 10)
  let kx = if on: track.right - 10 else: track.left + 10
  setColor(ui.brush, rgb(Fg))
  fillEllipse(ui.rt, D2D1_ELLIPSE(point: pt(kx, y + 18), radiusX: 7, radiusY: 7), ui.brush)
  label(text, rect(x + 66, y, right - 10, y + 36), ui.bodyFmt, rgb(Fg))
  zone(row, k)

proc fieldNames(): array[4, string] =   # not a constant: follows the language
  [tr"Key", tr"Label", tr"Target (program, file, folder or address)", tr"Arguments (optional)"]

proc drawBindings() =
  let L = rect(20, 96, 300, H - 72)
  panel(L)
  let area = rect(L.left + 6, L.top + 6, L.right - 6, L.bottom - 52)
  pushClip(ui.rt, area)
  for i, b in ui.binds:
    let y = area.top + i.float * RowH - ui.listScroll
    if y + RowH < area.top or y > area.bottom: continue
    let r = rect(area.left, y, area.right, y + RowH - 4)
    if i == ui.sel:
      fill(r, rgb(Fg, 0.10), 8)
      fill(rect(r.left, r.top + 10, r.left + 3, r.bottom - 10), rgb(Accent), 1.5)
    elif hovered(zRow, i): fill(r, rgb(Fg, 0.05), 8)
    let badge = rect(r.left + 10, r.top + 6, r.left + 38, r.top + 34)
    fill(badge, rgb(Accent, 0.18), 7)
    stroke(badge, rgb(Accent, 0.7), 7)
    label(toStr(b.f[0].s), badge, ui.badgeFmt, rgb(Fg))
    let name = toStr(b.f[1].s)
    label(if name.len > 0: name else: tr"(no label)", rect(r.left + 48, r.top + 3, r.right - 8, r.top + 21),
          ui.bodyFmt, rgb(Fg, if name.len > 0: 1.0 else: 0.5))
    label(toStr(b.f[2].s), rect(r.left + 48, r.top + 20, r.right - 8, r.top + 37), ui.smallFmt, rgb(Sub, 0.55))
    zone(rect(r.left, max(r.top, area.top), r.right, min(r.bottom, area.bottom)), zRow, i)
  popClip(ui.rt)
  button(rect(L.left + 8, L.bottom - 44, L.right - 8, L.bottom - 8), tr"+  New key", zAdd)

  let E = rect(316, 96, W - 20, H - 72)
  panel(E)
  if ui.sel < 0:
    label(tr"No key selected", E, ui.centerFmt, rgb(Sub, 0.5))
    return
  for i, fieldName in fieldNames():
    let r = fieldRect(i)
    label(fieldName, rect(EX, r.top - 24, ER, r.top - 4), ui.smallFmt, rgb(Sub, 0.7))
    textField(i, r)
  button(rect(ER - 112, 264, ER, 300), tr"Browse …", zBrowse)
  if not isMacro():   # Makro-Schritte haben je ein eigenes focus_or_launch in config.json
    switch(ui.binds[ui.sel].focus, 384, tr"Bring running window to front instead of starting again", zFocus, x = EX - 12, right = ER)
  button(rect(EX, E.bottom - 48, EX + 150, E.bottom - 12), tr"Delete key", zDelete, danger = true)

proc prettyHotkey(s: string): string =
  s.replace("+", " + ").replace("Space", tr"Space").replace("Ctrl", tr"Ctrl").replace("Shift", tr"Shift")

proc sliderX(): float = 52 + 320 * (ui.outroMs - 60) / (1000 - 60)

proc drawGeneral() =
  panel(rect(20, 96, W - 20, H - 72))
  label(tr"Hotkey to open", rect(52, 112, W - 52, 132), ui.smallFmt, rgb(Sub, 0.7))
  let hk = rect(52, 136, 372, 172)
  fill(hk, rgb(Well, WellAlpha), 6)
  stroke(hk, if ui.capturing: rgb(Accent, 0.9) elif hovered(zHotkey): rgb(Fg, 0.22) else: rgb(Fg, 0.12), 6)
  label(if ui.capturing: tr"Press a new combination …  (Esc = cancel)" else: prettyHotkey(ui.hotkey),
        rect(hk.left + 12, hk.top, hk.right - 8, hk.bottom), ui.bodyFmt, rgb(Fg, if ui.capturing: 0.7 else: 1.0))
  zone(hk, zHotkey)
  label(tr"Click to change", rect(388, 136, W - 52, 172), ui.smallFmt, rgb(Sub, 0.5))

  switch(ui.caseSens, 200, tr"Case-sensitive keys (t and T can be assigned separately)", zCase)
  switch(ui.atCursor, 242, tr"Open at the mouse pointer instead of the screen center", zCursor)

  label(tr("Fade-out after launch: $1 ms", [$ui.outroMs]), rect(52, 294, W - 52, 314), ui.smallFmt, rgb(Sub, 0.7))
  fill(rect(52, 330, 372, 334), rgb(Fg, 0.16), 2)
  fill(rect(52, 330, sliderX(), 334), rgb(Accent, 0.9), 2)
  setColor(ui.brush, rgb(Fg))
  fillEllipse(ui.rt, D2D1_ELLIPSE(point: pt(sliderX(), 332), radiusX: 8, radiusY: 8), ui.brush)
  zone(rect(40, 316, 384, 348), zSlider)

  label(tr"Language", rect(52, 364, W - 52, 384), ui.smallFmt, rgb(Sub, 0.7))
  button(rect(52, 388, 372, 424), languageName(ui.language) & "  ▾", zLanguage)

proc paint() =
  let rt = ui.rt
  ui.zones.setLen(0)
  beginDraw(rt)
  clear(rt, D2D1_COLOR_F())
  # Glas: Acrylic liefert Unschärfe + Grundton; ohne Acrylic deckend zeichnen.
  fill(rect(0, 0, W, H), rgb(Bg, if ui.glass: 0.25 else: 1.0))
  fill(rect(0, 0, W, TitleH), rgb(Fg, 0.03))
  stroke(rect(0, 0, W, H), rgb(Fg, 0.14))
  label(tr"LaunchOne  ·  Settings", rect(20, 0, W - 60, TitleH), ui.titleFmt, rgb(Fg))
  let cl = rect(W - 46, 0, W, 36)
  if hovered(zClose): fill(cl, rgb(0xE81123, 0.9))
  label("✕", cl, ui.centerFmt, rgb(Fg))
  zone(cl, zClose)

  for i, t in [tr"Keys", tr"General"]:
    let r = rect(20 + i.float * 120, 54, 132 + i.float * 120, 86)
    if ui.tab == i: fill(r, rgb(Fg, 0.12), 8)
    elif hovered(zTab, i): fill(r, rgb(Fg, 0.06), 8)
    label(t, r, ui.centerFmt, rgb(Fg, if ui.tab == i: 1.0 else: 0.65))
    zone(r, zTab, i)

  if ui.tab == 0: drawBindings() else: drawGeneral()

  label(ui.error, rect(20, H - 58, W - 250, H - 18), ui.smallFmt, rgb(Warn))
  button(rect(W - 236, H - 56, W - 132, H - 20), tr"Cancel", zCancel)
  button(rect(W - 120, H - 56, W - 20, H - 20), tr"Save", zSave, primary = true)
  discard endDraw(rt)

proc resizeSurface(dpi: int) =
  ui.dpi = dpi
  ui.pw = scale(W.int, dpi).int32
  ui.ph = scale(H.int, dpi).int32
  if ui.dib != 0:
    SelectObject(ui.memDc, ui.oldBmp)
    DeleteObject(ui.dib)
  var bi = BITMAPINFO()
  bi.bmiHeader = BITMAPINFOHEADER(biSize: sizeof(BITMAPINFOHEADER).DWORD, biWidth: ui.pw, biHeight: -ui.ph,
                                  biPlanes: 1, biBitCount: 32)
  var bits: pointer
  ui.dib = CreateDIBSection(ui.memDc, bi.addr, DIB_RGB_COLORS, bits.addr, 0, 0)
  ui.oldBmp = SelectObject(ui.memDc, ui.dib)
  bindDC(ui.rt, ui.memDc, ui.pw, ui.ph)
  setDpi(ui.rt, dpi.float32)

# --- Eingabe ----------------------------------------------------------------------

proc setAccent(state: int32): bool =
  let fn = cast[proc(h: HWND, d: ptr WinCompAttrData): BOOL {.stdcall.}](
    GetProcAddress(GetModuleHandleW("user32"), "SetWindowCompositionAttribute"))
  if fn == nil: return false
  var ap = AccentPolicy(state: state, flags: 2, color: Tint)
  var d = WinCompAttrData(attrib: WCA_ACCENT_POLICY, data: ap.addr, size: sizeof(ap).SIZE_T)
  fn(ui.hwnd, d.addr) != 0

proc field(): ptr TextField = ui.binds[ui.sel].f[ui.focus].addr

proc clickField(z: Zone, p: D2D1_POINT_2F, extend: bool) =
  let f = ui.binds[ui.sel].f[z.idx].addr
  var lay = createTextLayout(ui.dwf, toWs(f.s), ui.bodyFmt, 10000, z.r.bottom - z.r.top)
  f[].moveTo(lay.hitTest(p.x - (z.r.left + 10 - f.scroll), p.y - z.r.top), extend)
  release(lay)

proc setSlider(x: float) =
  ui.outroMs = clamp(int(round((x - 52) / 320 * (1000 - 60) / 10)) * 10 + 60, 60, 1000)

proc clipSet(s: seq[uint16]) =
  if s.len == 0 or OpenClipboard(ui.hwnd) == 0: return
  EmptyClipboard()
  let h = GlobalAlloc(GMEM_MOVEABLE, SIZE_T((s.len + 1) * 2))
  let p = cast[ptr UncheckedArray[uint16]](GlobalLock(h))
  for i, c in s: p[i] = c
  p[s.len] = 0
  GlobalUnlock(h)
  SetClipboardData(CF_UNICODETEXT, h)
  CloseClipboard()

proc clipGet(): seq[uint16] =
  if OpenClipboard(ui.hwnd) == 0: return
  let h = GetClipboardData(CF_UNICODETEXT)
  if h != 0:
    let p = cast[ptr UncheckedArray[uint16]](GlobalLock(h))
    var i = 0
    while p[i] notin [0'u16, 10, 13]: (result.add p[i]; inc i)   # einzeilig: bis zum Zeilenende
    GlobalUnlock(h)
  discard CloseClipboard()

proc browse() =
  var buf: array[1024, WCHAR]
  var filter: seq[uint16]
  for part in [tr"Programs and shortcuts", "*.exe;*.lnk;*.bat;*.cmd", tr"All files", "*.*"]:
    filter.add toU16(part)
    filter.add 0
  filter.add 0
  var ofn = OPENFILENAMEW(lStructSize: sizeof(OPENFILENAMEW).DWORD, hwndOwner: ui.hwnd,
    lpstrFilter: cast[LPCWSTR](filter[0].addr), lpstrFile: buf[0].addr, nMaxFile: buf.len.DWORD,
    Flags: OFN_FILEMUSTEXIST or OFN_NODEREFERENCELINKS or OFN_NOCHANGEDIR)
  if GetOpenFileNameW(ofn.addr) == 0: return
  var path: seq[uint16]
  for c in buf:
    if c == 0: break
    path.add uint16(c)
  let b = ui.binds[ui.sel].addr
  b.f[2].setText(path)
  if b.f[1].s.len == 0: b.f[1].setText(toU16(splitFile(toStr(path)).name))

proc stopCapture() =
  if ui.capturing:
    ui.capturing = false
    ui.onCapture(false)

proc capture(vk: int) =
  ## Hotkey aufnehmen; erlaubt sind dieselben Tasten wie in parseHotkey.
  if vk == VK_ESCAPE: (stopCapture(); return)
  if vk in [VK_SHIFT, VK_CONTROL, VK_MENU, VK_LWIN, VK_RWIN, VK_LSHIFT, VK_RSHIFT, VK_LCONTROL,
            VK_RCONTROL, VK_LMENU, VK_RMENU]: return
  let name =
    if vk in 0x41 .. 0x5A or vk in 0x30 .. 0x39: $chr(vk)
    elif vk in VK_F1 .. VK_F24: "F" & $(vk - 0x6F)
    elif vk == VK_SPACE: "Space"
    elif vk == VK_TAB: "Tab"
    elif vk == VK_RETURN: "Enter"
    else: ""
  if name.len == 0:
    ui.error = tr"This key cannot be used as a hotkey (allowed: A–Z, 0–9, F1–F24, Space, Tab, Enter)."
    return
  var parts: seq[string]
  if GetKeyState(VK_CONTROL) < 0: parts.add "Ctrl"
  if GetKeyState(VK_MENU) < 0: parts.add "Alt"
  if GetKeyState(VK_SHIFT) < 0: parts.add "Shift"
  if GetKeyState(VK_LWIN) < 0 or GetKeyState(VK_RWIN) < 0: parts.add "Win"
  if parts.len == 0:
    ui.error = tr"Please also hold Ctrl, Alt, Shift or Win."
    return
  parts.add name
  ui.hotkey = parts.join("+")
  ui.error = ""
  stopCapture()

proc onMouseDown(p: D2D1_POINT_2F) =
  let z = zoneAt(p)
  if z.kind != zHotkey: stopCapture()
  if z.kind != zField: ui.focus = -1
  case z.kind
  of zClose, zCancel: tryClose(); return
  of zTab: ui.tab = z.idx
  of zSave: save(); return
  of zAdd:
    var b = newBind(Binding())
    ui.binds.add b
    ui.sel = ui.binds.high
    ui.focus = 0
    ui.listScroll = max(0.0, ui.binds.len.float * RowH - (H - 72 - 52 - 96 - 12))
  of zDelete:
    let b = ui.binds[ui.sel]
    let key = toStr(b.f[0].s)
    let name = if b.f[1].s.len > 0: toStr(b.f[1].s) else: toStr(b.f[2].s)
    # Leere, gerade erst angelegte Einträge ohne Rückfrage entfernen
    if (key.len > 0 or name.len > 0) and not glassConfirm(ui.hwnd, "LaunchOne", tr("Delete key \"$1\" ($2)?", [key, name]),
                                                          tr"Delete", tr"Cancel", danger = true):
      return
    ui.binds.delete(ui.sel)
    ui.sel = min(ui.sel, ui.binds.high)
  of zBrowse: (if not isMacro(): browse())
  of zRow: ui.sel = z.idx
  of zField:
    if isMacro() and z.idx >= 2: return
    ui.focus = z.idx
    clickField(z, p, extend = GetKeyState(VK_SHIFT) < 0)
    ui.dragging = zField
    SetCapture(ui.hwnd)
  of zCase: ui.caseSens = not ui.caseSens
  of zCursor: ui.atCursor = not ui.atCursor
  of zFocus: ui.binds[ui.sel].focus = not ui.binds[ui.sel].focus
  of zLanguage:
    let choices = languages()
    var items: seq[tuple[id: int, text: string]]
    for i, language in choices: items.add (i + 1, languageName(language))
    let choice = showMenu(ui.hwnd, items)
    if choice > 0: ui.language = choices[choice - 1]   # takes effect on saving
  of zHotkey:
    if not ui.capturing:
      ui.capturing = true
      ui.onCapture(true)      # globalen Hotkey freigeben, damit wir ihn selbst empfangen
  of zSlider:
    setSlider(p.x)
    ui.dragging = zSlider
    SetCapture(ui.hwnd)
  of zNone: discard
  ui.caretOn = true
  invalidate()

proc onKey(vk: int): bool =
  ## true = behandelt.
  if ui.capturing: (capture(vk); invalidate(); return true)
  let ctrl = GetKeyState(VK_CONTROL) < 0
  let shift = GetKeyState(VK_SHIFT) < 0
  if ctrl and vk == ord('S'): (save(); return true)
  if vk == VK_ESCAPE:
    if ui.focus >= 0: ui.focus = -1 else: tryClose()
    invalidate()
    return true
  if ui.tab != 0 or ui.sel < 0: return false
  if vk == VK_TAB:
    let n = if isMacro(): 2 else: 4
    ui.focus = (ui.focus + (if shift: n - 1 else: 1) + (if ui.focus < 0 and shift: 1 else: 0)) mod n
    field()[].selectAll()
  elif ui.focus >= 0:
    let f = field()
    case vk
    of VK_LEFT: f[].moveTo(if f[].hasSel and not shift: f[].selRange[0] else: f.caret - 1, shift)
    of VK_RIGHT: f[].moveTo(if f[].hasSel and not shift: f[].selRange[1] else: f.caret + 1, shift)
    of VK_HOME: f[].moveTo(0, shift)
    of VK_END: f[].moveTo(f.s.len, shift)
    of VK_BACK: f[].backspace()
    of VK_DELETE: f[].deleteFwd()
    else:
      if not ctrl: return false
      case vk
      of ord('A'): f[].selectAll()
      of ord('C'): clipSet(f[].selected)
      of ord('X'): (clipSet(f[].selected); f[].deleteSel())
      of ord('V'): f[].insert(clipGet())
      else: return false
  else: return false
  ui.caretOn = true
  invalidate()
  true

proc wndProc(h: HWND, msg: UINT, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_NCHITTEST:
    var p = POINT(x: cast[int16](LOWORD(lp)).int32, y: cast[int16](HIWORD(lp)).int32)
    ScreenToClient(h, p.addr)
    let d = pt(p.x.float * 96 / ui.dpi.float, p.y.float * 96 / ui.dpi.float)
    return if d.y < TitleH and d.x < W - 46: HTCAPTION else: HTCLIENT
  of WM_PAINT:
    var ps: PAINTSTRUCT
    let dc = BeginPaint(h, ps.addr)
    paint()
    BitBlt(dc, 0, 0, ui.pw, ui.ph, ui.memDc, 0, 0, SRCCOPY)   # 32-bit mit Alpha → Acrylic scheint durch
    EndPaint(h, ps.addr)
  of WM_ERASEBKGND: return 1
  of WM_CLOSE: tryClose()   # Alt+F4, Taskleiste
  of WM_LBUTTONDOWN: onMouseDown(toDip(lp))
  of WM_LBUTTONDBLCLK:
    let z = zoneAt(toDip(lp))
    if z.kind == zField and ui.sel >= 0:
      ui.focus = z.idx
      field()[].selectAll()
      invalidate()
  of WM_MOUSEMOVE:
    let p = toDip(lp)
    case ui.dragging
    of zField: (clickField(Zone(r: fieldRect(ui.focus), kind: zField, idx: ui.focus), p, extend = true); invalidate())
    of zSlider: (setSlider(p.x); invalidate())
    else:
      let z = zoneAt(p)
      if z.kind != ui.hoverKind or z.idx != ui.hoverIdx:
        (ui.hoverKind, ui.hoverIdx) = (z.kind, z.idx)
        var tme = TTRACKMOUSEEVENT(cbSize: sizeof(TTRACKMOUSEEVENT).DWORD, dwFlags: TME_LEAVE, hwndTrack: h)
        TrackMouseEvent(tme.addr)
        invalidate()
  of WM_MOUSELEAVE:
    ui.hoverKind = zNone
    invalidate()
  of WM_LBUTTONUP:
    ui.dragging = zNone
    ReleaseCapture()
  of WM_MOUSEWHEEL:
    let visible = H - 72 - 52 - 96 - 12
    let maxScroll = max(0.0, ui.binds.len.float * RowH - visible)
    ui.listScroll = clamp(ui.listScroll - cast[int16](HIWORD(wp)).float / 120 * RowH, 0, maxScroll)
    invalidate()
  of WM_SETCURSOR:
    if LOWORD(lp) == HTCLIENT:
      var p: POINT
      GetCursorPos(p.addr)
      ScreenToClient(h, p.addr)
      let z = zoneAt(pt(p.x.float * 96 / ui.dpi.float, p.y.float * 96 / ui.dpi.float))
      SetCursor(LoadCursorW(0, if z.kind == zField: IDC_IBEAM else: IDC_ARROW))
      return 1
    return DefWindowProcW(h, msg, wp, lp)
  of WM_KEYDOWN:
    if not onKey(wp.int): return DefWindowProcW(h, msg, wp, lp)
  of WM_SYSKEYDOWN:
    if ui.capturing: (capture(wp.int); invalidate())
    else: return DefWindowProcW(h, msg, wp, lp)   # Alt+F4 usw.
  of WM_CHAR:
    if ui.focus >= 0 and ui.sel >= 0 and ui.tab == 0 and wp >= 0x20 and wp != 0x7F:
      field()[].insert([uint16(wp)])
      ui.caretOn = true
      invalidate()
  of WM_SYSCHAR:
    if not ui.capturing: return DefWindowProcW(h, msg, wp, lp)
  of WM_TIMER:
    if ui.focus >= 0:
      ui.caretOn = not ui.caretOn
      invalidate()
  of WM_DPICHANGED:
    let r = cast[ptr RECT](lp)
    resizeSurface(LOWORD(wp).int)
    SetWindowPos(h, 0, r.left, r.top, r.right - r.left, r.bottom - r.top, SWP_NOZORDER or SWP_NOACTIVATE)
    invalidate()
  of WM_ENTERSIZEMOVE:
    if ui.glass: discard setAccent(ACCENT_ENABLE_BLURBEHIND)        # Acrylic ruckelt unter Win10 beim Verschieben
  of WM_EXITSIZEMOVE:
    if ui.glass: discard setAccent(ACCENT_ENABLE_ACRYLICBLURBEHIND)
  of WM_DESTROY:
    stopCapture()
    KillTimer(h, CaretTimer)
    SelectObject(ui.memDc, ui.oldBmp)
    DeleteObject(ui.dib)
    DeleteDC(ui.memDc)
    for f in [ui.titleFmt, ui.bodyFmt, ui.smallFmt, ui.centerFmt, ui.badgeFmt]:
      var f = f
      release(f)
    release(ui.brush)
    release(ui.rt)
    release(ui.dwf)
    release(ui.d2f)
    let (saved, capt, path) = (ui.onSaved, ui.onCapture, ui.cfgPath)
    ui = Ui(onSaved: saved, onCapture: capt, cfgPath: path)
    trimWorkingSet()
  else:
    return DefWindowProcW(h, msg, wp, lp)
  0

proc refreshSettings*() =
  ## Nach einem Wechsel von Hell/Dunkel neu tönen und zeichnen.
  if ui.hwnd == 0: return
  if ui.glass: discard setAccent(ACCENT_ENABLE_ACRYLICBLURBEHIND)
  invalidate()

proc openSettings*(cfgPath: string, onSaved: proc(), onCapture: proc(active: bool)) =
  ## Öffnet das Fenster (oder holt es nach vorn). onCapture(true/false): globalen Hotkey aus-/einschalten.
  if ui.hwnd != 0:
    ShowWindow(ui.hwnd, SW_RESTORE)
    SetForegroundWindow(ui.hwnd)
    return
  ui = Ui(cfgPath: cfgPath, onSaved: onSaved, onCapture: onCapture, sel: -1, focus: -1)
  loadModel()
  ui.snapshot = rendered()
  let inst = GetModuleHandleW(nil)
  var wc: WNDCLASSEXW
  if GetClassInfoExW(inst, "LaunchOneSettings", wc.addr) == 0:
    wc = WNDCLASSEXW(cbSize: sizeof(WNDCLASSEXW).UINT, style: CS_DBLCLKS or CS_DROPSHADOW, lpfnWndProc: wndProc,
                     hInstance: inst, hCursor: LoadCursorW(0, IDC_ARROW), lpszClassName: "LaunchOneSettings",
                     hIcon: LoadIconW(inst, MAKEINTRESOURCE(1)))
    RegisterClassExW(wc.addr)
  let mm = queryMonitorForCursor()
  try:
    ui.d2f = createD2DFactory()
    ui.dwf = createDWriteFactory()
    ui.rt = createDCRenderTarget(ui.d2f)
    ui.brush = createSolidBrush(ui.rt)
    ui.titleFmt = createTextFormat(ui.dwf, "Segoe UI", 15, weight = 600, leading = true)
    ui.bodyFmt = createTextFormat(ui.dwf, "Segoe UI", 13, leading = true)
    ui.smallFmt = createTextFormat(ui.dwf, "Segoe UI", 11.5, leading = true)
    ui.centerFmt = createTextFormat(ui.dwf, "Segoe UI", 13)
    ui.badgeFmt = createTextFormat(ui.dwf, "Segoe UI", 15, weight = 600)
  except OSError as e:
    MessageBoxW(0, +$e.msg, "LaunchOne", MB_ICONERROR)
    return
  ui.memDc = CreateCompatibleDC(0)
  resizeSurface(mm.dpi.int)
  let w = mm.workPx
  let (x, y) = centerIn(ui.pw, ui.ph, w.left, w.top, w.right, w.bottom)
  ui.hwnd = CreateWindowExW(WS_EX_APPWINDOW, "LaunchOneSettings", +$tr"LaunchOne – Settings",
                            WS_POPUP or WS_MINIMIZEBOX or WS_SYSMENU, x.int32, y.int32, ui.pw, ui.ph, 0, 0, inst, nil)
  ui.glass = setAccent(ACCENT_ENABLE_ACRYLICBLURBEHIND)
  SetTimer(ui.hwnd, CaretTimer, 530, nil)
  ShowWindow(ui.hwnd, SW_SHOW)
  SetForegroundWindow(ui.hwnd)
