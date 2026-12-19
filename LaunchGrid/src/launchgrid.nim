## Meilenstein 1: Overlay, Direct2D-Raster, Tray, Hotkey (Alt+Leertaste).
## Direct2D/DirectWrite have no winim binding -> minimal vtable calls.
import winim/lean
import winim/inc/shellapi
import std/os
import std/strutils
from std/unicode import toUpper
import std/[math, times]
import layout, config, d2d, settings, tiledit, shell, icons, hooks, theme, shadow, popup, skin
import ../../core/dpi_window
import ../../core/tray
from ../../core/config_util import appDataConfigPath
from ../../core/state_machine import trimWorkingSet

const
  WmTray = WM_APP + 1
  IdHotkey = 1
  IdQuit = 100
proc msgFilter(windowHandle: HWND, message: UINT, action: DWORD, filterStruct: pointer): WINBOOL
  {.stdcall, dynlib: "user32", importc: "ChangeWindowMessageFilterEx".}


const
  FadeMs = 140   # Dauer Ein-/Ausblenden
  SparkMs = 300  # fade-out with the launch effect
  Palette = [0x5E81AC, 0x88C0D0, 0xA3BE8C, 0xEBCB8B, 0xD08770, 0xB48EAD, 0xBF616A, 0x81A1C1, 0x8FBCBB]


var
  hwnd: HWND
  renderTarget, brush, nameFormat, badgeFormat, initialFormat, leftFormat, titleFormat, headFormat, labelFormat, smallFormat: pointer
  edgeBrush, glassBrush, coreBrush: pointer   # gradients of the skin, bound to the render target
  outline, innerLine: pointer                 # outline for cut corners (nil = rounded rectangle)
  plateBrush, screenBrush, litBrush: pointer  # console: metal plates, dark and bright picture tube (nil = other skin)
  elbowTop, elbowBottom: pointer                 # elbows of the side rail (nil = skin without a rail)
  decoKey: (int, int, int, bool, int)         # size, DPI, theme and page count the gradients and outline were built for
  showHelp: bool     # key overview on top of the tiles
  lastPage, lastSlot = -1   # tile launched last (in memory only)
  dragFrom = -1      # tile the left mouse button was pressed on (click or reorder)
  moving: bool       # long click recognised: the tile is being moved (cursor = cross)
  dragX, dragY, grabDx, grabDy: int   # pointer while moving, grab point relative to the tile
  dragPage: int      # page of the tile being moved (the target may be on another page)
  dotHover = -1      # page dot the pointer is lingering over while moving
  dropSlot = -1      # tile under a file drag from another window (feedback)
  highlight: array[MaxSlots, float32]   # highlight per tile 0..1, follows the focus smoothly (timer 9)
  fadeDir: int       # fade in/out (timer 10): 1 = in, -1 = out, 0 = idle
  fadeStart: DWORD
  fadeMs = FadeMs
  sparkSlot = -1     # tile that was launched and sprays sparks while fading out
  tipHover, tipSlot = -1   # tile under the mouse / tile whose tooltip is currently visible
  tipX, tipY: int    # mouse position (client) when the tooltip appeared
  curDpi = 96
  page = 0
  focus = 0
  cfg: Config
  grid = DefaultGrid   # derived from cfg (applyConfig)
  cfgPath: string
  skinTime: Time     # modification time of the active skin file; if it differs, showOverlay reloads
  skinError: string
  hotkeyOk = true
  panelAlpha = 1'f32     # opacity of the panel (glass effect: < 1, background shows through)
  shadowWindow: HWND

template cAccent: int = accentColor(cfg.accent)

proc keys(): string = keyChars(grid, cfg.numpad)

proc isMissing(path: string): bool =
  ## Target not found. URIs such as "ms-settings:" never have an icon and do not count as missing.
  path.len > 0 and path.find(':') <= 1 and getIcon(renderTarget, path) == nil

proc makeTarget() =
  if renderTarget != nil: return
  let (width, height) = winSize(grid, curDpi)
  (renderTarget, brush) = makeHwndTarget(hwnd, width, height, true)   # with alpha: soft corners, translucent panel

proc dropDeco() =
  release edgeBrush; release glassBrush; release coreBrush
  release plateBrush; release screenBrush; release litBrush
  release outline; release innerLine; release elbowTop; release elbowBottom

proc dropTarget() =
  dropDeco(); release brush; release renderTarget

proc makeDeco(width, height: int) =
  ## Build the skin's gradients and outline for the current size.
  let designKey = (width, height, curDpi, dark, cfg.pages.len)
  if edgeBrush != nil and designKey == decoKey: return
  dropDeco()
  decoKey = designKey
  let (floatWidth, floatHeight) = (float32 width, float32 height)
  edgeBrush = makeLinear(renderTarget, 0, floatHeight * 0.4, floatWidth, floatHeight * 0.6, [GradStop(pos: 0, color: col(CEdge1)), GradStop(pos: 0.5, color: col(CEdge1)),
                                                        GradStop(pos: 0.75, color: col(CEdge2)), GradStop(pos: 1, color: col(CEdge3))])
  glassBrush = makeLinear(renderTarget, 0, 0, floatWidth, floatHeight, [GradStop(pos: 0, color: col(CGlass1)), GradStop(pos: 0.5, color: col(CBg)), GradStop(pos: 1, color: col(CGlass2))])
  coreBrush = makeRadial(renderTarget, floatWidth / 2, floatHeight / 2, min(floatWidth, floatHeight) * 0.5, [GradStop(pos: 0, color: col(CEdge1, 0.5)), GradStop(pos: 0.45, color: col(CEdge2, 0.2)),
                                                              GradStop(pos: 1, color: col(CEdge2, 0))])
  if look.cut:
    let dpiScale = float32(curDpi) / 96
    let (margin, cornerSize, notchSize) = (float32(look.margin) * dpiScale + 0.5, float32(look.corner) * dpiScale, float32(look.notch) * dpiScale)
    outline = makePolygon(cutOutline(margin, margin, floatWidth - margin, floatHeight - margin, cornerSize, notchSize))
    let innerInset = margin + 5 * dpiScale
    innerLine = makePolygon(cutOutline(innerInset, innerInset, floatWidth - innerInset, floatHeight - innerInset, max(0, cornerSize - 3 * dpiScale), notchSize))
  if look.console:   # in the unit square, placeBrush maps them onto the plates and tiles
    plateBrush = makeLinear(renderTarget, 0, 0, 0, 1, [GradStop(pos: 0, color: col(CGlass1)), GradStop(pos: 1, color: col(CGlass2))])
    screenBrush = makeRadial(renderTarget, 0.5, 0.5, 0.72, [GradStop(pos: 0, color: col(mixColor(CTile, CHover, 0.16))), GradStop(pos: 1, color: col(CTile))])
    litBrush = makeRadial(renderTarget, 0.5, 0.5, 0.72, [GradStop(pos: 0, color: col(mixColor(CHover, 0xFFF0C8, 0.55))), GradStop(pos: 0.6, color: col(CHover)),
                                              GradStop(pos: 1, color: col(mixColor(CHover, CTile, 0.6)))])
  if look.rail:
    let dpiScale = float32(curDpi) / 96
    let railInset = float32(sc(grid.margin + BotPad, curDpi))
    let (tileLeftX, railGap) = (float32(tileRect(grid, 0, curDpi).l), float32(sc(RailGap, curDpi)))
    let (first, last) = (railSeg(grid, 0, curDpi), railSeg(grid, cfg.pages.len, curDpi))
    let corner = max(0, float32(look.corner) * dpiScale - 4 * dpiScale)
    elbowTop = makePolygon(elbow(railInset, railInset, tileLeftX - 6 * dpiScale, float32(first.t) - railGap, RailW * dpiScale, HeadH * dpiScale, corner, 12 * dpiScale))
    elbowBottom = makePolygon(elbow(railInset, floatHeight - railInset, tileLeftX - 6 * dpiScale, float32(last.b) + railGap, RailW * dpiScale, FootH * dpiScale, corner, 12 * dpiScale))

proc makeFormats() =
  release nameFormat; release badgeFormat; release initialFormat; release leftFormat; release titleFormat
  release headFormat; release labelFormat; release smallFormat
  nameFormat = makeFmt(float32 sc(12, curDpi), 400, true)
  badgeFormat = makeFmt(float32 sc(10, curDpi), 600, true)
  initialFormat = makeFmt(float32 sc(22, curDpi), 600, true)
  leftFormat = makeFmt(float32 sc(12, curDpi), 400, true, 0)
  titleFormat = makeFmt(float32 sc(12, curDpi), 700, true, 1)
  let alignment = if look.console: 2'i32 else: 0'i32
  headFormat = makeFmt(float32 sc(17, curDpi), 700, true, alignment)
  labelFormat = makeFmt(float32 sc(13, curDpi), 700, true, alignment)
  smallFormat = makeFmt(float32 sc(10, curDpi), 400, true, alignment)

proc fadeP(): float32 = float32(GetTickCount() - fadeStart) / float32(fadeMs)

proc noise(index: int, salt: float32): float32 =
  ## Fixed pseudo-random 0..1 per index: sparks without stored state.
  let raw = sin(float32(index) * 12.9898 + salt * 78.233) * 43758.547
  raw - floor(raw)

proc fade(): float32 =
  ## Current opacity of the overlay (1 = fully visible at rest).
  if fadeDir == 0: 1'f32 else: fadeCurve(fadeP(), fadeDir == 1)

proc paint() =
  makeTarget()
  if nameFormat == nil: makeFormats()
  if renderTarget == nil or nameFormat == nil or badgeFormat == nil or initialFormat == nil or leftFormat == nil or titleFormat == nil or
    headFormat == nil or labelFormat == nil or smallFormat == nil: return
  let dpi = curDpi
  template scaled(value: int): float32 = float32 sc(value, dpi)
  let tileCornerRadius = float32(look.tileRadius) * float32(dpi) / 96
  let fadeAlpha = fade()   # fade in/out: affects everything drawn
  proc fill(colorValue: int, alpha = 1'f32) =
    var fillColor = col(colorValue, alpha * fadeAlpha)
    setColor(brush, fillColor)
  var clearColor = col(CBg, 0)   # transparent; the rounded panel provides the coverage
  let tileAlpha = (if panelAlpha < 1: 0.85'f32 else: 1'f32) * float32(look.tileOpacity)
  proc tileColor(tileIndex: int): int = (if look.tileColors.len > 0: int look.tileColors[tileIndex mod look.tileColors.len] else: CTile)
  let onTile = if look.tileColors.len > 0: int look.onTile else: CText
  let onTileMuted = if look.tileColors.len > 0: onTile else: CMuted
  proc content(pageIndex, tileIndex: int, tileLeft, tileTop, tileRight, tileBottom: float32, contentAlpha = 1'f32) =
    ## Icon and name of a tile; contentAlpha = opacity (floating tile while moving).
    let tile = cfg.pages[pageIndex].tiles[tileIndex]
    let name = tile.name
    if name.len == 0: return
    let railLabel = look.rail and not cfg.hideLabels   # name and target bottom left, icon top right next to the launch key
    let lit = if not look.console: 0'f32 elif contentAlpha < 1: 1'f32 else: highlight[tileIndex]   # bright picture tube (contentAlpha < 1: floating tile)
    let onTile = if look.console: mixColor(CText, int look.onTile, lit) else: onTile
    let onTileMuted = if look.console: onTile else: onTileMuted
    let iconCenterX = if railLabel: tileRight - scaled(32) else: (tileLeft + tileRight) / 2
    let iconTopY = if cfg.hideLabels: (tileTop + tileBottom) / 2 - scaled(24) elif railLabel: tileTop + scaled(6) elif look.console: tileTop + scaled(9) else: tileTop + scaled(14)   # ohne Beschriftung mittig
    let iconHalfSize = if look.console and not cfg.hideLabels: min(scaled(24), (tileBottom - tileTop - scaled(47)) / 2) else: scaled(24)   # low tile: leave room for the name
    var iconRect = RRect(rc: RectF(l: iconCenterX - iconHalfSize, t: iconTopY, r: iconCenterX + iconHalfSize, b: iconTopY + 2 * iconHalfSize), rx: scaled(10), ry: scaled(10))
    let path = tile.path
    let iconBitmapPtr = getIcon(renderTarget, path)
    let gone = isMissing(path)
    if iconBitmapPtr != nil:
      if look.iconTint == 0 or lit < 1: drawBitmap(renderTarget, iconBitmapPtr, iconRect.rc, contentAlpha * fadeAlpha * (if look.iconTint == 0: 1'f32 else: 1 - lit))
      if look.iconTint != 0 and lit > 0:
        let darkIcon = getIcon(renderTarget, path, true)
        if darkIcon != nil: drawBitmap(renderTarget, darkIcon, iconRect.rc, contentAlpha * fadeAlpha * lit)
    elif gone:   # target missing: grey placeholder with "!"
      fill(CHover, contentAlpha); fillRR(renderTarget, iconRect, brush)
      fill(CMuted, contentAlpha); drawText(renderTarget, "!", initialFormat, iconRect.rc, brush)
    else:   # no icon found (e.g. ms-settings:): coloured placeholder with the initial letter
      fill(if look.iconTint != 0: mixColor(int look.iconTint, int look.onTile, lit) else: Palette[(tileIndex + pageIndex * 3) mod Palette.len], contentAlpha)
      fillRR(renderTarget, iconRect, brush)
      fill(if lit > 0.5: CHover else: CBg, contentAlpha); drawText(renderTarget, $name[0], initialFormat, iconRect.rc, brush)
    if tile.admin:   # shield bottom right of the icon: launches as administrator
      let shieldBitmap = getShield(renderTarget)
      if shieldBitmap != nil:
        var shieldRect = RectF(l: iconRect.rc.r - scaled(14), t: iconRect.rc.b - scaled(14), r: iconRect.rc.r + scaled(2), b: iconRect.rc.b + scaled(2))
        drawBitmap(renderTarget, shieldBitmap, shieldRect, contentAlpha * fadeAlpha)
    if look.console and lit > 0:   # target marks around the icon
      let (markLeft, markTop, markRight, markBottom, markLength) = (iconRect.rc.l - scaled(5), iconRect.rc.t - scaled(3), iconRect.rc.r + scaled(5), iconRect.rc.b + scaled(3), scaled(8))
      fill(int look.onTile, contentAlpha * lit)
      for (x, stepX) in [(markLeft, markLength), (markRight, -markLength)]:
        for (y, stepY) in [(markTop, markLength), (markBottom, -markLength)]:
          drawLine(renderTarget, x, y, x + stepX, y, brush, scaled(1)); drawLine(renderTarget, x, y, x, y + stepY, brush, scaled(1))
    if cfg.hideLabels: return
    if look.console:
      proc fit(text: string, textFormat: pointer): string = ellipsize(text, max(4, int((tileRight - tileLeft - scaled(10)) / max(1, textWidth("W", textFormat)))))
      var nameRect = RectF(l: tileLeft, t: tileBottom - scaled(36), r: tileRight, b: tileBottom - scaled(19))
      var pathRect = RectF(l: tileLeft, t: tileBottom - scaled(21), r: tileRight, b: tileBottom - scaled(8))
      fill(onTile, contentAlpha * (if gone: 0.6 else: 1)); drawText(renderTarget, fit(name.toUpper, labelFormat), labelFormat, nameRect, brush)
      fill(onTile, contentAlpha * 0.75); drawText(renderTarget, fit(path.extractFilename.toUpper, smallFormat), smallFormat, pathRect, brush)
      return
    if railLabel:
      var nameRect = RectF(l: tileLeft + scaled(7), t: tileBottom - scaled(33), r: tileRight - scaled(4), b: tileBottom - scaled(16))
      var pathRect = RectF(l: tileLeft + scaled(7), t: tileBottom - scaled(18), r: tileRight - scaled(4), b: tileBottom - scaled(5))
      fill(onTile, contentAlpha * (if gone: 0.6 else: 1))
      drawText(renderTarget, ellipsize(name.toUpper), labelFormat, nameRect, brush)
      drawText(renderTarget, ellipsize(path.extractFilename.toUpper, 18), smallFormat, pathRect, brush)
      return
    var textRect = RectF(l: tileLeft + scaled(4), t: tileBottom - scaled(28), r: tileRight - scaled(4), b: tileBottom - scaled(6))
    fill(if gone: onTileMuted else: onTile, contentAlpha); drawText(renderTarget, ellipsize(name), nameFormat, textRect, brush)
  beginDraw(renderTarget)
  clear(renderTarget, clearColor)
  block:
    let (windowWidthPx, windowHeightPx) = winSize(grid, dpi)
    setScale(renderTarget, 0.96 + 0.04 * fadeAlpha, float32(windowWidthPx) / 2, float32(windowHeightPx) / 2)   # slight zoom-in while fading in
  let (windowWidth, windowHeight) = winSize(grid, dpi)
  makeDeco(windowWidth, windowHeight)
  let panelMargin = scaled(grid.margin)
  let corner = float32(look.corner) * float32(dpi) / 96
  var panel = RRect(rc: RectF(l: panelMargin + 0.5, t: panelMargin + 0.5, r: float32(windowWidth) - panelMargin - 0.5, b: float32(windowHeight) - panelMargin - 0.5), rx: corner, ry: corner)
  proc stroke(strokeBrush: pointer, strokeWidth: float32) = (if outline != nil: drawGeo(renderTarget, outline, strokeBrush, strokeWidth) else: drawRR(renderTarget, panel, strokeBrush, strokeWidth))
  block:
    var fillBrush = brush
    if CGlass1 == CBg and CGlass2 == CBg or glassBrush == nil: fill(CBg, panelAlpha)
    else: (fillBrush = glassBrush; setOpacity(fillBrush, panelAlpha * fadeAlpha))
    if outline != nil: fillGeo(renderTarget, outline, fillBrush) else: fillRR(renderTarget, panel, fillBrush)
  if look.lines:   # fine grid; the distance to the frame keeps it out of the cut corners
    let gridInset = panelMargin + max(scaled(12), corner / 2 + 1)
    fill(CEdge1, 0.07)
    var x = gridInset
    while x <= float32(windowWidth) - gridInset: (drawLine(renderTarget, x, gridInset, x, float32(windowHeight) - gridInset, brush, 1); x += scaled(24))
    var y = gridInset
    while y <= float32(windowHeight) - gridInset: (drawLine(renderTarget, gridInset, y, float32(windowWidth) - gridInset, y, brush, 1); y += scaled(24))
  if look.core and coreBrush != nil:
    setOpacity(coreBrush, fadeAlpha)
    fillEllipse(renderTarget, float32(windowWidth) / 2, float32(windowHeight) / 2, float32(min(windowWidth, windowHeight)) / 2 - panelMargin, coreBrush)
  proc paintRail() =
    ## Side rail (segments = pages), header bar with page name and hotkey, footer bar with key hint.
    let railInset = panelMargin + scaled(BotPad)
    let segmentGap = scaled(RailGap)
    let contentLeftX = float32 tileRect(grid, 0, dpi).l
    let right = float32(windowWidth) - panelMargin - scaled(Pad)
    proc bar(barLeft, barTop, barRight, barBottom: float32, barColor: int) =
      var barRect = RRect(rc: RectF(l: barLeft, t: barTop, r: barRight, b: barBottom))
      fill(barColor); fillRR(renderTarget, barRect, brush)
    proc tail(barLeft, barTop, barBottom: float32) =   # bar from `barLeft`, two colour fields and a round end up to the right edge
      let capLeft = right - scaled(14)
      let segmentWidth = scaled(12)
      bar(barLeft, barTop, capLeft - 2 * (segmentWidth + segmentGap) - segmentGap, barBottom, CEdge1)
      bar(capLeft - 2 * (segmentWidth + segmentGap), barTop, capLeft - segmentWidth - 2 * segmentGap, barBottom, CEdge2)
      bar(capLeft - segmentWidth - segmentGap, barTop, capLeft - segmentGap, barBottom, CEdge3)
      var capRect = RRect(rc: RectF(l: capLeft, t: barTop, r: right, b: barBottom), rx: scaled(7), ry: scaled(7))
      fill(CEdge1); fillRR(renderTarget, capRect, brush)
      bar(capLeft, barTop, capLeft + scaled(7), barBottom, CEdge1)
    if elbowTop != nil: (fill(CEdge1); fillGeo(renderTarget, elbowTop, brush))
    if elbowBottom != nil: (fill(CEdge1); fillGeo(renderTarget, elbowBottom, brush))
    for pageIndex in 0 .. cfg.pages.len:   # the last segment is decoration only
      let segmentBounds = railSeg(grid, pageIndex, dpi)
      let isRealPage = pageIndex < cfg.pages.len
      bar(float32 segmentBounds.l, float32 segmentBounds.t, float32 segmentBounds.r, float32 segmentBounds.b,
          if isRealPage and pageIndex == page: cAccent elif isRealPage: mixColor(CBg, tileColor(pageIndex), 0.75) else: CEdge2)
      if isRealPage:
        var labelRect = RectF(l: float32(segmentBounds.l) + scaled(4), t: float32 segmentBounds.t, r: float32(segmentBounds.r) - scaled(6), b: float32 segmentBounds.b)
        fill(onTile); drawText(renderTarget, ellipsize(cfg.pages[pageIndex].name.toUpper, 10), titleFormat, labelRect, brush)
    let head = "LAUNCHGRID // " & ellipsize(cfg.pages[page].name.toUpper, 10)
    var headRect = RectF(l: contentLeftX, t: railInset - scaled(2), r: right, b: railInset + scaled(18))
    var hotkeyRect = RectF(l: contentLeftX, t: railInset + scaled(17), r: right, b: railInset + scaled(HeadH))
    fill(CText); drawText(renderTarget, head, headFormat, headRect, brush)
    fill(CMuted); drawText(renderTarget, "HOTKEY: " & cfg.hotkey.toUpper, smallFormat, hotkeyRect, brush)
    tail(contentLeftX + textWidth(head, headFormat) + scaled(8), railInset, railInset + scaled(HeadH))
    const Hint = "? HILFE // F2 EINSTELLUNGEN"
    let footerY = float32(windowHeight) - railInset
    var footerRect = RectF(l: contentLeftX, t: footerY - scaled(FootH), r: right, b: footerY)
    fill(CText); drawText(renderTarget, Hint, smallFormat, footerRect, brush)
    tail(contentLeftX + textWidth(Hint, smallFormat) + scaled(8), footerY - scaled(FootH), footerY)
  proc plate(leftEdge, topEdge, rightEdge, bottomEdge: float32) =
    ## Metal plate with a light edge on top, a shadow edge and four screws.
    var plateRect = RRect(rc: RectF(l: leftEdge, t: topEdge, r: rightEdge, b: bottomEdge), rx: scaled(4), ry: scaled(4))
    placeBrush(plateBrush, leftEdge, topEdge, rightEdge - leftEdge, bottomEdge - topEdge); setOpacity(plateBrush, panelAlpha * fadeAlpha)
    fillRR(renderTarget, plateRect, plateBrush)
    fill(0, 0.7); drawRR(renderTarget, plateRect, brush, scaled(1))
    fill(0xFFFFFF, 0.13); drawLine(renderTarget, leftEdge + scaled(4), topEdge + scaled(1), rightEdge - scaled(4), topEdge + scaled(1), brush, scaled(1))
    for x in [leftEdge + scaled(5), rightEdge - scaled(5)]:
      for y in [topEdge + scaled(5), bottomEdge - scaled(5)]:
        fill(0, 0.75); fillEllipse(renderTarget, x, y, scaled(2), brush)
        fill(0xFFFFFF, 0.2); drawLine(renderTarget, x - scaled(1), y - scaled(1), x + scaled(1), y + scaled(1), brush, 1)
  proc screen(tileIndex: int, tileLeft, tileTop, tileRight, tileBottom: float32, empty: bool) =
    ## Picture tube: gradient, scan lines and dark border; bright when the tile has focus.
    var screenRect = RRect(rc: RectF(l: tileLeft, t: tileTop, r: tileRight, b: tileBottom), rx: tileCornerRadius, ry: tileCornerRadius)
    fill(0); fillRR(renderTarget, screenRect, brush)
    for (gradientBrush, gradientOpacity) in [(screenBrush, if empty: 0.6'f32 else: 1'f32), (litBrush, highlight[tileIndex] * (if empty: 0.35'f32 else: 1'f32))]:
      if gradientBrush != nil and gradientOpacity > 0:
        placeBrush(gradientBrush, tileLeft, tileTop, tileRight - tileLeft, tileBottom - tileTop); setOpacity(gradientBrush, gradientOpacity * fadeAlpha); fillRR(renderTarget, screenRect, gradientBrush)
    fill(0, 0.2)
    var y = tileTop + scaled(2)
    while y < tileBottom - scaled(1):   # correspondingly shorter in the rounded corners
      let cornerInset = max(0, tileCornerRadius - min(y - tileTop, tileBottom - y))
      let lineInset = tileCornerRadius - sqrt(max(0, tileCornerRadius * tileCornerRadius - cornerInset * cornerInset)) + 1
      drawLine(renderTarget, tileLeft + lineInset, y, tileRight - lineInset, y, brush, scaled(1)); y += scaled(3)
    fill(0, 0.85); drawRR(renderTarget, screenRect, brush, scaled(2))
    fill(mixColor(CMuted, CHover, highlight[tileIndex]), 0.3 + 0.5 * highlight[tileIndex]); drawRR(renderTarget, screenRect, brush, 1)
  proc paintConsole() =
    ## Header plate, plates behind the tiles and footer plate (carrying page name, page dots, key hint).
    let (plateInset, tileGap) = (panelMargin + scaled(8), max(scaled(grid.gap) / 2 - 0.5, 0))
    let (first, last) = (tileRect(grid, 0, dpi), tileRect(grid, grid.slots - 1, dpi))
    let right = float32(windowWidth) - plateInset
    let headBottom = float32(first.t) - scaled(6)
    plate(plateInset, plateInset, right, headBottom)
    for tileIndex in 0 ..< grid.slots:
      let tileBounds = tileRect(grid, tileIndex, dpi)
      plate(if tileBounds.l == first.l: plateInset else: float32(tileBounds.l) - tileGap, if tileBounds.t == first.t: headBottom + scaled(1) else: float32(tileBounds.t) - tileGap,
            if tileBounds.r == last.r: right else: float32(tileBounds.r) + tileGap, if tileBounds.b == last.b: float32(tileBounds.b) + scaled(4) else: float32(tileBounds.b) + tileGap)
    plate(plateInset, float32(last.b) + scaled(5), right, float32(windowHeight) - plateInset)
    let head = "LAUNCHGRID // " & ellipsize(cfg.pages[page].name.toUpper, 10)
    var headRect = RectF(l: plateInset, t: plateInset + scaled(3), r: right, b: plateInset + scaled(24))
    var hotkeyRect = RectF(l: plateInset, t: plateInset + scaled(23), r: right, b: headBottom - scaled(3))
    fill(CText); drawText(renderTarget, head, headFormat, headRect, brush)
    fill(CMuted)
    drawText(renderTarget, (if look.subtitle.len > 0: look.subtitle & " • " else: "") & cfg.hotkey.toUpper, smallFormat, hotkeyRect, brush)
    if textWidth(head, headFormat) + scaled(84) < right - plateInset:   # crosshairs only if there is room next to the title
      let y = (plateInset + headBottom) / 2
      for x in [plateInset + scaled(22), right - scaled(22)]:
        fill(CMuted, 0.7)
        drawLine(renderTarget, x - scaled(8), y, x + scaled(8), y, brush, 1); drawLine(renderTarget, x, y - scaled(8), x, y + scaled(8), brush, 1)
        var crosshairRect = RRect(rc: RectF(l: x - scaled(4), t: y - scaled(4), r: x + scaled(4), b: y + scaled(4)), rx: scaled(4), ry: scaled(4))
        drawRR(renderTarget, crosshairRect, brush, 1)
  if look.console and plateBrush != nil: paintConsole()
  for tileIndex in 0 ..< grid.slots:
    let tileBounds = tileRect(grid, tileIndex, dpi)
    let (tileLeft, tileTop, tileRight, tileBottom) = (float32 tileBounds.l, float32 tileBounds.t, float32 tileBounds.r, float32 tileBounds.b)
    var roundedTile = RRect(rc: RectF(l: tileLeft, t: tileTop, r: tileRight, b: tileBottom), rx: tileCornerRadius, ry: tileCornerRadius)
    let empty = cfg.pages[page].tiles[tileIndex].path.len == 0
    if look.console: screen(tileIndex, tileLeft, tileTop, tileRight, tileBottom, empty)
    else:
      fill(mixColor(tileColor(tileIndex), CHover, highlight[tileIndex]), tileAlpha * (if empty: 0.45 else: 1))   # empty tile toned down
      fillRR(renderTarget, roundedTile, brush)
    if empty and not (moving and tileIndex == dragFrom and page == dragPage):
      fill(onTileMuted, 0.55); drawText(renderTarget, "+", initialFormat, roundedTile.rc, brush)
    if look.tileBorder:
      var borderRect = RRect(rc: RectF(l: tileLeft + 0.5, t: tileTop + 0.5, r: tileRight - 0.5, b: tileBottom - 0.5), rx: tileCornerRadius, ry: tileCornerRadius)
      fill(mixColor(CMuted, cAccent, highlight[tileIndex]), 0.3 + 0.7 * highlight[tileIndex]); drawRR(renderTarget, borderRect, brush, 1)
    if highlight[tileIndex] > 0 and not cfg.glow:   # with glow only the glow shows the focus
      roundedTile.rc = RectF(l: roundedTile.rc.l + 0.5, t: roundedTile.rc.t + 0.5, r: roundedTile.rc.r - 0.5, b: roundedTile.rc.b - 0.5)
      fill(cAccent, highlight[tileIndex]); drawRR(renderTarget, roundedTile, brush, scaled(1))
    # Tastatur-Badge 18x18 oben links
    if not cfg.hideKeys:
      var badgeRect = RRect(rc: RectF(l: tileLeft + scaled(6), t: tileTop + scaled(6), r: tileLeft + scaled(24), b: tileTop + scaled(24)), rx: scaled(4), ry: scaled(4))
      if look.brackets:
        badgeRect.rc.r = tileLeft + scaled(34)
        if look.console: badgeRect.rc = RectF(l: tileLeft + scaled(8), t: tileTop + scaled(7), r: tileLeft + scaled(32), b: tileTop + scaled(23))   # frei vom runden Rand
        fill(if look.console: mixColor(CText, int look.onTile, if empty: 0'f32 else: highlight[tileIndex]) elif look.tileColors.len > 0: onTile else: cAccent)
        drawText(renderTarget, "[" & $keys()[tileIndex] & "]", (if look.rail: labelFormat else: badgeFormat), badgeRect.rc, brush)
      else:
        fill(onTileMuted); drawText(renderTarget, $keys()[tileIndex], badgeFormat, badgeRect.rc, brush)   # subtle, without a box
    if not (moving and tileIndex == dragFrom and page == dragPage): content(page, tileIndex, tileLeft, tileTop, tileRight, tileBottom)   # the origin stays empty while moving
  if dropSlot in 0 ..< grid.slots:   # a file is being dragged over the tile
    let tileBounds = tileRect(grid, dropSlot, dpi)
    var dropRect = RRect(rc: RectF(l: float32(tileBounds.l) + 1, t: float32(tileBounds.t) + 1, r: float32(tileBounds.r) - 1, b: float32(tileBounds.b) - 1), rx: tileCornerRadius, ry: tileCornerRadius)
    if cfg.pages[page].tiles[dropSlot].locked:
      fill(CBg, 0.8); fillRR(renderTarget, dropRect, brush)
      fill(CMuted); drawRR(renderTarget, dropRect, brush, scaled(2))
      drawText(renderTarget, "Geschützt", nameFormat, dropRect.rc, brush)
    else:
      fill(cAccent, 0.22); fillRR(renderTarget, dropRect, brush)
      fill(cAccent); drawRR(renderTarget, dropRect, brush, scaled(2))
  for glowIndex in 0 ..< (if cfg.glow: grid.slots else: 0):   # soft accent glow, fades with the highlight
    if highlight[glowIndex] <= 0: continue
    let tileBounds = tileRect(grid, glowIndex, dpi)
    for ringIndex in 1 .. 3:
      let ringOffset = scaled(2 * ringIndex)
      var glowRect = RRect(rc: RectF(l: float32(tileBounds.l) - ringOffset, t: float32(tileBounds.t) - ringOffset, r: float32(tileBounds.r) + ringOffset, b: float32(tileBounds.b) + ringOffset), rx: tileCornerRadius + ringOffset, ry: tileCornerRadius + ringOffset)
      fill(if look.rail or look.console: CHover else: cAccent, highlight[glowIndex] * 0.32 / float32 ringIndex); drawRR(renderTarget, glowRect, brush, scaled(2))
  # Seiten-Indikator
  let pageCount = cfg.pages.len
  let dotsCenterY = float32 dotsY(grid, dpi)
  if look.rail: paintRail()
  else:
    for dotIndex in 0 ..< pageCount:
      fill(if dotIndex == page: cAccent elif look.console: mixColor(CBg, CMuted, 0.5) else: CHover)
      fillEllipse(renderTarget, float32(windowWidth) / 2 + (float32(dotIndex) - float32(pageCount - 1) / 2) * scaled(14), dotsCenterY, scaled(3), brush)
  block:
    var pageNameRect = RectF(l: panelMargin + scaled(16), t: dotsCenterY - scaled(10), r: float32(windowWidth) / 2 - scaled(30), b: dotsCenterY + scaled(10))
    if not look.rail: (fill(CMuted); drawText(renderTarget, ellipsize(cfg.pages[page].name, 10), leftFormat, pageNameRect, brush))
    if look.console:
      const Hint = "? HILFE • F2 SETUP"
      let hintRight = float32(windowWidth) - panelMargin - scaled(18)
      var hintRect = RectF(l: hintRight - textWidth(Hint, smallFormat) - 2, t: dotsCenterY - scaled(10), r: hintRight, b: dotsCenterY + scaled(10))
      fill(CMuted); drawText(renderTarget, Hint, smallFormat, hintRect, brush)
    if look.title:
      var titleRect = RectF(l: float32(windowWidth) / 2 + scaled(30), t: dotsCenterY - scaled(10), r: float32(windowWidth) - panelMargin - scaled(18), b: dotsCenterY + scaled(10))
      fill(mixColor(cAccent, CText, 0.4)); drawText(renderTarget, "LAUNCHGRID", titleFormat, titleRect, brush)
    if showHelp:
      let helpInset = panelMargin + (if look.cut: max(scaled(8), corner / 2 + 1) else: scaled(8))
      var helpRect = RRect(rc: RectF(l: helpInset, t: helpInset, r: float32(windowWidth) - helpInset, b: float32(windowHeight) - helpInset), rx: scaled(12), ry: scaled(12))
      fill(CBg, 0.97); fillRR(renderTarget, helpRect, brush)
      var helpTextRect = RectF(l: panelMargin + scaled(28), t: panelMargin + scaled(16), r: float32(windowWidth) - panelMargin - scaled(20), b: float32(windowHeight) - panelMargin - scaled(16))
      fill(CText); drawText(renderTarget, "Tastenkürzel\pageCount\nTaste der Kachel – starten\nUmschalt + Taste – starten, offen lassen\nStrg + Taste – als Administrator\nPfeile, Enter – Fokus, starten\nTab, 1–4 – Seite wechseln\nF2 – Einstellungen\nRechtsklick – Kachel bearbeiten\nLang klicken + ziehen – verschieben\nStrg + Z – rückgängig\pageCount? oder F1 – diese Hilfe\nEsc – schließen", leftFormat, helpTextRect, brush)
  if moving and dragFrom in 0 ..< grid.slots:   # floating tile follows the pointer, on top of everything
    let tileBounds = tileRect(grid, dragFrom, dpi)
    let (tileLeft, tileTop) = (float32(dragX - grabDx), float32(dragY - grabDy))
    let (tileRight, tileBottom) = (tileLeft + float32(tileBounds.r - tileBounds.l), tileTop + float32(tileBounds.b - tileBounds.t))
    var floatingRect = RRect(rc: RectF(l: tileLeft, t: tileTop, r: tileRight, b: tileBottom), rx: tileCornerRadius, ry: tileCornerRadius)
    fill(CHover, 0.85); fillRR(renderTarget, floatingRect, brush)
    fill(cAccent); drawRR(renderTarget, floatingRect, brush, scaled(2))
    content(dragPage, dragFrom, tileLeft, tileTop, tileRight, tileBottom, 0.85)
  if tipSlot in 0 ..< grid.slots and not moving and not showHelp:   # tooltip with the full name
    let name = cfg.pages[page].tiles[tipSlot].name
    let tipWidth = textWidth(name, nameFormat) + scaled(24)
    let tipHeight = scaled(28)
    var x = min(max(float32(tipX) - tipWidth / 2, scaled(4)), float32(windowWidth) - tipWidth - scaled(4))
    var y = float32(tipY) + scaled(22)
    if y + tipHeight > float32(windowHeight) - scaled(4): y = float32(tipY) - scaled(10) - tipHeight   # no room below: show it above the pointer
    for shadowStep in 1 .. 3:   # weicher Schatten
      let shadowGrow = scaled(shadowStep * 2)
      var shadowRect = RRect(rc: RectF(l: x - shadowGrow, t: y - shadowGrow + scaled(2), r: x + tipWidth + shadowGrow, b: y + tipHeight + shadowGrow + scaled(2)), rx: scaled(8) + shadowGrow, ry: scaled(8) + shadowGrow)
      fill(0, 0.07); fillRR(renderTarget, shadowRect, brush)
    var tipRect = RRect(rc: RectF(l: x, t: y, r: x + tipWidth, b: y + tipHeight), rx: scaled(8), ry: scaled(8))
    fill(CBg, 0.94); fillRR(renderTarget, tipRect, brush)
    fill(CHover); drawRR(renderTarget, tipRect, brush, 1)
    fill(CText); drawText(renderTarget, name, nameFormat, tipRect.rc, brush)
  if sparkSlot in 0 ..< grid.slots and fadeDir == -1:   # launch effect: the tile lights up and sprays sparks
    let progress = clamp(fadeP(), 0, 1)
    let eased = 1 - (1 - progress) * (1 - progress) * (1 - progress)
    let tileBounds = tileRect(grid, sparkSlot, dpi)
    var sparkRect = RRect(rc: RectF(l: float32 tileBounds.l, t: float32 tileBounds.t, r: float32 tileBounds.r, b: float32 tileBounds.b), rx: tileCornerRadius, ry: tileCornerRadius)
    fill(cAccent, 0.45 * (1 - progress)); fillRR(renderTarget, sparkRect, brush)
    fill(cAccent); drawRR(renderTarget, sparkRect, brush, scaled(2))
    let (centerX, centerY, tileHalfSize) = (float32(tileBounds.l + tileBounds.r) / 2, float32(tileBounds.t + tileBounds.b) / 2, float32(max(tileBounds.r - tileBounds.l, tileBounds.b - tileBounds.t)) / 2)
    for sparkIndex in 0 ..< 90:
      let angle = 2 * float32(PI) * noise(sparkIndex, 1)
      let innerRadius = tileHalfSize * (0.55 + (0.3 + 1.1 * noise(sparkIndex, 2)) * eased)
      let outerRadius = innerRadius + scaled(4) + scaled(16) * noise(sparkIndex, 3) * (1 - 0.5 * eased)
      fill((case sparkIndex mod 6
        of 0: CEdge3
        of 1, 2: CEdge2
        else: CEdge1), 0.4 + 0.6 * noise(sparkIndex, 4))
      drawLine(renderTarget, centerX + innerRadius * cos(angle), centerY + innerRadius * sin(angle), centerX + outerRadius * cos(angle), centerY + outerRadius * sin(angle), brush, scaled(1) * (0.8 + noise(sparkIndex, 5)))
  if look.neon and edgeBrush != nil:   # wide, pale strokes as glow, then the outline and a fine inner line
    for (strokeWidth, strokeAlpha) in [(16'f32, 0.07'f32), (10'f32, 0.11'f32), (5'f32, 0.25'f32), (1.8'f32, 1'f32)]:
      setOpacity(edgeBrush, strokeAlpha * fadeAlpha)
      stroke(edgeBrush, strokeWidth * float32(dpi) / 96)
    if innerLine != nil:
      setOpacity(edgeBrush, 0.5 * fadeAlpha)
      drawGeo(renderTarget, innerLine, edgeBrush, 0.8 * float32(dpi) / 96)
  elif not (look.rail or look.console):
    fill(CHover); stroke(brush, 1)   # fine border like in the settings dialog
  if endDraw(renderTarget) == RecreateTarget:
    clearIcons()   # bitmaps belong to the target
    dropTarget()

var
  keepUntil: DWORD   # multi-launch: until then ignore focus loss and grab the focus back
  inMenu: bool       # context menu open: ignore focus loss
  trayIcon: Tray
  lastMove: LPARAM
  wasDown: bool      # outside-click guard: the mouse button was already down at the last tick

var missing: seq[string]   # tiles whose target was not found (reported after start / reload)

proc notify(title, text: string) =
  ## Balloon/toast message via the tray icon (only if it has been created already).
  trayIcon.balloon(title, text)

proc reportMissing() =
  ## A skin error takes precedence: a second message would replace the first immediately.
  if skinError.len > 0: notify("Skin „" & cfg.skin & "“ konnte nicht geladen werden", skinError)
  elif missing.len > 0: notify("LaunchGrid", "Ziel nicht gefunden: " & missing.join(", "))

proc grabFocus() =
  ## Grab the focus despite the foreground lock by attaching to the thread input (needed when the trigger is not RegisterHotKey).
  if GetForegroundWindow() != hwnd:
    let foregroundThreadId = GetWindowThreadProcessId(GetForegroundWindow(), nil)
    AttachThreadInput(GetCurrentThreadId(), foregroundThreadId, TRUE)
    SetForegroundWindow(hwnd)
    AttachThreadInput(GetCurrentThreadId(), foregroundThreadId, FALSE)
  SetFocus(hwnd)   # detaching can lose the keyboard focus: window in front, but keys would only arrive as WM_SYSKEYDOWN

proc hideTip() =
  KillTimer(hwnd, 8)
  tipHover = -1
  if tipSlot >= 0: (tipSlot = -1; InvalidateRect(hwnd, nil, FALSE))

proc hideOverlay() =
  keepUntil = 0
  dropSlot = -1
  hideTip()
  KillTimer(hwnd, 9)
  for id in 1 .. 4: KillTimer(hwnd, UINT_PTR id)   # 1 focus recapture, 2 drag guard, 3 grace period, 4 outside-click guard
  if IsWindowVisible(hwnd) == 0 or fadeDir == -1: return   # already running: focus loss does not restart it
  fadeMs = if sparkSlot >= 0: SparkMs else: FadeMs
  (fadeDir, fadeStart) = (-1, GetTickCount())   # fade out; timer 10 hides the window at the end
  SetTimer(hwnd, 10, 15, nil)

proc finishHide() =
  fadeDir = 0
  sparkSlot = -1
  ShowWindow(hwnd, SW_HIDE)
  ShowWindow(shadowWindow, SW_HIDE)
  trimWorkingSet()  # Leerlauf-RAM trimmen

proc placeShadow() =
  if not look.shadow: (ShowWindow(shadowWindow, SW_HIDE); return)   # the neon frame glows by itself
  showShadow(shadowWindow, hwnd, sc(int look.corner, curDpi), sc(24, curDpi), sc(6, curDpi), if dark: 0.55 else: 0.25)

proc fileTime(path: string): Time =
  ## Modification time; Time() = file missing or built-in skin.
  try: getLastModificationTime(path) except OSError: Time()

proc skinDir(): string = cfgPath.parentDir / "skins"

proc applyConfig()

proc showOverlay() =
  if fileTime(skinFile(skinDir(), cfg.skin)) != skinTime: (applyConfig(); invalidateSettings(); reportMissing())   # Skin-Datei bearbeitet
  let monitorMetrics = queryMonitorForCursor()
  let cursorPoint = monitorMetrics.cursor
  if int(monitorMetrics.dpi) != curDpi or nameFormat == nil:
    curDpi = int monitorMetrics.dpi
    makeFormats()
  let (windowWidth, windowHeight) = winSize(grid, curDpi)
  let workArea = monitorMetrics.workPx
  let (centerX, centerY) = if cfg.openAtCursor: (int cursorPoint.x, int cursorPoint.y)
                 else: (int(workArea.left + workArea.right) div 2, int(workArea.top + workArea.bottom) div 2)
  let clamped = clampRectToWork(int32(centerX - windowWidth div 2), int32(centerY - windowHeight div 2), int32 windowWidth, int32 windowHeight, workArea)
  let (x, y) = (clamped.x, clamped.y)
  SetWindowPos(hwnd, HWND_TOPMOST, int32 x, int32 y, int32 windowWidth, int32 windowHeight, SWP_NOACTIVATE)
  if renderTarget != nil: resizeRT(renderTarget, windowWidth, windowHeight)
  showHelp = false
  if cfg.rememberLast and lastSlot in 0 ..< grid.slots and lastPage in 0 ..< cfg.pages.len: (page = lastPage; focus = lastSlot)
  for slotIndex in 0 ..< MaxSlots: highlight[slotIndex] = (if slotIndex == focus: 1 else: 0)   # when opening, without fading in
  sparkSlot = -1
  fadeMs = FadeMs
  (fadeDir, fadeStart) = (1, GetTickCount())
  SetTimer(hwnd, 10, 15, nil)
  ShowWindow(hwnd, SW_SHOW)
  placeShadow()
  fadeShadow(shadowWindow, 0)
  grabFocus()
  wasDown = true   # a click in progress (e.g. mouse trigger) does not count as an outside click
  SetTimer(hwnd, 4, 100, nil)
  InvalidateRect(hwnd, nil, FALSE)

proc setPage(pageNumber: int) =
  page = (pageNumber + cfg.pages.len) mod cfg.pages.len
  hideTip()
  InvalidateRect(hwnd, nil, FALSE)

proc dotAt(pixelX, pixelY: int): int =
  ## Page dot under (pixelX, pixelY) or -1 (geometry as in paint).
  let windowWidth = winSize(grid, curDpi)[0]
  let pageCount = cfg.pages.len
  if look.rail:   # segments of the side rail
    for pageIndex in 0 ..< pageCount:
      let segmentBounds = railSeg(grid, pageIndex, curDpi)
      if pixelX >= segmentBounds.l and pixelX < segmentBounds.r and pixelY >= segmentBounds.t and pixelY < segmentBounds.b: return pageIndex
    return -1
  let dotsCenterY = dotsY(grid, curDpi)
  if abs(pixelY - dotsCenterY) > sc(10, curDpi): return -1
  for pageIndex in 0 ..< pageCount:
    if abs(float(pixelX) - (float(windowWidth) / 2 + (float(pageIndex) - float(pageCount - 1) / 2) * float(sc(14, curDpi)))) <= float(sc(7, curDpi)): return pageIndex
  -1

proc dropHover() =
  ## Highlight the target tile while a file from another window is dragged over the overlay.
  ## WM_DROPFILES only reports the drop itself; a pressed mouse button + pointer over the window is a sufficient hint.
  var cursorPoint: POINT
  var windowRect: windef.RECT
  GetCursorPos(addr cursorPoint)
  GetWindowRect(hwnd, addr windowRect)
  var hitSlotIndex = -1
  # our own click/move inside the overlay holds the capture and does not count
  if GetCapture() != hwnd and GetAsyncKeyState(VK_LBUTTON) < 0 and PtInRect(addr windowRect, cursorPoint) != 0:
    hitSlotIndex = hitTest(grid, int(cursorPoint.x - windowRect.left), int(cursorPoint.y - windowRect.top), curDpi)
  if hitSlotIndex != dropSlot: (dropSlot = hitSlotIndex; InvalidateRect(hwnd, nil, FALSE))

proc setFocus(slotIndex: int) =
  if slotIndex != focus and slotIndex >= 0:
    focus = slotIndex
    InvalidateRect(hwnd, nil, FALSE)

proc preloadIcons() =
  ## Load all icons once so that fading in causes no disk access.
  makeTarget()
  missing.setLen 0
  for pageData in cfg.pages:
    for tile in pageData.tiles:
      if isMissing(tile.path): missing.add tile.name
      if look.iconTint != 0: discard getIcon(renderTarget, tile.path, true)

proc launch(slot: int, keepOpen, admin: bool) =
  var tile = cfg.pages[page].tiles[slot]
  if tile.path.len == 0: return
  (lastPage, lastSlot) = (page, slot)
  if tile.path.toLowerAscii.endsWith(".lnk"):
    let resolved = resolveLnk(tile.path)
    if resolved.path.len > 0:   # UWP/special links without a file path go to the shell unchanged
      tile.path = resolved.path
      if tile.args.len == 0: tile.args = resolved.args
      if tile.dir.len == 0: tile.dir = resolved.dir
  if keepOpen:
    keepUntil = GetTickCount() + 2000
    SetTimer(hwnd, 1, 250, nil)
  else:
    if look.sparks: sparkSlot = slot
    hideOverlay()  # hide first so that the target gets the focus
  if not shellRun(if admin or tile.admin: "runas" else: "open", tile.path, tile.args, tile.dir):
    MessageBeep(MB_ICONERROR)
    if GetLastError() != ERROR_CANCELLED:   # a cancelled UAC prompt is not a failure
      notify("Start fehlgeschlagen", tile.name & ": " & tile.path)
  if sparkSlot >= 0 and fadeDir == -1: fadeStart = GetTickCount()   # shellRun blocks briefly: only start counting the effect afterwards

proc setBlur(want: bool) =
  ## Glass effect = translucent panel. No acrylic blur: on Windows 10 it ignores the window
  ## shape and fills the rounded corners with square ones.
  panelAlpha = if want: 0.88 else: 1
  extendFrame(hwnd, true)   # make the render target's alpha visible (soft corners, see-through)

proc applyHotkey() = hotkeyOk = installHotkey(hwnd, IdHotkey, cfg.hotkey)
proc applyHook() = installMouse(hwnd, cfg.mouseTrigger)

proc reloadSkin() =
  skinTime = fileTime(skinFile(skinDir(), cfg.skin))   # remember it on failure too: otherwise every open reports it again
  skinError = ""
  try: look = loadSkin(skinDir(), cfg.skin)
  except CatchableError as e: (look = defaultSkin(); skinError = e.msg)
  makeFormats()

proc applyConfig() =
  reloadSkin()
  grid = Grid(cols: cfg.cols, rows: cfg.rows, tw: cfg.tileW, th: cfg.tileH, gap: cfg.gap, margin: int look.margin,
              left: (if look.rail: RailLeft else: 0), top: (if look.rail or look.console: RailTop else: 0))
  focus = 0   # the slot count may have changed
  setBlur(cfg.translucent)
  if cfg.autostart: setAutostart(true)   # keep the path current in case the exe was moved
  applyHotkey(); applyHook()
  clearIcons(); dropTarget()   # new render target (icons belong to the target)
  preloadIcons()
  InvalidateRect(hwnd, nil, FALSE)

var undoPages: seq[Page]   # tiles before the last change (empty = nothing to undo)

proc remember() = undoPages = cfg.pages   # call before every tile change

proc reloadConfig() =
  undoPages.setLen 0
  cfg = loadConfig(cfgPath)
  page = 0
  applyConfig()
  reportMissing()

proc saveCfg() =
  try: saveConfig(cfg, cfgPath)
  except IOError, OSError: MessageBeep(MB_ICONERROR)   # e.g. no write permission

proc undo() =
  if undoPages.len == 0: (MessageBeep(MB_OK); return)
  cfg.pages = undoPages
  undoPages.setLen 0
  page = min(page, cfg.pages.len - 1)
  saveCfg()
  InvalidateRect(hwnd, nil, FALSE)

proc onSettingsSave(newConfig: Config, origin: seq[int]) =
  ## Apply settings (including pages from the dialog's copy).
  undoPages.setLen 0   # pages may have changed: the old state no longer matches
  if cfg.autostart and not newConfig.autostart: setAutostart(false)   # only on a deliberate change (a foreign Run entry is not deleted at startup)
  let (live, skin) = (cfg.pages, cfg.skin)
  cfg = newConfig   # pages (names/count) come from the dialog, the tiles from the running state
  cfg.pages = mergePages(newConfig.pages, origin, live)
  cfg.skin = skin   # the skin is chosen in the tray menu, also while the dialog is open
  page = min(page, cfg.pages.len - 1)
  saveCfg()
  applyConfig()

var editSlot, editPage: int

proc onTileEdited(editedTile: Tile) =
  if editPage >= cfg.pages.len: return   # page deleted in the meantime
  remember()
  var tile = editedTile
  if tile.path.len > 0: tile.locked = cfg.pages[editPage].tiles[editSlot].locked   # the editor does not know about the protection
  cfg.pages[editPage].tiles[editSlot] = tile
  saveCfg()
  InvalidateRect(hwnd, nil, FALSE)

proc tileMenu(tileIndex: int) =
  let tile = cfg.pages[page].tiles[tileIndex]
  var menuItems: seq[MenuItem]
  let empty = tile.path.len == 0
  if not empty:
    menuItems.add item(201, "Als Administrator starten")
    menuItems.add item(206, "Immer als Administrator", tile.admin)
    menuItems.add item(207, "Kachel schützen", tile.locked)
  menuItems.add item(204, if empty: "Kachel anlegen …" else: "Kachel bearbeiten …")
  if not empty:
    menuItems.add item(203, "Kachel leeren")
    if cfg.pages.len > 1:
      var pageSubmenu: seq[MenuItem]
      for pageIndex, pageData in cfg.pages:
        if pageIndex != page: pageSubmenu.add item(210 + pageIndex, if pageData.name.len > 0: pageData.name else: "Seite " & $(pageIndex + 1))
      menuItems.add submenu("Auf Seite verschieben", pageSubmenu)
  menuItems.add sep()
  menuItems.add item(205, "Konfiguration …")
  inMenu = true   # the menu must not trigger the focus-loss hide
  let cmd = popupMenu(menuItems, cfg.translucent)
  inMenu = false
  case cmd
  of 201: launch(tileIndex, false, true)
  of 204:
    hideOverlay()
    (editSlot, editPage) = (tileIndex, page)
    openTileEdit(tile, onTileEdited)
  of 203:
    remember()
    cfg.pages[page].tiles[tileIndex] = Tile()
    saveCfg()
    InvalidateRect(hwnd, nil, FALSE)
  of 205: (hideOverlay(); openSettings(cfg, onSettingsSave))   # wie F2
  of 206:   # toggle permanently; launch evaluates tile.admin
    remember()
    cfg.pages[page].tiles[tileIndex].admin = not tile.admin
    saveCfg()
    InvalidateRect(hwnd, nil, FALSE)
  of 207:   # protection against being overwritten by a drop
    remember()
    cfg.pages[page].tiles[tileIndex].locked = not tile.locked
    saveCfg()
    InvalidateRect(hwnd, nil, FALSE)
  of 210 .. 213:   # onto the first free tile of the target page
    let pageIndex = cmd - 210
    let freeSlot = firstFree(cfg.pages[pageIndex], grid.slots)
    if freeSlot < 0: MessageBeep(MB_ICONWARNING)   # Zielseite voll
    else:
      remember()
      cfg.pages[pageIndex].tiles[freeSlot] = tile
      cfg.pages[page].tiles[tileIndex] = Tile()
      saveCfg()
      InvalidateRect(hwnd, nil, FALSE)
  else: discard
  if IsWindowVisible(hwnd) != 0: grabFocus()

proc themeChanged() =
  InvalidateRect(hwnd, nil, FALSE)
  if IsWindowVisible(hwnd) != 0: placeShadow()   # shadow strength depends on the mode
  invalidateSettings()

proc openSkinDir() =
  ## Create the folder; if it is empty, put a copy of the default skin in it as a template.
  let dir = skinDir()
  try:
    createDir(dir)
    var empty = true
    for _ in walkDir(dir): (empty = false; break)
    if empty: writeFile(dir / "Mein Skin.json", builtinText())
  except IOError, OSError: (MessageBeep(MB_ICONERROR); return)
  discard shellRun("open", dir, "", "")

proc trayMenu() =
  let skins = listSkins(skinDir())
  var skinMenu: seq[MenuItem]
  for skinIndex, skinName in skins: skinMenu.add item(300 + skinIndex, skinName, cmpIgnoreCase(skinName, cfg.skin) == 0)
  skinMenu.add sep()
  skinMenu.add item(105, "Skin-Ordner öffnen")
  SetForegroundWindow(hwnd)  # foreground right for the menu window
  let cmd = popupMenu(@[item(103, "Einstellungen …"), item(101, "Konfigurationsdatei öffnen"), item(102, "Neu laden"),
                   item(104, "Dunkles Design", dark),   # test switch, not saved
                   submenu("Skin", skinMenu), sep(), item(IdQuit, "Beenden")], cfg.translucent)
  case cmd
  of IdQuit: DestroyWindow(hwnd)
  of 101: discard shellRun("open", "notepad.exe", "\"" & cfgPath & "\"", "")
  of 102: reloadConfig()
  of 103: openSettings(cfg, onSettingsSave)
  of 104: dark = not dark; themeChanged()
  of 105: openSkinDir()
  else:
    if cmd >= 300 and cmd < 300 + skins.len:
      cfg.skin = skins[cmd - 300]
      saveCfg()
      applyConfig()
      themeChanged()
      reportMissing()

proc wndProcImpl(windowHandle: HWND, message: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT =
  case message
  of WM_HOTKEY, WmToggle:
    if (message == WM_HOTKEY or wParam == 1) and captureHotkey(cfg.hotkey): discard   # capture in the settings dialog
    elif IsWindowVisible(windowHandle) != 0 and fadeDir != -1: hideOverlay() else: showOverlay()
  of WmTray:
    if LOWORD(lParam) == WM_RBUTTONUP: trayMenu()
    elif LOWORD(lParam) == WM_LBUTTONUP: showOverlay()
  of WM_PAINT:
    var paintStruct: PAINTSTRUCT
    BeginPaint(windowHandle, addr paintStruct); paint(); EndPaint(windowHandle, addr paintStruct)
    for slotIndex in 0 ..< MaxSlots:   # Fokus gewechselt: Hervorhebung weich nachziehen
      if highlight[slotIndex] != (if slotIndex == focus and slotIndex < grid.slots: 1'f32 else: 0'f32): (SetTimer(windowHandle, 9, 15, nil); break)
  of WM_ERASEBKGND: return 1
  of WM_SETTINGCHANGE:
    if isThemeMsg(lParam): (refreshTheme(); themeChanged())
  of WM_ACTIVATE:
    if LOWORD(wParam) != WA_INACTIVE: SetFocus(windowHandle)   # DefWindowProc does not run here: without focus the keys would arrive as WM_SYSKEYDOWN
    elif not inMenu and GetTickCount() >= keepUntil:
      # mouse button down = possibly a file drag from another window onto a tile: hide only after release
      if GetAsyncKeyState(VK_LBUTTON) < 0: SetTimer(windowHandle, 2, 50, nil)
      else: hideOverlay()
  of WM_TIMER:
    case int wParam
    of 1:
      grabFocus()
      if GetTickCount() >= keepUntil:
        KillTimer(windowHandle, 1)
        if GetForegroundWindow() != windowHandle: hideOverlay()
    of 2:
      dropHover()
      if GetAsyncKeyState(VK_LBUTTON) >= 0:   # losgelassen
        KillTimer(windowHandle, 2)
        var cursorPoint: POINT
        GetCursorPos(addr cursorPoint)
        # a drop is only possible over the overlay: wait for the drop message only then, otherwise close at once
        if WindowFromPoint(cursorPoint) == windowHandle: SetTimer(windowHandle, 3, 300, nil)
        elif GetForegroundWindow() != windowHandle: hideOverlay()
    of 10:   # Ein-/Ausblenden
      let fadeLevel = fade()
      fadeShadow(shadowWindow, fadeLevel)
      InvalidateRect(windowHandle, nil, FALSE)
      if GetTickCount() - fadeStart >= DWORD fadeMs:
        KillTimer(windowHandle, 10)
        if fadeDir == -1: finishHide() else: fadeDir = 0
    of 9:   # Hervorhebung animieren
      var busy = false
      for slotIndex in 0 ..< MaxSlots:
        let highlightTarget = if slotIndex == focus and slotIndex < grid.slots: 1'f32 else: 0'f32
        highlight[slotIndex] = approach(highlight[slotIndex], highlightTarget)
        busy = busy or highlight[slotIndex] != highlightTarget
      if not busy: KillTimer(windowHandle, 9)
      InvalidateRect(windowHandle, nil, FALSE)
    of 8:   # Verweilzeit um: Tooltip einblenden
      KillTimer(windowHandle, 8)
      if tipHover >= 0 and not moving:
        var cursorPoint: POINT
        GetCursorPos(addr cursorPoint); ScreenToClient(windowHandle, addr cursorPoint)
        (tipSlot, tipX, tipY) = (tipHover, int cursorPoint.x, int cursorPoint.y)
        InvalidateRect(windowHandle, nil, FALSE)
    of 7:   # lingered over a page dot while moving: switch page
      KillTimer(windowHandle, 7)
      if moving and dotHover >= 0: setPage(dotHover)
    of 6:   # Haltezeit um: Verschiebe-Modus
      KillTimer(windowHandle, 6)
      if dragFrom >= 0 and GetAsyncKeyState(VK_LBUTTON) < 0:
        moving = true
        InvalidateRect(windowHandle, nil, FALSE)
        SetCursor(LoadCursorW(0, IDC_SIZEALL))   # stays until release: with capture no WM_SETCURSOR arrives
    of 5:   # Windows silently removes stuck LL hooks: reinstall them regularly
      if hooksActive():
        dropMouseHook(); applyHotkey(); applyHook()
    of 4:   # click outside: close with the same grace period as for a drag (a drop onto a tile stays possible)
      dropHover()   # in case the overlay only appeared during the drag
      let down = GetAsyncKeyState(VK_LBUTTON) < 0 or GetAsyncKeyState(VK_RBUTTON) < 0 or GetAsyncKeyState(VK_MBUTTON) < 0
      var cursorPoint: POINT
      GetCursorPos(addr cursorPoint)
      if down and not wasDown and not inMenu and WindowFromPoint(cursorPoint) != windowHandle: SetTimer(windowHandle, 2, 50, nil)
      wasDown = down
    else:
      KillTimer(windowHandle, 3)
      if GetForegroundWindow() != windowHandle: hideOverlay()
  of WM_DROPFILES:   # .exe/.lnk dropped onto a tile
    let dropHandle = cast[HDROP](wParam)
    var dropPoint: POINT
    DragQueryPoint(dropHandle, addr dropPoint)
    var tiles: seq[Tile]
    for fileIndex in 0 ..< int DragQueryFileW(dropHandle, cast[UINT](-1), nil, 0):
      var nameBuffer: array[520, WCHAR]
      if DragQueryFileW(dropHandle, UINT fileIndex, cast[LPWSTR](addr nameBuffer[0]), 520) == 0: continue
      let droppedPath = wstr nameBuffer
      if not (fileExists(droppedPath) or dirExists(droppedPath)): continue
      let (droppedDir, droppedBase, ext) = droppedPath.splitFile
      var droppedTile = Tile(name: (if droppedBase.len > 0: droppedBase else: droppedDir.lastPathPart), path: droppedPath)   # Ordner/Laufwerk ohne Dateinamen
      if ext.toLowerAscii == ".exe":   # name from the version resource instead of the file name ("chrome" -> "Google Chrome")
        let description = exeDescription(droppedPath)
        if description.len > 0: droppedTile.name = description
      if ext.toLowerAscii == ".lnk":
        let resolved = resolveLnk(droppedPath)
        if resolved.path.len > 0: (droppedTile.path = resolved.path; droppedTile.args = resolved.args; droppedTile.dir = resolved.dir)
      tiles.add droppedTile
    DragFinish(dropHandle)
    let slot = hitTest(grid, int dropPoint.x, int dropPoint.y, curDpi)
    KillTimer(windowHandle, 2); KillTimer(windowHandle, 3)
    if tiles.len == 0 or slot < 0: MessageBeep(MB_ICONERROR)
    elif cfg.pages[page].tiles[slot].locked:
      MessageBeep(MB_ICONWARNING)
      notify("Kachel geschützt", "„" & cfg.pages[page].tiles[slot].name & "“ wird nicht ersetzt (Rechtsklick → Kachel schützen).")
    else:
      let previousTile = cfg.pages[page].tiles[slot]
      var replaceConfirmed = true
      if previousTile.path.len > 0:
        let oldName = if previousTile.name.len > 0: previousTile.name else: previousTile.path.extractFilename
        inMenu = true   # the dialog must not trigger the focus-loss hide
        replaceConfirmed = MessageBoxW(windowHandle, "„" & oldName & "“ durch „" & tiles[0].name & "“ ersetzen?", "LaunchGrid",
                         MB_YESNO or MB_ICONQUESTION) == IDYES
        inMenu = false
      if replaceConfirmed:
        remember()
        let targetSlots = dropSlots(cfg.pages[page], slot, tiles.len, grid.slots)
        for fileIndex, targetSlot in targetSlots: cfg.pages[page].tiles[targetSlot] = tiles[fileIndex]
        if targetSlots.len < tiles.len: MessageBeep(MB_ICONWARNING)   # not enough free tiles on the page
        saveCfg()
        InvalidateRect(windowHandle, nil, FALSE)
    grabFocus()   # keep the overlay visible and usable after the drop
  of WM_RBUTTONUP:
    hideTip()
    let slotIndex = hitTest(grid, int GET_X_LPARAM(lParam), int GET_Y_LPARAM(lParam), curDpi)
    if slotIndex >= 0:
      setFocus slotIndex
      tileMenu slotIndex
  of WM_MOUSEMOVE:   # real movement only: synthetic moves (window under a resting mouse) would reset the keyboard focus
    if lParam != lastMove:
      lastMove = lParam
      let hoverSlot = hitTest(grid, int GET_X_LPARAM(lParam), int GET_Y_LPARAM(lParam), curDpi)
      setFocus hoverSlot
      if hoverSlot != tipHover:   # tooltip after lingering briefly on an occupied tile
        hideTip()
        tipHover = hoverSlot
        if hoverSlot >= 0 and not moving and cfg.pages[page].tiles[hoverSlot].name.len > 0: SetTimer(windowHandle, 8, 500, nil)
      var trackMouseEvent = TTRACKMOUSEEVENT(cbSize: DWORD sizeof(TTRACKMOUSEEVENT), dwFlags: TME_LEAVE, hwndTrack: windowHandle)
      TrackMouseEvent(addr trackMouseEvent)
      if moving:
        (dragX, dragY) = (int GET_X_LPARAM(lParam), int GET_Y_LPARAM(lParam))
        let dotIndex = dotAt(dragX, dragY)
        if dotIndex != dotHover:
          dotHover = dotIndex
          if dotIndex >= 0 and dotIndex != page: SetTimer(windowHandle, 7, 400, nil) else: KillTimer(windowHandle, 7)
        InvalidateRect(windowHandle, nil, FALSE)
  of WM_MOUSELEAVE: hideTip()
  of WM_LBUTTONDOWN:
    hideTip()
    if showHelp: (showHelp = false; InvalidateRect(windowHandle, nil, FALSE))
    else:
      dragFrom = hitTest(grid, int GET_X_LPARAM(lParam), int GET_Y_LPARAM(lParam), curDpi)
      discard SetCapture(windowHandle)   # keep receiving the release outside the tile (reordering)
      if dragFrom >= 0:
        let tileBounds = tileRect(grid, dragFrom, curDpi)
        (dragX, dragY) = (int GET_X_LPARAM(lParam), int GET_Y_LPARAM(lParam))
        (grabDx, grabDy) = (dragX - tileBounds.l, dragY - tileBounds.t)
        dragPage = page
        SetTimer(windowHandle, 6, 400, nil)   # langer Klick = verschieben
  of WM_CAPTURECHANGED:
    dragFrom = -1
    if moving: (SetCursor(LoadCursorW(0, IDC_ARROW)); InvalidateRect(windowHandle, nil, FALSE))
    moving = false
    dotHover = -1
    KillTimer(windowHandle, 6); KillTimer(windowHandle, 7)
  of WM_LBUTTONUP, WM_MBUTTONUP:   # middle: the overlay stays open; Ctrl+click: as admin
    let releasedSlot = hitTest(grid, int GET_X_LPARAM(lParam), int GET_Y_LPARAM(lParam), curDpi)
    let pressedSlot = dragFrom
    let wasMoving = moving and message == WM_LBUTTONUP   # read before ReleaseCapture: WM_CAPTURECHANGED resets it
    if message == WM_LBUTTONUP: (dragFrom = -1; ReleaseCapture())
    if releasedSlot >= 0:
      if message == WM_MBUTTONUP or (pressedSlot == releasedSlot and not wasMoving): launch(releasedSlot, message == WM_MBUTTONUP, GetKeyState(VK_CONTROL) < 0)
      elif wasMoving and pressedSlot >= 0 and (dragPage, pressedSlot) != (page, releasedSlot):   # after a long click on another tile (also another page): swap, onto an empty one = move
        remember()
        swap(cfg.pages[dragPage].tiles[pressedSlot], cfg.pages[page].tiles[releasedSlot])
        focus = releasedSlot
        saveCfg()
        InvalidateRect(windowHandle, nil, FALSE)
    elif message == WM_LBUTTONUP and pressedSlot < 0:   # click on a page dot
      let dotIndex = dotAt(int GET_X_LPARAM(lParam), int GET_Y_LPARAM(lParam))
      if dotIndex >= 0: setPage(dotIndex)
  of WM_MOUSEWHEEL: setPage(page + (if GET_WHEEL_DELTA_WPARAM(wParam) > 0: -1 else: 1))
  of WM_CHAR:
    if wParam == ord('?'): (showHelp = not showHelp; InvalidateRect(windowHandle, nil, FALSE))
  of WM_KEYDOWN:
    hideTip()
    let shift = GetKeyState(VK_SHIFT) < 0
    let ctrl = GetKeyState(VK_CONTROL) < 0
    var keyCode = int wParam
    if ctrl and keyCode == ord('Z'): (undo(); return 0)   # before the tile keys: otherwise Ctrl+key would launch as admin
    if keyCode in int(VK_NUMPAD0) .. int(VK_NUMPAD9): keyCode = ord('0') + keyCode - int(VK_NUMPAD0)
    let slot = if keyCode < 128: keys().find(char keyCode) else: -1
    if slot >= 0:   # one-key launch; Shift = overlay stays open, Ctrl = as admin
      setFocus slot
      if cfg.quickLaunch: launch(slot, shift, ctrl)   # otherwise just focus, Enter launches
      return 0
    case keyCode
    of VK_ESCAPE: (if showHelp: (showHelp = false; InvalidateRect(windowHandle, nil, FALSE)) else: hideOverlay())
    of VK_F1: (showHelp = not showHelp; InvalidateRect(windowHandle, nil, FALSE))
    of VK_F2: (hideOverlay(); openSettings(cfg, onSettingsSave))
    of VK_RETURN: launch(focus, shift, ctrl)
    of VK_TAB: setPage(page + (if shift: -1 else: 1))
    of VK_SPACE: setPage(page + 1)
    of ord('1') .. ord('4'): (if keyCode - ord('1') < cfg.pages.len: setPage(keyCode - ord('1')))
    of VK_LEFT: setFocus(if focus mod grid.cols > 0: focus - 1 else: focus)
    of VK_RIGHT: setFocus(if focus mod grid.cols < grid.cols - 1: focus + 1 else: focus)
    of VK_UP: setFocus(if focus >= grid.cols: focus - grid.cols else: focus)
    of VK_DOWN: setFocus(if focus + grid.cols < grid.slots: focus + grid.cols else: focus)
    else: discard
  of WM_DESTROY: PostQuitMessage(0)
  else: return DefWindowProcW(windowHandle, message, wParam, lParam)
  0

proc wndProc(windowHandle: HWND, message: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT {.stdcall.} =
  if trayIcon.onTaskbarCreated(message): return 0   # Explorer neu gestartet: Tray-Icon neu angelegt
  try: wndProcImpl(windowHandle, message, wParam, lParam)
  except Exception: 0   # an exception must not terminate the resident LaunchGrid

proc main() =
  enablePerMonitorDpiV2()
  if not acquireSingleInstance("LaunchGridSingleton"):   # already running: toggle the existing overlay instead of exiting silently
    PostMessageW(FindWindowW("LaunchGridWnd", nil), WmToggle, 0, 0)
    return
  if not initGfx():
    MessageBoxW(0, "Direct2D/DirectWrite nicht verfügbar", "LaunchGrid", MB_ICONERROR)
    return
  let moduleHandle = GetModuleHandleW(nil)
  var windowClass = WNDCLASSEXW(cbSize: UINT sizeof(WNDCLASSEXW), lpfnWndProc: wndProc, hInstance: moduleHandle,
    hCursor: LoadCursorW(0, IDC_ARROW), lpszClassName: "LaunchGridWnd")
  RegisterClassExW(addr windowClass)
  hwnd = CreateWindowExW(WS_EX_TOPMOST or WS_EX_TOOLWINDOW, "LaunchGridWnd",
    "LaunchGrid", WS_POPUP, 0, 0, 388, 384, 0, 0, moduleHandle, nil)
  shadowWindow = newShadow()

  discard coInit(nil, 2)
  cfgPath = appDataConfigPath("LaunchGrid")   # %APPDATA%: writable even if the exe lives under Program Files
  try:
    createDir(cfgPath.parentDir)
    migrateConfig(getAppFilename().parentDir / "config.json", cfgPath)
  except OSError, IOError: discard   # loadConfig falls back to the defaults
  cfg = loadConfig(cfgPath)
  refreshTheme()
  DragAcceptFiles(hwnd, TRUE)
  discard msgFilter(hwnd, WM_DROPFILES, 1, nil)      # UIPI: also from higher-privileged processes (Explorer as admin)
  discard msgFilter(hwnd, 0x49, 1, nil)              # WM_COPYGLOBALDATA
  applyConfig()
  trayIcon = initTray(hwnd, WmTray, "LaunchGrid", appIcon())
  trayIcon.add()
  SetTimer(hwnd, 5, 300_000, nil)
  reportMissing()
  if not hotkeyOk and paramCount() == 0:
    MessageBoxW(0, "Hotkey \"" & cfg.hotkey & "\" ist belegt (config.json: \"hotkey\" ändern)", "LaunchGrid", MB_ICONWARNING)
  if paramCount() > 0 and paramStr(1) == "--show": showOverlay()  # Test/Debug
  var message: MSG
  while GetMessageW(addr message, 0, 0, 0) > 0:
    if not handleMsg(message): (TranslateMessage(addr message); DispatchMessageW(addr message))
  trayIcon.remove()

main()
