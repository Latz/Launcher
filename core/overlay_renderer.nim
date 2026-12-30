## Direct2D basics every overlay needs: factories, render target, brush, text formats, icons, glass and small helpers.
## One process draws one overlay, so all of it is module state. d2d_gfx has the drawing calls themselves.
import winim/lean
import d2d_gfx, glass, icon_cache
export d2d_gfx, icon_cache

var
  factory*: ptr ID2D1Factory
  renderTarget*: ptr ID2D1HwndRenderTarget
  brush*: ptr ID2D1SolidColorBrush
  backdropBrush*: ptr ID2D1BitmapBrush     ## valid after prepareGlass returned true
  icons*: IconCache
  onDiscardTarget*: proc ()                ## releases brushes a program has created itself
  dwriteFactory: ptr IDWriteFactory
  textFormats: seq[ptr IDWriteTextFormat]
  renderTargetSize: tuple[width, height: int]
  renderTargetDpi: float32
  backdrop: tuple[pixels: seq[uint32], width, height: int]
  backdropBitmap: ptr ID2D1Bitmap

# --- Life cycle ----------------------------------------------------------------------

proc initGraphics*() =
  initCom()
  icons = initIconCache()
  factory = createD2DFactory()
  dwriteFactory = createDWriteFactory()

proc textFormat*(size: float32, weight, alignment: uint32, family = "Segoe UI", ellipsis = false): ptr IDWriteTextFormat =
  ## Belongs to this module, closeGraphics releases it. `ellipsis`: text that is too long ends in "…".
  result = dwriteFactory.createTextFormat(family, size, weight, alignment)
  if ellipsis: dwriteFactory.trimWithEllipsis(result)
  textFormats.add result

proc discardBackdropBrush() =
  release backdropBrush
  release backdropBitmap

proc discardTarget*() =
  ## The next beginFrame builds everything again.
  if onDiscardTarget != nil: onDiscardTarget()
  discardBackdropBrush()
  icons.invalidateBitmaps()
  release brush
  release renderTarget

proc closeGraphics*() =
  discardTarget()
  icons.close()
  for format in textFormats.mitems: release format
  textFormats.setLen 0
  release dwriteFactory
  release factory

proc preloadIcon*(path: string) =
  ## Extracting an icon can take 100 ms and more; done in advance, the hotkey does not have to wait for it.
  discard icons.pixels(path)

# --- Frame -----------------------------------------------------------------------------

proc beginFrame*(hwnd: HWND, dpi: int32, transparent = true): bool {.discardable.} =
  ## Draws over the whole window from here on. `dpi` may be smaller than that of the monitor, see shrinkToFit.
  ## true = the render target is new, so brushes of the program have to be created (again).
  var client: RECT
  GetClientRect(hwnd, client.addr)
  let size = (width: client.right.int, height: client.bottom.int)
  if renderTarget != nil and (size != renderTargetSize or dpi.float32 != renderTargetDpi): discardTarget()
  if renderTarget == nil:
    renderTarget = createHwndRenderTarget(factory, hwnd, size.width.int32, size.height.int32, dpi.float32, rkDefault, premultiplied = transparent)
    brush = createSolidBrush(renderTarget)
    (renderTargetSize, renderTargetDpi) = (size, dpi.float32)
    result = true
  renderTarget.beginDraw()
  renderTarget.setTransform(D2D1_MATRIX_3X2_F(m11: 1, m22: 1))
  if transparent: renderTarget.clear(D2D1_COLOR_F())

proc endFrame*() =
  if icons.onEndDraw(renderTarget.endDraw()): discardTarget()

# --- Glass -------------------------------------------------------------------------------

proc captureGlass*(x, y, widthPx, heightPx: int32, radius = 3) =
  ## Remember what is behind the window, blurred. Only before the overlay is really visible:
  ## it would shine through its own backdrop.
  backdrop = captureBlurred(x, y, widthPx, heightPx, radius = radius)
  discardBackdropBrush()

proc releaseGlass*() =
  ## The copy of the screen is of no use while the overlay is hidden.
  backdrop.pixels = @[]
  discardBackdropBrush()

proc prepareGlass*(widthDip, heightDip: float): bool =
  ## Window size in DIPs. false = no backdrop (not captured, or that failed): the background then has to be opaque.
  if backdrop.pixels.len == 0: return false
  if backdropBrush == nil:
    try:
      backdropBitmap = renderTarget.createBitmap(backdrop.width, backdrop.height, backdrop.pixels[0].addr)
      backdropBrush = renderTarget.createBitmapBrush(backdropBitmap)
    except OSError: discard
    if backdropBrush == nil: return false
    backdropBrush.setScale(float32(widthDip / backdrop.width.float), float32(heightDip / backdrop.height.float))
  true

# --- Drawing helpers, all in DIPs ----------------------------------------------------------

proc toColor*(color: int, alpha = 1.0): D2D1_COLOR_F =
  ## 0xRRGGBB
  D2D1_COLOR_F(r: float32((color shr 16) and 0xFF) / 255, g: float32((color shr 8) and 0xFF) / 255,
               b: float32(color and 0xFF) / 255, a: alpha.float32)

proc paint*(color: int, alpha = 1.0) = brush.setColor(toColor(color, alpha))   ## for the next calls that use `brush`

proc rect*(left, top, right, bottom: float): D2D1_RECT_F =
  D2D1_RECT_F(left: left.float32, top: top.float32, right: right.float32, bottom: bottom.float32)

proc rounded*(box: D2D1_RECT_F, radius: float): D2D1_ROUNDED_RECT =
  D2D1_ROUNDED_RECT(rect: box, radiusX: radius.float32, radiusY: radius.float32)

proc rounded*(left, top, right, bottom, radius: float): D2D1_ROUNDED_RECT = rounded(rect(left, top, right, bottom), radius)

proc circle*(x, y, radius: float): D2D1_ELLIPSE =
  D2D1_ELLIPSE(point: D2D1_POINT_2F(x: x.float32, y: y.float32), radiusX: radius.float32, radiusY: radius.float32)
