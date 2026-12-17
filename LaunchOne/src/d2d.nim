## Minimale Direct2D-/DirectWrite-Bindings (winim liefert keine).
## Aufruf über vtable-Index aus d2d1.h / dwrite.h; nur die genutzten Methoden.
## Keine Methoden mit Struct-Rückgabe (GetSize o. ä.): deren ABI unterscheidet sich bei MinGW.
import std/strutils, winim/lean
import i18n

type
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
  D2D1_MATRIX_3X2_F* = object
    m11*, m12*, m21*, m22*, dx*, dy*: float32
  D2D1_PIXEL_FORMAT = object
    format, alphaMode: uint32
  D2D1_RENDER_TARGET_PROPERTIES = object
    typ: uint32
    pixelFormat: D2D1_PIXEL_FORMAT
    dpiX, dpiY: float32
    usage, minLevel: uint32
  D2D1_BITMAP_PROPERTIES = object
    pixelFormat: D2D1_PIXEL_FORMAT
    dpiX, dpiY: float32
  DWRITE_TRIMMING = object
    granularity, delimiter, delimiterCount: uint32

  Vtbl = ptr UncheckedArray[pointer]
  ID2D1Factory* = object
    vtbl: Vtbl
  ID2D1DCRenderTarget* = object
    vtbl: Vtbl
  ID2D1SolidColorBrush* = object
    vtbl: Vtbl
  ID2D1GradientBrush* = object
    vtbl: Vtbl
  ID2D1PathGeometry* = object
    vtbl: Vtbl
  ID2D1Unknown = object      # Hilfsobjekte, die nur beim Anlegen gebraucht werden (Sink, Farbstopps)
    vtbl: Vtbl
  GradientStop* = object
    pos*: float32
    color*: D2D1_COLOR_F
  ID2D1Bitmap* = object
    vtbl: Vtbl
  IDWriteTextLayout* = object
    vtbl: Vtbl
  DWRITE_HIT_TEST_METRICS* = object
    textPosition*, length*: uint32
    left*, top*, width*, height*: float32
    bidiLevel*: uint32
    isText*, isTrimmed*: int32
  IDWriteFactory* = object
    vtbl: Vtbl
  IDWriteTextFormat* = object
    vtbl: Vtbl

const
  IID_ID2D1Factory = DEFINE_GUID("06152247-6f50-465a-9245-118bfd3b6007")
  IID_IDWriteFactory = DEFINE_GUID("b859ee5a-d838-4b5b-a2e8-1adc7d93db48")
  DXGI_FORMAT_B8G8R8A8_UNORM = 87'u32
  D2D1_ALPHA_MODE_PREMULTIPLIED = 1'u32
  D2D1_RENDER_TARGET_TYPE_SOFTWARE = 2'u32
  D2D1_TEXT_ANTIALIAS_MODE_GRAYSCALE = 2'u32
  DWRITE_TEXT_ALIGNMENT_LEADING = 0'u32
  DWRITE_TEXT_ALIGNMENT_CENTER* = 2'u32
  DWRITE_WORD_WRAPPING_NO_WRAP = 1'u32
  DWRITE_TRIMMING_GRANULARITY_CHARACTER = 1'u32
  DWRITE_PARAGRAPH_ALIGNMENT_CENTER* = 2'u32

proc D2D1CreateFactory(typ: uint32, riid: ptr GUID, opts: pointer, f: ptr pointer): HRESULT
  {.stdcall, dynlib: "d2d1", importc.}
proc DWriteCreateFactory(typ: uint32, riid: ptr GUID, f: ptr pointer): HRESULT
  {.stdcall, dynlib: "dwrite", importc.}

template vt(o: typed, i: int, T: typedesc): untyped = cast[T](o.vtbl[i])

proc check(hr: HRESULT, what: string) =
  if FAILED(hr): raise newException(OSError, tr(mFailed, what) & " (HRESULT 0x" & toHex(hr.int32) & ")")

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

proc createDCRenderTarget*(f: ptr ID2D1Factory): ptr ID2D1DCRenderTarget =
  # Software-Rasterizer: bei 240 px schneller als GPU-Readback und lädt keine D3D-/Treiber-DLLs (RAM).
  var p = D2D1_RENDER_TARGET_PROPERTIES(typ: D2D1_RENDER_TARGET_TYPE_SOFTWARE,
    pixelFormat: D2D1_PIXEL_FORMAT(format: DXGI_FORMAT_B8G8R8A8_UNORM, alphaMode: D2D1_ALPHA_MODE_PREMULTIPLIED))
  check vt(f, 16, proc(this: pointer, p: ptr D2D1_RENDER_TARGET_PROPERTIES, o: ptr ptr ID2D1DCRenderTarget): HRESULT {.stdcall.})(
    f, p.addr, result.addr), "CreateDCRenderTarget"
  # ClearType auf transparentem Grund ergibt falsche Alphawerte.
  vt(result, 34, proc(this: pointer, m: uint32) {.stdcall.})(result, D2D1_TEXT_ANTIALIAS_MODE_GRAYSCALE)

proc createTextFormat*(f: ptr IDWriteFactory, family: string, sizeDip: float32, weight = 400'u32,
                       leading = false): ptr IDWriteTextFormat =
  ## `leading`: linksbündig, einzeilig und am Rand abgeschnitten (für Listen).
  let fam = +$family
  let loc = +$"de-de"
  check vt(f, 15, proc(this: pointer, fam: ptr WCHAR, coll: pointer, weight, style, stretch: uint32,
      size: float32, locale: ptr WCHAR, o: ptr ptr IDWriteTextFormat): HRESULT {.stdcall.})(
    f, &fam, nil, weight, 0, 5, sizeDip, &loc, result.addr), "CreateTextFormat"
  discard vt(result, 3, proc(this: pointer, a: uint32): HRESULT {.stdcall.})(
    result, if leading: DWRITE_TEXT_ALIGNMENT_LEADING else: DWRITE_TEXT_ALIGNMENT_CENTER)
  discard vt(result, 4, proc(this: pointer, a: uint32): HRESULT {.stdcall.})(result, DWRITE_PARAGRAPH_ALIGNMENT_CENTER)
  if leading:
    discard vt(result, 5, proc(this: pointer, w: uint32): HRESULT {.stdcall.})(result, DWRITE_WORD_WRAPPING_NO_WRAP)
    var trim = DWRITE_TRIMMING(granularity: DWRITE_TRIMMING_GRANULARITY_CHARACTER)
    discard vt(result, 9, proc(this: pointer, t: ptr DWRITE_TRIMMING, sign: pointer): HRESULT {.stdcall.})(result, trim.addr, nil)

proc alignRight*(fmt: ptr IDWriteTextFormat) =
  discard vt(fmt, 3, proc(this: pointer, a: uint32): HRESULT {.stdcall.})(fmt, 1)   # DWRITE_TEXT_ALIGNMENT_TRAILING

proc createPolygon*(f: ptr ID2D1Factory, pts: openArray[D2D1_POINT_2F]): ptr ID2D1PathGeometry =
  ## Geschlossener, gefüllter Linienzug.
  check vt(f, 10, proc(this: pointer, o: ptr ptr ID2D1PathGeometry): HRESULT {.stdcall.})(f, result.addr), "CreatePathGeometry"
  var sink: ptr ID2D1Unknown
  check vt(result, 17, proc(this: pointer, o: ptr ptr ID2D1Unknown): HRESULT {.stdcall.})(result, sink.addr), "PathGeometry.Open"
  defer: release(sink)
  vt(sink, 5, proc(this: pointer, p: D2D1_POINT_2F, begin: uint32) {.stdcall.})(sink, pts[0], 0)
  vt(sink, 6, proc(this: pointer, p: ptr D2D1_POINT_2F, n: uint32) {.stdcall.})(sink, pts[1].unsafeAddr, uint32(pts.len - 1))
  vt(sink, 8, proc(this: pointer, how: uint32) {.stdcall.})(sink, 1)   # geschlossen
  check vt(sink, 9, proc(this: pointer): HRESULT {.stdcall.})(sink), "GeometrySink.Close"

# --- Render Target ------------------------------------------------------------

proc createSolidBrush*(rt: ptr ID2D1DCRenderTarget): ptr ID2D1SolidColorBrush =
  var c = D2D1_COLOR_F(a: 1)
  check vt(rt, 8, proc(this: pointer, c: ptr D2D1_COLOR_F, props: pointer, o: ptr ptr ID2D1SolidColorBrush): HRESULT {.stdcall.})(
    rt, c.addr, nil, result.addr), "CreateSolidColorBrush"

proc createStops(rt: ptr ID2D1DCRenderTarget, stops: openArray[GradientStop]): ptr ID2D1Unknown =
  check vt(rt, 9, proc(this: pointer, s: ptr GradientStop, n, gamma, extend: uint32, o: ptr ptr ID2D1Unknown): HRESULT {.stdcall.})(
    rt, stops[0].unsafeAddr, stops.len.uint32, 0, 0, result.addr), "CreateGradientStopCollection"

proc createLinearGradient*(rt: ptr ID2D1DCRenderTarget, a, b: D2D1_POINT_2F, stops: openArray[GradientStop]): ptr ID2D1GradientBrush =
  var sc = createStops(rt, stops)
  defer: release(sc)
  var props = [a, b]
  check vt(rt, 10, proc(this, props, bp, stops: pointer, o: ptr ptr ID2D1GradientBrush): HRESULT {.stdcall.})(
    rt, props.addr, nil, sc, result.addr), "CreateLinearGradientBrush"

proc createRadialGradient*(rt: ptr ID2D1DCRenderTarget, center: D2D1_POINT_2F, r: float32, stops: openArray[GradientStop]): ptr ID2D1GradientBrush =
  var sc = createStops(rt, stops)
  defer: release(sc)
  var props = [center.x, center.y, 0'f32, 0'f32, r, r]   # Mitte, Versatz, Radien
  check vt(rt, 11, proc(this, props, bp, stops: pointer, o: ptr ptr ID2D1GradientBrush): HRESULT {.stdcall.})(
    rt, props.addr, nil, sc, result.addr), "CreateRadialGradientBrush"

proc setOpacity*(b: ptr ID2D1GradientBrush, o: float32) =
  vt(b, 4, proc(this: pointer, o: float32) {.stdcall.})(b, o)

proc drawGeometry*(rt: ptr ID2D1DCRenderTarget, g: ptr ID2D1PathGeometry, b: pointer, w: float32) =
  vt(rt, 22, proc(this, g, b: pointer, w: float32, s: pointer) {.stdcall.})(rt, g, b, w, nil)

proc fillGeometry*(rt: ptr ID2D1DCRenderTarget, g: ptr ID2D1PathGeometry, b: pointer) =
  vt(rt, 23, proc(this, g, b, o: pointer) {.stdcall.})(rt, g, b, nil)

proc bindDC*(rt: ptr ID2D1DCRenderTarget, dc: HDC, w, h: int32) =
  var r = RECT(left: 0, top: 0, right: w, bottom: h)
  check vt(rt, 57, proc(this: pointer, dc: HDC, r: ptr RECT): HRESULT {.stdcall.})(rt, dc, r.addr), "BindDC"

proc setDpi*(rt: ptr ID2D1DCRenderTarget, dpi: float32) =
  vt(rt, 51, proc(this: pointer, x, y: float32) {.stdcall.})(rt, dpi, dpi)

proc beginDraw*(rt: ptr ID2D1DCRenderTarget) =
  vt(rt, 48, proc(this: pointer) {.stdcall.})(rt)

proc endDraw*(rt: ptr ID2D1DCRenderTarget): HRESULT =
  vt(rt, 49, proc(this: pointer, t1, t2: pointer): HRESULT {.stdcall.})(rt, nil, nil)

proc clear*(rt: ptr ID2D1DCRenderTarget, c: D2D1_COLOR_F) =
  var c = c
  vt(rt, 47, proc(this: pointer, c: ptr D2D1_COLOR_F) {.stdcall.})(rt, c.addr)

proc setTransform*(rt: ptr ID2D1DCRenderTarget, m: D2D1_MATRIX_3X2_F) =
  var m = m
  vt(rt, 30, proc(this: pointer, m: ptr D2D1_MATRIX_3X2_F) {.stdcall.})(rt, m.addr)

proc fillRoundedRect*(rt: ptr ID2D1DCRenderTarget, r: D2D1_ROUNDED_RECT, b: ptr ID2D1SolidColorBrush) =
  var r = r
  vt(rt, 19, proc(this: pointer, r: ptr D2D1_ROUNDED_RECT, b: pointer) {.stdcall.})(rt, r.addr, b)

proc drawRoundedRect*(rt: ptr ID2D1DCRenderTarget, r: D2D1_ROUNDED_RECT, b: ptr ID2D1SolidColorBrush, w: float32) =
  var r = r
  vt(rt, 18, proc(this: pointer, r: ptr D2D1_ROUNDED_RECT, b: pointer, w: float32, s: pointer) {.stdcall.})(rt, r.addr, b, w, nil)

proc fillEllipse*(rt: ptr ID2D1DCRenderTarget, e: D2D1_ELLIPSE, b: pointer) =
  var e = e
  vt(rt, 21, proc(this: pointer, e: ptr D2D1_ELLIPSE, b: pointer) {.stdcall.})(rt, e.addr, b)

proc drawEllipse*(rt: ptr ID2D1DCRenderTarget, e: D2D1_ELLIPSE, b: ptr ID2D1SolidColorBrush, w: float32) =
  var e = e
  vt(rt, 20, proc(this: pointer, e: ptr D2D1_ELLIPSE, b: pointer, w: float32, s: pointer) {.stdcall.})(rt, e.addr, b, w, nil)

proc drawText*(rt: ptr ID2D1DCRenderTarget, text: wstring, fmt: ptr IDWriteTextFormat, r: D2D1_RECT_F, b: ptr ID2D1SolidColorBrush) =
  var r = r
  vt(rt, 27, proc(this: pointer, s: ptr WCHAR, n: uint32, f: pointer, r: ptr D2D1_RECT_F, b: pointer, opt, mm: uint32) {.stdcall.})(
    rt, &text, text.len.uint32, fmt, r.addr, b, 0, 0)

proc setColor*(b: ptr ID2D1SolidColorBrush, c: D2D1_COLOR_F) =
  var c = c
  vt(b, 8, proc(this: pointer, c: ptr D2D1_COLOR_F) {.stdcall.})(b, c.addr)

proc createBitmap*(rt: ptr ID2D1DCRenderTarget, w, h: int, bgraPremul: pointer): ptr ID2D1Bitmap =
  ## Bitmap aus 32-bit-BGRA-Pixeln (vormultipliziertes Alpha), 96 dpi → 1 px = 1 DIP.
  var props = D2D1_BITMAP_PROPERTIES(dpiX: 96, dpiY: 96,
    pixelFormat: D2D1_PIXEL_FORMAT(format: DXGI_FORMAT_B8G8R8A8_UNORM, alphaMode: D2D1_ALPHA_MODE_PREMULTIPLIED))
  check vt(rt, 4, proc(this: pointer, sz: D2D1_SIZE_U, src: pointer, pitch: uint32, p: ptr D2D1_BITMAP_PROPERTIES,
      o: ptr ptr ID2D1Bitmap): HRESULT {.stdcall.})(
    rt, D2D1_SIZE_U(width: w.uint32, height: h.uint32), bgraPremul, uint32(w * 4), props.addr, result.addr), "CreateBitmap"

proc drawBitmap*(rt: ptr ID2D1DCRenderTarget, b: ptr ID2D1Bitmap, dst: D2D1_RECT_F, opacity: float32) =
  var dst = dst
  vt(rt, 26, proc(this: pointer, b: pointer, dst: ptr D2D1_RECT_F, op: float32, interp: uint32, src: pointer) {.stdcall.})(
    rt, b, dst.addr, opacity, 1, nil)   # 1 = linear

proc drawLine*(rt: ptr ID2D1DCRenderTarget, a, b: D2D1_POINT_2F, br: ptr ID2D1SolidColorBrush, w: float32) =
  vt(rt, 15, proc(this: pointer, a, b: D2D1_POINT_2F, br: pointer, w: float32, s: pointer) {.stdcall.})(rt, a, b, br, w, nil)

# --- Text-Layouts (Textfelder: Cursor, Markierung, Klickposition) ------------------

proc createTextLayout*(f: ptr IDWriteFactory, text: wstring, fmt: ptr IDWriteTextFormat, w, h: float32): ptr IDWriteTextLayout =
  check vt(f, 18, proc(this: pointer, s: ptr WCHAR, n: uint32, fmt: pointer, w, h: float32,
      o: ptr ptr IDWriteTextLayout): HRESULT {.stdcall.})(f, &text, text.len.uint32, fmt, w, h, result.addr), "CreateTextLayout"

proc caretX*(l: ptr IDWriteTextLayout, pos: int): float32 =
  ## x-Position vor dem Zeichen `pos`.
  var x, y: float32
  var m: DWRITE_HIT_TEST_METRICS
  discard vt(l, 65, proc(this: pointer, pos: uint32, trailing: int32, x, y: ptr float32,
      m: ptr DWRITE_HIT_TEST_METRICS): HRESULT {.stdcall.})(l, pos.uint32, 0, x.addr, y.addr, m.addr)
  x

proc hitTest*(l: ptr IDWriteTextLayout, x, y: float32): int =
  ## Zeichenposition für einen Klick (relativ zum Layout-Ursprung).
  var trailing, inside: int32
  var m: DWRITE_HIT_TEST_METRICS
  discard vt(l, 64, proc(this: pointer, x, y: float32, trailing, inside: ptr int32,
      m: ptr DWRITE_HIT_TEST_METRICS): HRESULT {.stdcall.})(l, x, y, trailing.addr, inside.addr, m.addr)
  m.textPosition.int + (if trailing != 0: m.length.int else: 0)

proc drawTextLayout*(rt: ptr ID2D1DCRenderTarget, origin: D2D1_POINT_2F, l: ptr IDWriteTextLayout, b: ptr ID2D1SolidColorBrush) =
  vt(rt, 28, proc(this: pointer, o: D2D1_POINT_2F, l, b: pointer, opt: uint32) {.stdcall.})(rt, origin, l, b, 0)

proc pushClip*(rt: ptr ID2D1DCRenderTarget, r: D2D1_RECT_F) =
  var r = r
  vt(rt, 45, proc(this: pointer, r: ptr D2D1_RECT_F, aa: uint32) {.stdcall.})(rt, r.addr, 0)

proc popClip*(rt: ptr ID2D1DCRenderTarget) =
  vt(rt, 46, proc(this: pointer) {.stdcall.})(rt)
