## Modales Hinweisfenster im Glas-Look des Einstellungsfensters (Acrylic, gleiche Farben).
import winim/lean
import d2d, anim

const
  W = 400.0                 # Größe in DIP
  H = 210.0
  Light = 0xECEFF4'u32
  Accent = 0x88C0D0'u32
  Warn = 0xEBCB8B'u32
  Tint = 0xCC1F1A18'u32     # wie im Einstellungsfenster
  WCA_ACCENT_POLICY = 19'i32
  ACCENT_ENABLE_ACRYLICBLURBEHIND = 4'i32

type
  AccentPolicy = object
    state, flags: int32
    color: uint32
    anim: int32
  WinCompAttrData = object
    attrib: int32
    data: pointer
    size: SIZE_T

var
  box: tuple[hwnd: HWND, dpi: int, pw, ph: int32, glass, hot: bool, text: string,
             memDc: HDC, rt: ptr ID2D1DCRenderTarget, brush: ptr ID2D1SolidColorBrush,
             bodyFmt, iconFmt: ptr IDWriteTextFormat]

proc GetDpiForWindow(h: HWND): UINT {.stdcall, dynlib: "user32", importc.}

proc rgb(hex: uint32, a = 1.0): D2D1_COLOR_F =
  D2D1_COLOR_F(r: float32((hex shr 16) and 0xFF) / 255, g: float32((hex shr 8) and 0xFF) / 255,
               b: float32(hex and 0xFF) / 255, a: a.float32)
proc rect(l, t, r, b: float): D2D1_RECT_F = D2D1_RECT_F(left: l, top: t, right: r, bottom: b)
proc rounded(r: D2D1_RECT_F, radius: float): D2D1_ROUNDED_RECT = D2D1_ROUNDED_RECT(rect: r, radiusX: radius, radiusY: radius)

proc okRect(): D2D1_RECT_F = rect(W / 2 - 60, H - 56, W / 2 + 60, H - 20)

proc paint() =
  let (rt, br) = (box.rt, box.brush)
  beginDraw(rt)
  clear(rt, D2D1_COLOR_F())
  setColor(br, rgb(0x16181D, if box.glass: 0.25 else: 1.0)); fillRoundedRect(rt, rounded(rect(0, 0, W, H), 0), br)
  setColor(br, rgb(Light, 0.14)); drawRoundedRect(rt, rounded(rect(0.5, 0.5, W - 0.5, H - 0.5), 0), br, 1)
  # Warnsymbol: Kreis mit Ausrufezeichen
  let c = D2D1_POINT_2F(x: W / 2, y: 40)
  setColor(br, rgb(Warn, 0.15)); fillEllipse(rt, D2D1_ELLIPSE(point: c, radiusX: 18, radiusY: 18), br)
  setColor(br, rgb(Warn, 0.8)); drawEllipse(rt, D2D1_ELLIPSE(point: c, radiusX: 18, radiusY: 18), br, 1.5)
  setColor(br, rgb(Warn)); drawText(rt, +$"!", box.iconFmt, rect(c.x - 18, c.y - 18, c.x + 18, c.y + 18), br)
  setColor(br, rgb(Light)); drawText(rt, +$box.text, box.bodyFmt, rect(28, 66, W - 28, H - 66), br)
  let ok = okRect()
  setColor(br, rgb(Accent, if box.hot: 1.0 else: 0.85)); fillRoundedRect(rt, rounded(ok, 8), br)
  setColor(br, rgb(0x16181D)); drawText(rt, +$"OK", box.bodyFmt, ok, br)
  discard endDraw(rt)

proc toDip(lp: LPARAM): D2D1_POINT_2F =
  D2D1_POINT_2F(x: cast[int16](LOWORD(lp)).float32 * 96 / box.dpi.float32,
                y: cast[int16](HIWORD(lp)).float32 * 96 / box.dpi.float32)

proc onOk(p: D2D1_POINT_2F): bool =
  let r = okRect()
  p.x >= r.left and p.x < r.right and p.y >= r.top and p.y < r.bottom

proc close() =
  EnableWindow(GetWindow(box.hwnd, GW_OWNER), TRUE)   # vor dem Zerstören, damit der Fokus zum Besitzer zurückgeht
  DestroyWindow(box.hwnd)

proc wndProc(h: HWND, msg: UINT, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_NCHITTEST:
    var p = POINT(x: cast[int16](LOWORD(lp)).int32, y: cast[int16](HIWORD(lp)).int32)
    ScreenToClient(h, p.addr)
    let lpc = LPARAM((p.y.int and 0xFFFF) shl 16 or (p.x.int and 0xFFFF))
    return if onOk(toDip(lpc)): HTCLIENT else: HTCAPTION   # überall außer dem Knopf verschiebbar
  of WM_PAINT:
    var ps: PAINTSTRUCT
    let dc = BeginPaint(h, ps.addr)
    paint()
    BitBlt(dc, 0, 0, box.pw, box.ph, box.memDc, 0, 0, SRCCOPY)
    EndPaint(h, ps.addr)
  of WM_ERASEBKGND: return 1
  of WM_MOUSEMOVE:
    let hot = onOk(toDip(lp))
    if hot != box.hot:
      box.hot = hot
      var tme = TTRACKMOUSEEVENT(cbSize: sizeof(TTRACKMOUSEEVENT).DWORD, dwFlags: TME_LEAVE, hwndTrack: h)
      TrackMouseEvent(tme.addr)
      InvalidateRect(h, nil, FALSE)
  of WM_MOUSELEAVE:
    box.hot = false
    InvalidateRect(h, nil, FALSE)
  of WM_LBUTTONUP:
    if onOk(toDip(lp)): close()
  of WM_KEYDOWN:
    if wp in [VK_RETURN, VK_ESCAPE, VK_SPACE]: close()
  of WM_CLOSE: close()
  else: return DefWindowProcW(h, msg, wp, lp)
  0

proc glassMessage*(owner: HWND, title, text: string) =
  ## Zeigt `text` modal über `owner` an und kehrt nach OK/Enter/Esc zurück.
  let inst = GetModuleHandleW(nil)
  var wc: WNDCLASSEXW
  if GetClassInfoExW(inst, "LaunchOneMessage", wc.addr) == 0:
    wc = WNDCLASSEXW(cbSize: sizeof(WNDCLASSEXW).UINT, style: CS_DROPSHADOW, lpfnWndProc: wndProc,
                     hInstance: inst, hCursor: LoadCursorW(0, IDC_ARROW), lpszClassName: "LaunchOneMessage")
    RegisterClassExW(wc.addr)
  var d2f: ptr ID2D1Factory
  var dwf: ptr IDWriteFactory
  try:
    d2f = createD2DFactory()
    dwf = createDWriteFactory()
    box.rt = createDCRenderTarget(d2f)
    box.brush = createSolidBrush(box.rt)
    box.bodyFmt = createTextFormat(dwf, "Segoe UI", 13.5)
    box.iconFmt = createTextFormat(dwf, "Segoe UI", 20, weight = 700)
  except OSError:
    MessageBoxW(owner, +$text, +$title, MB_OK or MB_ICONWARNING)   # Rückfall ohne Direct2D
    return
  box.text = text
  box.hot = false
  box.dpi = int(GetDpiForWindow(owner))
  if box.dpi == 0: box.dpi = 96
  box.pw = scale(W.int, box.dpi).int32
  box.ph = scale(H.int, box.dpi).int32
  box.memDc = CreateCompatibleDC(0)
  var bi = BITMAPINFO()
  bi.bmiHeader = BITMAPINFOHEADER(biSize: sizeof(BITMAPINFOHEADER).DWORD, biWidth: box.pw, biHeight: -box.ph,
                                  biPlanes: 1, biBitCount: 32)
  var bits: pointer
  let dib = CreateDIBSection(box.memDc, bi.addr, DIB_RGB_COLORS, bits.addr, 0, 0)
  let oldBmp = SelectObject(box.memDc, dib)
  bindDC(box.rt, box.memDc, box.pw, box.ph)
  setDpi(box.rt, box.dpi.float32)

  # über dem Besitzer zentrieren, im Arbeitsbereich seines Monitors halten
  var orc: RECT
  GetWindowRect(owner, orc.addr)
  var mi = MONITORINFO(cbSize: sizeof(MONITORINFO).DWORD)
  GetMonitorInfoW(MonitorFromWindow(owner, MONITOR_DEFAULTTONEAREST), mi.addr)
  let (cx, cy) = centerIn(box.pw, box.ph, orc.left, orc.top, orc.right, orc.bottom)
  let w = mi.rcWork
  let (x, y) = clampInto(cx, cy, box.pw, box.ph, w.left, w.top, w.right, w.bottom)

  box.hwnd = CreateWindowExW(WS_EX_TOPMOST or WS_EX_TOOLWINDOW, "LaunchOneMessage", +$title, WS_POPUP,
                             x.int32, y.int32, box.pw, box.ph, owner, 0, inst, nil)
  let setComp = cast[proc(h: HWND, d: ptr WinCompAttrData): BOOL {.stdcall.}](
    GetProcAddress(GetModuleHandleW("user32"), "SetWindowCompositionAttribute"))
  if setComp != nil:
    var ap = AccentPolicy(state: ACCENT_ENABLE_ACRYLICBLURBEHIND, flags: 2, color: Tint)
    var d = WinCompAttrData(attrib: WCA_ACCENT_POLICY, data: ap.addr, size: sizeof(ap).SIZE_T)
    box.glass = setComp(box.hwnd, d.addr) != 0
  EnableWindow(owner, FALSE)
  ShowWindow(box.hwnd, SW_SHOW)
  SetForegroundWindow(box.hwnd)

  var m: MSG
  while IsWindow(box.hwnd) != 0 and GetMessageW(m.addr, 0, 0, 0) > 0:   # eigene Modal-Schleife, Besitzer animiert weiter
    TranslateMessage(m.addr)
    DispatchMessageW(m.addr)
  if m.message == WM_QUIT: PostQuitMessage(m.wParam.int32)

  SelectObject(box.memDc, oldBmp)
  DeleteObject(dib)
  DeleteDC(box.memDc)
  release(box.bodyFmt)
  release(box.iconFmt)
  release(box.brush)
  release(box.rt)
  release(dwf)
  release(d2f)
  box.hwnd = 0
