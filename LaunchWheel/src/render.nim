## Direct2D-Renderpass (make.md §4.1): Hintergrund, Fokus-Linie, Slots (Platzhalter), Label.
import winim/lean
import ../../core/[d2d_gfx, icon_cache]
import wheel, place, config

type Renderer* = object
  d2d: ptr ID2D1Factory
  dw: ptr IDWriteFactory
  rt: ptr ID2D1HwndRenderTarget
  brush: ptr ID2D1SolidColorBrush
  glyph, label: ptr IDWriteTextFormat
  hwnd: HWND
  icons*: IconCache                 # Pixel + ID2D1Bitmap-Cache (core/icon_cache)
  keys: seq[string]                 # Icon-Schlüssel je Slot (aufgelöstes Ziel)

const
  Bg = D2D1_COLOR_F(r: 0.07, g: 0.07, b: 0.09, a: 1)

proc init*(r: var Renderer) =
  r.d2d = createD2DFactory()
  r.dw = createDWriteFactory()
  r.icons = initIconCache()
  r.glyph = createTextFormat(r.dw, "Segoe UI", 22, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  r.label = createTextFormat(r.dw, "Segoe UI", 13, 500, DWRITE_TEXT_ALIGNMENT_CENTER)

proc dropTarget(r: var Renderer) =
  r.icons.invalidateBitmaps()
  release r.brush
  release r.rt

proc setIcons*(r: var Renderer, keys: seq[string]) =
  ## Neue Slot-Ziele übernehmen; die Bitmaps entstehen beim nächsten Zeichnen.
  r.icons.invalidateBitmaps()
  r.keys = keys

proc attach*(r: var Renderer, hwnd: HWND) = r.hwnd = hwnd

proc resize*(r: var Renderer, w, h: int32, dpi: int32) =
  if r.rt != nil:
    r.rt.setDpi(dpi.float32)
    r.rt.resize(w, h)

proc draw*(r: var Renderer, slots: seq[Slot], pvis: float, p: Params, yFocus: float, right: bool, focusIdx: int) =
  ## Zeichnet einen Frame; legt das Render-Target bei Bedarf (neu) an.
  if r.hwnd == 0: return
  var rc: RECT
  GetClientRect(r.hwnd, rc.addr)
  if rc.right <= 0 or rc.bottom <= 0: return
  let dpi = GetDpiForWindow(r.hwnd).int32
  if r.rt == nil:
    r.rt = createHwndRenderTarget(r.d2d, r.hwnd, rc.right, rc.bottom, dpi.float32)
    r.brush = createSolidBrush(r.rt)
  let wDip = rc.right.float * 96.0 / dpi.float
  let hDipAll = (rc.bottom.float * 96.0 / dpi.float).float32
  # x in "Links-Geometrie"; am rechten Rand an der Fensterbreite gespiegelt
  proc px(xl: float): float32 = (if right: wDip - xl else: xl).float32

  r.rt.beginDraw()
  r.rt.setTransform(D2D1_MATRIX_3X2_F(m11: 1, m22: 1))
  r.rt.clear(Bg)

  # dezente Rast-Linie auf Fokushöhe und Akzentkante am Bildschirmrand
  r.brush.setColor(D2D1_COLOR_F(r: 1, g: 1, b: 1, a: 0.10))
  r.rt.drawLine(D2D1_POINT_2F(x: px(0), y: yFocus.float32), D2D1_POINT_2F(x: px(wDip), y: yFocus.float32), r.brush, 1)
  r.brush.setColor(D2D1_COLOR_F(r: 0.35, g: 0.55, b: 0.95, a: 0.9))
  r.rt.drawLine(D2D1_POINT_2F(x: px(1), y: 0), D2D1_POINT_2F(x: px(1), y: hDipAll), r.brush, 2)

  for s in visibleSlots(pvis, slots.len, p):
    let cx = px(Anchor + s.bulge)
    let cy = (yFocus + s.dy).float32
    let k = s.scale.float32
    let a = s.alpha.float32
    r.rt.setTransform(D2D1_MATRIX_3X2_F(m11: k, m22: k, dx: cx, dy: cy))   # Skalierung um die Slot-Mitte
    let disc = D2D1_ELLIPSE(radiusX: BaseRadius, radiusY: BaseRadius)
    let bmp = if s.idx < r.keys.len: r.icons.bitmap(r.rt, r.keys[s.idx]) else: nil
    r.brush.setColor(D2D1_COLOR_F(r: slots[s.idx].r, g: slots[s.idx].g, b: slots[s.idx].b, a: if bmp != nil: a * 0.28 else: a))
    r.rt.fillEllipse(disc, r.brush)
    if bmp != nil:
      let h = BaseRadius.float32 * 0.82
      r.rt.drawBitmap(bmp, D2D1_RECT_F(left: -h, top: -h, right: h, bottom: h), a)
    else:   # kein Icon: Initiale
      r.brush.setColor(D2D1_COLOR_F(r: 1, g: 1, b: 1, a: a))
      r.rt.drawText($slots[s.idx].label[0], r.glyph,
        D2D1_RECT_F(left: -BaseRadius, top: -BaseRadius, right: BaseRadius, bottom: BaseRadius), r.brush)
    if s.w > 0.01:   # Fokusring
      r.brush.setColor(D2D1_COLOR_F(r: 1, g: 1, b: 1, a: 0.85 * s.w.float32))
      r.rt.drawEllipse(D2D1_ELLIPSE(radiusX: BaseRadius + 3, radiusY: BaseRadius + 3), r.brush, 2)

  # Beschriftung des fokussierten Slots in einer Leiste unter dem Rad
  let hDip = hDipAll
  r.rt.setTransform(D2D1_MATRIX_3X2_F(m11: 1, m22: 1))
  r.brush.setColor(Bg)
  r.rt.fillRect(D2D1_RECT_F(left: 0, top: hDip - LabelH, right: wDip.float32, bottom: hDip), r.brush)
  r.brush.setColor(D2D1_COLOR_F(r: 1, g: 1, b: 1, a: 0.10))
  r.rt.drawLine(D2D1_POINT_2F(x: 0, y: hDip - LabelH), D2D1_POINT_2F(x: wDip.float32, y: hDip - LabelH), r.brush, 1)
  r.brush.setColor(D2D1_COLOR_F(r: 1, g: 1, b: 1, a: 1))
  r.rt.drawText(slots[focusIdx].label, r.label,
    D2D1_RECT_F(left: 0, top: hDip - LabelH, right: wDip.float32, bottom: hDip), r.brush)

  if r.icons.onEndDraw(r.rt.endDraw()):
    r.dropTarget()   # beim nächsten Frame neu erzeugen
