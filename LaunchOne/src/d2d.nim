## Minimal Direct2D/DirectWrite bindings (winim provides none).
## Called via vtable index from d2d1.h / dwrite.h; only the methods in use.
## No methods that return a struct (GetSize etc.): their ABI differs on MinGW.
import std/strutils, winim/lean
import i18n

type
  D2D1_COLOR_F* = object
    r*, g*, b*, a*: float32
  D2D1_POINT_2F* {.bycopy.} = object   # passed by value (DrawLine)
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
  ID2D1Unknown = object      # helper objects that are only needed during creation (sink, gradient stops)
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

proc D2D1CreateFactory(factoryType: uint32, riid: ptr GUID, options: pointer, output: ptr pointer): HRESULT
  {.stdcall, dynlib: "d2d1", importc.}
proc DWriteCreateFactory(factoryType: uint32, riid: ptr GUID, output: ptr pointer): HRESULT
  {.stdcall, dynlib: "dwrite", importc.}

template vt(comObject: typed, methodIndex: int, T: typedesc): untyped = cast[T](comObject.vtbl[methodIndex])

proc check(hr: HRESULT, what: string) =
  if FAILED(hr): raise newException(OSError, tr(mFailed, what) & " (HRESULT 0x" & toHex(hr.int32) & ")")

proc release*[T](comObject: var ptr T) =
  if comObject != nil:
    discard vt(comObject, 2, proc(this: pointer): ULONG {.stdcall.})(comObject)
    comObject = nil

# --- Fabriken -----------------------------------------------------------------

proc createD2DFactory*(): ptr ID2D1Factory =
  var interfaceId = IID_ID2D1Factory
  check D2D1CreateFactory(0, interfaceId.addr, nil, cast[ptr pointer](result.addr)), "D2D1CreateFactory"

proc createDWriteFactory*(): ptr IDWriteFactory =
  var interfaceId = IID_IDWriteFactory
  check DWriteCreateFactory(0, interfaceId.addr, cast[ptr pointer](result.addr)), "DWriteCreateFactory"

proc createDCRenderTarget*(factory: ptr ID2D1Factory): ptr ID2D1DCRenderTarget =
  # Software rasteriser: faster than a GPU readback at 240 px and loads no D3D/driver DLLs (RAM).
  var properties = D2D1_RENDER_TARGET_PROPERTIES(typ: D2D1_RENDER_TARGET_TYPE_SOFTWARE,
    pixelFormat: D2D1_PIXEL_FORMAT(format: DXGI_FORMAT_B8G8R8A8_UNORM, alphaMode: D2D1_ALPHA_MODE_PREMULTIPLIED))
  check vt(factory, 16, proc(this: pointer, properties: ptr D2D1_RENDER_TARGET_PROPERTIES, output: ptr ptr ID2D1DCRenderTarget): HRESULT {.stdcall.})(
    factory, properties.addr, result.addr), "CreateDCRenderTarget"
  # ClearType on a transparent background produces wrong alpha values.
  vt(result, 34, proc(this: pointer, mode: uint32) {.stdcall.})(result, D2D1_TEXT_ANTIALIAS_MODE_GRAYSCALE)

proc createTextFormat*(factory: ptr IDWriteFactory, family: string, sizeDip: float32, weight = 400'u32,
                       leading = false, condensed = false): ptr IDWriteTextFormat =
  ## `leading`: left-aligned, single line and clipped at the edge (for lists).
  let familyWide = +$family
  let localeWide = +$"de-de"
  check vt(factory, 15, proc(this: pointer, familyWide: ptr WCHAR, fontCollection: pointer, weight, style, stretch: uint32,
      size: float32, locale: ptr WCHAR, output: ptr ptr IDWriteTextFormat): HRESULT {.stdcall.})(
    factory, &familyWide, nil, weight, 0, (if condensed: 3 else: 5), sizeDip, &localeWide, result.addr), "CreateTextFormat"
  discard vt(result, 3, proc(this: pointer, alignment: uint32): HRESULT {.stdcall.})(
    result, if leading: DWRITE_TEXT_ALIGNMENT_LEADING else: DWRITE_TEXT_ALIGNMENT_CENTER)
  discard vt(result, 4, proc(this: pointer, alignment: uint32): HRESULT {.stdcall.})(result, DWRITE_PARAGRAPH_ALIGNMENT_CENTER)
  if leading:
    discard vt(result, 5, proc(this: pointer, wrapping: uint32): HRESULT {.stdcall.})(result, DWRITE_WORD_WRAPPING_NO_WRAP)
    var trim = DWRITE_TRIMMING(granularity: DWRITE_TRIMMING_GRANULARITY_CHARACTER)
    discard vt(result, 9, proc(this: pointer, trimming: ptr DWRITE_TRIMMING, sign: pointer): HRESULT {.stdcall.})(result, trim.addr, nil)

proc alignRight*(textFormat: ptr IDWriteTextFormat) =
  discard vt(textFormat, 3, proc(this: pointer, alignment: uint32): HRESULT {.stdcall.})(textFormat, 1)   # DWRITE_TEXT_ALIGNMENT_TRAILING

proc createPolygon*(factory: ptr ID2D1Factory, points: openArray[D2D1_POINT_2F]): ptr ID2D1PathGeometry =
  ## Closed, filled polyline.
  check vt(factory, 10, proc(this: pointer, output: ptr ptr ID2D1PathGeometry): HRESULT {.stdcall.})(factory, result.addr), "CreatePathGeometry"
  var sink: ptr ID2D1Unknown
  check vt(result, 17, proc(this: pointer, output: ptr ptr ID2D1Unknown): HRESULT {.stdcall.})(result, sink.addr), "PathGeometry.Open"
  defer: release(sink)
  vt(sink, 5, proc(this: pointer, point: D2D1_POINT_2F, begin: uint32) {.stdcall.})(sink, points[0], 0)
  vt(sink, 6, proc(this: pointer, point: ptr D2D1_POINT_2F, count: uint32) {.stdcall.})(sink, points[1].unsafeAddr, uint32(points.len - 1))
  vt(sink, 8, proc(this: pointer, closeMode: uint32) {.stdcall.})(sink, 1)   # geschlossen
  check vt(sink, 9, proc(this: pointer): HRESULT {.stdcall.})(sink), "GeometrySink.Close"

# --- Render Target ------------------------------------------------------------

proc createSolidBrush*(renderTarget: ptr ID2D1DCRenderTarget): ptr ID2D1SolidColorBrush =
  var color = D2D1_COLOR_F(a: 1)
  check vt(renderTarget, 8, proc(this: pointer, color: ptr D2D1_COLOR_F, props: pointer, output: ptr ptr ID2D1SolidColorBrush): HRESULT {.stdcall.})(
    renderTarget, color.addr, nil, result.addr), "CreateSolidColorBrush"

proc createStops(renderTarget: ptr ID2D1DCRenderTarget, stops: openArray[GradientStop]): ptr ID2D1Unknown =
  check vt(renderTarget, 9, proc(this: pointer, stopsPointer: ptr GradientStop, count, gamma, extendMode: uint32, output: ptr ptr ID2D1Unknown): HRESULT {.stdcall.})(
    renderTarget, stops[0].unsafeAddr, stops.len.uint32, 0, 0, result.addr), "CreateGradientStopCollection"

proc createLinearGradient*(renderTarget: ptr ID2D1DCRenderTarget, startPoint, endPoint: D2D1_POINT_2F, stops: openArray[GradientStop]): ptr ID2D1GradientBrush =
  var stopCollection = createStops(renderTarget, stops)
  defer: release(stopCollection)
  var props = [startPoint, endPoint]
  check vt(renderTarget, 10, proc(this, props, brushProperties, stops: pointer, output: ptr ptr ID2D1GradientBrush): HRESULT {.stdcall.})(
    renderTarget, props.addr, nil, stopCollection, result.addr), "CreateLinearGradientBrush"

proc createRadialGradient*(renderTarget: ptr ID2D1DCRenderTarget, center: D2D1_POINT_2F, radius: float32, stops: openArray[GradientStop]): ptr ID2D1GradientBrush =
  var stopCollection = createStops(renderTarget, stops)
  defer: release(stopCollection)
  var props = [center.x, center.y, 0'f32, 0'f32, radius, radius]   # Mitte, Versatz, Radien
  check vt(renderTarget, 11, proc(this, props, brushProperties, stops: pointer, output: ptr ptr ID2D1GradientBrush): HRESULT {.stdcall.})(
    renderTarget, props.addr, nil, stopCollection, result.addr), "CreateRadialGradientBrush"

proc setOpacity*(brush: ptr ID2D1GradientBrush, opacity: float32) =
  vt(brush, 4, proc(this: pointer, opacity: float32) {.stdcall.})(brush, opacity)

proc place*(brush: ptr ID2D1GradientBrush, rectangle: D2D1_RECT_F) =
  ## Map a gradient from the unit square onto a rectangle (ID2D1Brush::SetTransform).
  var matrix = D2D1_MATRIX_3X2_F(m11: rectangle.right - rectangle.left, m22: rectangle.bottom - rectangle.top, dx: rectangle.left, dy: rectangle.top)
  vt(brush, 5, proc(this: pointer, matrix: ptr D2D1_MATRIX_3X2_F) {.stdcall.})(brush, matrix.addr)

proc drawGeometry*(renderTarget: ptr ID2D1DCRenderTarget, geometry: ptr ID2D1PathGeometry, brush: pointer, strokeWidth: float32) =
  vt(renderTarget, 22, proc(this, geometry, brush: pointer, strokeWidth: float32, strokeStyle: pointer) {.stdcall.})(renderTarget, geometry, brush, strokeWidth, nil)

proc fillGeometry*(renderTarget: ptr ID2D1DCRenderTarget, geometry: ptr ID2D1PathGeometry, brush: pointer) =
  vt(renderTarget, 23, proc(this, geometry, brush, opacityBrush: pointer) {.stdcall.})(renderTarget, geometry, brush, nil)

proc bindDC*(renderTarget: ptr ID2D1DCRenderTarget, deviceContext: HDC, width, height: int32) =
  var bounds = RECT(left: 0, top: 0, right: width, bottom: height)
  check vt(renderTarget, 57, proc(this: pointer, deviceContext: HDC, bounds: ptr RECT): HRESULT {.stdcall.})(renderTarget, deviceContext, bounds.addr), "BindDC"

proc setDpi*(renderTarget: ptr ID2D1DCRenderTarget, dpi: float32) =
  vt(renderTarget, 51, proc(this: pointer, dpiX, dpiY: float32) {.stdcall.})(renderTarget, dpi, dpi)

proc beginDraw*(renderTarget: ptr ID2D1DCRenderTarget) =
  vt(renderTarget, 48, proc(this: pointer) {.stdcall.})(renderTarget)

proc endDraw*(renderTarget: ptr ID2D1DCRenderTarget): HRESULT =
  vt(renderTarget, 49, proc(this: pointer, t1, t2: pointer): HRESULT {.stdcall.})(renderTarget, nil, nil)

proc clear*(renderTarget: ptr ID2D1DCRenderTarget, color: D2D1_COLOR_F) =
  var color = color
  vt(renderTarget, 47, proc(this: pointer, color: ptr D2D1_COLOR_F) {.stdcall.})(renderTarget, color.addr)

proc setTransform*(renderTarget: ptr ID2D1DCRenderTarget, matrix: D2D1_MATRIX_3X2_F) =
  var matrix = matrix
  vt(renderTarget, 30, proc(this: pointer, matrix: ptr D2D1_MATRIX_3X2_F) {.stdcall.})(renderTarget, matrix.addr)

proc fillRoundedRect*(renderTarget: ptr ID2D1DCRenderTarget, roundedRect: D2D1_ROUNDED_RECT, brush: pointer) =
  var roundedRect = roundedRect
  vt(renderTarget, 19, proc(this: pointer, roundedRect: ptr D2D1_ROUNDED_RECT, brush: pointer) {.stdcall.})(renderTarget, roundedRect.addr, brush)

proc drawRoundedRect*(renderTarget: ptr ID2D1DCRenderTarget, roundedRect: D2D1_ROUNDED_RECT, brush: ptr ID2D1SolidColorBrush, strokeWidth: float32) =
  var roundedRect = roundedRect
  vt(renderTarget, 18, proc(this: pointer, roundedRect: ptr D2D1_ROUNDED_RECT, brush: pointer, strokeWidth: float32, strokeStyle: pointer) {.stdcall.})(renderTarget, roundedRect.addr, brush, strokeWidth, nil)

proc fillEllipse*(renderTarget: ptr ID2D1DCRenderTarget, ellipse: D2D1_ELLIPSE, brush: pointer) =
  var ellipse = ellipse
  vt(renderTarget, 21, proc(this: pointer, ellipse: ptr D2D1_ELLIPSE, brush: pointer) {.stdcall.})(renderTarget, ellipse.addr, brush)

proc drawEllipse*(renderTarget: ptr ID2D1DCRenderTarget, ellipse: D2D1_ELLIPSE, brush: ptr ID2D1SolidColorBrush, strokeWidth: float32) =
  var ellipse = ellipse
  vt(renderTarget, 20, proc(this: pointer, ellipse: ptr D2D1_ELLIPSE, brush: pointer, strokeWidth: float32, strokeStyle: pointer) {.stdcall.})(renderTarget, ellipse.addr, brush, strokeWidth, nil)

proc drawText*(renderTarget: ptr ID2D1DCRenderTarget, text: wstring, textFormat: ptr IDWriteTextFormat, rectangle: D2D1_RECT_F, brush: ptr ID2D1SolidColorBrush) =
  var rectangle = rectangle
  vt(renderTarget, 27, proc(this: pointer, textPointer: ptr WCHAR, length: uint32, formatPointer: pointer, rectangle: ptr D2D1_RECT_F, brush: pointer, options, measuringMode: uint32) {.stdcall.})(
    renderTarget, &text, text.len.uint32, textFormat, rectangle.addr, brush, 0, 0)

proc setColor*(brush: ptr ID2D1SolidColorBrush, color: D2D1_COLOR_F) =
  var color = color
  vt(brush, 8, proc(this: pointer, color: ptr D2D1_COLOR_F) {.stdcall.})(brush, color.addr)

proc createBitmap*(renderTarget: ptr ID2D1DCRenderTarget, width, height: int, bgraPremul: pointer): ptr ID2D1Bitmap =
  ## Bitmap from 32-bit BGRA pixels (premultiplied alpha), 96 dpi -> 1 px = 1 DIP.
  var props = D2D1_BITMAP_PROPERTIES(dpiX: 96, dpiY: 96,
    pixelFormat: D2D1_PIXEL_FORMAT(format: DXGI_FORMAT_B8G8R8A8_UNORM, alphaMode: D2D1_ALPHA_MODE_PREMULTIPLIED))
  check vt(renderTarget, 4, proc(this: pointer, pixelSize: D2D1_SIZE_U, sourceData: pointer, pitch: uint32, properties: ptr D2D1_BITMAP_PROPERTIES,
      o: ptr ptr ID2D1Bitmap): HRESULT {.stdcall.})(
    renderTarget, D2D1_SIZE_U(width: width.uint32, height: height.uint32), bgraPremul, uint32(width * 4), props.addr, result.addr), "CreateBitmap"

proc drawBitmap*(renderTarget: ptr ID2D1DCRenderTarget, bitmap: ptr ID2D1Bitmap, destination: D2D1_RECT_F, opacity: float32) =
  var destination = destination
  vt(renderTarget, 26, proc(this: pointer, bitmap: pointer, destination: ptr D2D1_RECT_F, opacityValue: float32, interpolation: uint32, sourceRect: pointer) {.stdcall.})(
    renderTarget, bitmap, destination.addr, opacity, 1, nil)   # 1 = linear

proc drawLine*(renderTarget: ptr ID2D1DCRenderTarget, startPoint, endPoint: D2D1_POINT_2F, brush: ptr ID2D1SolidColorBrush, strokeWidth: float32) =
  vt(renderTarget, 15, proc(this: pointer, startPoint, endPoint: D2D1_POINT_2F, brush: pointer, strokeWidth: float32, strokeStyle: pointer) {.stdcall.})(renderTarget, startPoint, endPoint, brush, strokeWidth, nil)

# --- Text-Layouts (Textfelder: Cursor, Markierung, Klickposition) ------------------

proc createTextLayout*(factory: ptr IDWriteFactory, text: wstring, textFormat: ptr IDWriteTextFormat, maxWidth, maxHeight: float32): ptr IDWriteTextLayout =
  check vt(factory, 18, proc(this: pointer, textPointer: ptr WCHAR, length: uint32, textFormat: pointer, maxWidth, maxHeight: float32,
      o: ptr ptr IDWriteTextLayout): HRESULT {.stdcall.})(factory, &text, text.len.uint32, textFormat, maxWidth, maxHeight, result.addr), "CreateTextLayout"

proc caretX*(layout: ptr IDWriteTextLayout, pos: int): float32 =
  ## x position before the character `pos`.
  var x, y: float32
  var metrics: DWRITE_HIT_TEST_METRICS
  discard vt(layout, 65, proc(this: pointer, pos: uint32, trailing: int32, x, y: ptr float32,
      m: ptr DWRITE_HIT_TEST_METRICS): HRESULT {.stdcall.})(layout, pos.uint32, 0, x.addr, y.addr, metrics.addr)
  x

proc hitTest*(layout: ptr IDWriteTextLayout, x, y: float32): int =
  ## Character position for a click (relative to the layout origin).
  var trailing, inside: int32
  var metrics: DWRITE_HIT_TEST_METRICS
  discard vt(layout, 64, proc(this: pointer, x, y: float32, trailing, inside: ptr int32,
      m: ptr DWRITE_HIT_TEST_METRICS): HRESULT {.stdcall.})(layout, x, y, trailing.addr, inside.addr, metrics.addr)
  metrics.textPosition.int + (if trailing != 0: metrics.length.int else: 0)

proc drawTextLayout*(renderTarget: ptr ID2D1DCRenderTarget, origin: D2D1_POINT_2F, layout: ptr IDWriteTextLayout, brush: ptr ID2D1SolidColorBrush) =
  vt(renderTarget, 28, proc(this: pointer, originPoint: D2D1_POINT_2F, layout, brush: pointer, options: uint32) {.stdcall.})(renderTarget, origin, layout, brush, 0)

proc pushClip*(renderTarget: ptr ID2D1DCRenderTarget, clipRect: D2D1_RECT_F) =
  var clipRect = clipRect
  vt(renderTarget, 45, proc(this: pointer, clipRect: ptr D2D1_RECT_F, antialias: uint32) {.stdcall.})(renderTarget, clipRect.addr, 0)

proc popClip*(renderTarget: ptr ID2D1DCRenderTarget) =
  vt(renderTarget, 46, proc(this: pointer) {.stdcall.})(renderTarget)
