## LaunchDaisy: Overlay, Hotkey, Zustandsmaschine, Feder, Direct2D-Ring, Klick-Aktionen,
## config.json, icon cache, tray menu, optional mouse trigger.
import std/[math, algorithm, os, strutils, unicode]
import winim/lean, winim/inc/shellapi
import ringmath, config, blur, skins
import ../../core/[spring, dpi_window, state_machine, launch_exec, d2d_gfx, icon_cache, tray, hooks]
from ../../core/hotkey import Hotkey
from ../../core/config_util import saveTextAtomic
from ../../core/skin_util import mixColor

const
  WM_APP_TRIGGER = WM_APP + 1
  WM_APP_TRAY = WM_APP + 2
  WM_APP_CLOSE = WM_APP + 3
  MenuReload = 1
  MenuOpenConfig = 2
  MenuExit = 3
  MenuSkin = 100                 # + index in Skins
  WM_DPICHANGED = 0x02E0
  HotkeyId = 1
  FadeIn = 0.11                  # s
  FadeOut = 0.13                 # s
  Omega = 20.0                   # spring eigenfrequency
  # geometry in DIPs (96-DPI base)
  RingR = 120.0
  SlotR = 26.0
  Half = RingR + SlotR * 1.3 + 14  # window half size: ring + largest (focused + hovered) slot + glow margin
  # glass look (skins.nim): blurred backdrop, 80 % tint, thin panel.
  # Not real acrylic: on Win10 it ignores the window region and fills the square corners.
  BackScale = 4                  # backdrop is captured at 1/4 resolution (cheap blur, smooth upscale)
  BlurRadius = 3                 # in backdrop pixels, 3 box passes
  GlowTime = 0.12                # s for the hover glow to fade fully in or out

var
  cfg: Config
  skin: Skin
  backdrop: seq[uint32]              # blurred screen behind the wheel (BGRA, opaque), backdropSize x backdropSize
  backdropSize: int
  windowPosition: POINT                     # window origin; capture pending while backPending
  backPending = false
  backdropBitmap: ptr ID2D1Bitmap
  backdropBrush: ptr ID2D1BitmapBrush
  hwnd: HWND
  overlayController: OverlayController
  spinning = false                   # the wheel is spinning (in addition to osOpening/osActive)
  clock: FrameClock
  alpha = 0.0
  visiblePosition, velocity = 0.0
  targetSlot, wheelAccum = 0
  glow: seq[float]                   # hover glow per slot, 0..1 (eased)
  hoveredSlot = -1                      # slot under the mouse, -1 = none
  mouse: POINT                       # last cursor position, client pixels
  mouseIn = false
  dpi: UINT = 96
  sizePx: int32
  factory: ptr ID2D1Factory
  dwriteFactory: ptr IDWriteFactory
  labelTextFormat, letterTextFormat, smallTextFormat: ptr IDWriteTextFormat
  renderTarget: ptr ID2D1HwndRenderTarget
  brush: ptr ID2D1SolidColorBrush
  labels, letters: seq[string]       # slot label / its first character (shown when there is no icon)
  icons: IconCache                   # pixels + ID2D1Bitmap cache (core/icon_cache)
  iconKeys: seq[string]              # resolved target per slot
  trayIcon: Tray
  hookButton: int                    # XBUTTON1/2 swallowed by the hook, 0 = off


# ---------------------------------------------------------------- rendering

proc discardBackdrop() =
  if backdropBrush != nil: backdropBrush.release(); backdropBrush = nil
  if backdropBitmap != nil: backdropBitmap.release(); backdropBitmap = nil

proc discardTarget() =
  discardBackdrop()
  icons.invalidateBitmaps()
  release brush
  release renderTarget

proc ensureTarget() =
  if renderTarget == nil:
    renderTarget = createHwndRenderTarget(factory, hwnd, sizePx, sizePx, dpi.float32, rkDefault, premultiplied = true)
    brush = createSolidBrush(renderTarget)
  else:
    renderTarget.setDpi(dpi.float32)
    renderTarget.resize(sizePx, sizePx)

proc col(hexColor: int, alpha = 1.0): D2D1_COLOR_F =
  D2D1_COLOR_F(r: float32((hexColor shr 16) and 0xFF) / 255, g: float32((hexColor shr 8) and 0xFF) / 255,
               b: float32(hexColor and 0xFF) / 255, a: alpha.float32)

proc ellipse(x, y, radius: float): D2D1_ELLIPSE =
  D2D1_ELLIPSE(point: D2D1_POINT_2F(x: x.float32, y: y.float32), radiusX: radius.float32, radiusY: radius.float32)

proc rect(left, top, right, bottom: float): D2D1_RECT_F =
  D2D1_RECT_F(left: left.float32, top: top.float32, right: right.float32, bottom: bottom.float32)

proc paint(color: int, opacity = 1.0) =
  brush.setColor(col(color))
  brush.setOpacity(opacity.float32)

type Slot = tuple[x, y, radius, weight: float]

proc slotCount(): int = cfg.slots.len

proc layout(): (seq[Slot], seq[int]) =
  ## Slot geometry in DIPs plus draw order (ascending focus weight).
  var slots = newSeq[Slot](slotCount())
  var order = newSeq[int](slotCount())
  for slotIndex in 0 ..< slotCount():
    let weight = focusWeight(wrapHalf(slotIndex.float - visiblePosition, slotCount().float))
    let angle = -PI / 2 + (slotIndex.float - visiblePosition) * 2 * PI / slotCount().float
    let hoverGrowth = if slotIndex < glow.len: 0.1 * glow[slotIndex] else: 0.0   # hovered slot grows slightly
    slots[slotIndex] = (Half + RingR * cos(angle), Half + RingR * sin(angle), SlotR * (0.85 + 0.35 * weight + hoverGrowth), weight)
    order[slotIndex] = slotIndex
  order.sort(proc (first, second: int): int = cmp(slots[first].weight, slots[second].weight))
  (slots, order)

proc slotAt(xPx, yPx: int): int =
  ## Slot under a client point (highest focus first, as drawn on top), else -1.
  let x = xPx.float * 96 / dpi.float
  let y = yPx.float * 96 / dpi.float
  let (slots, order) = layout()
  for drawRank in countdown(slotCount() - 1, 0):
    let slotIndex = order[drawRank]
    if hypot(x - slots[slotIndex].x, y - slots[slotIndex].y) <= slots[slotIndex].radius * 1.1: return slotIndex
  -1

proc arc(radius, startAngle, endAngle, strokeWidth: float) =
  ## Arc around the centre in the current brush colour; angles in degrees, clockwise from 12 o'clock.
  ## Inner joints overlap slightly, otherwise thick opaque arcs show seams.
  let segmentCount = max(1, int(ceil((endAngle - startAngle) / 3)))
  proc at(segmentIndex: float): D2D1_POINT_2F =
    let pointAngle = degToRad(startAngle + (endAngle - startAngle) * (segmentIndex / segmentCount.float) - 90)
    D2D1_POINT_2F(x: float32(Half + radius * cos(pointAngle)), y: float32(Half + radius * sin(pointAngle)))
  for segmentIndex in 0 ..< segmentCount:
    renderTarget.drawLine(at(if segmentIndex == 0: 0.0 else: segmentIndex.float - 0.15), at(if segmentIndex == segmentCount - 1: segmentCount.float else: segmentIndex.float + 1.15), brush, strokeWidth.float32)

proc shade(x, y, radius: float, inner, outer: int) =
  ## Opaque radial gradient out of nested discs.
  const Steps = 14
  for layerIndex in 0 ..< Steps:
    let fraction = 1 - layerIndex / Steps
    paint(mixColor(inner, outer, float32(fraction * fraction)))
    renderTarget.fillEllipse(ellipse(x, y, radius * fraction), brush)

proc scanlines(x, y, radius: float) =
  paint(0, 0.22)
  var lineOffset = 2 - radius
  while lineOffset < radius - 1:
    let half = sqrt(radius * radius - lineOffset * lineOffset)
    renderTarget.drawLine(D2D1_POINT_2F(x: float32(x - half), y: float32(y + lineOffset)), D2D1_POINT_2F(x: float32(x + half), y: float32(y + lineOffset)), brush, 1)
    lineOffset += 3

proc drawPanel() =
  ## The disc behind the slots.
  let disc = ellipse(Half, Half, Half - 2)
  case skin.look
  of lkGlass, lkNeon:
    if backdropBrush == nil and backdrop.len > 0:
      try:
        backdropBitmap = renderTarget.createBitmap(backdropSize, backdropSize, addr backdrop[0])
        backdropBrush = renderTarget.createBitmapBrush(backdropBitmap)
      except OSError: discard
    if backdropBrush != nil:
      let backdropScale = float32(2 * Half / backdropSize.float)          # backdrop pixels -> DIPs
      backdropBrush.setScale(backdropScale, backdropScale)
      renderTarget.fillEllipse(disc, backdropBrush)
      paint(skin.tint, 0.80); renderTarget.fillEllipse(disc, brush)
      paint(skin.bg, 0.25); renderTarget.fillEllipse(disc, brush)
    else:
      paint(skin.bg, 0.88); renderTarget.fillEllipse(disc, brush)
    if skin.look == lkGlass:
      paint(skin.rim, 0.10); renderTarget.drawEllipse(disc, brush, 1)   # light glass edge
      return
    for layerIndex in 1 .. 12:                                  # light core behind the label
      paint(skin.accent, 0.018); renderTarget.fillEllipse(ellipse(Half, Half, 7.0 * layerIndex.float), brush)
    for angleDegrees in countup(0, 357, 3):                       # neon ring, colours running from left to right
      let blend = (sin(degToRad(angleDegrees.float + 1.5)) + 1) / 2
      let blendedColor = if blend < 0.5: mixColor(skin.edges[0], skin.edges[1], float32(2 * blend))
              else: mixColor(skin.edges[1], skin.edges[2], float32(2 * blend - 1))
      for (strokeWidth, strokeAlpha) in [(9.0, 0.12), (5.0, 0.25), (1.8, 1.0)]:
        paint(blendedColor, strokeAlpha); arc(Half - 7, angleDegrees.float, angleDegrees.float + 3, strokeWidth)
      if angleDegrees mod 90 in 33 .. 54: (paint(blendedColor, 0.8); arc(Half - 13, angleDegrees.float, angleDegrees.float + 3, 2.5))
    for angleDegrees in countup(0, 354, 6):
      paint(skin.muted, 0.4); arc(Half - 13, angleDegrees.float - 0.3, angleDegrees.float + 0.3, 4)
  of lkRail:
    paint(skin.bg); renderTarget.fillEllipse(disc, brush)
    for (startAngle, endAngle, colorIndex) in [(16.0, 46.0, 1), (48.0, 118.0, 0), (120.0, 136.0, 2), (138.0, 178.0, 1),   # gap at 12 o'clock: focus marker
                        (180.0, 206.0, 2), (208.0, 312.0, 0), (314.0, 328.0, 2), (330.0, 344.0, 1)]:
      paint(skin.edges[colorIndex]); arc(Half - 8, startAngle, endAngle, 11)
    for y in [Half - 34, Half + 34]:                   # bars above and below the label
      for (barStart, barEnd, colorIndex) in [(-62.0, 22.0, 0), (25.0, 41.0, 1), (44.0, 62.0, 2)]:
        paint(skin.edges[colorIndex]); renderTarget.fillRect(rect(Half + barStart, y - 3, Half + barEnd, y + 3), brush)
  of lkConsole:
    shade(Half, Half, Half - 2, skin.tint, skin.rim)
    paint(0, 0.8); renderTarget.drawEllipse(disc, brush, 2)
    for angleDegrees in [45.0, 135.0, 225.0, 315.0]:              # screws
      let (x, y) = (Half + (Half - 9) * cos(degToRad(angleDegrees)), Half + (Half - 9) * sin(degToRad(angleDegrees)))
      paint(0, 0.75); renderTarget.fillEllipse(ellipse(x, y, 3), brush)
      paint(0xFFFFFF, 0.25)
      renderTarget.drawLine(D2D1_POINT_2F(x: float32(x - 1.5), y: float32(y - 1.5)), D2D1_POINT_2F(x: float32(x + 1.5), y: float32(y + 1.5)), brush, 1)
    const R = 80.0                                     # screen for the label
    shade(Half, Half, R, mixColor(skin.bg, skin.accent, 0.2), skin.bg)
    paint(skin.muted, 0.6)
    for (dx, dy) in [(0.0, 1.0), (0.0, -1.0)]:   # vertical only: long labels reach the sides
      renderTarget.drawLine(D2D1_POINT_2F(x: float32(Half + dx * (R - 12)), y: float32(Half + dy * (R - 12))),
                  D2D1_POINT_2F(x: float32(Half + dx * (R - 3)), y: float32(Half + dy * (R - 3))), brush, 1)
    paint(0, 0.85); renderTarget.drawEllipse(ellipse(Half, Half, R), brush, 3)

proc drawSlot(slotIndex: int, slotGeometry: Slot, glowLevel: float) =
  let (x, y, radius, weight) = slotGeometry
  let disc = ellipse(x, y, radius)
  let lit = max(weight, glowLevel)
  let icon = icons.bitmap(renderTarget, iconKeys[slotIndex])
  var ink = skin.text                                  # letter when there is no icon
  case skin.look
  of lkGlass, lkNeon:
    if skin.look == lkNeon: (paint(skin.bg, 0.75); renderTarget.fillEllipse(disc, brush))   # keep the ring line out of the glass
    paint(cfg.slots[slotIndex].color, min(1.0, (if icon != nil: 0.35 else: 0.55) + 0.45 * weight + 0.3 * glowLevel))
    renderTarget.fillEllipse(disc, brush)
    if skin.look == lkNeon: (paint(skin.rim, 0.45); renderTarget.drawEllipse(disc, brush, 1))
  of lkRail:
    ink = skin.bg
    paint(mixColor(skin.slots[slotIndex mod skin.slots.len], skin.accent, float32 lit)); renderTarget.fillEllipse(disc, brush)
  of lkConsole:                                        # picture tube, bright when focused
    ink = mixColor(skin.text, skin.onTint, float32 weight)
    let focusLevel = float32 weight
    shade(x, y, radius, mixColor(mixColor(skin.bg, skin.accent, 0.2), mixColor(skin.accent, 0xFFF0C8, 0.55), focusLevel),
          mixColor(skin.bg, mixColor(skin.accent, skin.bg, 0.35), focusLevel))
  if skin.look == lkConsole:
    paint(0, 0.85); renderTarget.drawEllipse(disc, brush, 3)
    paint(skin.muted, 0.5); renderTarget.drawEllipse(disc, brush, 1)
  if lit > 0.01:
    paint(skin.accent, lit); renderTarget.drawEllipse(disc, brush, 2)
  if icon != nil:
    let iconHalfSide = radius * 0.68                         # half side of the icon square, stays inside the circle
    let iconBox = rect(x - iconHalfSide, y - iconHalfSide, x + iconHalfSide, y + iconHalfSide)
    if skin.iconTint == 0:
      renderTarget.drawBitmap(icon, iconBox, if skin.look == lkRail: 1'f32 else: float32(0.6 + 0.4 * weight))
    else:                                    # fades to the dark version on the bright tube
      if weight < 1: renderTarget.drawBitmap(icon, iconBox, float32(1 - weight))
      let dark = if weight > 0: icons.bitmap(renderTarget, iconKeys[slotIndex], inverse = true) else: nil
      if dark != nil: renderTarget.drawBitmap(dark, iconBox, weight.float32)
  else:
    paint(ink, 0.6 + 0.4 * weight)
    renderTarget.drawText(letters[slotIndex], letterTextFormat, rect(x - radius, y - radius, x + radius, y + radius), brush)
  if skin.look == lkConsole: scanlines(x, y, radius - 1)

proc drawWheel() =
  renderTarget.setTransform(D2D1_MATRIX_3X2_F(m11: 1, m22: 1))
  renderTarget.clear(D2D1_COLOR_F())                     # fully transparent outside the disc
  drawPanel()
  paint(skin.track); renderTarget.drawEllipse(ellipse(Half, Half, RingR), brush, 2)
  # fixed focus marker at 12 o'clock
  paint(skin.accent, 0.9); renderTarget.drawEllipse(ellipse(Half, Half - RingR, SlotR * 1.2 + 5), brush, 2.5)

  let (slots, order) = layout()
  for slotIndex in order:
    let glowLevel = glow[slotIndex]
    if glowLevel > 0.01:                                   # hover glow: soft accent halo fading outwards
      for haloStep in 1 .. 8:
        let haloFade = 1 - haloStep / 9
        paint(skin.accent, glowLevel * 0.7 * haloFade * haloFade); renderTarget.drawEllipse(ellipse(slots[slotIndex].x, slots[slotIndex].y, slots[slotIndex].radius + 1.6 * haloStep.float), brush, 2.4)
    drawSlot(slotIndex, slots[slotIndex], glowLevel)

  let focusedIndex = order[^1]
  let plain = skin.look == lkGlass
  paint(skin.text, 0.95)
  renderTarget.drawText(if plain: labels[focusedIndex] else: labels[focusedIndex].toUpper, labelTextFormat,
              rect(Half - RingR + SlotR, Half - 20, Half + RingR - SlotR, Half + 20), brush)
  if not plain:
    paint(skin.muted)
    renderTarget.drawText("LAUNCHDAISY", smallTextFormat, rect(Half - 60, Half - 29, Half + 60, Half - 13), brush)
    renderTarget.drawText(if skin.look == lkConsole: "TYRELL CORP" else: $(focusedIndex + 1) & " // " & $slotCount(), smallTextFormat,
                rect(Half - 60, Half + 13, Half + 60, Half + 29), brush)
  if skin.look == lkConsole: scanlines(Half, Half, 79)

proc render() =
  ensureTarget()
  renderTarget.beginDraw()
  drawWheel()
  if icons.onEndDraw(renderTarget.endDraw()): discardTarget()

proc applySkin() =
  skin = Skins[findSkin(cfg.skin)]
  icons.tint = skin.iconTint
  icons.tintDark = skin.onTint
  discardTarget()                                # icon bitmaps carry the old tint
  release labelTextFormat
  release letterTextFormat
  release smallTextFormat
  labelTextFormat = dwriteFactory.createTextFormat(skin.font, skin.labelSize, 600, DWRITE_TEXT_ALIGNMENT_CENTER, skin.condensed)
  letterTextFormat = dwriteFactory.createTextFormat(skin.font, 20, 600, DWRITE_TEXT_ALIGNMENT_CENTER, skin.condensed)
  smallTextFormat = dwriteFactory.createTextFormat(skin.font, 10, 400, DWRITE_TEXT_ALIGNMENT_CENTER, skin.condensed)

# ---------------------------------------------------------------- state machine

proc startTimer() =
  if not overlayController.timerOn: discard clock.tick()
  overlayController.startTimer()

proc stopTimer() = overlayController.stopTimer()

proc setAlpha() = setOverlayAlpha(hwnd, BYTE(alpha * 255))

proc updateHook() =
  ## The hook exists only while needed: thumb-button trigger configured, or wheel visible
  ## (then a click beside the disc closes it; the click itself still reaches the window under the cursor).
  let shown = overlayController.state != osHidden
  let halfSize = sizePx div 2
  setMouseHook(MouseHookCfg(target: hwnd, xButton: hookButton, triggerMsg: WM_APP_TRIGGER,
                            outsideClose: shown, outsideX: windowPosition.x + halfSize, outsideY: windowPosition.y + halfSize, outsideR: halfSize,
                            closeMsg: WM_APP_CLOSE))

proc hide() =
  ShowWindow(hwnd, SW_HIDE)
  spinning = false
  overlayController.state = osHidden
  stopTimer()
  wheelAccum = 0
  velocity = 0
  visiblePosition = targetSlot.float
  mouseIn = false
  hoveredSlot = -1
  for glowLevel in glow.mitems: glowLevel = 0
  updateHook()
  trimWorkingSet()   # trim RAM while idle

proc close() =
  if overlayController.state in {osHidden, osClosing}: return
  if not overlayController.timerOn: discard clock.tick()
  discard overlayController.beginClose()

proc captureBackdrop(x, y: int32) =
  ## Screen behind the wheel, downscaled and blurred. Plain BitBlt/StretchBlt (no CAPTUREBLT)
  ## skips layered windows, so the already shown wheel is not part of its own backdrop.
  backdropSize = max(1, sizePx div BackScale)
  var bitmapInfo = BITMAPINFO(bmiHeader: BITMAPINFOHEADER(biSize: DWORD sizeof(BITMAPINFOHEADER),
    biWidth: int32 backdropSize, biHeight: -int32 backdropSize, biPlanes: 1, biBitCount: 32))
  var bits: pointer
  let screenDc = GetDC(0)
  let memoryDc = CreateCompatibleDC(screenDc)
  let dibBitmap = CreateDIBSection(memoryDc, addr bitmapInfo, DIB_RGB_COLORS, addr bits, 0, 0)
  backdrop.setLen(0)
  if dibBitmap != 0:
    let previousBitmap = SelectObject(memoryDc, dibBitmap)
    SetStretchBltMode(memoryDc, COLORONCOLOR)            # fast; the blur hides the aliasing
    if StretchBlt(memoryDc, 0, 0, int32 backdropSize, int32 backdropSize, screenDc, x, y, sizePx, sizePx, SRCCOPY) != 0:
      backdrop.setLen(backdropSize * backdropSize)
      copyMem(addr backdrop[0], bits, backdrop.len * 4)
      boxBlur(backdrop, backdropSize, backdropSize, BlurRadius)
    SelectObject(memoryDc, previousBitmap)
    DeleteObject(dibBitmap)
  DeleteDC(memoryDc)
  ReleaseDC(0, screenDc)
  discardBackdrop()

proc open() =
  let monitorMetrics = queryMonitorForCursor()
  dpi = monitorMetrics.dpi.UINT
  sizePx = int32(round(2 * Half * dpi.float / 96))
  # centred on the cursor (cursor untouched) or on the work area, clamped to the work area
  let workArea = monitorMetrics.workPx
  let centre = if cfg.openAtCursor: monitorMetrics.cursor
          else: POINT(x: (workArea.left + workArea.right) div 2, y: (workArea.top + workArea.bottom) div 2)
  let (x, y) = (let clamped = clampRectToWork(centre.x - sizePx div 2, centre.y - sizePx div 2, sizePx, sizePx, workArea); (clamped.x, clamped.y))
  alpha = 0
  setAlpha()
  # capture later (first tick): the screen readback costs ~20 ms and would delay the opening
  windowPosition = POINT(x: x, y: y)
  backPending = true
  backdrop.setLen(0)
  discardBackdrop()
  # round region slightly larger than the disc: outside stays click-through, anti-aliased edge intact
  SetWindowRgn(hwnd, CreateEllipticRgn(0, 0, sizePx + 1, sizePx + 1), FALSE)
  SetWindowPos(hwnd, HWND_TOPMOST, x, y, sizePx, sizePx, SWP_SHOWWINDOW)
  render()
  showAndFocus(hwnd)
  spinning = false
  if not overlayController.timerOn: discard clock.tick()
  discard overlayController.beginOpen()
  updateHook()

proc hitSlot(xPx, yPx: int): int =
  ## Slot under the click; else the dialled slot if inside the disc; else -1.
  result = slotAt(xPx, yPx)
  if result < 0 and hypot(xPx.float * 96 / dpi.float - Half, yPx.float * 96 / dpi.float - Half) <= Half:
    result = targetSlot

proc updateHover(): bool =
  ## Recomputes the hovered slot; true if it changed.
  let previousHover = hoveredSlot
  hoveredSlot = if mouseIn and overlayController.state notin {osHidden, osClosing}: slotAt(mouse.x, mouse.y) else: -1
  hoveredSlot != previousHover

proc stepGlow(deltaTime: float): bool =
  ## Eases every slot's glow towards its target; true while any is still moving.
  for slotIndex in 0 ..< glow.len:
    let glowTarget = if slotIndex == hoveredSlot: 1.0 else: 0.0
    glow[slotIndex] = if glowTarget > glow[slotIndex]: min(glowTarget, glow[slotIndex] + deltaTime / GlowTime) else: max(glowTarget, glow[slotIndex] - deltaTime / GlowTime)
    if glow[slotIndex] != glowTarget: result = true

proc warn(text: string) =
  MessageBoxW(0, +$text, L"LaunchDaisy", MB_ICONWARNING or MB_SETFOREGROUND)

proc runSlot(slotIndex: int, verb: LaunchVerb) =
  let slot = cfg.slots[slotIndex]
  let workingDirectory = if slot.workdir.len > 0: slot.workdir
            elif fileExists(slot.target): slot.target.parentDir
            else: ""
  if not executeTarget(hwnd, ResolvedTarget(path: slot.target, args: slot.args, workdir: workingDirectory), verb) and
     GetLastError() != ERROR_CANCELLED:   # UAC prompt declined: no message
    warn("Start fehlgeschlagen:\n" & slot.target)

proc onClick(message: UINT, lParam: LPARAM) =
  if overlayController.state in {osHidden, osClosing}: return            # no double launch while fading out
  let slotIndex = hitSlot(GET_X_LPARAM(lParam), GET_Y_LPARAM(lParam))
  close()
  if slotIndex < 0: return
  case message
  of WM_LBUTTONDOWN: runSlot(slotIndex, lvOpenNormal)
  of WM_MBUTTONDOWN: runSlot(slotIndex, lvRunAsAdmin)
  else: runSlot(slotIndex, lvRevealInExplorer)

# ---------------------------------------------------------------- config, tray, mouse hook

proc applyConfig() =
  ## Startup and "Konfiguration neu laden": slots, icons, hotkey, mouse hook.
  let (loaded, err) = loadConfig()
  if err.len > 0: warn(err)
  cfg = loaded
  applySkin()
  icons.clear()
  labels.setLen(0)
  letters.setLen(0)
  iconKeys.setLen(0)
  for slot in cfg.slots.mitems:
    if slot.target.toLowerAscii.endsWith(".lnk"):
      let resolved = resolveShortcutOrPath(slot.target)
      if resolved.path != slot.target and resolved.path.len > 0:     # config values win over the link's own
        slot.target = resolved.path
        if slot.args.len == 0: slot.args = resolved.args
        if slot.workdir.len == 0: slot.workdir = resolved.workdir
    labels.add slot.label
    letters.add(if slot.label.len > 0: $slot.label.runeAt(0) else: "?")
    iconKeys.add slot.target
  glow = newSeq[float](slotCount())
  targetSlot = min(targetSlot, slotCount() - 1)
  visiblePosition = targetSlot.float

  removeHotkey(hwnd, HotkeyId)
  let parsedHotkey = parseHotkey(cfg.hotkey)
  if parsedHotkey.vk == 0:
    warn("Ungültiger Hotkey \"" & cfg.hotkey & "\" in " & configPath())
  elif not installHotkey(hwnd, HotkeyId, Hotkey(mods: parsedHotkey.mods, vk: parsedHotkey.vk)):   # with keyboard fallback
    warn("Hotkey " & cfg.hotkey & " ist bereits belegt (z. B. von PowerToys Run).\n" &
         "Anderen Hotkey in " & configPath() & " eintragen und über das Tray-Menü neu laden.")

  hookButton = cfg.mouseTrigger
  updateHook()

proc chooseSkin(skinIndex: int) =
  ## Saves the choice in config.json; a broken file is reported and left alone.
  try: saveTextAtomic(configPath(), withSkin(readFile(configPath()), Skins[skinIndex].name))
  except CatchableError as saveError:
    warn("Skin konnte nicht gespeichert werden:\n" & saveError.msg)
    return
  if overlayController.state != osHidden: hide()
  cfg.skin = Skins[skinIndex].name
  applySkin()

proc trayMenu() =
  var items = @[(MenuReload, "Konfiguration neu laden"), (MenuOpenConfig, "Konfiguration öffnen"), (0, "")]
  for skinIndex, skin in Skins: items.add (MenuSkin + skinIndex, "Skin: " & skin.name)
  items.add [(0, ""), (MenuExit, "Beenden")]
  let choice = showMenu(hwnd, items, checked = MenuSkin + findSkin(cfg.skin))
  case choice
  of MenuReload:
    if overlayController.state != osHidden: hide()
    applyConfig()
  of MenuOpenConfig:
    if ShellExecuteW(0, L"open", +$configPath(), nil, nil, SW_SHOWNORMAL) <= 32:   # no .json handler
      ShellExecuteW(0, L"open", L"notepad.exe", +$("\"" & configPath() & "\""), nil, SW_SHOWNORMAL)
  of MenuExit: DestroyWindow(hwnd)
  of MenuSkin .. MenuSkin + Skins.high: chooseSkin(choice - MenuSkin)
  else: discard

proc trigger() =
  case overlayController.state
  of osHidden: open()
  of osClosing: discard
  else: close()

proc tick() =
  let deltaTime = clock.tick().float
  if backPending:
    backPending = false
    captureBackdrop(windowPosition.x, windowPosition.y)
  if overlayController.state == osClosing:
    alpha = max(0.0, alpha - deltaTime / FadeOut)
    if alpha <= 0: hide(); return
  else:
    alpha = min(1.0, alpha + deltaTime / FadeIn)
    if overlayController.state == osOpening and alpha >= 1: overlayController.state = osActive
  if spinning and overlayController.state != osClosing:
    var springState = Spring1D(pos: visiblePosition.float32, vel: velocity.float32, target: targetSlot.float32,
                      omega: float32(Omega * cfg.animationSpeed))
    let arrived = stepRingSpring(springState, slotCount(), deltaTime.float32)
    visiblePosition = springState.pos.float
    velocity = springState.vel.float
    if arrived: spinning = false
    discard updateHover()                          # slots move under a resting cursor
  let glowing = stepGlow(deltaTime)
  setAlpha()
  render()
  if overlayController.state == osActive and not spinning and alpha >= 1 and not glowing: stopTimer()   # idle: 0 % CPU

# ---------------------------------------------------------------- window

proc wndProc(windowHandle: HWND, msg: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_HOTKEY, WM_APP_TRIGGER: trigger()
  of WM_APP_CLOSE: close()
  of WM_TIMER: tick()
  of WM_MOUSEWHEEL:
    if overlayController.state notin {osHidden, osClosing}:
      if applyWheel(wheelAccum, targetSlot, GET_WHEEL_DELTA_WPARAM(wParam).int, slotCount()):
        spinning = true
        startTimer()
  of WM_LBUTTONDOWN, WM_MBUTTONDOWN, WM_RBUTTONDOWN: onClick(msg, lParam)
  of WM_MOUSEMOVE:
    mouse = POINT(x: int32 GET_X_LPARAM(lParam), y: int32 GET_Y_LPARAM(lParam))
    if not mouseIn:
      mouseIn = true
      var trackMouseEvent = TTRACKMOUSEEVENT(cbSize: DWORD sizeof(TTRACKMOUSEEVENT), dwFlags: TME_LEAVE, hwndTrack: windowHandle)
      TrackMouseEvent(addr trackMouseEvent)
    if updateHover(): startTimer()
  of WM_MOUSELEAVE:
    mouseIn = false
    if updateHover(): startTimer()
  of WM_SETCURSOR:
    var cursorPoint: POINT                                  # sent before WM_MOUSEMOVE: use the live position
    GetCursorPos(addr cursorPoint)
    ScreenToClient(windowHandle, addr cursorPoint)
    if LOWORD(lParam) == HTCLIENT and overlayController.state notin {osHidden, osClosing} and slotAt(cursorPoint.x, cursorPoint.y) >= 0:   # hand = clickable
      SetCursor(LoadCursorW(0, IDC_HAND))
      return TRUE
    return DefWindowProcW(windowHandle, msg, wParam, lParam)
  of WM_KEYDOWN:
    if wParam == VK_ESCAPE: close()
  of WM_ACTIVATE:
    if LOWORD(wParam) == WA_INACTIVE: close()
  of WM_KILLFOCUS: close()
  of WM_DPICHANGED: discard        # size/position are set explicitly in open()
  of WM_ERASEBKGND: return 1
  of WM_PAINT:
    ValidateRect(windowHandle, nil)
    if overlayController.state != osHidden: render()
  of WM_APP_TRAY:
    if LOWORD(lParam) in [WORD WM_RBUTTONUP, WM_LBUTTONUP]: trayMenu()
  of WM_DESTROY:
    trayIcon.remove()
    clearMouseHook()
    PostQuitMessage(0)
  else:
    if not trayIcon.onTaskbarCreated(msg):   # explorer restarted: icon re-added
      return DefWindowProcW(windowHandle, msg, wParam, lParam)
  0

proc main() =
  enablePerMonitorDpiV2()
  clock = initClock()
  # single instance: a second start would only fail on the hotkey
  if not acquireSingleInstance("LaunchDaisy.SingleInstance"):
    warn("LaunchDaisy läuft bereits (Tray-Icon).")
    return
  initCom()
  icons = initIconCache()
  factory = createD2DFactory()
  dwriteFactory = createDWriteFactory()

  let moduleHandle = GetModuleHandleW(nil)
  hwnd = createOverlayWindow(moduleHandle, L"LaunchDaisy", wndProc)
  overlayController = initController(hwnd, 1, USER_TIMER_MINIMUM)
  doAssert hwnd != 0
  enablePerPixelAlpha(hwnd)                        # per-pixel alpha of the render target (soft edges)
  # IDI_APP_ICON (assets/app.rc) at small-icon size: picks the 16/24 px tray frames
  trayIcon = initTray(hwnd, WM_APP_TRAY, "LaunchDaisy", appIcon())
  trayIcon.add()
  applyConfig()
  trimWorkingSet()
  var message: MSG
  while GetMessageW(addr message, 0, 0, 0) > 0:
    TranslateMessage(addr message)
    DispatchMessageW(addr message)

when isMainModule: main()
