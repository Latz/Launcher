## Minimal Direct2D/DirectWrite/WIC bindings for an ID2D1HwndRenderTarget (winim provides none).
## Called via vtable index from d2d1.h / dwrite.h / wincodec.h; only the methods in use.
## Taken over from LaunchWheel/src/d2d.nim, extended by COM init and WIC (HICON -> BGRA).
import std/strutils, winim/lean

type
  RenderTargetKind* = enum rkDefault = 0, rkSoftware = 1, rkHardware = 2   # D2D1_RENDER_TARGET_TYPE
  D2D1_COLOR_F* = object
    r*, g*, b*, a*: float32
  D2D1_POINT_2F* {.bycopy.} = object   # passed by value (DrawLine)
    x*, y*: float32
  D2D1_SIZE_U {.bycopy.} = object
    width, height: uint32
  D2D1_RECT_F* = object
    left*, top*, right*, bottom*: float32
  D2D1_ELLIPSE* = object
    point*: D2D1_POINT_2F
    radiusX*, radiusY*: float32
  D2D1_ROUNDED_RECT* = object
    rect*: D2D1_RECT_F
    radiusX*, radiusY*: float32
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

proc D2D1CreateFactory(factoryType: uint32, riid: ptr GUID, options: pointer, output: ptr pointer): HRESULT
  {.stdcall, dynlib: "d2d1", importc.}
proc DWriteCreateFactory(factoryType: uint32, riid: ptr GUID, output: ptr pointer): HRESULT
  {.stdcall, dynlib: "dwrite", importc.}

template vt(comObject: typed, methodIndex: int, T: typedesc): untyped = cast[T](comObject.vtbl[methodIndex])

proc check(hr: HRESULT, what: string) =
  if FAILED(hr): raise newException(OSError, what & " fehlgeschlagen (HRESULT 0x" & toHex(hr.int32) & ")")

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

proc createTextFormat*(factory: ptr IDWriteFactory, family: string, sizeDip: float32, weight: uint32,
                       align: uint32, condensed = false): ptr IDWriteTextFormat =
  ## Einzeilig, vertikal zentriert.
  let familyWide = +$family
  let localeWide = +$"de-de"
  check vt(factory, 15, proc(this: pointer, familyWide: ptr WCHAR, fontCollection: pointer, weight, style, stretch: uint32,
      size: float32, locale: ptr WCHAR, output: ptr ptr IDWriteTextFormat): HRESULT {.stdcall.})(
    factory, &familyWide, nil, weight, 0, (if condensed: 3 else: 5), sizeDip, &localeWide, result.addr), "CreateTextFormat"
  discard vt(result, 3, proc(this: pointer, alignment: uint32): HRESULT {.stdcall.})(result, align)
  discard vt(result, 4, proc(this: pointer, alignment: uint32): HRESULT {.stdcall.})(result, DWRITE_PARAGRAPH_ALIGNMENT_CENTER)
  discard vt(result, 5, proc(this: pointer, wrapping: uint32): HRESULT {.stdcall.})(result, DWRITE_WORD_WRAPPING_NO_WRAP)

# --- Render Target ------------------------------------------------------------

proc createHwndRenderTarget*(factory: ptr ID2D1Factory, hwnd: HWND, width, height: int32, dpi: float32,
                             kind = rkHardware, premultiplied = false): ptr ID2D1HwndRenderTarget =
  ## `premultiplied`: use the window's alpha channel (soft edges, together with enablePerPixelAlpha).
  ## Note: rkHardware has been the default in Wheel so far (the earlier constant was wrongly named SOFTWARE).
  var renderProperties = D2D1_RENDER_TARGET_PROPERTIES(typ: kind.uint32, dpiX: dpi, dpiY: dpi)
  if premultiplied: (renderProperties.format = DXGI_FORMAT_B8G8R8A8_UNORM; renderProperties.alphaMode = 1)
  var hwndProperties = D2D1_HWND_RENDER_TARGET_PROPERTIES(hwnd: hwnd, pixelSize: D2D1_SIZE_U(width: width.uint32, height: height.uint32))
  check vt(factory, 14, proc(this: pointer, renderProperties: ptr D2D1_RENDER_TARGET_PROPERTIES, hwndProperties: ptr D2D1_HWND_RENDER_TARGET_PROPERTIES,
      o: ptr ptr ID2D1HwndRenderTarget): HRESULT {.stdcall.})(factory, renderProperties.addr, hwndProperties.addr, result.addr), "CreateHwndRenderTarget"

proc resize*(renderTarget: ptr ID2D1HwndRenderTarget, width, height: int32) =
  var pixelSize = D2D1_SIZE_U(width: width.uint32, height: height.uint32)
  discard vt(renderTarget, 58, proc(this: pointer, pixelSize: ptr D2D1_SIZE_U): HRESULT {.stdcall.})(renderTarget, pixelSize.addr)

proc setDpi*(renderTarget: ptr ID2D1HwndRenderTarget, dpi: float32) =
  vt(renderTarget, 51, proc(this: pointer, dpiX, dpiY: float32) {.stdcall.})(renderTarget, dpi, dpi)

proc createSolidBrush*(renderTarget: ptr ID2D1HwndRenderTarget): ptr ID2D1SolidColorBrush =
  var color = D2D1_COLOR_F(a: 1)
  check vt(renderTarget, 8, proc(this: pointer, color: ptr D2D1_COLOR_F, props: pointer, output: ptr ptr ID2D1SolidColorBrush): HRESULT {.stdcall.})(
    renderTarget, color.addr, nil, result.addr), "CreateSolidColorBrush"

proc beginDraw*(renderTarget: ptr ID2D1HwndRenderTarget) =
  vt(renderTarget, 48, proc(this: pointer) {.stdcall.})(renderTarget)

proc endDraw*(renderTarget: ptr ID2D1HwndRenderTarget): HRESULT =
  vt(renderTarget, 49, proc(this: pointer, t1, t2: pointer): HRESULT {.stdcall.})(renderTarget, nil, nil)

proc clear*(renderTarget: ptr ID2D1HwndRenderTarget, color: D2D1_COLOR_F) =
  var color = color
  vt(renderTarget, 47, proc(this: pointer, color: ptr D2D1_COLOR_F) {.stdcall.})(renderTarget, color.addr)

proc setTransform*(renderTarget: ptr ID2D1HwndRenderTarget, matrix: D2D1_MATRIX_3X2_F) =
  var matrix = matrix
  vt(renderTarget, 30, proc(this: pointer, matrix: ptr D2D1_MATRIX_3X2_F) {.stdcall.})(renderTarget, matrix.addr)

proc fillEllipse*(renderTarget: ptr ID2D1HwndRenderTarget, ellipse: D2D1_ELLIPSE, brush: ptr ID2D1SolidColorBrush) =
  var ellipse = ellipse
  vt(renderTarget, 21, proc(this: pointer, ellipse: ptr D2D1_ELLIPSE, brush: pointer) {.stdcall.})(renderTarget, ellipse.addr, brush)

proc fillEllipse*(renderTarget: ptr ID2D1HwndRenderTarget, ellipse: D2D1_ELLIPSE, brush: ptr ID2D1BitmapBrush) =
  var ellipse = ellipse
  vt(renderTarget, 21, proc(this: pointer, ellipse: ptr D2D1_ELLIPSE, brush: pointer) {.stdcall.})(renderTarget, ellipse.addr, brush)

proc setOpacity*(brush: ptr ID2D1SolidColorBrush, opacity: float32) =
  vt(brush, 4, proc(this: pointer, opacity: float32) {.stdcall.})(brush, opacity)

proc createBitmapBrush*(renderTarget: ptr ID2D1HwndRenderTarget, bitmap: ptr ID2D1Bitmap): ptr ID2D1BitmapBrush =
  ## Brush from a bitmap (e.g. a blurred background as fill); nil on failure.
  if FAILED(vt(renderTarget, 7, proc(this: pointer, bitmapPointer: pointer, bitmapProperties, brushProperties: pointer, output: ptr ptr ID2D1BitmapBrush): HRESULT {.stdcall.})(
      renderTarget, bitmap, nil, nil, result.addr)): result = nil

proc setScale*(brush: ptr ID2D1BitmapBrush, scaleX, scaleY: float32) =
  var matrix = D2D1_MATRIX_3X2_F(m11: scaleX, m22: scaleY)
  vt(brush, 5, proc(this: pointer, matrix: ptr D2D1_MATRIX_3X2_F) {.stdcall.})(brush, matrix.addr)

proc drawEllipse*(renderTarget: ptr ID2D1HwndRenderTarget, ellipse: D2D1_ELLIPSE, brush: ptr ID2D1SolidColorBrush, strokeWidth: float32) =
  var ellipse = ellipse
  vt(renderTarget, 20, proc(this: pointer, ellipse: ptr D2D1_ELLIPSE, brush: pointer, strokeWidth: float32, strokeStyle: pointer) {.stdcall.})(renderTarget, ellipse.addr, brush, strokeWidth, nil)

proc fillRect*(renderTarget: ptr ID2D1HwndRenderTarget, rectangle: D2D1_RECT_F, brush: ptr ID2D1SolidColorBrush) =
  var rectangle = rectangle
  vt(renderTarget, 17, proc(this: pointer, rectangle: ptr D2D1_RECT_F, brush: pointer) {.stdcall.})(renderTarget, rectangle.addr, brush)

proc drawRoundedRect*(renderTarget: ptr ID2D1HwndRenderTarget, rectangle: D2D1_ROUNDED_RECT, brush: ptr ID2D1SolidColorBrush, strokeWidth: float32) =
  var rectangle = rectangle
  vt(renderTarget, 18, proc(this: pointer, rectangle: ptr D2D1_ROUNDED_RECT, brush: pointer, strokeWidth: float32, strokeStyle: pointer) {.stdcall.})(renderTarget, rectangle.addr, brush, strokeWidth, nil)

proc fillRoundedRect*(renderTarget: ptr ID2D1HwndRenderTarget, rectangle: D2D1_ROUNDED_RECT, brush: ptr ID2D1SolidColorBrush) =
  var rectangle = rectangle
  vt(renderTarget, 19, proc(this: pointer, rectangle: ptr D2D1_ROUNDED_RECT, brush: pointer) {.stdcall.})(renderTarget, rectangle.addr, brush)

proc drawLine*(renderTarget: ptr ID2D1HwndRenderTarget, startPoint, endPoint: D2D1_POINT_2F, brush: ptr ID2D1SolidColorBrush, strokeWidth: float32) =
  vt(renderTarget, 15, proc(this: pointer, startPoint, endPoint: D2D1_POINT_2F, brush: pointer, strokeWidth: float32, strokeStyle: pointer) {.stdcall.})(renderTarget, startPoint, endPoint, brush, strokeWidth, nil)

proc drawText*(renderTarget: ptr ID2D1HwndRenderTarget, text: string, textFormat: ptr IDWriteTextFormat, rectangle: D2D1_RECT_F, brush: ptr ID2D1SolidColorBrush,
               clip = false) =
  ## `clip`: clip the text at the rectangle (D2D1_DRAW_TEXT_OPTIONS_CLIP).
  var rectangle = rectangle
  let wideText = +$text
  vt(renderTarget, 27, proc(this: pointer, text: ptr WCHAR, length: uint32, format: pointer, rectangle: ptr D2D1_RECT_F, brush: pointer, options, measuringMode: uint32) {.stdcall.})(
    renderTarget, &wideText, wideText.len.uint32, textFormat, rectangle.addr, brush, (if clip: 2'u32 else: 0'u32), 0)   # UTF-16 units, not bytes

proc setColor*(brush: ptr ID2D1SolidColorBrush, color: D2D1_COLOR_F) =
  var color = color
  vt(brush, 8, proc(this: pointer, color: ptr D2D1_COLOR_F) {.stdcall.})(brush, color.addr)

proc createBitmap*(renderTarget: ptr ID2D1HwndRenderTarget, width, height: int, bgraPremul: pointer): ptr ID2D1Bitmap =
  ## Bitmap from 32-bit BGRA pixels (premultiplied alpha), 96 dpi -> 1 px = 1 DIP.
  var bitmapProperties = D2D1_BITMAP_PROPERTIES(format: 87, alphaMode: 1, dpiX: 96, dpiY: 96)   # B8G8R8A8_UNORM, premultiplied
  check vt(renderTarget, 4, proc(this: pointer, pixelSize: D2D1_SIZE_U, sourceData: pointer, pitch: uint32, properties: ptr D2D1_BITMAP_PROPERTIES,
      o: ptr ptr ID2D1Bitmap): HRESULT {.stdcall.})(
    renderTarget, D2D1_SIZE_U(width: width.uint32, height: height.uint32), bgraPremul, uint32(width * 4), bitmapProperties.addr, result.addr), "CreateBitmap"

proc drawBitmap*(renderTarget: ptr ID2D1HwndRenderTarget, bitmap: ptr ID2D1Bitmap, destination: D2D1_RECT_F, opacity: float32) =
  var destination = destination
  vt(renderTarget, 26, proc(this: pointer, bitmap: pointer, destination: ptr D2D1_RECT_F, opacityValue: float32, interpolation: uint32, sourceRect: pointer) {.stdcall.})(
    renderTarget, bitmap, destination.addr, opacity, 1, nil)   # 1 = linear

# --- COM / WIC ----------------------------------------------------------------

proc CoInitializeEx(reserved: pointer, flags: DWORD): HRESULT {.stdcall, dynlib: "ole32", importc.}
proc CoCreateInstance(clsid: ptr GUID, outer: pointer, context: DWORD, iid: ptr GUID, output: ptr pointer): HRESULT
  {.stdcall, dynlib: "ole32", importc.}

proc initCom*() = discard CoInitializeEx(nil, 2)   # apartment-threaded; calling it repeatedly is harmless

proc createWicFactory*(): ptr IWICImagingFactory =
  var clsid = DEFINE_GUID("317d06e8-5f24-433d-bdf7-79ce68d8abc2")
  var interfaceId = DEFINE_GUID("ec5ec8a9-c395-4314-9c77-54d7a935ff70")
  check CoCreateInstance(clsid.addr, nil, 1, interfaceId.addr, cast[ptr pointer](result.addr)), "WICImagingFactory"

proc wicToBgra(wicFactory: ptr IWICImagingFactory, sourceBitmap: pointer): tuple[width, height: int, bgra: seq[byte]] =
  ## IWICBitmapSource -> 96x96 (Fant) -> 32bpp PBGRA -> pixels. width = 0 on failure.
  # Scale down to 96x96: jumbo icons (256 px) would otherwise flicker with D2D's linear downscale.
  var scaler: ptr IWICBitmap
  if FAILED(vt(wicFactory, 11, proc(this: pointer, output: ptr ptr IWICBitmap): HRESULT {.stdcall.})(wicFactory, scaler.addr)): return
  defer: release(scaler)
  if FAILED(vt(scaler, 8, proc(this: pointer, sourceBitmap: pointer, width, height, mode: uint32): HRESULT {.stdcall.})(scaler, sourceBitmap, 96, 96, 3)): return
  var formatConverter: ptr IWICFormatConverter
  if FAILED(vt(wicFactory, 10, proc(this: pointer, output: ptr ptr IWICFormatConverter): HRESULT {.stdcall.})(wicFactory, formatConverter.addr)): return
  defer: release(formatConverter)
  var pixelFormat = DEFINE_GUID("6fddc324-4e03-4bfe-b185-3d77768dc910")   # GUID_WICPixelFormat32bppPBGRA
  if FAILED(vt(formatConverter, 8, proc(this: pointer, sourceBitmap: pointer, pixelFormatId: ptr GUID, ditherType: uint32, palette: pointer,
      alpha: float64, paletteType: uint32): HRESULT {.stdcall.})(formatConverter, scaler, pixelFormat.addr, 0, nil, 0.0, 0)): return
  var width, height: uint32
  if FAILED(vt(formatConverter, 3, proc(this: pointer, width, height: ptr uint32): HRESULT {.stdcall.})(formatConverter, width.addr, height.addr)) or width == 0 or height == 0: return
  var pixelBuffer = newSeq[byte](int(width) * int(height) * 4)
  if FAILED(vt(formatConverter, 7, proc(this: pointer, sourceRect: pointer, stride, size: uint32, destination: pointer): HRESULT {.stdcall.})(
      formatConverter, nil, width * 4, uint32(pixelBuffer.len), pixelBuffer[0].addr)): return
  (int(width), int(height), pixelBuffer)

proc hiconToBgra*(wicFactory: ptr IWICImagingFactory, iconHandle: HICON): tuple[width, height: int, bgra: seq[byte]] =
  var wicBitmap: ptr IWICBitmap
  if FAILED(vt(wicFactory, 22, proc(this: pointer, icon: HICON, output: ptr ptr IWICBitmap): HRESULT {.stdcall.})(wicFactory, iconHandle, wicBitmap.addr)): return
  defer: release(wicBitmap)
  wicToBgra(wicFactory, wicBitmap)

proc hbitmapToBgra*(wicFactory: ptr IWICImagingFactory, bitmapHandle: HBITMAP): tuple[width, height: int, bgra: seq[byte]] =
  ## HBITMAP with premultiplied alpha (e.g. from IShellItemImageFactory) -> pixels.
  var wicBitmap: ptr IWICBitmap
  if FAILED(vt(wicFactory, 21, proc(this: pointer, bitmapHandle: HBITMAP, palette: pointer, options: uint32, output: ptr ptr IWICBitmap): HRESULT {.stdcall.})(
      wicFactory, bitmapHandle, nil, 2, wicBitmap.addr)): return   # 2 = WICBitmapUsePremultipliedAlpha
  defer: release(wicBitmap)
  wicToBgra(wicFactory, wicBitmap)
