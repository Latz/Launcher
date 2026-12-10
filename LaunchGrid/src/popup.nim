## Kontextmenü im Stil der Oberfläche (Direct2D, weiche Ecken, Schatten, optional Blur).
## Modal wie TrackPopupMenu(TPM_RETURNCMD): liefert die gewählte ID oder 0.
## Untermenüs klappen im selben Fenster auf (mit Zurück-Zeile) statt als zweites Fenster.
import winim/lean
import d2d, theme, shadow

type MenuItem* = object
  id*: int          # 0 = Trennlinie
  text*: string
  checked*: bool
  sub*: seq[MenuItem]

proc item*(id: int, text: string, checked = false): MenuItem = MenuItem(id: id, text: text, checked: checked)
proc sep*(): MenuItem = MenuItem()
proc submenu*(text: string, sub: seq[MenuItem]): MenuItem = MenuItem(id: -1, text: text, sub: sub)

const
  ItemH = 30
  SepH = 9
  Pad = 6
  MenuW = 250
  Radius = 10
  BackId = -2
  Cls = "LaunchGridMenu"

template CBg: int = (if dark: 0x1E2128 else: 0xF7F8FA)
template CHov: int = (if dark: 0x2E3440 else: 0xE5E8EE)
template CText: int = (if dark: 0xECEFF4 else: 0x1F2328)
template CMuted: int = (if dark: 0x8F98A8 else: 0x6B7280)

proc rowH(it: MenuItem): int = (if it.id == 0: SepH else: ItemH)

proc menuH*(items: seq[MenuItem]): int =
  ## Höhe in unskalierten Pixeln.
  result = 2 * Pad
  for it in items: result += rowH(it)

proc rowAt*(items: seq[MenuItem], y: int): int =
  ## Index der wählbaren Zeile unter y (unskaliert) oder -1 (Rand, Trennlinie).
  var t = Pad
  for i, it in items:
    if y >= t and y < t + rowH(it): return (if it.id == 0: -1 else: i)
    t += rowH(it)
  -1

var
  wnd, shadowWnd: HWND
  rt, brush, fText, fRight: pointer
  scale = 1'f32
  root, shown: seq[MenuItem]   # oberste Ebene / angezeigte Ebene
  hover = -1
  blur, done: bool
  chosen: int
  anchor: POINT
  workArea: RECT

proc margin(): int = int(20 * scale)

proc place() =
  let (w, h) = (int(MenuW * scale), int(float32(menuH(shown)) * scale))
  var x = int anchor.x
  var y = int anchor.y
  if x + w > workArea.right: x -= w       # rechts kein Platz: nach links öffnen
  if y + h > workArea.bottom: y -= h      # unten kein Platz (Taskleiste): nach oben öffnen
  x = max(x, int workArea.left)
  y = max(y, int workArea.top)
  SetWindowPos(wnd, HWND_TOPMOST, int32 x, int32 y, int32 w, int32 h, SWP_NOACTIVATE)
  # Acrylic deckt das ganze Rechteck: nur dann Ecken per Region abschneiden
  SetWindowRgn(wnd, if blur: CreateRoundRectRgn(0, 0, int32 w + 1, int32 h + 1, int32(2 * Radius * scale), int32(2 * Radius * scale)) else: 0, TRUE)
  if rt != nil: resizeRT(rt, w, h)
  if IsWindowVisible(wnd) != 0:
    showShadow(shadowWnd, wnd, int(Radius * scale), margin(), int(4 * scale), if dark: 0.5 else: 0.22)
  InvalidateRect(wnd, nil, FALSE)

proc paint() =
  var rc: RECT
  GetClientRect(wnd, addr rc)
  if rt == nil: (rt, brush) = makeHwndTarget(wnd, rc.right, rc.bottom, true)
  if rt == nil or fText == nil or fRight == nil: return
  template s(v: int): float32 = float32(v) * scale
  proc fill(c: int, a = 1'f32) =
    var cc = col(c, a)
    setColor(brush, cc)
  let W = float32 rc.right
  beginDraw(rt)
  var z = col(0, 0)
  clear(rt, z)
  var panel = RRect(rc: RectF(l: 0.5, t: 0.5, r: W - 0.5, b: float32(rc.bottom) - 0.5), rx: s(Radius), ry: s(Radius))
  if not blur: (fill(CBg); fillRR(rt, panel, brush))
  var t = Pad
  for i, it in shown:
    let h = rowH(it)
    if it.id == 0:
      var ln = RRect(rc: RectF(l: s(12), t: s(t + SepH div 2), r: W - s(12), b: s(t + SepH div 2) + 1))
      fill(CHov); fillRR(rt, ln, brush)
    else:
      if i == hover:
        var hr = RRect(rc: RectF(l: s(Pad), t: s(t), r: W - s(Pad), b: s(t + h)), rx: s(6), ry: s(6))
        fill(CHov, if blur: 0.8 else: 1); fillRR(rt, hr, brush)
      var mark = RectF(l: s(12), t: s(t), r: s(30), b: s(t + h))
      fill(CText)
      if it.checked: drawText(rt, "✓", fText, mark, brush)
      if it.id == BackId: drawText(rt, "‹", fText, mark, brush)
      var tr = RectF(l: s(34), t: s(t), r: W - s(30), b: s(t + h))
      drawText(rt, it.text, fText, tr, brush)
      if it.sub.len > 0:
        var ar = RectF(l: W - s(40), t: s(t), r: W - s(16), b: s(t + h))
        fill(CMuted); drawText(rt, "›", fRight, ar, brush)
    t += h
  fill(CHov); drawRR(rt, panel, brush, 1)
  if endDraw(rt) == RecreateTarget: (release brush; release rt)

proc activate(i: int) =
  let it = shown[i]
  if it.id == BackId: (shown = root; hover = -1; place())
  elif it.sub.len > 0:
    shown = @[MenuItem(id: BackId, text: it.text), sep()] & it.sub
    hover = 2
    place()
  else: (chosen = it.id; done = true)

proc step(d: int) =
  ## Tastatur: zur nächsten wählbaren Zeile (zyklisch).
  var i = hover
  for _ in 0 ..< shown.len:
    i = (i + d + shown.len) mod shown.len
    if shown[i].id != 0: break
  hover = i
  InvalidateRect(wnd, nil, FALSE)

proc wndProc(h: HWND, msg: UINT, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  template rowY(): int = rowAt(shown, int(float32(GET_Y_LPARAM(lp)) / scale))
  template inside(): bool =
    (var rc: RECT; GetClientRect(h, addr rc); GET_X_LPARAM(lp) in 0 ..< rc.right and GET_Y_LPARAM(lp) in 0 ..< rc.bottom)
  case msg
  of WM_PAINT:
    var ps: PAINTSTRUCT
    BeginPaint(h, addr ps); paint(); EndPaint(h, addr ps)
  of WM_ERASEBKGND: return 1
  of WM_MOUSEMOVE:
    let i = if inside(): rowY() else: -1
    if i != hover: (hover = i; InvalidateRect(h, nil, FALSE))
  of WM_LBUTTONDOWN, WM_RBUTTONDOWN:   # Klick außerhalb schließt (und wird verschluckt, wie beim Systemmenü)
    if not inside(): done = true
  of WM_LBUTTONUP, WM_RBUTTONUP:
    if inside() and rowY() >= 0: activate(rowY())
  of WM_KEYDOWN:
    case int wp
    of VK_UP: step(-1)
    of VK_DOWN: step(1)
    of VK_RETURN, VK_SPACE, VK_RIGHT: (if hover >= 0 and (wp != VK_RIGHT or shown[hover].sub.len > 0): activate(hover))
    of VK_LEFT, VK_BACK: (if shown != root: (shown = root; hover = -1; place()))
    of VK_ESCAPE: (if shown != root: (shown = root; hover = -1; place()) else: done = true)
    else: discard
  of WM_ACTIVATE: (if LOWORD(wp) == WA_INACTIVE: done = true)
  of WM_CAPTURECHANGED: (if HWND(lp) != h: done = true)   # z.B. Alt+Tab
  else: return DefWindowProcW(h, msg, wp, lp)
  0

proc popupMenu*(items: seq[MenuItem], glass: bool): int =
  ## Menü am Mauszeiger öffnen; blockiert bis zur Auswahl (ID) oder zum Abbruch (0).
  root = items; shown = items; hover = -1; done = false; chosen = 0
  blur = glass and GetSystemMetrics(SM_REMOTESESSION) == 0   # Remotedesktop: kein DWM-Blur
  let inst = GetModuleHandleW(nil)
  if wnd == 0:
    var wc = WNDCLASSEXW(cbSize: UINT sizeof(WNDCLASSEXW), lpfnWndProc: wndProc, hInstance: inst,
      hCursor: LoadCursorW(0, IDC_ARROW), lpszClassName: Cls)
    RegisterClassExW(addr wc)
    wnd = CreateWindowExW(WS_EX_TOPMOST or WS_EX_TOOLWINDOW, Cls, "", WS_POPUP, 0, 0, 10, 10, 0, 0, inst, nil)
    shadowWnd = newShadow()
  GetCursorPos(addr anchor)
  let mon = MonitorFromPoint(anchor, MONITOR_DEFAULTTONEAREST)
  var mi = MONITORINFO(cbSize: DWORD sizeof(MONITORINFO))
  GetMonitorInfoW(mon, addr mi)
  workArea = mi.rcWork
  var dx, dy: UINT
  if getDpiMon(mon, 0, addr dx, addr dy) < 0: dx = 96
  scale = float32(dx) / 96
  release fText; release fRight
  fText = makeFmt(13 * scale, 400, true, 0)
  fRight = makeFmt(16 * scale, 400, true, 1)
  extendFrame(wnd, not blur)
  setAcrylic(wnd, blur)
  place()
  ShowWindow(wnd, SW_SHOW)
  place()   # jetzt sichtbar: Schatten mit einblenden
  SetForegroundWindow(wnd)
  SetCapture(wnd)
  var msg: MSG
  while not done:
    if GetMessageW(addr msg, 0, 0, 0) <= 0:
      PostQuitMessage(int32 msg.wParam)   # WM_QUIT an die Hauptschleife weiterreichen
      break
    TranslateMessage(addr msg)
    DispatchMessageW(addr msg)
  done = true   # ReleaseCapture löst WM_CAPTURECHANGED aus
  ReleaseCapture()
  ShowWindow(shadowWnd, SW_HIDE)
  ShowWindow(wnd, SW_HIDE)
  chosen
