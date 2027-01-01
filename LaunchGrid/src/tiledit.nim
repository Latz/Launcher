## Kachel-Editor im Stil der Oberfläche: Direct2D-Karte mit runden Ecken und Schatten; nur die vier
## Textfelder sind echte EDIT-Controls (Cursor, Markieren, Einfügen kommen so vom System).
## Enter = OK, Esc = Abbrechen, Tab = nächstes Feld (über IsDialogMessage in der Hauptschleife).
import winim/lean
import winim/inc/commdlg
import std/[os, unicode]
import gettext_i18n
import config, d2d, theme, shadow
import ../../core/dpi_window

useDomain "launchgrid"

const
  Cls = "LaunchGridTileEdit"
  W = 460
  Pad = 24
  RowY = 64        # erste Beschriftung
  RowH = 62        # Abstand der Felder
  FieldH = 32
  Radius = 16
  IdBrowse = 30
  IdAdmin = 20

# Farben wie im Einstellungsdialog (settings.nim)
template CBg: int = (if dark: 0x15171C else: 0xF7F8FA)
template CField: int = (if dark: 0x20242C else: 0xFFFFFF)
template CHov: int = (if dark: 0x2E3440 else: 0xE5E8EE)
template CHi: int = (if dark: 0x3B4252 else: 0xD5DAE3)
template CText: int = (if dark: 0xECEFF4 else: 0x1F2328)
template CMuted: int = (if dark: 0x8F98A8 else: 0x6B7280)
template Cyan: int = (if dark: 0x3DD6F5 else: 0x0891B2)
template CCyanHov: int = (if dark: 0x6FE3F8 else: 0x0E7490)
template COnAccent: int = (if dark: 0x15171C else: 0xFFFFFF)

var
  hw, shadowWnd: HWND
  edits: array[4, HWND]
  admin: bool
  hoverId: int
  font: HFONT
  fieldBrush: HBRUSH
  rt, brush, fTitle, fLabel, fBtn: pointer
  scale = 1'f32
  cb: proc(t: Tile) {.nimcall.}

proc labels(): array[4, string] = [tr"Name", tr"Program / file / folder / address", tr"Arguments", tr"Working directory"]

proc H(): int = RowY + 4 * RowH + 2 * 44 + Pad   # Admin-Zeile, Knöpfe, Rand

proc fieldRect(i: int): RectF =
  let y = float32(RowY + i * RowH + 20)
  RectF(l: Pad, t: y, r: float32(if i == 1: W - Pad - 120 else: W - Pad), b: y + FieldH)

proc btnRects(): array[3, (int, RectF)] =
  ## Klickflächen (unskaliert): Durchsuchen, Abbrechen, OK. Der Admin-Schalter steht in hit().
  let by = float32(RowY + 4 * RowH + 44)
  let f = fieldRect(1)
  [(IdBrowse, RectF(l: f.r + 8, t: f.t, r: W - Pad, b: f.b)),
   (IDCANCEL, RectF(l: W - Pad - 2 * 100 - 8, t: by, r: W - Pad - 108, b: by + 34)),
   (IDOK, RectF(l: W - Pad - 100, t: by, r: W - Pad, b: by + 34))]

proc adminRect(): RectF =
  let y = float32(RowY + 4 * RowH + 2)
  RectF(l: W - Pad - 44, t: y, r: W - Pad, b: y + 22)

proc hit(x, y: int): int =
  let (fx, fy) = (float32(x) / scale, float32(y) / scale)
  template inside(q: RectF): bool = fx >= q.l and fx < q.r and fy >= q.t and fy < q.b
  for (id, r) in btnRects():
    if inside(r): return id
  var a = adminRect()
  a.l = Pad   # ganze Zeile klickbar
  if inside(a): return IdAdmin

proc text(h: HWND): string =
  var b: array[1024, WCHAR]
  GetWindowTextW(h, cast[LPWSTR](addr b[0]), 1024)
  $cast[PWCHAR](addr b[0])

proc rgb(c: int): COLORREF = COLORREF(((c and 255) shl 16) or (c and 0xFF00) or ((c shr 16) and 255))

proc browse() =
  var buf: array[1024, WCHAR]
  var flt: seq[WCHAR]   # Filter-Liste ist NUL-getrennt, deshalb zeichenweise
  for c in runes(tr"Programs and files" & "\0*.exe;*.lnk;*.bat;*.cmd;*.msc\0" & tr"All files" & "\0*.*\0\0"): flt.add WCHAR c
  var ofn = OPENFILENAMEW(lStructSize: DWORD sizeof(OPENFILENAMEW), hwndOwner: hw, lpstrFilter: cast[LPCWSTR](addr flt[0]),
    lpstrFile: cast[LPWSTR](addr buf[0]), nMaxFile: 1024, Flags: OFN_FILEMUSTEXIST or OFN_PATHMUSTEXIST or OFN_NOCHANGEDIR or OFN_EXPLORER)
  if GetOpenFileNameW(addr ofn) != 0:
    let f = $cast[PWCHAR](addr buf[0])
    SetWindowTextW(edits[1], f)
    if text(edits[0]).len == 0: SetWindowTextW(edits[0], f.splitFile.name)

proc paint() =
  var rc: RECT
  GetClientRect(hw, addr rc)
  if rt == nil: (rt, brush) = makeHwndTarget(hw, rc.right, rc.bottom, true)
  if rt == nil or fTitle == nil or fLabel == nil or fBtn == nil: return
  proc fill(c: int, a = 1'f32) =
    var cc = col(c, a)
    setColor(brush, cc)
  proc sr(r: RectF): RectF = RectF(l: r.l * scale, t: r.t * scale, r: r.r * scale, b: r.b * scale)
  proc rr(r: RectF, rad: float32): RRect = RRect(rc: sr(r), rx: rad * scale, ry: rad * scale)
  var z = col(0, 0)
  beginDraw(rt)
  clear(rt, z)
  var panel = RRect(rc: RectF(l: 0.5, t: 0.5, r: float32(rc.right) - 0.5, b: float32(rc.bottom) - 0.5),
                    rx: Radius * scale, ry: Radius * scale)
  fill(CBg); fillRR(rt, panel, brush)
  var textRect = sr(RectF(l: Pad, t: 16, r: W - Pad, b: 48))
  fill(CText); drawText(rt, tr"Edit tile", fTitle, textRect, brush)
  let labels = labels()
  for i in 0 .. 3:
    let y = float32(RowY + i * RowH)
    var lr = sr(RectF(l: Pad, t: y, r: W - Pad, b: y + 18))
    fill(CMuted); drawText(rt, labels[i], fLabel, lr, brush)
    var f = rr(fieldRect(i), 8)
    fill(CField); fillRR(rt, f, brush)
    if GetFocus() == edits[i]: (fill(Cyan); drawRR(rt, f, brush, 1.5 * scale))   # aktives Feld
  block:   # Admin-Schalter wie im Einstellungsdialog
    let a = adminRect()
    var lr = sr(RectF(l: Pad, t: a.t, r: a.l - 8, b: a.b))
    fill(CText); drawText(rt, tr"Run as administrator", fLabel, lr, brush)
    var t = rr(a, 11)
    fill(if admin: Cyan else: CHi); fillRR(rt, t, brush)
    fill(if admin: COnAccent else: CText)
    fillEllipse(rt, (if admin: a.r - 11 else: a.l + 11) * scale, (a.t + a.b) / 2 * scale, 8 * scale, brush)
  for (id, r) in btnRects():
    let hov = id == hoverId
    var b = rr(r, 6)
    if id == IDOK: fill(if hov: CCyanHov else: Cyan) else: fill(if hov: CHi else: CHov)
    fillRR(rt, b, brush)
    fill(if id == IDOK: COnAccent else: CText)
    drawText(rt, (if id == IDOK: "OK" elif id == IDCANCEL: tr"Cancel" else: tr"Browse …"), fBtn, b.rc, brush)
  fill(CHov); drawRR(rt, panel, brush, 1)
  if endDraw(rt) == RecreateTarget: (release brush; release rt)

proc close() = DestroyWindow(hw)

proc ok() =
  var t = Tile(name: text(edits[0]), path: text(edits[1]), args: text(edits[2]), dir: text(edits[3]), admin: admin)
  if t.path.len > 0 and t.name.len == 0: t.name = t.path.splitFile.name   # Name leer: aus dem Pfad
  if t.path.len == 0: t = Tile()                                          # ohne Pfad = Kachel leeren
  if cb != nil: cb(t)
  close()

proc wndProc(h: HWND, msg: UINT, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_PAINT:
    var ps: PAINTSTRUCT
    BeginPaint(h, addr ps); paint(); EndPaint(h, addr ps)
  of WM_ERASEBKGND: return 1
  of WM_CTLCOLOREDIT:   # Textfelder in Kartenfarben
    SetTextColor(HDC wp, rgb(CText)); SetBkColor(HDC wp, rgb(CField))
    return LRESULT fieldBrush
  of WM_COMMAND:
    case int LOWORD(wp)
    of IDOK: ok()
    of IDCANCEL: close()
    else:
      if int(HIWORD(wp)) in [EN_SETFOCUS, EN_KILLFOCUS]: InvalidateRect(h, nil, FALSE)   # Fokusrahmen
  of WM_MOUSEMOVE:
    let id = hit(int GET_X_LPARAM(lp), int GET_Y_LPARAM(lp))
    if id != hoverId: (hoverId = id; InvalidateRect(h, nil, FALSE))
  of WM_LBUTTONDOWN:   # freie Fläche: Fenster ziehen
    if hit(int GET_X_LPARAM(lp), int GET_Y_LPARAM(lp)) == 0:
      ReleaseCapture()
      SendMessageW(h, WM_NCLBUTTONDOWN, HTCAPTION, 0)
  of WM_LBUTTONUP:
    case hit(int GET_X_LPARAM(lp), int GET_Y_LPARAM(lp))
    of IDOK: ok()
    of IDCANCEL: close()
    of IdBrowse: browse()
    of IdAdmin: (admin = not admin; InvalidateRect(h, nil, FALSE))
    else: discard
  of WM_MOVE: moveShadow(shadowWnd, h, int(24 * scale))
  of WM_SETTINGCHANGE:
    if isThemeMsg(lp):
      refreshTheme()
      DeleteObject(fieldBrush); fieldBrush = CreateSolidBrush(rgb(CField))
      InvalidateRect(h, nil, TRUE)
  of WM_CLOSE: close()
  of WM_DESTROY:
    ShowWindow(shadowWnd, SW_HIDE)
    release brush; release rt
    DeleteObject(font); DeleteObject(fieldBrush); hw = 0
  else: return DefWindowProcW(h, msg, wp, lp)
  0

proc handleMsg*(m: var MSG): bool =
  ## In die Nachrichtenschleife einhängen (Tab/Enter/Esc).
  hw != 0 and IsDialogMessageW(hw, addr m) != 0

proc openTileEdit*(t: Tile, onOk: proc(t: Tile) {.nimcall.}) =
  if hw != 0: DestroyWindow(hw)
  cb = onOk
  admin = t.admin
  hoverId = 0
  let inst = GetModuleHandleW(nil)
  var wc = WNDCLASSEXW(cbSize: UINT sizeof(WNDCLASSEXW), lpfnWndProc: wndProc, hInstance: inst,
    hCursor: LoadCursorW(0, IDC_ARROW), lpszClassName: Cls)
  RegisterClassExW(addr wc)   # schlägt ab dem 2. Aufruf harmlos fehl
  if shadowWnd == 0: shadowWnd = newShadow()
  let mm = queryMonitorForCursor()
  scale = float32(mm.dpi) / 96
  template s(v: SomeNumber): int32 = int32(float32(v) * scale + 0.5)
  let (w, h) = (s(W), s(H()))
  let wa = mm.workPx
  hw = CreateWindowExW(WS_EX_TOPMOST or WS_EX_TOOLWINDOW, Cls, tr"Edit tile", WS_POPUP or WS_CLIPCHILDREN,
    (wa.left + wa.right - w) div 2, (wa.top + wa.bottom - h) div 2, w, h, 0, 0, inst, nil)
  # Alpha nur am Rand (weiche Ecken); innen deckend, sonst würde der GDI-Text der Textfelder durchsichtig
  extendFrame(hw, true, s(Radius))
  release fTitle; release fLabel; release fBtn
  fTitle = makeFmt(20 * scale, 600, true, 0)
  fLabel = makeFmt(13 * scale, 400, true, 0)
  fBtn = makeFmt(13 * scale, 600, true, 2)
  font = CreateFontW(-s(15), 0, 0, 0, 400, 0, 0, 0, DEFAULT_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, "Segoe UI")
  fieldBrush = CreateSolidBrush(rgb(CField))
  let vals = [t.name, t.path, t.args, t.dir]
  for i in 0 .. 3:
    let f = fieldRect(i)
    edits[i] = CreateWindowExW(0, "EDIT", vals[i], WS_CHILD or WS_VISIBLE or WS_TABSTOP or ES_AUTOHSCROLL,
      s(f.l + 10), s(f.t + 6), s(f.r - f.l - 20), s(FieldH - 12), hw, HMENU(10 + i), inst, nil)
    SendMessageW(edits[i], WM_SETFONT, WPARAM font, TRUE)
  ShowWindow(hw, SW_SHOW)
  showShadow(shadowWnd, hw, s(Radius), s(24), s(6), if dark: 0.55 else: 0.25)
  SetForegroundWindow(hw)
  SetFocus(edits[1])
