## Minimal Direct2D/DirectWrite bindings via vtable calls (winim has none) plus small drawing helpers.
import winim/lean
import theme

const RecreateTarget* = 0x8899000C'i32   # D2DERR_RECREATE_TARGET

type
  Col* = object
    r*, g*, b*, a*: float32
  RectF* = object
    l*, t*, r*, b*: float32
  RRect* = object
    rc*: RectF
    rx*, ry*: float32
  Pt* {.bycopy.} = object   # passed by value
    x*, y*: float32
  GradStop* = object
    pos*: float32
    color*: Col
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

proc d2d1CreateFactory(factoryType: uint32, riid: ptr GUID, options: pointer, output: ptr pointer): HRESULT
  {.stdcall, dynlib: "d2d1", importc: "D2D1CreateFactory".}
proc dwriteCreateFactory(factoryType: uint32, riid: ptr GUID, output: ptr pointer): HRESULT
  {.stdcall, dynlib: "dwrite", importc: "DWriteCreateFactory".}
proc getDpiMon*(monitor: HMONITOR, dpiType: int32, dpiX, dpiY: ptr UINT): HRESULT
  {.stdcall, dynlib: "shcore", importc: "GetDpiForMonitor".}
proc setDpiCtx*(context: pointer): WINBOOL
  {.stdcall, dynlib: "user32", importc: "SetProcessDpiAwarenessContext".}

var d2dFactory*, dwriteFactory*: pointer

template vt*(comObject: pointer, methodIndex: int): pointer =
  cast[ptr UncheckedArray[pointer]](cast[ptr pointer](comObject)[])[methodIndex]

proc release*(comObject: var pointer) =
  if comObject != nil:
    discard cast[proc(self: pointer): uint32 {.stdcall.}](vt(comObject, 2))(comObject)
    comObject = nil

# Methoden-Indizes (ID2D1RenderTarget / Brush / DWrite)
proc fillRR*(renderTarget: pointer, roundedRect: var RRect, brush: pointer) =
  cast[proc(self: pointer, roundedRect: ptr RRect, brushPointer: pointer) {.stdcall.}](vt(renderTarget, 19))(renderTarget, addr roundedRect, brush)
proc drawRR*(renderTarget: pointer, roundedRect: var RRect, brush: pointer, strokeWidth: float32) =
  cast[proc(self: pointer, roundedRect: ptr RRect, brushPointer: pointer, strokeWidth: float32, strokeStyle: pointer) {.stdcall.}](vt(renderTarget, 18))(renderTarget, addr roundedRect, brush, strokeWidth, nil)
proc fillEllipse*(renderTarget: pointer, x, y, radius: float32, brush: pointer) =
  var ellipseData = [x, y, radius, radius]
  cast[proc(self: pointer, ellipseData: pointer, brushPointer: pointer) {.stdcall.}](vt(renderTarget, 21))(renderTarget, addr ellipseData, brush)
proc drawText*(renderTarget: pointer, text: string, textFormat: pointer, rectangle: var RectF, brush: pointer) =
  let wideText = newWideCString(text)
  cast[proc(self: pointer, text: pointer, length: uint32, formatPointer: pointer, rectangle: ptr RectF, brushPointer: pointer,
            o: uint32, measuringMode: int32) {.stdcall.}](vt(renderTarget, 27))(renderTarget, unsafeAddr wideText[0], uint32(wideText.len), textFormat, addr rectangle, brush, 2, 0)
proc textWidth*(text: string, textFormat: pointer): float32 =
  ## Width of text in pixels (IDWriteFactory::CreateTextLayout + IDWriteTextLayout::GetMetrics).
  let wideText = newWideCString(text)
  var textLayout: pointer
  if cast[proc(self: pointer, text: pointer, length: uint32, formatPointer: pointer, maxWidth, maxHeight: float32, output: ptr pointer): HRESULT {.stdcall.}](
      vt(dwriteFactory, 18))(dwriteFactory, unsafeAddr wideText[0], uint32(wideText.len), textFormat, 4096, 4096, addr textLayout) < 0: return 0
  var metrics: array[9, float32]   # DWRITE_TEXT_METRICS: left, top, width, ...
  if cast[proc(self: pointer, metrics: pointer): HRESULT {.stdcall.}](vt(textLayout, 60))(textLayout, addr metrics) >= 0: result = metrics[2]
  release textLayout

proc setScale*(renderTarget: pointer, scaleFactor, centerX, centerY: float32) =
  ## Scale drawing around (centerX, centerY) by scaleFactor (ID2D1RenderTarget::SetTransform); scaleFactor = 1 resets it.
  var matrix = [scaleFactor, 0, 0, scaleFactor, centerX * (1 - scaleFactor), centerY * (1 - scaleFactor)]
  cast[proc(self: pointer, matrix: pointer) {.stdcall.}](vt(renderTarget, 30))(renderTarget, addr matrix)

proc clear*(renderTarget: pointer, color: var Col) =
  cast[proc(self: pointer, color: ptr Col) {.stdcall.}](vt(renderTarget, 47))(renderTarget, addr color)
proc beginDraw*(renderTarget: pointer) = cast[proc(self: pointer) {.stdcall.}](vt(renderTarget, 48))(renderTarget)
proc endDraw*(renderTarget: pointer): HRESULT =
  cast[proc(self, reserved1, reserved2: pointer): HRESULT {.stdcall.}](vt(renderTarget, 49))(renderTarget, nil, nil)
proc resizeRT*(renderTarget: pointer, width, height: int) =
  var size = SizeU(w: uint32 width, h: uint32 height)
  discard cast[proc(self: pointer, size: ptr SizeU): HRESULT {.stdcall.}](vt(renderTarget, 58))(renderTarget, addr size)
proc setColor*(brush: pointer, color: var Col) =
  cast[proc(self: pointer, color: ptr Col) {.stdcall.}](vt(brush, 8))(brush, addr color)
proc drawBitmap*(renderTarget, bitmap: pointer, destination: var RectF, opacity = 1'f32) =
  cast[proc(self, bitmapPointer: pointer, destination: ptr RectF, opacity: float32, interpolation: uint32, sourceRect: pointer) {.stdcall.}](vt(renderTarget, 26))(renderTarget, bitmap, addr destination, opacity, 1, nil)

proc col*(hexColor: int, alpha = 1'f32): Col =
  Col(r: float32((hexColor shr 16) and 255) / 255, g: float32((hexColor shr 8) and 255) / 255,
      b: float32(hexColor and 255) / 255, a: alpha)

proc guid*(data1: int32, data2, data3: uint16, data4: array[8, byte]): GUID =
  GUID(Data1: data1, Data2: data2, Data3: data3, Data4: data4)

proc makeFmt*(size: float32, weight: int32, vAlignCenter: bool, align = 2'i32): pointer =
  ## align: 0 links, 1 rechts, 2 zentriert. Einzeilig, ohne Umbruch.
  let name = newWideCString(look.font)   # unknown font: DirectWrite picks a fallback
  let localeWide = newWideCString("de-DE")
  let hr = cast[proc(self: pointer, familyPointer: pointer, fontCollection: pointer, fontWeight, fontStyle, fontStretch: int32, fontSize: float32,
                    l: pointer, output: ptr pointer): HRESULT {.stdcall.}](vt(dwriteFactory, 15))(
    dwriteFactory, unsafeAddr name[0], nil, weight, 0, (if look.condensed: 3 else: 5), size, unsafeAddr localeWide[0], addr result)
  if hr < 0: return nil
  discard cast[proc(self: pointer, alignment: int32): HRESULT {.stdcall.}](vt(result, 3))(result, align)
  if vAlignCenter: discard cast[proc(self: pointer, alignment: int32): HRESULT {.stdcall.}](vt(result, 4))(result, 2)
  discard cast[proc(self: pointer, alignment: int32): HRESULT {.stdcall.}](vt(result, 5))(result, 1)

proc initGfx*(): bool =
  var d2dGuid = guid(0x06152247, 0x6f50, 0x465a, [0x92'u8, 0x45, 0x11, 0x8b, 0xfd, 0x3b, 0x60, 0x07])
  var dwriteGuid = guid(0xb859ee5a'i32, 0xd838, 0x4b5b, [0xa2'u8, 0xe8, 0x1a, 0xdc, 0x7d, 0x93, 0xdb, 0x48])
  d2d1CreateFactory(0, addr d2dGuid, nil, addr d2dFactory) >= 0 and dwriteCreateFactory(0, addr dwriteGuid, addr dwriteFactory) >= 0

proc drawLine*(renderTarget: pointer, startX, startY, endX, endY: float32, brush: pointer, strokeWidth: float32) =
  cast[proc(self: pointer, startPoint, endPoint: Pt, brush: pointer, strokeWidth: float32, strokeStyle: pointer) {.stdcall.}](vt(renderTarget, 15))(
    renderTarget, Pt(x: startX, y: startY), Pt(x: endX, y: endY), brush, strokeWidth, nil)

proc makePolygon*(points: openArray[(float32, float32)]): pointer =
  ## Closed polyline (ID2D1PathGeometry); only depends on the factory. nil on failure.
  if cast[proc(self: pointer, output: ptr pointer): HRESULT {.stdcall.}](vt(d2dFactory, 10))(d2dFactory, addr result) < 0: return nil
  var sink: pointer
  if cast[proc(self: pointer, output: ptr pointer): HRESULT {.stdcall.}](vt(result, 17))(result, addr sink) < 0: (release result; return)
  var pathPoints: seq[Pt]
  for (x, y) in points: pathPoints.add Pt(x: x, y: y)
  cast[proc(self: pointer, pathPoints: Pt, begin: uint32) {.stdcall.}](vt(sink, 5))(sink, pathPoints[0], 0)
  cast[proc(self: pointer, pathPoints: ptr Pt, count: uint32) {.stdcall.}](vt(sink, 6))(sink, addr pathPoints[1], uint32(pathPoints.len - 1))
  cast[proc(self: pointer, closeMode: uint32) {.stdcall.}](vt(sink, 8))(sink, 1)   # geschlossen
  let hr = cast[proc(self: pointer): HRESULT {.stdcall.}](vt(sink, 9))(sink)
  release sink
  if hr < 0: release result

proc fillGeo*(renderTarget, geometry, brush: pointer) =
  cast[proc(self, geometry, brushPointer, opacityBrush: pointer) {.stdcall.}](vt(renderTarget, 23))(renderTarget, geometry, brush, nil)
proc drawGeo*(renderTarget, geometry, brush: pointer, strokeWidth: float32) =
  cast[proc(self, geometry, brushPointer: pointer, strokeWidth: float32, strokeStyle: pointer) {.stdcall.}](vt(renderTarget, 22))(renderTarget, geometry, brush, strokeWidth, nil)
proc setOpacity*(brush: pointer, opacity: float32) =
  cast[proc(self: pointer, opacity: float32) {.stdcall.}](vt(brush, 4))(brush, opacity)

proc placeBrush*(brush: pointer, left, top, width, height: float32) =
  ## Map a gradient from the unit square onto a rectangle (ID2D1Brush::SetTransform).
  var matrix = [width, 0, 0, height, left, top]
  cast[proc(self: pointer, matrix: pointer) {.stdcall.}](vt(brush, 5))(brush, addr matrix)

proc makeGradient(renderTarget: pointer, vtableIndex: int, gradientProps: pointer, stops: openArray[GradStop]): pointer =
  var stopCollection: pointer
  if cast[proc(self, stopsPointer: pointer, stopCount, gamma, extendMode: uint32, output: ptr pointer): HRESULT {.stdcall.}](vt(renderTarget, 9))(
      renderTarget, unsafeAddr stops[0], uint32 stops.len, 0, 0, addr stopCollection) < 0: return nil
  if cast[proc(self, propsPointer, brushProperties, stopCollectionPointer: pointer, output: ptr pointer): HRESULT {.stdcall.}](vt(renderTarget, vtableIndex))(renderTarget, gradientProps, nil, stopCollection, addr result) < 0: result = nil
  release stopCollection

proc makeLinear*(renderTarget: pointer, startX, startY, endX, endY: float32, stops: openArray[GradStop]): pointer =
  var gradientProps = [startX, startY, endX, endY]
  makeGradient(renderTarget, 10, addr gradientProps, stops)

proc makeRadial*(renderTarget: pointer, centerX, centerY, radius: float32, stops: openArray[GradStop]): pointer =
  var gradientProps = [centerX, centerY, 0'f32, 0'f32, radius, radius]   # Mitte, Versatz, Radien
  makeGradient(renderTarget, 11, addr gradientProps, stops)

proc makeHwndTarget*(hwnd: HWND, width, height: int, alpha = false): (pointer, pointer) =
  ## HwndRenderTarget (96 DPI, we scale in pixels ourselves) + one reusable brush instance.
  var targetProps = RTProps(dx: 96, dy: 96, fmt: (if alpha: 87 else: 0), alpha: (if alpha: 1 else: 0))   # 87 = B8G8R8A8, 1 = premultiplied
  var hwndProps = HwProps(hwnd: hwnd, w: uint32 width, h: uint32 height)
  var renderTarget, brush: pointer
  discard cast[proc(self: pointer, properties: ptr RTProps, hwndProperties: ptr HwProps, output: ptr pointer): HRESULT {.stdcall.}](
    vt(d2dFactory, 14))(d2dFactory, addr targetProps, addr hwndProps, addr renderTarget)
  if renderTarget == nil: return
  var whiteColor = col(0xFFFFFF)
  discard cast[proc(self: pointer, color: ptr Col, brushProperties: pointer, output: ptr pointer): HRESULT {.stdcall.}](
    vt(renderTarget, 8))(renderTarget, addr whiteColor, nil, addr brush)
  (renderTarget, brush)
