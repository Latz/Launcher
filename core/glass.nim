## Glass look without DWM acrylic (which fills the corners of round windows on Windows 10): a blurred copy of the
## screen behind the overlay. The box blur (three passes ~ Gaussian) is tested in LaunchDaisy/tests/tblur.nim.
import winim/lean

proc blurPass(src: openArray[uint32], dst: var seq[uint32], w, h, r, step, lineStep: int) =
  ## One 1-D running-sum pass; step = 1 (rows) or w (columns). Edges are clamped.
  let (n, lines) = if step == 1: (w, h) else: (h, w)
  let span = 2 * r + 1
  for line in 0 ..< lines:
    let base = line * lineStep
    var sb, sg, sr = 0
    template px(i: int): uint32 = src[base + clamp(i, 0, n - 1) * step]
    for i in -r .. r:
      let p = px(i)
      sb += int(p and 0xFF); sg += int((p shr 8) and 0xFF); sr += int((p shr 16) and 0xFF)
    for i in 0 ..< n:
      dst[base + i * step] = 0xFF000000'u32 or uint32(sr div span) shl 16 or
                             uint32(sg div span) shl 8 or uint32(sb div span)
      let a = px(i + r + 1)
      let b = px(i - r)
      sb += int(a and 0xFF) - int(b and 0xFF)
      sg += int((a shr 8) and 0xFF) - int((b shr 8) and 0xFF)
      sr += int((a shr 16) and 0xFF) - int((b shr 16) and 0xFF)

proc boxBlur*(px: var seq[uint32], w, h, r: int, passes = 3) =
  ## In place; result is opaque (alpha 255), as the screen capture behind the wheel.
  var tmp = newSeq[uint32](px.len)
  for _ in 1 .. passes:
    blurPass(px, tmp, w, h, r, 1, w)    # rows
    blurPass(tmp, px, w, h, r, w, 1)    # columns

proc captureBlurred*(x, y, widthPx, heightPx: int32, downscale = 4, radius = 3): tuple[pixels: seq[uint32], width, height: int] =
  ## Screen area (in pixels), captured at 1/`downscale` size: cheap to blur, and smooth when scaled up again.
  ## `pixels` is empty on failure. StretchBlt without CAPTUREBLT skips layered windows, so an overlay that is already
  ## visible does not end up in its own backdrop.
  result.width = max(1, widthPx.int div downscale)
  result.height = max(1, heightPx.int div downscale)
  var bitmapInfo = BITMAPINFO(bmiHeader: BITMAPINFOHEADER(biSize: DWORD sizeof(BITMAPINFOHEADER),
    biWidth: int32 result.width, biHeight: -int32 result.height, biPlanes: 1, biBitCount: 32))
  var bits: pointer
  let screen = GetDC(0)
  let memoryContext = CreateCompatibleDC(screen)
  let bitmap = CreateDIBSection(memoryContext, bitmapInfo.addr, DIB_RGB_COLORS, bits.addr, 0, 0)
  if bitmap != 0:
    let previousBitmap = SelectObject(memoryContext, bitmap)
    SetStretchBltMode(memoryContext, COLORONCOLOR)      # fast; the blur hides the aliasing
    if StretchBlt(memoryContext, 0, 0, int32 result.width, int32 result.height, screen, x, y, widthPx, heightPx, SRCCOPY) != 0:
      result.pixels.setLen(result.width * result.height)
      copyMem(result.pixels[0].addr, bits, result.pixels.len * 4)
      boxBlur(result.pixels, result.width, result.height, radius)
    SelectObject(memoryContext, previousBitmap)
    DeleteObject(bitmap)
  DeleteDC(memoryContext)
  discard ReleaseDC(0, screen)
