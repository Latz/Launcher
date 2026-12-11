## Minimale Direct2D/DirectWrite-Bindings per vtable-Aufruf (winim hat keine) plus kleine Zeichenhelfer.
import winim/lean

const RecreateTarget* = 0x8899000C'i32   # D2DERR_RECREATE_TARGET

type
  Col* = object
    r*, g*, b*, a*: float32
  RectF* = object
    l*, t*, r*, b*: float32
  RRect* = object
    rc*: RectF
    rx*, ry*: float32
  SizeU* = object
    w*, h*: uint32
  RTProps = object
    typ: uint32
    fmt, alpha: uint32
    dx, dy: float32
    usage, minLevel: uint32
  HwProps = object
    hwnd: HWND
    w, h: uint32
    present: uint32
  BmpProps* = object
    fmt*, alpha*: uint32
    dx*, dy*: float32

proc d2d1CreateFactory(t: uint32, riid: ptr GUID, o: pointer, f: ptr pointer): HRESULT
  {.stdcall, dynlib: "d2d1", importc: "D2D1CreateFactory".}
proc dwriteCreateFactory(t: uint32, riid: ptr GUID, f: ptr pointer): HRESULT
  {.stdcall, dynlib: "dwrite", importc: "DWriteCreateFactory".}
proc getDpiMon*(m: HMONITOR, t: int32, x, y: ptr UINT): HRESULT
  {.stdcall, dynlib: "shcore", importc: "GetDpiForMonitor".}
proc setDpiCtx*(c: pointer): WINBOOL
  {.stdcall, dynlib: "user32", importc: "SetProcessDpiAwarenessContext".}

var d2dF*, dwF*: pointer

template vt*(o: pointer, i: int): pointer =
  cast[ptr UncheckedArray[pointer]](cast[ptr pointer](o)[])[i]

proc release*(o: var pointer) =
  if o != nil:
    discard cast[proc(t: pointer): uint32 {.stdcall.}](vt(o, 2))(o)
    o = nil

# Methoden-Indizes (ID2D1RenderTarget / Brush / DWrite)
proc fillRR*(rt: pointer, r: var RRect, br: pointer) =
  cast[proc(t: pointer, r: ptr RRect, b: pointer) {.stdcall.}](vt(rt, 19))(rt, addr r, br)
proc drawRR*(rt: pointer, r: var RRect, br: pointer, w: float32) =
  cast[proc(t: pointer, r: ptr RRect, b: pointer, w: float32, s: pointer) {.stdcall.}](vt(rt, 18))(rt, addr r, br, w, nil)
proc fillEllipse*(rt: pointer, x, y, rad: float32, br: pointer) =
  var e = [x, y, rad, rad]
  cast[proc(t: pointer, e: pointer, b: pointer) {.stdcall.}](vt(rt, 21))(rt, addr e, br)
proc drawText*(rt: pointer, s: string, fmt: pointer, r: var RectF, br: pointer) =
  let w = newWideCString(s)
  cast[proc(t: pointer, s: pointer, n: uint32, f: pointer, r: ptr RectF, b: pointer,
            o: uint32, m: int32) {.stdcall.}](vt(rt, 27))(rt, unsafeAddr w[0], uint32(w.len), fmt, addr r, br, 2, 0)
proc textWidth*(s: string, fmt: pointer): float32 =
  ## Breite von s in Pixeln (IDWriteFactory::CreateTextLayout + IDWriteTextLayout::GetMetrics).
  let w = newWideCString(s)
  var lay: pointer
  if cast[proc(t: pointer, s: pointer, n: uint32, f: pointer, mw, mh: float32, o: ptr pointer): HRESULT {.stdcall.}](
      vt(dwF, 18))(dwF, unsafeAddr w[0], uint32(w.len), fmt, 4096, 4096, addr lay) < 0: return 0
  var m: array[9, float32]   # DWRITE_TEXT_METRICS: left, top, width, ...
  if cast[proc(t: pointer, m: pointer): HRESULT {.stdcall.}](vt(lay, 60))(lay, addr m) >= 0: result = m[2]
  release lay

proc setScale*(rt: pointer, k, cx, cy: float32) =
  ## Zeichnen um (cx, cy) mit Faktor k skalieren (ID2D1RenderTarget::SetTransform); k = 1 setzt zurück.
  var m = [k, 0, 0, k, cx * (1 - k), cy * (1 - k)]
  cast[proc(t: pointer, m: pointer) {.stdcall.}](vt(rt, 30))(rt, addr m)

proc clear*(rt: pointer, c: var Col) =
  cast[proc(t: pointer, c: ptr Col) {.stdcall.}](vt(rt, 47))(rt, addr c)
proc beginDraw*(rt: pointer) = cast[proc(t: pointer) {.stdcall.}](vt(rt, 48))(rt)
proc endDraw*(rt: pointer): HRESULT =
  cast[proc(t, a, b: pointer): HRESULT {.stdcall.}](vt(rt, 49))(rt, nil, nil)
proc resizeRT*(rt: pointer, w, h: int) =
  var s = SizeU(w: uint32 w, h: uint32 h)
  discard cast[proc(t: pointer, s: ptr SizeU): HRESULT {.stdcall.}](vt(rt, 58))(rt, addr s)
proc setColor*(br: pointer, c: var Col) =
  cast[proc(t: pointer, c: ptr Col) {.stdcall.}](vt(br, 8))(br, addr c)
proc drawBitmap*(rt, bmp: pointer, d: var RectF, o = 1'f32) =
  cast[proc(t, b: pointer, d: ptr RectF, o: float32, m: uint32, s: pointer) {.stdcall.}](vt(rt, 26))(rt, bmp, addr d, o, 1, nil)

proc col*(hex: int, a = 1'f32): Col =
  Col(r: float32((hex shr 16) and 255) / 255, g: float32((hex shr 8) and 255) / 255,
      b: float32(hex and 255) / 255, a: a)

proc guid*(a: int32, b, c: uint16, d: array[8, byte]): GUID =
  GUID(Data1: a, Data2: b, Data3: c, Data4: d)

proc makeFmt*(size: float32, weight: int32, vAlignCenter: bool, align = 2'i32): pointer =
  ## align: 0 links, 1 rechts, 2 zentriert. Einzeilig, ohne Umbruch.
  let name = newWideCString("Segoe UI")
  let loc = newWideCString("de-DE")
  let hr = cast[proc(t: pointer, n: pointer, c: pointer, w, s, st: int32, sz: float32,
                    l: pointer, o: ptr pointer): HRESULT {.stdcall.}](vt(dwF, 15))(
    dwF, unsafeAddr name[0], nil, weight, 0, 5, size, unsafeAddr loc[0], addr result)
  if hr < 0: return nil
  discard cast[proc(t: pointer, a: int32): HRESULT {.stdcall.}](vt(result, 3))(result, align)
  if vAlignCenter: discard cast[proc(t: pointer, a: int32): HRESULT {.stdcall.}](vt(result, 4))(result, 2)
  discard cast[proc(t: pointer, a: int32): HRESULT {.stdcall.}](vt(result, 5))(result, 1)

proc initGfx*(): bool =
  var g1 = guid(0x06152247, 0x6f50, 0x465a, [0x92'u8, 0x45, 0x11, 0x8b, 0xfd, 0x3b, 0x60, 0x07])
  var g2 = guid(0xb859ee5a'i32, 0xd838, 0x4b5b, [0xa2'u8, 0xe8, 0x1a, 0xdc, 0x7d, 0x93, 0xdb, 0x48])
  d2d1CreateFactory(0, addr g1, nil, addr d2dF) >= 0 and dwriteCreateFactory(0, addr g2, addr dwF) >= 0

proc makeHwndTarget*(hwnd: HWND, w, h: int, alpha = false): (pointer, pointer) =
  ## HwndRenderTarget (96 DPI, wir skalieren selbst in Pixeln) + eine wiederverwendbare Pinsel-Instanz.
  var p = RTProps(dx: 96, dy: 96, fmt: (if alpha: 87 else: 0), alpha: (if alpha: 1 else: 0))   # 87 = B8G8R8A8, 1 = premultiplied
  var hp = HwProps(hwnd: hwnd, w: uint32 w, h: uint32 h)
  var rt, brush: pointer
  discard cast[proc(t: pointer, p: ptr RTProps, h: ptr HwProps, o: ptr pointer): HRESULT {.stdcall.}](
    vt(d2dF, 14))(d2dF, addr p, addr hp, addr rt)
  if rt == nil: return
  var c = col(0xFFFFFF)
  discard cast[proc(t: pointer, c: ptr Col, bp: pointer, o: ptr pointer): HRESULT {.stdcall.}](
    vt(rt, 8))(rt, addr c, nil, addr brush)
  (rt, brush)
