## Minimale Direct2D-/DirectWrite-/WIC-Bindings für einen ID2D1HwndRenderTarget (winim liefert keine).
## Aufruf über vtable-Index aus d2d1.h / dwrite.h / wincodec.h; nur die genutzten Methoden.
## Übernommen aus LaunchWheel/src/d2d.nim, ergänzt um COM-Init und WIC (HICON -> BGRA).
import std/strutils, winim/lean

type
  RenderTargetKind* = enum rkDefault = 0, rkSoftware = 1, rkHardware = 2   # D2D1_RENDER_TARGET_TYPE
  D2D1_COLOR_F* = object
    r*, g*, b*, a*: float32
  D2D1_POINT_2F* {.bycopy.} = object   # wird per Wert übergeben (DrawLine)
    x*, y*: float32
  D2D1_SIZE_U {.bycopy.} = object
    width, height: uint32
  D2D1_RECT_F* = object
    left*, top*, right*, bottom*: float32
  D2D1_ROUNDED_RECT* = object
    rect*: D2D1_RECT_F
    radiusX*, radiusY*: float32
  D2D1_ELLIPSE* = object
    point*: D2D1_POINT_2F
    radiusX*, radiusY*: float32
  D2D1_BEZIER_SEGMENT* = object
    point1*, point2*, point3*: D2D1_POINT_2F   # two control points, end point
  D2D1_GRADIENT_STOP* = object
    position*: float32                         # 0 .. 1
    color*: D2D1_COLOR_F
  D2D1_MATRIX_3X2_F* = object
    m11*, m12*, m21*, m22*, dx*, dy*: float32
  D2D1_RENDER_TARGET_PROPERTIES = object
    typ, format, alphaMode: uint32
    dpiX, dpiY: float32
    usage, minLevel: uint32
  D2D1_BITMAP_PROPERTIES = object
    format, alphaMode: uint32
    dpiX, dpiY: float32
  D2D1_HWND_RENDER_TARGET_PROPERTIES = object
    hwnd: HWND
    pixelSize: D2D1_SIZE_U
    presentOptions: uint32

  Vtbl = ptr UncheckedArray[pointer]
  ID2D1Factory* = object
    vtbl: Vtbl
  ID2D1HwndRenderTarget* = object
    vtbl: Vtbl
  ID2D1SolidColorBrush* = object
    vtbl: Vtbl
  ID2D1Bitmap* = object
    vtbl: Vtbl
  ID2D1BitmapBrush* = object
    vtbl: Vtbl
  ID2D1LinearGradientBrush* = object
    vtbl: Vtbl
  ID2D1GradientStopCollection = object
    vtbl: Vtbl
  ID2D1PathGeometry* = object
    vtbl: Vtbl
  ID2D1GeometrySink = object
    vtbl: Vtbl
  IDWriteFactory* = object
    vtbl: Vtbl
  IDWriteTextFormat* = object
    vtbl: Vtbl
  IWICImagingFactory* = object
    vtbl: Vtbl
  IWICBitmap* = object
    vtbl: Vtbl
  IWICFormatConverter* = object
    vtbl: Vtbl

const
  IID_ID2D1Factory = DEFINE_GUID("06152247-6f50-465a-9245-118bfd3b6007")
  IID_IDWriteFactory = DEFINE_GUID("b859ee5a-d838-4b5b-a2e8-1adc7d93db48")
  D2DERR_RECREATE_TARGET* = 0x8899000C'i32
  DXGI_FORMAT_B8G8R8A8_UNORM = 87'u32
  DWRITE_TEXT_ALIGNMENT_LEADING* = 0'u32
  DWRITE_TEXT_ALIGNMENT_TRAILING* = 1'u32
  DWRITE_TEXT_ALIGNMENT_CENTER* = 2'u32
  DWRITE_PARAGRAPH_ALIGNMENT_CENTER = 2'u32
  DWRITE_WORD_WRAPPING_NO_WRAP = 1'u32

proc D2D1CreateFactory(typ: uint32, riid: ptr GUID, opts: pointer, f: ptr pointer): HRESULT
  {.stdcall, dynlib: "d2d1", importc.}
proc DWriteCreateFactory(typ: uint32, riid: ptr GUID, f: ptr pointer): HRESULT
  {.stdcall, dynlib: "dwrite", importc.}

template vt(o: typed, i: int, T: typedesc): untyped = cast[T](o.vtbl[i])

proc check(hr: HRESULT, what: string) =
  if FAILED(hr): raise newException(OSError, what & " fehlgeschlagen (HRESULT 0x" & toHex(hr.int32) & ")")

proc release*[T](o: var ptr T) =
  if o != nil:
    discard vt(o, 2, proc(this: pointer): ULONG {.stdcall.})(o)
    o = nil

# --- Fabriken -----------------------------------------------------------------

proc createD2DFactory*(): ptr ID2D1Factory =
  var iid = IID_ID2D1Factory
  check D2D1CreateFactory(0, iid.addr, nil, cast[ptr pointer](result.addr)), "D2D1CreateFactory"

proc createDWriteFactory*(): ptr IDWriteFactory =
  var iid = IID_IDWriteFactory
  check DWriteCreateFactory(0, iid.addr, cast[ptr pointer](result.addr)), "DWriteCreateFactory"

proc createTextFormat*(f: ptr IDWriteFactory, family: string, sizeDip: float32, weight: uint32,
                       align: uint32): ptr IDWriteTextFormat =
  ## Einzeilig, vertikal zentriert.
  let fam = +$family
  let loc = +$"de-de"
  check vt(f, 15, proc(this: pointer, fam: ptr WCHAR, coll: pointer, weight, style, stretch: uint32,
      size: float32, locale: ptr WCHAR, o: ptr ptr IDWriteTextFormat): HRESULT {.stdcall.})(
    f, &fam, nil, weight, 0, 5, sizeDip, &loc, result.addr), "CreateTextFormat"
  discard vt(result, 3, proc(this: pointer, a: uint32): HRESULT {.stdcall.})(result, align)
  discard vt(result, 4, proc(this: pointer, a: uint32): HRESULT {.stdcall.})(result, DWRITE_PARAGRAPH_ALIGNMENT_CENTER)
  discard vt(result, 5, proc(this: pointer, w: uint32): HRESULT {.stdcall.})(result, DWRITE_WORD_WRAPPING_NO_WRAP)

proc trimWithEllipsis*(factory: ptr IDWriteFactory, textFormat: ptr IDWriteTextFormat) =
  ## Text wider than its rectangle ends in "…" instead of running over. Without the sign it is merely cut off.
  var ellipsisSign: ptr IDWriteTextFormat        # really IDWriteInlineObject; only handed on and released here
  discard vt(factory, 20, proc(this, textFormat: pointer, sign: ptr ptr IDWriteTextFormat): HRESULT {.stdcall.})(
    factory, textFormat, ellipsisSign.addr)
  var trimming = [1'u32, 0, 0]                   # DWRITE_TRIMMING: per character, no delimiter
  discard vt(textFormat, 9, proc(this, trimming, sign: pointer): HRESULT {.stdcall.})(textFormat, trimming.addr, ellipsisSign)
  release ellipsisSign                           # the format holds its own reference

# --- Render Target ------------------------------------------------------------

proc createHwndRenderTarget*(f: ptr ID2D1Factory, hwnd: HWND, w, h: int32, dpi: float32,
                             kind = rkHardware, premultiplied = false): ptr ID2D1HwndRenderTarget =
  ## `premultiplied`: Alphakanal des Fensters nutzen (weiche Kanten, zusammen mit enablePerPixelAlpha).
  ## Hinweis: rkHardware war bei Wheel bisher der Standard (die frühere Konstante hieß irrtümlich SOFTWARE).
  var p = D2D1_RENDER_TARGET_PROPERTIES(typ: kind.uint32, dpiX: dpi, dpiY: dpi)
  if premultiplied: (p.format = DXGI_FORMAT_B8G8R8A8_UNORM; p.alphaMode = 1)
  var hp = D2D1_HWND_RENDER_TARGET_PROPERTIES(hwnd: hwnd, pixelSize: D2D1_SIZE_U(width: w.uint32, height: h.uint32))
  check vt(f, 14, proc(this: pointer, p: ptr D2D1_RENDER_TARGET_PROPERTIES, hp: ptr D2D1_HWND_RENDER_TARGET_PROPERTIES,
      o: ptr ptr ID2D1HwndRenderTarget): HRESULT {.stdcall.})(f, p.addr, hp.addr, result.addr), "CreateHwndRenderTarget"

proc resize*(rt: ptr ID2D1HwndRenderTarget, w, h: int32) =
  var s = D2D1_SIZE_U(width: w.uint32, height: h.uint32)
  discard vt(rt, 58, proc(this: pointer, s: ptr D2D1_SIZE_U): HRESULT {.stdcall.})(rt, s.addr)

proc setDpi*(rt: ptr ID2D1HwndRenderTarget, dpi: float32) =
  vt(rt, 51, proc(this: pointer, x, y: float32) {.stdcall.})(rt, dpi, dpi)

proc createSolidBrush*(rt: ptr ID2D1HwndRenderTarget): ptr ID2D1SolidColorBrush =
  var c = D2D1_COLOR_F(a: 1)
  check vt(rt, 8, proc(this: pointer, c: ptr D2D1_COLOR_F, props: pointer, o: ptr ptr ID2D1SolidColorBrush): HRESULT {.stdcall.})(
    rt, c.addr, nil, result.addr), "CreateSolidColorBrush"

proc beginDraw*(rt: ptr ID2D1HwndRenderTarget) =
  vt(rt, 48, proc(this: pointer) {.stdcall.})(rt)

proc endDraw*(rt: ptr ID2D1HwndRenderTarget): HRESULT =
  vt(rt, 49, proc(this: pointer, t1, t2: pointer): HRESULT {.stdcall.})(rt, nil, nil)

proc clear*(rt: ptr ID2D1HwndRenderTarget, c: D2D1_COLOR_F) =
  var c = c
  vt(rt, 47, proc(this: pointer, c: ptr D2D1_COLOR_F) {.stdcall.})(rt, c.addr)

proc setTransform*(rt: ptr ID2D1HwndRenderTarget, m: D2D1_MATRIX_3X2_F) =
  var m = m
  vt(rt, 30, proc(this: pointer, m: ptr D2D1_MATRIX_3X2_F) {.stdcall.})(rt, m.addr)

proc fillEllipse*(rt: ptr ID2D1HwndRenderTarget, e: D2D1_ELLIPSE, b: ptr ID2D1SolidColorBrush) =
  var e = e
  vt(rt, 21, proc(this: pointer, e: ptr D2D1_ELLIPSE, b: pointer) {.stdcall.})(rt, e.addr, b)

proc fillEllipse*(rt: ptr ID2D1HwndRenderTarget, e: D2D1_ELLIPSE, b: ptr ID2D1BitmapBrush) =
  var e = e
  vt(rt, 21, proc(this: pointer, e: ptr D2D1_ELLIPSE, b: pointer) {.stdcall.})(rt, e.addr, b)

proc setOpacity*(b: ptr ID2D1SolidColorBrush, o: float32) =
  vt(b, 4, proc(this: pointer, o: float32) {.stdcall.})(b, o)

proc createBitmapBrush*(rt: ptr ID2D1HwndRenderTarget, bmp: ptr ID2D1Bitmap): ptr ID2D1BitmapBrush =
  ## Pinsel mit Bitmap (z. B. unscharfer Hintergrund als Füllung); nil bei Fehler.
  if FAILED(vt(rt, 7, proc(this: pointer, b: pointer, bp, p: pointer, o: ptr ptr ID2D1BitmapBrush): HRESULT {.stdcall.})(
      rt, bmp, nil, nil, result.addr)): result = nil

proc setScale*(b: ptr ID2D1BitmapBrush, sx, sy: float32) =
  var m = D2D1_MATRIX_3X2_F(m11: sx, m22: sy)
  vt(b, 5, proc(this: pointer, m: ptr D2D1_MATRIX_3X2_F) {.stdcall.})(b, m.addr)

proc drawEllipse*(rt: ptr ID2D1HwndRenderTarget, e: D2D1_ELLIPSE, b: ptr ID2D1SolidColorBrush, w: float32) =
  var e = e
  vt(rt, 20, proc(this: pointer, e: ptr D2D1_ELLIPSE, b: pointer, w: float32, s: pointer) {.stdcall.})(rt, e.addr, b, w, nil)

proc fillRect*(rt: ptr ID2D1HwndRenderTarget, r: D2D1_RECT_F, b: ptr ID2D1SolidColorBrush) =
  var r = r
  vt(rt, 17, proc(this: pointer, r: ptr D2D1_RECT_F, b: pointer) {.stdcall.})(rt, r.addr, b)

proc drawRoundedRect*(rt: ptr ID2D1HwndRenderTarget, r: D2D1_ROUNDED_RECT, b: ptr ID2D1SolidColorBrush, w: float32) =
  var r = r
  vt(rt, 18, proc(this: pointer, r: ptr D2D1_ROUNDED_RECT, b: pointer, w: float32, s: pointer) {.stdcall.})(rt, r.addr, b, w, nil)

proc fillRoundedRect*(rt: ptr ID2D1HwndRenderTarget, r: D2D1_ROUNDED_RECT, b: ptr ID2D1SolidColorBrush) =
  var r = r
  vt(rt, 19, proc(this: pointer, r: ptr D2D1_ROUNDED_RECT, b: pointer) {.stdcall.})(rt, r.addr, b)

proc fillRoundedRect*(rt: ptr ID2D1HwndRenderTarget, r: D2D1_ROUNDED_RECT, b: ptr ID2D1BitmapBrush) =
  var r = r
  vt(rt, 19, proc(this: pointer, r: ptr D2D1_ROUNDED_RECT, b: pointer) {.stdcall.})(rt, r.addr, b)

proc drawLine*(rt: ptr ID2D1HwndRenderTarget, a, b: D2D1_POINT_2F, br: ptr ID2D1SolidColorBrush, w: float32) =
  vt(rt, 15, proc(this: pointer, a, b: D2D1_POINT_2F, br: pointer, w: float32, s: pointer) {.stdcall.})(rt, a, b, br, w, nil)

proc createBezierPath*(f: ptr ID2D1Factory, start: D2D1_POINT_2F, segments: openArray[D2D1_BEZIER_SEGMENT],
                       closed: bool): ptr ID2D1PathGeometry =
  ## One figure of cubic Béziers: `closed` = filled outline, otherwise an open line for drawGeometry. nil on failure.
  if segments.len == 0 or FAILED(vt(f, 10, proc(this: pointer, o: ptr ptr ID2D1PathGeometry): HRESULT {.stdcall.})(f, result.addr)): return nil
  var sink: ptr ID2D1GeometrySink
  if FAILED(vt(result, 17, proc(this: pointer, o: ptr ptr ID2D1GeometrySink): HRESULT {.stdcall.})(result, sink.addr)):
    release result
    return
  vt(sink, 5, proc(this: pointer, start: D2D1_POINT_2F, figureBegin: uint32) {.stdcall.})(sink, start, if closed: 0 else: 1)   # 0 = filled
  vt(sink, 7, proc(this, segments: pointer, count: uint32) {.stdcall.})(sink, segments[0].unsafeAddr, segments.len.uint32)
  vt(sink, 8, proc(this: pointer, figureEnd: uint32) {.stdcall.})(sink, if closed: 1 else: 0)
  if FAILED(vt(sink, 9, proc(this: pointer): HRESULT {.stdcall.})(sink)): release result
  release sink

proc drawGeometry*[Brush](rt: ptr ID2D1HwndRenderTarget, geometry: ptr ID2D1PathGeometry, b: ptr Brush, w: float32) =
  vt(rt, 22, proc(this, geometry, b: pointer, w: float32, style: pointer) {.stdcall.})(rt, geometry, b, w, nil)

proc fillGeometry*[Brush](rt: ptr ID2D1HwndRenderTarget, geometry: ptr ID2D1PathGeometry, b: ptr Brush) =
  vt(rt, 23, proc(this, geometry, b, opacityBrush: pointer) {.stdcall.})(rt, geometry, b, nil)

proc createLinearGradientBrush*(rt: ptr ID2D1HwndRenderTarget, start, finish: D2D1_POINT_2F,
                                stops: openArray[D2D1_GRADIENT_STOP]): ptr ID2D1LinearGradientBrush =
  var collection: ptr ID2D1GradientStopCollection
  check vt(rt, 9, proc(this, stops: pointer, count, gamma, extend: uint32, o: ptr ptr ID2D1GradientStopCollection): HRESULT {.stdcall.})(
    rt, stops[0].unsafeAddr, stops.len.uint32, 0, 0, collection.addr), "CreateGradientStopCollection"
  defer: release collection                      # the brush holds its own reference
  var points = [start, finish]                   # D2D1_LINEAR_GRADIENT_BRUSH_PROPERTIES
  check vt(rt, 10, proc(this, points, props, collection: pointer, o: ptr ptr ID2D1LinearGradientBrush): HRESULT {.stdcall.})(
    rt, points.addr, nil, collection, result.addr), "CreateLinearGradientBrush"

proc setOpacity*(b: ptr ID2D1LinearGradientBrush, o: float32) =
  vt(b, 4, proc(this: pointer, o: float32) {.stdcall.})(b, o)

proc drawText*(rt: ptr ID2D1HwndRenderTarget, text: string, fmt: ptr IDWriteTextFormat, r: D2D1_RECT_F, b: ptr ID2D1SolidColorBrush,
               clip = false) =
  ## `clip`: cut the text off at the rectangle instead of letting it run over.
  var r = r
  let w = +$text
  vt(rt, 27, proc(this: pointer, s: ptr WCHAR, n: uint32, f: pointer, r: ptr D2D1_RECT_F, b: pointer, opt, mm: uint32) {.stdcall.})(
    rt, &w, w.len.uint32, fmt, r.addr, b, if clip: 2'u32 else: 0'u32, 0)   # UTF-16-Einheiten, nicht Bytes

proc setColor*(b: ptr ID2D1SolidColorBrush, c: D2D1_COLOR_F) =
  var c = c
  vt(b, 8, proc(this: pointer, c: ptr D2D1_COLOR_F) {.stdcall.})(b, c.addr)

proc createBitmap*(rt: ptr ID2D1HwndRenderTarget, w, h: int, bgraPremul: pointer): ptr ID2D1Bitmap =
  ## Bitmap aus 32-bit-BGRA-Pixeln (vormultipliziertes Alpha), 96 dpi → 1 px = 1 DIP.
  var props = D2D1_BITMAP_PROPERTIES(format: 87, alphaMode: 1, dpiX: 96, dpiY: 96)   # B8G8R8A8_UNORM, premultiplied
  check vt(rt, 4, proc(this: pointer, sz: D2D1_SIZE_U, src: pointer, pitch: uint32, p: ptr D2D1_BITMAP_PROPERTIES,
      o: ptr ptr ID2D1Bitmap): HRESULT {.stdcall.})(
    rt, D2D1_SIZE_U(width: w.uint32, height: h.uint32), bgraPremul, uint32(w * 4), props.addr, result.addr), "CreateBitmap"

proc drawBitmap*(rt: ptr ID2D1HwndRenderTarget, b: ptr ID2D1Bitmap, dst: D2D1_RECT_F, opacity: float32) =
  var dst = dst
  vt(rt, 26, proc(this: pointer, b: pointer, dst: ptr D2D1_RECT_F, op: float32, interp: uint32, src: pointer) {.stdcall.})(
    rt, b, dst.addr, opacity, 1, nil)   # 1 = linear

# --- COM / WIC ----------------------------------------------------------------

proc CoInitializeEx(r: pointer, flags: DWORD): HRESULT {.stdcall, dynlib: "ole32", importc.}
proc CoCreateInstance(clsid: ptr GUID, outer: pointer, ctx: DWORD, iid: ptr GUID, o: ptr pointer): HRESULT
  {.stdcall, dynlib: "ole32", importc.}

proc initCom*() = discard CoInitializeEx(nil, 2)   # apartment-threaded; wiederholter Aufruf ist harmlos

proc createWicFactory*(): ptr IWICImagingFactory =
  var clsid = DEFINE_GUID("317d06e8-5f24-433d-bdf7-79ce68d8abc2")
  var iid = DEFINE_GUID("ec5ec8a9-c395-4314-9c77-54d7a935ff70")
  check CoCreateInstance(clsid.addr, nil, 1, iid.addr, cast[ptr pointer](result.addr)), "WICImagingFactory"

proc wicToBgra(wic: ptr IWICImagingFactory, src: pointer): tuple[w, h: int, px: seq[byte]] =
  ## IWICBitmapSource -> 96x96 (Fant) -> 32bpp PBGRA -> Pixel. w = 0 bei Fehler.
  # Auf 96x96 verkleinern: Jumbo-Icons (256 px) flimmern sonst beim linearen D2D-Downscale.
  var scaler: ptr IWICBitmap
  if FAILED(vt(wic, 11, proc(this: pointer, o: ptr ptr IWICBitmap): HRESULT {.stdcall.})(wic, scaler.addr)): return
  defer: release(scaler)
  if FAILED(vt(scaler, 8, proc(this: pointer, src: pointer, w, h, mode: uint32): HRESULT {.stdcall.})(scaler, src, 96, 96, 3)): return
  var conv: ptr IWICFormatConverter
  if FAILED(vt(wic, 10, proc(this: pointer, o: ptr ptr IWICFormatConverter): HRESULT {.stdcall.})(wic, conv.addr)): return
  defer: release(conv)
  var pbgra = DEFINE_GUID("6fddc324-4e03-4bfe-b185-3d77768dc910")   # GUID_WICPixelFormat32bppPBGRA
  if FAILED(vt(conv, 8, proc(this: pointer, src: pointer, fmt: ptr GUID, dither: uint32, pal: pointer,
      alpha: float64, ptype: uint32): HRESULT {.stdcall.})(conv, scaler, pbgra.addr, 0, nil, 0.0, 0)): return
  var w, h: uint32
  if FAILED(vt(conv, 3, proc(this: pointer, w, h: ptr uint32): HRESULT {.stdcall.})(conv, w.addr, h.addr)) or w == 0 or h == 0: return
  var buf = newSeq[byte](int(w) * int(h) * 4)
  if FAILED(vt(conv, 7, proc(this: pointer, rc: pointer, stride, size: uint32, p: pointer): HRESULT {.stdcall.})(
      conv, nil, w * 4, uint32(buf.len), buf[0].addr)): return
  (int(w), int(h), buf)

proc hiconToBgra*(wic: ptr IWICImagingFactory, ic: HICON): tuple[w, h: int, px: seq[byte]] =
  var bmp: ptr IWICBitmap
  if FAILED(vt(wic, 22, proc(this: pointer, i: HICON, o: ptr ptr IWICBitmap): HRESULT {.stdcall.})(wic, ic, bmp.addr)): return
  defer: release(bmp)
  wicToBgra(wic, bmp)

proc hbitmapToBgra*(wic: ptr IWICImagingFactory, hb: HBITMAP): tuple[w, h: int, px: seq[byte]] =
  ## HBITMAP mit vormultipliziertem Alpha (z. B. von IShellItemImageFactory) -> Pixel.
  var bmp: ptr IWICBitmap
  if FAILED(vt(wic, 21, proc(this: pointer, h: HBITMAP, pal: pointer, opt: uint32, o: ptr ptr IWICBitmap): HRESULT {.stdcall.})(
      wic, hb, nil, 2, bmp.addr)): return   # 2 = WICBitmapUsePremultipliedAlpha
  defer: release(bmp)
  wicToBgra(wic, bmp)
