## Kinetic Stage: animation state + drawing of the HUD: tile, cards of the key bindings on two light arcs.
## Renders through an ID2D1DCRenderTarget into a 32-bit DIB and outputs it with UpdateLayeredWindow
## (an HwndRenderTarget has no per-pixel alpha for rounded corners / fade).
import std/[math, random, sequtils, unicode], winim/lean
import d2d, anim, i18n, skin, theme
from ../../core/skin_util import elbow, tintPremultiplied

const
  TileDip* = 240        # drawing grid of the tile: all measurements are in tile coordinates relative to it
  MaxCards = 10         # including "?"; whatever does not fit is shown by the overview
  IconDip* = 48
  FadeInSec = 0.09
  DismissSec = 0.2
  InvalidSec = 0.18
  KeepOpenHoldSec = 0.35   # after Shift+key: leave the feedback visible briefly, then back to idle
  Center = TileDip / 2
  CoreY = Center - 8       # centre of the animations (slightly above the middle, leaves room for the hint)
  IdleDots = 14
  BurstDots = 30

type
  StageState* = enum idle, triggerLaunch, triggerInvalid, peek, closing, assign, macroSeq, dismissing
  AnimMode* = enum   # random on every open
    ripple, lissajous, particles, orbit, vortex, bars, polygon,
    waves, grid, sunflower, radar, pulse, helix, rays, rose, arcs, tunnel,
    stars, clock, pendulums, snow, spiro, honeycomb, bounce, infinity, cube, blob
  PeekItem* = tuple[key, label: string, icon: ptr ID2D1Bitmap]   # the icon belongs to the caller
  Stage* = object
    state*: StageState
    mode*: AnimMode
    dpi*: int
    pxW*, pxH*: int32       # window size in physical pixels
    hudW, hudH, hudX, hudY: float   # window size and tile centre in DIP, derived from the skin
    hotkey*: string         # shown on the tile
    outroSec*: float
    peekItems*: seq[PeekItem]
    t: float                # seconds since opening
    t0: float               # start of the current state
    dt: float
    fade: float             # 0..1: fade-out, the tile shrinks and the cards slide beneath it
    back: StageState        # state to return to after the invalid shake
    last, freq: int64
    trigKey, trigLabel: wstring
    trigIcon: ptr ID2D1Bitmap      # belongs to the caller
    focused: bool                  # an already running window was activated instead of launching anew
    macroSteps: seq[tuple[label: string, icon: ptr ID2D1Bitmap]]   # the icons belong to the caller
    macroStagger, macroClose: float
    macroCloses: bool              # fade out after the decay (otherwise back to idle)
    fired: int                     # macro steps already fired
    stepT: float                   # time of the last step (zoom-in of icon and label)
    waves: seq[tuple[t: float, failed: bool]]
    assignName: wstring
    assignIcon: ptr ID2D1Bitmap    # belongs to the caller
    parts: seq[Particle]
    rng: Rand
    memDc: HDC
    dib: HBITMAP
    oldBmp: HGDIOBJ
    d2f: ptr ID2D1Factory
    dwf: ptr IDWriteFactory
    rt: ptr ID2D1DCRenderTarget
    brush: ptr ID2D1SolidColorBrush
    hintFmt, keyFmt, labelFmt, peekFmt, chipFmt, microFmt, wordFmt, wordLeftFmt, lineLeftFmt: ptr IDWriteTextFormat
    cardKeyFmt, cardFmt: array[2, ptr IDWriteTextFormat]   # 0 = left cards (right-aligned), 1 = right cards
    outline: ptr ID2D1PathGeometry
    elbowTop, elbowBot: ptr ID2D1PathGeometry                # elbows of the side rail (only with look.rail)
    wordW: float                                             # width of the wordmark
    edgeBrush, glassBrush, coreBrush: ptr ID2D1GradientBrush
    plateBrush, screenBrush: ptr ID2D1GradientBrush          # metal and picture tube (look.console), in the unit square
    skinDark: bool                 # theme the gradients were created for

proc rgb(hex: uint32, alpha = 1.0): D2D1_COLOR_F =
  D2D1_COLOR_F(r: float32((hex shr 16) and 0xFF) / 255, g: float32((hex shr 8) and 0xFF) / 255,
               b: float32(hex and 0xFF) / 255, a: alpha.float32)

proc glow(strength: float): D2D1_COLOR_F =
  ## Accent for animations; on a light background the same line needs more opacity.
  rgb(Accent, min(1.0, strength * (if not onLight: 1.0 else: 2.2)))

proc mix(fromColor, toColor: D2D1_COLOR_F, amount: float): D2D1_COLOR_F =
  let amount = amount.float32
  D2D1_COLOR_F(r: fromColor.r + (toColor.r - fromColor.r) * amount, g: fromColor.g + (toColor.g - fromColor.g) * amount, b: fromColor.b + (toColor.b - fromColor.b) * amount, a: fromColor.a + (toColor.a - fromColor.a) * amount)

proc rect(left, top, right, bottom: float): D2D1_RECT_F =
  D2D1_RECT_F(left: left, top: top, right: right, bottom: bottom)

proc pt(x, y: float): D2D1_POINT_2F = D2D1_POINT_2F(x: x, y: y)

proc circle(centerX, centerY, radius: float): D2D1_ELLIPSE =
  D2D1_ELLIPSE(point: pt(centerX, centerY), radiusX: radius, radiusY: radius)

proc transform(stage: Stage, scale, offsetX: float): D2D1_MATRIX_3X2_F =
  ## Tile -> window coordinates: scaling around the tile centre plus a horizontal offset.
  let factor = look.scale * scale * (1 - 0.3 * stage.fade)
  D2D1_MATRIX_3X2_F(m11: factor, m22: factor, dx: stage.hudX + (offsetX - Center) * factor, dy: stage.hudY - Center * factor)

const HudTransform = D2D1_MATRIX_3X2_F(m11: 1, m22: 1)

proc stop(pos: float, color: D2D1_COLOR_F): GradientStop = GradientStop(pos: pos, color: color)

proc buildSkin(stage: var Stage) =
  ## Gradients matching the theme; gradient stops cannot be changed afterwards.
  if stage.edgeBrush != nil and stage.skinDark == dark: return
  release(stage.edgeBrush); release(stage.glassBrush); release(stage.coreBrush); release(stage.plateBrush); release(stage.screenBrush)
  stage.edgeBrush = createLinearGradient(stage.rt, pt(0, 90), pt(TileDip, 150),
    [stop(0, rgb(Edge1)), stop(0.5, rgb(Edge1)), stop(0.75, rgb(Edge2)), stop(1, rgb(Edge3))])
  stage.glassBrush = createLinearGradient(stage.rt, pt(20, 0), pt(220, TileDip),
    [stop(0, rgb(Glass1, 0.93)), stop(0.5, rgb(Bg, 0.95)), stop(1, rgb(Glass2, 0.93))])
  stage.coreBrush = createRadialGradient(stage.rt, pt(Center, CoreY), 105,
    [stop(0, rgb(Accent, 0.85)), stop(0.3, rgb(Accent, 0.4)), stop(0.6, rgb(Edge2, 0.2)), stop(1, rgb(Edge2, 0))])
  stage.plateBrush = createLinearGradient(stage.rt, pt(0, 0), pt(0, 1), [stop(0, rgb(Glass1)), stop(1, rgb(Glass2))])
  stage.screenBrush = createRadialGradient(stage.rt, pt(0.5, 0.5), 0.72, [stop(0, mix(rgb(Bg), rgb(Accent), 0.16)), stop(1, rgb(Bg))])
  stage.skinDark = dark

proc resize*(stage: var Stage, dpi: int)

proc applySkin*(stage: var Stage) =
  ## Recreate fonts, outline and window size according to `look`; the gradients follow with the next frame.
  for formatPointer in [stage.hintFmt.addr, stage.keyFmt.addr, stage.labelFmt.addr, stage.peekFmt.addr, stage.chipFmt.addr, stage.microFmt.addr, stage.wordFmt.addr,
            stage.wordLeftFmt.addr, stage.lineLeftFmt.addr, stage.cardKeyFmt[0].addr, stage.cardKeyFmt[1].addr, stage.cardFmt[0].addr, stage.cardFmt[1].addr]:
    release(formatPointer[])
  release(stage.outline); release(stage.elbowTop); release(stage.elbowBot)
  release(stage.edgeBrush)   # buildSkin recreates all gradients
  let font = look.font   # unknown font: DirectWrite picks a fallback
  stage.hintFmt = createTextFormat(stage.dwf, font, 11, condensed = look.condensed)
  stage.keyFmt = createTextFormat(stage.dwf, font, 60, weight = 700, condensed = look.condensed)
  stage.labelFmt = createTextFormat(stage.dwf, font, 17, condensed = look.condensed)
  stage.peekFmt = createTextFormat(stage.dwf, font, 11.5, leading = true, condensed = look.condensed)
  stage.chipFmt = createTextFormat(stage.dwf, font, 10.5, weight = 600, condensed = look.condensed)
  stage.microFmt = createTextFormat(stage.dwf, font, 7.5, condensed = look.condensed)
  stage.wordFmt = createTextFormat(stage.dwf, font, 21, weight = 700, condensed = look.condensed)
  stage.wordLeftFmt = createTextFormat(stage.dwf, font, 21, weight = 700, leading = true, condensed = look.condensed)
  stage.lineLeftFmt = createTextFormat(stage.dwf, font, 12, leading = true, condensed = look.condensed)
  for side in 0 .. 1:
    stage.cardKeyFmt[side] = createTextFormat(stage.dwf, font, 22, weight = 700, leading = true, condensed = look.condensed)
    stage.cardFmt[side] = createTextFormat(stage.dwf, font, 12, leading = true, condensed = look.condensed)
  alignRight(stage.cardKeyFmt[0])
  alignRight(stage.cardFmt[0])
  var outlinePoints: seq[D2D1_POINT_2F]
  for (x, y) in look.outline: outlinePoints.add pt(x, y)
  stage.outline = createPolygon(stage.d2f, outlinePoints)
  if look.rail:
    proc corner(formatPointer: ptr ID2D1Factory, top, bottom, bar: float32): ptr ID2D1PathGeometry =
      var cornerPoints: seq[D2D1_POINT_2F]
      for (x, y) in elbow(6, top, 58, bottom, 24, bar, 18, 10): cornerPoints.add pt(x, y)
      createPolygon(formatPointer, cornerPoints)
    stage.elbowTop = corner(stage.d2f, 6, 72, 20)
    stage.elbowBot = corner(stage.d2f, 234, 168, 14)
    var textLayout = createTextLayout(stage.dwf, +$"LAUNCHONE", stage.wordLeftFmt, 1000, 30)
    stage.wordW = textLayout.caretX(9)
    release(textLayout)

  let tile = Center * look.scale + 12   # with room for the glow
  var (halfWidth, halfHeight) = (tile, tile)
  if look.arcs:
    halfWidth = max(halfWidth, look.distance + 20)
    halfHeight = max(halfHeight, look.distance * 0.8 + 6)
  if look.cards:
    halfWidth = max(halfWidth, max(look.distance - 30, tile + 14) + look.cardW + 20)
    halfHeight = max(halfHeight, 2 * (look.cardH + 20) + look.cardH / 2 + 26)
  if look.footer: halfWidth = max(halfWidth, 200)
  (stage.hudX, stage.hudY) = (halfWidth, halfHeight)
  (stage.hudW, stage.hudH) = (2 * halfWidth, 2 * halfHeight + (if look.footer: 38 else: 0))
  let dpi = if stage.dpi == 0: 96 else: stage.dpi
  stage.dpi = 0              # force a new image size
  stage.resize(dpi)

proc init*(stage: var Stage) =
  ## Create everything up front so that opening only has to draw (latency).
  stage.d2f = createD2DFactory()
  stage.dwf = createDWriteFactory()
  stage.rt = createDCRenderTarget(stage.d2f)
  stage.brush = createSolidBrush(stage.rt)
  stage.memDc = CreateCompatibleDC(0)
  stage.outroSec = 0.18
  var counter: LARGE_INTEGER
  QueryPerformanceFrequency(counter.addr)
  stage.freq = counter.QuadPart
  QueryPerformanceCounter(counter.addr)
  stage.rng = initRand(counter.QuadPart)
  stage.applySkin()

proc makeIcon*(stage: Stage, size: int, pixels: seq[uint32]): ptr ID2D1Bitmap =
  ## Icon pixels -> ID2D1Bitmap (the caller's cache). nil if there are no pixels.
  if pixels.len == 0: return nil
  var pixels = pixels
  if look.iconTint != 0:
    for pixel in pixels.mitems: pixel = tintPremultiplied(pixel, look.iconTint.int, OnAccent.int)
  try: createBitmap(stage.rt, size, size, pixels[0].unsafeAddr)
  except OSError: nil

proc resize*(stage: var Stage, dpi: int) =
  ## Recreate the DIB to match the monitor DPI; drawing afterwards happens in DIPs.
  if dpi == stage.dpi: return
  stage.dpi = dpi
  stage.pxW = scale(stage.hudW.int, dpi).int32
  stage.pxH = scale(stage.hudH.int, dpi).int32
  if stage.dib != 0:
    SelectObject(stage.memDc, stage.oldBmp)
    DeleteObject(stage.dib)
  var bitmapInfo = BITMAPINFO()
  bitmapInfo.bmiHeader.biSize = sizeof(BITMAPINFOHEADER).DWORD
  bitmapInfo.bmiHeader.biWidth = stage.pxW
  bitmapInfo.bmiHeader.biHeight = -stage.pxH      # top-down
  bitmapInfo.bmiHeader.biPlanes = 1
  bitmapInfo.bmiHeader.biBitCount = 32
  var bits: pointer
  stage.dib = CreateDIBSection(stage.memDc, bitmapInfo.addr, DIB_RGB_COLORS, bits.addr, 0, 0)
  if stage.dib == 0: raise newException(OSError, tr(mFailed, "CreateDIBSection"))
  stage.oldBmp = SelectObject(stage.memDc, stage.dib)
  bindDC(stage.rt, stage.memDc, stage.pxW, stage.pxH)
  setDpi(stage.rt, dpi.float32)

# --- Zustandswechsel ------------------------------------------------------------

proc enter(stage: var Stage, newState: StageState) =
  stage.state = newState
  stage.t0 = stage.t

proc shuffle*(stage: var Stage) =
  ## Pick a random animation mode other than the current one.
  let modeCount = ord(AnimMode.high) + 1
  stage.mode = AnimMode((ord(stage.mode) + 1 + stage.rng.rand(modeCount - 2)) mod modeCount)

proc start*(stage: var Stage) =
  stage.t = 0
  stage.last = 0
  stage.parts.setLen(0)
  if stage.mode == particles:
    for _ in 1 .. IdleDots:
      let angle = stage.rng.rand(2 * PI)
      let speed = stage.rng.rand(4.0 .. 10.0)
      stage.parts.add Particle(x: stage.rng.rand(30.0 .. 210.0), y: stage.rng.rand(30.0 .. 200.0),
                           vx: speed * cos(angle), vy: speed * sin(angle), size: stage.rng.rand(1.2 .. 2.0))
  stage.enter(idle)

proc busy*(stage: Stage): bool =
  ## While decaying, fading out and during a macro no keys are accepted and losing focus does not close.
  stage.state in {closing, macroSeq, dismissing}

proc macroProgress(stage: Stage): float =
  ## 0 until the last step, then 0..1 over the decay time.
  if stage.fired < stage.macroSteps.len: return 0
  clamp((stage.t - stage.t0 - (stage.macroSteps.len - 1).float * stage.macroStagger) / stage.macroClose, 0.0, 1.0)

proc launchMacro*(stage: var Stage, key, label: string, steps: seq[tuple[label: string, icon: ptr ID2D1Bitmap]],
                  staggerSec, closeSec: float, close: bool) =
  ## Start the sequence; the caller fires the steps itself as soon as dueStep releases them.
  stage.trigKey = +$key
  stage.trigLabel = +$label
  stage.trigIcon = nil
  stage.focused = false
  stage.macroSteps = steps
  stage.macroStagger = staggerSec
  stage.macroClose = max(closeSec, 0.01)
  stage.macroCloses = close
  stage.fired = 0
  stage.waves.setLen(0)
  stage.enter(macroSeq)

proc dueStep*(stage: var Stage, all = false): int =
  ## Next due macro step or -1. `all`: the rest at once (the tile is being closed right now).
  if stage.state != macroSeq or stage.fired >= stage.macroSteps.len: return -1
  if not all and stage.t - stage.t0 < stage.fired.float * stage.macroStagger: return -1
  result = stage.fired
  inc stage.fired

proc stepStarted*(stage: var Stage, stepIndex: int, focused: bool) =
  ## Fire a wave, show the step's icon and "stepIndex/n label".
  stage.waves.add (stage.t, false)
  stage.stepT = stage.t
  stage.trigIcon = stage.macroSteps[stepIndex].icon
  stage.trigLabel = +$((if focused: "◎ " else: "") & $(stepIndex + 1) & "/" & $stage.macroSteps.len & "  " & stage.macroSteps[stepIndex].label)

proc stepFailed*(stage: var Stage) =
  ## Short red partial pulse; the remaining steps carry on.
  if stage.state == macroSeq: stage.waves.add (stage.t, true)

proc launch*(stage: var Stage, key, label: string, icon: ptr ID2D1Bitmap, close: bool, focused = false) =
  stage.trigKey = +$key
  stage.trigLabel = +$(if focused: "◎ " & label else: label)
  stage.focused = focused
  stage.trigIcon = icon
  if stage.mode == particles:
    for dotIndex in 0 ..< BurstDots:
      let angle = dotIndex.float * 2 * PI / BurstDots + stage.rng.rand(-0.1 .. 0.1)
      let speed = stage.rng.rand(260.0 .. 420.0)
      stage.parts.add Particle(x: Center, y: CoreY, vx: speed * cos(angle), vy: speed * sin(angle),
                           maxLife: stage.rng.rand(0.45 .. 0.8), size: stage.rng.rand(1.2 .. 2.4))
  stage.enter(if close: closing else: triggerLaunch)

proc invalid*(stage: var Stage, key: string) =
  stage.trigKey = +$key
  stage.back = if stage.state == assign: assign else: idle
  stage.enter(triggerInvalid)

proc dismiss*(stage: var Stage) =
  ## Close without launching (Esc, hotkey, focus loss): just fade out.
  if stage.state != dismissing: stage.enter(dismissing)

proc setPeek*(stage: var Stage, on: bool) =
  if on and stage.state in {idle, triggerInvalid} and stage.back != assign: stage.enter(peek)
  elif not on and stage.state == peek: stage.enter(idle)

proc prompt*(stage: var Stage, name: string, icon: ptr ID2D1Bitmap) =
  ## Drag and drop: wait for the desired key.
  stage.assignName = +$name
  stage.assignIcon = icon
  stage.enter(assign)

proc cancelPrompt*(stage: var Stage) =
  if stage.state == assign or (stage.state == triggerInvalid and stage.back == assign):
    stage.back = idle
    stage.assignIcon = nil
    stage.enter(idle)

proc advance(stage: var Stage) =
  var now: LARGE_INTEGER
  QueryPerformanceCounter(now.addr)
  stage.dt = if stage.last != 0: min(float(now.QuadPart - stage.last) / stage.freq.float, 0.05) else: 0
  stage.t += stage.dt
  stage.last = now.QuadPart
  let stateAge = stage.t - stage.t0
  case stage.state
  of triggerInvalid:
    if stateAge >= InvalidSec: stage.enter(stage.back)
  of triggerLaunch:
    if stateAge >= stage.outroSec + KeepOpenHoldSec: stage.enter(idle)
  of macroSeq:
    if not stage.macroCloses and stage.macroProgress >= 1: stage.enter(idle)
  else: discard
  if stage.parts.len > 0:
    for particle in stage.parts.mitems:
      particle.step(stage.dt, if particle.maxLife > 0: 3.2 else: 0, 16, TileDip - 16)
    stage.parts.keepItIf(it.alive)

# --- Zeichnen -------------------------------------------------------------------

proc ring(stage: Stage, radius: float, color: D2D1_COLOR_F, lineWidth: float32) =
  setColor(stage.brush, color)
  drawEllipse(stage.rt, circle(Center, CoreY, radius), stage.brush, lineWidth)

proc text(stage: Stage, content: wstring, textFormat: ptr IDWriteTextFormat, rectangle: D2D1_RECT_F, color: D2D1_COLOR_F) =
  setColor(stage.brush, color)
  drawText(stage.rt, content, textFormat, rectangle, stage.brush)

proc drawRipple(stage: Stage, burst: float) =
  ## Idle: breathing ring + echo. burst (0..1, <0 = off): 3 shock waves out to the tile edge.
  let breathValue = breath(stage.t, 2.4)
  let cycle = (stage.t / 2.4) mod 1.0
  if burst < 0:
    stage.ring(30 + 60 * cycle, glow(0.22 * (1 - cycle)), 1.0)
    stage.ring(30 + 6 * breathValue, glow(0.35 + 0.3 * breathValue), 1.5)
    setColor(stage.brush, mix(rgb(Accent), rgb(Fg), breathValue * 0.5))
    fillEllipse(stage.rt, circle(Center, CoreY, 4.5 + 1.5 * breathValue), stage.brush)
  else:
    for ringIndex in 0 .. 2:
      let ringProgress = clamp((burst - ringIndex.float * 0.18) / 0.6, 0.0, 1.0)
      if ringProgress > 0 and ringProgress < 1:
        stage.ring(18 + 110 * easeOutCubic(ringProgress), glow(0.85 * (1 - ringProgress)), float32(0.5 + 2.5 * (1 - ringProgress)))

proc drawLissajous(stage: Stage, pluck: float) =
  ## Oszilloskop-Figur 3:2; `pluck` (0..1) zupft sie an: mehr Amplitude + hochfrequentes Zittern.
  const N = 140
  let amp = 1 + 0.35 * pluck
  let amplitudeX = 72 * amp
  let amplitudeY = 50 * amp
  let wobble = 9 * pluck
  for layer in 0 .. 1:                        # Nachleuchten + Hauptspur
    let delta = stage.t * 0.35 - layer.float * 0.22
    setColor(stage.brush, glow(if layer == 0: 0.75 else: 0.18))
    var prev = pt(0, 0)
    for sampleIndex in 0 .. N:
      let phase = 2 * PI * sampleIndex.float / N
      let cur = pt(Center + amplitudeX * sin(3 * phase + delta),
                   CoreY + amplitudeY * sin(2 * phase) + wobble * sin(13 * phase + 38 * stage.t))
      if sampleIndex > 0: drawLine(stage.rt, prev, cur, stage.brush, if layer == 0: 1.5 else: 1.0)
      prev = cur

proc drawParticles(stage: Stage) =
  for particleIndex, particle in stage.parts:
    if particle.maxLife > 0:
      let lifeFraction = 1 - particle.life / particle.maxLife
      setColor(stage.brush, rgb(Accent, lifeFraction).mix(rgb(Fg, lifeFraction), 0.3))
    else:
      setColor(stage.brush, glow(0.25 + 0.4 * breath(stage.t + particleIndex.float * 0.7, 3.0)))
    fillEllipse(stage.rt, circle(particle.x, particle.y, particle.size * (if not onLight: 1.0 else: 1.6)), stage.brush)   # hell: kleine Punkte gehen unter

proc polar(radius, angle: float): D2D1_POINT_2F = pt(Center + radius * cos(angle), CoreY + radius * sin(angle))

proc drawOrbit(stage: Stage, burst: float) =
  ## Atom: three tilted orbits with one electron each. burst: the orbits widen and spin faster.
  let eased = if burst < 0: 0.0 else: easeOutCubic(burst)
  let fade = if burst < 0: 1.0 else: 1 - burst
  let spin = stage.t * 0.25 + eased * 2.5
  for orbitIndex in 0 .. 2:
    let phi = spin + orbitIndex.float * PI / 3
    let (majorRadius, minorRadius) = (62 * (1 + 1.2 * eased), 22 * (1 + 1.2 * eased))
    proc at(angle: float): D2D1_POINT_2F =
      let (x, y) = (majorRadius * cos(angle), minorRadius * sin(angle))
      pt(Center + x * cos(phi) - y * sin(phi), CoreY + x * sin(phi) + y * cos(phi))
    setColor(stage.brush, glow(0.28 * fade))
    var prev = at(0)
    for pointIndex in 1 .. 48:
      let cur = at(2 * PI * pointIndex.float / 48)
      drawLine(stage.rt, prev, cur, stage.brush, 1.0)
      prev = cur
    setColor(stage.brush, glow(0.9 * fade))
    fillEllipse(stage.rt, circle(at(stage.t * (1.3 + 0.4 * orbitIndex.float) * (1 + 3 * eased) + orbitIndex.float * 2).x,
                             at(stage.t * (1.3 + 0.4 * orbitIndex.float) * (1 + 3 * eased) + orbitIndex.float * 2).y, 3.2), stage.brush)
  setColor(stage.brush, mix(rgb(Accent), rgb(Fg), 0.3 * breath(stage.t, 2.4)))
  fillEllipse(stage.rt, circle(Center, CoreY, (5 + 1.5 * breath(stage.t, 2.4)) * fade), stage.brush)

proc drawVortex(stage: Stage, burst: float) =
  ## Three spiral arms of dots that turn slowly. burst: the arms unwind outwards.
  let eased = if burst < 0: 0.0 else: easeOutCubic(burst)
  let fade = if burst < 0: 1.0 else: 1 - burst
  for arm in 0 .. 2:
    for dotIndex in 0 .. 13:
      let radius = (10 + dotIndex.float * 5.5) * (1 + 1.6 * eased)
      let angle = arm.float * 2 * PI / 3 + dotIndex.float * 0.32 * (1 - 0.7 * eased) + stage.t * 0.9
      let fadeFactor = 1 - dotIndex / 14
      setColor(stage.brush, glow((0.2 + 0.7 * fadeFactor) * fade))
      let position = polar(radius, angle)
      fillEllipse(stage.rt, circle(position.x, position.y, (1.0 + 2.2 * fadeFactor) * (if not onLight: 1.0 else: 1.3)), stage.brush)

proc drawBars(stage: Stage, burst: float) =
  ## Equaliser: nine bars, symmetric around the centre. burst: all swing fully and fade.
  const N = 9
  let fade = if burst < 0: 1.0 else: 1 - burst
  for barIndex in 0 ..< N:
    let x = Center + (barIndex.float - (N - 1) / 2) * 15
    let wave = 0.5 + 0.5 * sin(stage.t * (2.1 + 0.37 * barIndex.float) + barIndex.float * 1.7)
    let envelope = 1 - abs(barIndex.float - (N - 1) / 2) / N           # slightly shorter on the outside
    var barHeight = (8 + 34 * wave) * envelope
    if burst >= 0: barHeight = barHeight + 70 * (1 - burst) * envelope * (0.7 + 0.3 * wave)
    setColor(stage.brush, glow((0.35 + 0.45 * wave) * fade))
    fillRoundedRect(stage.rt, D2D1_ROUNDED_RECT(rect: rect(x - 4, CoreY - barHeight, x + 4, CoreY + barHeight), radiusX: 4, radiusY: 4), stage.brush)

proc drawPolygon(stage: Stage, burst: float) =
  ## Triangle, square and hexagon nested, rotating in opposite directions. burst: spin up and fly apart.
  let eased = if burst < 0: 0.0 else: easeOutCubic(burst)
  let fade = if burst < 0: 1.0 else: 1 - burst
  let breathValue = breath(stage.t, 2.4)
  for (sides, baseRadius, speed) in [(3, 26.0, 0.6), (4, 44.0, -0.4), (6, 62.0, 0.25)]:
    let rot = stage.t * speed * (1 + 6 * eased) - PI / 2
    let scaledRadius = (baseRadius + 3 * breathValue) * (1 + 1.3 * eased)
    setColor(stage.brush, glow((0.3 + 0.35 * (1 - baseRadius / 70)) * fade))
    for cornerIndex in 0 ..< sides:
      drawLine(stage.rt, polar(scaledRadius, rot + 2 * PI * cornerIndex.float / sides.float), polar(scaledRadius, rot + 2 * PI * (cornerIndex + 1).float / sides.float),
               stage.brush, 1.5)

proc ease(burst: float): (float, float) =
  ## (swing, opacity) for burst; idle (<0) = (0, 1).
  if burst < 0: (0.0, 1.0) else: (easeOutCubic(burst), 1 - burst)

proc dot(stage: Stage, center: D2D1_POINT_2F, radius: float, color: D2D1_COLOR_F) =
  setColor(stage.brush, color)
  fillEllipse(stage.rt, circle(center.x, center.y, radius * (if not onLight: 1.0 else: 1.3)), stage.brush)

template curve(stage: Stage, segments: int, color: D2D1_COLOR_F, lineWidth: float, pointExpression: untyped) =
  ## Polyline of `segments` segments; `pointExpression` is a point expression in `fraction` ∈ 0..1.
  setColor(stage.brush, color)
  var prev, cur: D2D1_POINT_2F
  for segmentIndex in 0 .. segments:
    let fraction {.inject.} = segmentIndex / segments
    cur = pointExpression
    if segmentIndex > 0: drawLine(stage.rt, prev, cur, stage.brush, lineWidth.float32)
    prev = cur

proc drawWaves(stage: Stage, burst: float) =
  ## Three superimposed sine waves. burst: the amplitude jumps up, the waves run faster.
  let (eased, fade) = ease(burst)
  for waveIndex in 0 .. 2:
    let amp = (14 + 6 * waveIndex.float) * (1 + 2 * eased)
    let phase = stage.t * (1.2 + 0.5 * waveIndex.float) * (1 + 4 * eased) + waveIndex.float * 2.1
    stage.curve(60, glow((0.7 - 0.2 * waveIndex.float) * fade), 1.5):
      pt(40 + 160 * fraction, CoreY + amp * sin(2 * PI * (1.5 + 0.5 * waveIndex.float) * fraction + phase) * sin(PI * fraction))

proc drawGrid(stage: Stage, burst: float) =
  ## 7x7 dot grid with a wave travelling out from the centre. burst: the dots are pushed outwards.
  let (eased, fade) = ease(burst)
  for column in -3 .. 3:
    for row in -3 .. 3:
      let distance = sqrt(float(column * column + row * row))
      let wave = 0.5 + 0.5 * sin(stage.t * 3 - distance * 1.2)
      let push = 1 + 0.8 * eased * (1 + distance / 4)
      stage.dot(pt(Center + column.float * 18 * push, CoreY + row.float * 15 * push), 1.2 + 1.6 * wave,
            glow((0.15 + 0.6 * wave) * fade))

proc drawSunflower(stage: Stage, burst: float) =
  ## Phyllotaxis: dots at the golden angle, turning slowly. burst: the blossom opens.
  let (eased, fade) = ease(burst)
  let golden = PI * (3 - sqrt(5.0))
  for seedIndex in 1 .. 90:
    let fadeFactor = 1 - seedIndex / 90
    let breathValue = breath(stage.t - seedIndex.float * 0.03, 2.4)
    stage.dot(polar(6.5 * sqrt(seedIndex.float) * (1 + 1.2 * eased), seedIndex.float * golden + stage.t * 0.3),
          0.8 + 1.4 * fadeFactor * (0.7 + 0.3 * breathValue), glow((0.2 + 0.6 * fadeFactor) * fade))

proc drawRadar(stage: Stage, burst: float) =
  ## Radar screen: rotating sweep with afterglow, blips light up as it passes. burst: a ring flashes outwards.
  let (eased, fade) = ease(burst)
  let sweepAngle = stage.t * 2.2 * (1 + 2 * eased)
  for ringRadius in [30.0, 60.0]: stage.ring(ringRadius, glow(0.15 * fade), 1.0)
  for trailIndex in 0 .. 11:
    let trailFade = 1 - trailIndex / 12
    setColor(stage.brush, glow(0.75 * trailFade * trailFade * fade))
    drawLine(stage.rt, pt(Center, CoreY), polar(62, sweepAngle - trailIndex.float * 0.07), stage.brush, 1.5)
  for (ringRadius, blipAngle) in [(40.0, 1.0), (52.0, 3.7), (24.0, 5.1)]:
    stage.dot(polar(ringRadius, blipAngle), 2.5, glow(0.9 * exp(-1.2 * floorMod(sweepAngle - blipAngle, 2 * PI)) * fade))
  if burst >= 0: stage.ring(20 + 100 * eased, glow(0.8 * fade), 2.0)

proc heartbeat(position: float): float =
  ## One heartbeat on position ∈ 0..1: P wave, QRS spikes, T wave.
  proc peak(center, width: float): float = exp(-(((position - center) / width) ^ 2))   # unary minus binds tighter than ^
  0.12 * peak(0.2, 0.04) - 0.15 * peak(0.36, 0.012) + peak(0.4, 0.015) - 0.3 * peak(0.44, 0.015) + 0.25 * peak(0.65, 0.06)

proc drawPulse(stage: Stage, burst: float) =
  ## ECG line written from left to right. burst: strong swing across the full width.
  let (eased, fade) = ease(burst)
  let head = (stage.t * 0.6) mod 1.0
  let amp = 45 * (1 + 0.8 * eased)
  var prev = pt(30, CoreY)
  for sampleIndex in 1 .. 90:
    let fraction = sampleIndex / 90
    let behind = 1 - floorMod(head - fraction, 1.0)
    let cur = pt(30 + 180 * fraction, CoreY - amp * heartbeat((fraction * 2) mod 1.0))
    setColor(stage.brush, glow(min(1.0, 0.85 * behind * behind + 0.6 * eased) * fade))
    drawLine(stage.rt, prev, cur, stage.brush, 1.5)
    prev = cur
  stage.dot(pt(30 + 180 * head, CoreY - amp * heartbeat((head * 2) mod 1.0)), 2.5, glow(0.9 * fade))

proc drawHelix(stage: Stage, burst: float) =
  ## DNA double helix rotating around its long axis. burst: the strands tear apart.
  let (eased, fade) = ease(burst)
  const N = 16
  for stepIndex in 0 ..< N:
    let x = 45 + 150 * stepIndex / (N - 1)
    let phase = stepIndex.float * 0.5 + stage.t * 1.6
    let amp = 34 * (1 + 1.5 * eased)
    let (y1, y2) = (CoreY + amp * sin(phase), CoreY - amp * sin(phase))
    let depth = 0.5 + 0.5 * cos(phase)   # brighter and larger in front
    setColor(stage.brush, glow(0.18 * fade * (1 - eased)))
    drawLine(stage.rt, pt(x, y1), pt(x, y2), stage.brush, 1.0)
    stage.dot(pt(x, y1), 1.5 + 1.5 * depth, glow((0.3 + 0.6 * depth) * fade))
    stage.dot(pt(x, y2), 1.5 + 1.5 * (1 - depth), glow((0.3 + 0.6 * (1 - depth)) * fade))

proc drawRays(stage: Stage, burst: float) =
  ## Ring of rays, each ray breathes with an offset. burst: the rays shoot out to the edge.
  let (eased, fade) = ease(burst)
  const N = 24
  for rayIndex in 0 ..< N:
    let angle = 2 * PI * rayIndex.float / N + stage.t * 0.15
    let pulse = 0.5 + 0.5 * sin(stage.t * 2.2 + rayIndex.float * 0.9)
    let innerRadius = 18 + 60 * eased
    setColor(stage.brush, glow((0.25 + 0.55 * pulse) * fade))
    drawLine(stage.rt, polar(innerRadius, angle), polar(innerRadius + (10 + 28 * pulse) * (1 + 1.5 * eased), angle), stage.brush, 2.0)

proc drawRose(stage: Stage, burst: float) =
  ## Rose curve radius = cos(2.5·θ) with afterglow, turning slowly. burst: the blossom grows and spins up.
  let (eased, fade) = ease(burst)
  let rot = stage.t * 0.3 * (1 + 5 * eased)
  let radius = 62 * (1 + 0.8 * eased) * (0.9 + 0.1 * breath(stage.t, 2.4))
  for layer in 0 .. 1:
    let lag = layer.float * 0.12
    stage.curve(200, glow((if layer == 0: 0.7 else: 0.18) * fade), (if layer == 0: 1.5 else: 1.0)):
      polar(radius * cos(2.5 * 4 * PI * fraction), 4 * PI * fraction + rot - lag)

proc drawArcs(stage: Stage, burst: float) =
  ## Three concentric arcs circling in opposite directions. burst: the arcs close into a ring and widen.
  let (eased, fade) = ease(burst)
  for arcIndex in 0 .. 2:
    let radius = (26 + 18 * arcIndex.float) * (1 + 0.8 * eased)
    let sweep = (0.9 + 0.5 * sin(stage.t * 1.3 + arcIndex.float)) * (1 - eased) + 2 * PI * eased
    let start = stage.t * (if arcIndex mod 2 == 0: 1.4 else: -1.0) * (1 + 0.3 * arcIndex.float)
    stage.curve(40, glow((0.75 - 0.15 * arcIndex.float) * fade), 3.0 - 0.6 * arcIndex.float):
      polar(radius, start + sweep * fraction)

proc drawTunnel(stage: Stage, burst: float) =
  ## Squares fly forward out of the depth. burst: the flight accelerates strongly.
  let (eased, fade) = ease(burst)
  const N = 6
  let travel = stage.t * 0.35 + eased * 1.5
  for squareIndex in 0 ..< N:
    let depth = floorMod(squareIndex / N + travel, 1.0)    # 0 = fern, 1 = nah
    let radius = 8 + 80 * depth * depth
    let rot = depth * 1.2 + stage.t * 0.2
    setColor(stage.brush, glow(sin(PI * depth) * 0.7 * fade))
    for cornerIndex in 0 .. 3:
      drawLine(stage.rt, polar(radius, rot + cornerIndex.float * PI / 2), polar(radius, rot + (cornerIndex + 1).float * PI / 2),
               stage.brush, float32(0.8 + 1.5 * depth))

proc noise(index: int, salt: float): float =
  ## Fixed pseudo-random 0..1 per index: animations without stored state.
  let raw = sin(index.float * 12.9898 + salt * 78.233) * 43758.5453
  raw - floor(raw)

proc drawStars(stage: Stage, burst: float) =
  ## Star field: stars fly in from the centre. burst: warp, the stars draw trails.
  let (eased, fade) = ease(burst)
  for starIndex in 0 ..< 40:
    let angle = 2 * PI * noise(starIndex, 1)
    let depth = floorMod(noise(starIndex, 2) + stage.t * 0.25 + eased * 0.8, 1.0)    # 0 = fern, 1 = nah
    let radius = 4 + 110 * depth * depth
    if eased > 0:
      setColor(stage.brush, glow(0.7 * depth * fade))
      drawLine(stage.rt, polar(radius * (1 - 0.4 * eased), angle), polar(radius, angle), stage.brush, float32(0.6 + 1.5 * depth))
    stage.dot(polar(radius, angle), 0.5 + 1.8 * depth, glow((0.2 + 0.7 * depth) * fade))

proc drawClock(stage: Stage, burst: float) =
  ## Clock face with twelve ticks and two hands. burst: the hands whirl, the face widens.
  let (eased, fade) = ease(burst)
  let radius = 58 * (1 + 0.6 * eased)
  for tickIndex in 0 ..< 12:
    let angle = 2 * PI * tickIndex.float / 12
    setColor(stage.brush, glow((if tickIndex mod 3 == 0: 0.6 else: 0.3) * fade))
    drawLine(stage.rt, polar(radius - (if tickIndex mod 3 == 0: 9.0 else: 5.0), angle), polar(radius, angle), stage.brush, 1.5)
  let minuteAngle = stage.t * 1.2 + eased * 12 - PI / 2
  setColor(stage.brush, glow(0.8 * fade))
  drawLine(stage.rt, pt(Center, CoreY), polar(radius * 0.8, minuteAngle), stage.brush, 1.5)
  setColor(stage.brush, glow(0.6 * fade))
  drawLine(stage.rt, pt(Center, CoreY), polar(radius * 0.5, stage.t * 0.1 + eased * 2 - PI / 2), stage.brush, 2.5)
  stage.dot(pt(Center, CoreY), 3.5, glow(0.9 * fade))

proc drawPendulums(stage: Stage, burst: float) =
  ## Pendulum wave: twelve pendulums of slightly different frequency drift apart and back together. burst: large swing.
  let (eased, fade) = ease(burst)
  const N = 12
  for pendulumIndex in 0 ..< N:
    let x = 42 + 156 * pendulumIndex / (N - 1)
    let y = CoreY + 10 + 32 * (1 + 1.2 * eased) * sin(stage.t * (1.2 + 0.12 * pendulumIndex.float))
    setColor(stage.brush, glow(0.15 * fade))
    drawLine(stage.rt, pt(x, CoreY - 50), pt(x, y), stage.brush, 1.0)
    stage.dot(pt(x, y), 3.5, glow(0.75 * fade))

proc drawSnow(stage: Stage, burst: float) =
  ## Snowfall with sideways tumbling. burst: the flakes are blown away from the centre.
  let (eased, fade) = ease(burst)
  for flakeIndex in 0 ..< 36:
    var y = 30 + floorMod(noise(flakeIndex, 4) * 160 + stage.t * (12 + 14 * noise(flakeIndex, 3)), 160.0)
    var x = 30 + 180 * noise(flakeIndex, 5) + 6 * sin(stage.t * 1.3 + flakeIndex.float)
    let (offsetX, offsetY) = (x - Center, y - CoreY)
    let distance = max(1.0, sqrt(offsetX * offsetX + offsetY * offsetY))
    x += offsetX / distance * 90 * eased
    y += offsetY / distance * 90 * eased
    stage.dot(pt(x, y), 0.8 + 1.4 * noise(flakeIndex, 6), glow((0.25 + 0.5 * noise(flakeIndex, 6)) * fade))

proc spiroPt(angle, distortion, radius, rot: float): D2D1_POINT_2F =
  ## Hypotrochoid (R=5, r=3), normalised to the radius `radius` and rotated by rot.
  let (x, y) = ((2 * cos(angle) + 1.6 * distortion * cos(2 / 3 * angle)) / (2 + 1.6 * distortion),
                (2 * sin(angle) - 1.6 * distortion * sin(2 / 3 * angle)) / (2 + 1.6 * distortion))
  pt(Center + radius * (x * cos(rot) - y * sin(rot)), CoreY + radius * (x * sin(rot) + y * cos(rot)))

proc drawSpiro(stage: Stage, burst: float) =
  ## Spirograph that slowly deforms. burst: grows and spins up.
  let (eased, fade) = ease(burst)
  let distortion = 0.6 + 0.25 * sin(stage.t * 0.4)
  let rot = stage.t * 0.2 + 3 * eased
  let radius = 62 * (1 + 0.7 * eased)
  stage.curve(300, glow(0.55 * fade), 1.0):
    spiroPt(6 * PI * fraction, distortion, radius, rot)

proc drawHoneycomb(stage: Stage, burst: float) =
  ## Seven honeycomb cells that light up one after another. burst: the cells fly apart.
  let (eased, fade) = ease(burst)
  const R = 20.0
  for cellIndex in 0 .. 6:
    let cellCenter = if cellIndex == 0: pt(Center, CoreY)
            else: polar(R * sqrt(3.0) * (1 + 1.5 * eased), PI / 6 + (cellIndex - 1).float * PI / 3)
    let glowWave = 0.5 + 0.5 * sin(stage.t * 2 - cellIndex.float * 0.9)
    setColor(stage.brush, glow((0.2 + 0.6 * glowWave) * fade))
    for sideIndex in 0 ..< 6:
      let (startAngle, endAngle) = (sideIndex.float * PI / 3, (sideIndex + 1).float * PI / 3)
      drawLine(stage.rt, pt(cellCenter.x + (R - 2) * cos(startAngle), cellCenter.y + (R - 2) * sin(startAngle)),
               pt(cellCenter.x + (R - 2) * cos(endAngle), cellCenter.y + (R - 2) * sin(endAngle)), stage.brush, 1.5)

proc drawBounce(stage: Stage, burst: float) =
  ## Five balls bounce with an offset along a line. burst: all jump out of the picture.
  let (eased, fade) = ease(burst)
  let ground = CoreY + 40
  setColor(stage.brush, glow(0.2 * fade))
  drawLine(stage.rt, pt(50, ground + 5), pt(190, ground + 5), stage.brush, 1.0)
  for ballIndex in 0 ..< 5:
    let phase = (stage.t * 1.1 + ballIndex.float * 0.2) mod 1.0
    let jumpHeight = 4 * phase * (1 - phase) * 55
    stage.dot(pt(64 + ballIndex.float * 28, ground - jumpHeight - 150 * eased), 4.5, glow((0.4 + 0.4 * jumpHeight / 55) * fade))

proc drawInfinity(stage: Stage, burst: float) =
  ## A comet draws a lying figure eight with a glowing tail. burst: the eight widens, the comet races.
  let (eased, fade) = ease(burst)
  let scale = 70 * (1 + 0.6 * eased)
  let head = stage.t * 1.1 + 6 * eased
  proc lem(angle: float): D2D1_POINT_2F =
    let denominator = 1 + sin(angle) * sin(angle)
    pt(Center + scale * cos(angle) / denominator, CoreY + scale * sin(angle) * cos(angle) / denominator)
  stage.curve(80, glow(0.12 * fade), 1.0):
    lem(2 * PI * fraction)
  for tailIndex in 0 ..< 24:
    let tailFade = 1 - tailIndex / 24
    stage.dot(lem(head - tailIndex.float * 0.06), 0.6 + 2.6 * tailFade, glow(0.85 * tailFade * fade))

proc drawCube(stage: Stage, burst: float) =
  ## Wireframe cube rotating around two axes. burst: spins up and grows.
  let (eased, fade) = ease(burst)
  let (yaw, pitch) = (stage.t * 0.7 + 4 * eased, stage.t * 0.45 + 2 * eased)
  let size = 30 * (1 + 0.9 * eased)
  var corners: array[8, D2D1_POINT_2F]
  var depth: array[8, float]
  for cornerIndex in 0 ..< 8:
    var (x, y, z) = (float((cornerIndex and 1) * 2 - 1), float((cornerIndex shr 1 and 1) * 2 - 1), float((cornerIndex shr 2 and 1) * 2 - 1))
    (x, z) = (x * cos(yaw) + z * sin(yaw), z * cos(yaw) - x * sin(yaw))
    (y, z) = (y * cos(pitch) - z * sin(pitch), y * sin(pitch) + z * cos(pitch))
    let persp = 4 / (4 + z)
    corners[cornerIndex] = pt(Center + x * size * persp, CoreY + y * size * persp)
    depth[cornerIndex] = z
  for firstCorner in 0 ..< 8:
    for bit in [1, 2, 4]:
      if (firstCorner and bit) == 0:
        let secondCorner = firstCorner or bit
        setColor(stage.brush, glow((0.5 - 0.1 * (depth[firstCorner] + depth[secondCorner])) * fade))   # hinten dunkler
        drawLine(stage.rt, corners[firstCorner], corners[secondCorner], stage.brush, 1.5)

proc blobR(angle, t, eased: float): float =
  (44 + 60 * eased) * (1 + (0.08 + 0.25 * eased) *
    (sin(3 * angle + t * 1.3) + 0.6 * sin(5 * angle - t * 1.9) + 0.4 * sin(7 * angle + t * 0.7)) / 2)

proc drawBlob(stage: Stage, burst: float) =
  ## Soft ring whose edge is deformed by three waves. burst: the edge swings out and widens.
  let (eased, fade) = ease(burst)
  for layer in 0 .. 1:
    let layerTime = stage.t - layer.float * 0.25
    stage.curve(120, glow((if layer == 0: 0.7 else: 0.2) * fade), (if layer == 0: 1.5 else: 1.0)):
      polar(blobR(2 * PI * fraction, layerTime, eased), 2 * PI * fraction)

proc drawShape(stage: Stage, burst: float) =
  ## Common dispatcher for all modes with a burst parameter (<0 = idle).
  case stage.mode
  of ripple: stage.drawRipple(burst)
  of orbit: stage.drawOrbit(burst)
  of vortex: stage.drawVortex(burst)
  of bars: stage.drawBars(burst)
  of polygon: stage.drawPolygon(burst)
  of waves: stage.drawWaves(burst)
  of grid: stage.drawGrid(burst)
  of sunflower: stage.drawSunflower(burst)
  of radar: stage.drawRadar(burst)
  of pulse: stage.drawPulse(burst)
  of helix: stage.drawHelix(burst)
  of rays: stage.drawRays(burst)
  of rose: stage.drawRose(burst)
  of arcs: stage.drawArcs(burst)
  of tunnel: stage.drawTunnel(burst)
  of stars: stage.drawStars(burst)
  of clock: stage.drawClock(burst)
  of pendulums: stage.drawPendulums(burst)
  of snow: stage.drawSnow(burst)
  of spiro: stage.drawSpiro(burst)
  of honeycomb: stage.drawHoneycomb(burst)
  of bounce: stage.drawBounce(burst)
  of infinity: stage.drawInfinity(burst)
  of cube: stage.drawCube(burst)
  of blob: stage.drawBlob(burst)
  of lissajous, particles: discard

proc drawIdle(stage: Stage) =
  case stage.mode
  of lissajous: stage.drawLissajous(0)
  of particles: stage.drawParticles()
  else: stage.drawShape(-1)

proc drawBurst(stage: Stage, progress, timeSinceLaunch: float) =
  case stage.mode
  of lissajous: stage.drawLissajous(exp(-7 * timeSinceLaunch))
  of particles: stage.drawParticles()
  else: stage.drawShape(progress)

proc drawFocus(stage: Stage, progress: float) =
  ## Focus instead of launch: a frame contracts from the tile edge and snaps in (counterpart to the outward pulse).
  let eased = easeOutCubic(min(1.0, progress * 1.6))
  setTransform(stage.rt, stage.transform(1 - 0.16 * eased, 0))
  setColor(stage.brush, glow(0.95 * (1 - progress)))
  drawGeometry(stage.rt, stage.outline, stage.brush, float32(1 + 2.5 * (1 - eased)))
  setTransform(stage.rt, stage.transform(1, 0))

proc drawCore(stage: Stage, strength: float) =
  ## Light core behind key and animation, with a horizontal and a vertical lens flare.
  if not look.core: return
  stage.coreBrush.setOpacity(strength)
  fillEllipse(stage.rt, circle(Center, CoreY, 100), stage.coreBrush)
  stage.coreBrush.setOpacity(min(1.0, strength * 1.6))
  fillEllipse(stage.rt, D2D1_ELLIPSE(point: pt(Center, CoreY), radiusX: 100, radiusY: 2), stage.coreBrush)
  fillEllipse(stage.rt, D2D1_ELLIPSE(point: pt(Center, CoreY), radiusX: 2, radiusY: 85), stage.coreBrush)

proc drawSparks(stage: Stage, progress: float) =
  ## Spark explosion on launch, in the three frame colours.
  let eased = easeOutCubic(progress)
  for sparkIndex in 0 ..< 130:
    let angle = 2 * PI * noise(sparkIndex, 7)
    let radius = 34 + (12 + 62 * noise(sparkIndex, 8)) * eased
    let sparkColor = case sparkIndex mod 6
      of 0: Edge3
      of 1, 2: Edge2
      else: Edge1
    setColor(stage.brush, rgb(sparkColor, (0.35 + 0.65 * noise(sparkIndex, 9)) * (1 - 0.6 * progress)))
    drawLine(stage.rt, polar(radius, angle), polar(radius + 3 + 16 * noise(sparkIndex, 10) * (1 - 0.5 * eased), angle), stage.brush, float32(0.6 + noise(sparkIndex, 11)))

proc drawIcon(stage: Stage, icon: ptr ID2D1Bitmap, x, y, size: float) =
  if icon != nil: drawBitmap(stage.rt, icon, rect(x, y, x + size, y + size), 1)

proc styled(): bool = look.rail or look.console   # tile with its own header and footer line

proc caps(text: string): string = (if styled(): text.toUpper else: text)

proc inner(): D2D1_RECT_F =
  ## Area of the tile for animation and text.
  if look.rail: rect(36, 44, 234, 216)
  elif look.console: rect(8, 44, 232, 213)
  else: rect(0, 0, TileDip, TileDip)

proc fill(stage: Stage, rectangle: D2D1_RECT_F, color: D2D1_COLOR_F, radius = 0.0) =
  setColor(stage.brush, color)
  fillRoundedRect(stage.rt, D2D1_ROUNDED_RECT(rect: rectangle, radiusX: radius, radiusY: radius), stage.brush)

proc drawRail(stage: Stage) =
  ## Side rail with header bar (wordmark, hotkey) and footer bar.
  for geometry in [stage.elbowTop, stage.elbowBot]:
    setColor(stage.brush, rgb(Edge1))
    fillGeometry(stage.rt, geometry, stage.brush)
  for (top, bottom, color) in [(75.0, 104.0, Edge2), (107.0, 133.0, Edge3), (136.0, 165.0, Edge2)]: stage.fill(rect(6, top, 30, bottom), rgb(color))
  proc tail(left, top, bottom: float) =   # bar from `l`, two colour fields and a round end
    stage.fill(rect(left, top, 200, bottom), rgb(Edge1))
    stage.fill(rect(203, top, 211, bottom), rgb(Edge2))
    stage.fill(rect(214, top, 222, bottom), rgb(Edge3))
    stage.fill(rect(225, top, 234, bottom), rgb(Edge1), 5)
    stage.fill(rect(225, top, 229, bottom), rgb(Edge1))
  stage.text(+$"LAUNCHONE", stage.wordLeftFmt, rect(63, 3, 200, 29), rgb(Fg))
  stage.text(+$("HOTKEY: " & stage.hotkey), stage.lineLeftFmt, rect(63, 28, 234, 42), rgb(Sub))
  tail(min(195.0, 63 + stage.wordW + 5), 6, 26)
  tail(61, 220, 234)

proc drawPlate(stage: Stage, rectangle: D2D1_RECT_F) =
  ## Metal plate with a light edge on top, a shadow edge and four screws.
  let box = D2D1_ROUNDED_RECT(rect: rectangle, radiusX: 4, radiusY: 4)
  stage.plateBrush.place(rectangle)
  fillRoundedRect(stage.rt, box, stage.plateBrush)
  setColor(stage.brush, rgb(0, 0.7))
  drawRoundedRect(stage.rt, box, stage.brush, 1)
  setColor(stage.brush, rgb(0xFFFFFF, 0.13))
  drawLine(stage.rt, pt(rectangle.left + 4, rectangle.top + 1), pt(rectangle.right - 4, rectangle.top + 1), stage.brush, 1)
  for x in [rectangle.left + 5, rectangle.right - 5]:
    for y in [rectangle.top + 5, rectangle.bottom - 5]:
      setColor(stage.brush, rgb(0, 0.75))
      fillEllipse(stage.rt, circle(x, y, 1.8), stage.brush)
      setColor(stage.brush, rgb(0xFFFFFF, 0.2))
      drawLine(stage.rt, pt(x - 1, y - 1), pt(x + 1, y + 1), stage.brush, 0.8)

proc drawScreen(stage: Stage, rectangle: D2D1_RECT_F, radius: float) =
  stage.fill(rectangle, rgb(0), radius)
  stage.screenBrush.place(rectangle)
  fillRoundedRect(stage.rt, D2D1_ROUNDED_RECT(rect: rectangle, radiusX: radius, radiusY: radius), stage.screenBrush)

proc drawScanlines(stage: Stage, rectangle: D2D1_RECT_F, radius: float) =
  ## Scan lines and border of the picture tube, drawn over the content.
  setColor(stage.brush, rgb(0, 0.22))
  var y = rectangle.top + 2.0
  while y < rectangle.bottom - 1:   # correspondingly shorter in the rounded corners
    let cornerInset = max(0.0, radius - min(y - rectangle.top, rectangle.bottom - y))
    let lineInset = radius - sqrt(max(0.0, radius * radius - cornerInset * cornerInset)) + 1
    drawLine(stage.rt, pt(rectangle.left + lineInset, y), pt(rectangle.right - lineInset, y), stage.brush, 1)
    y += 3
  let box = D2D1_ROUNDED_RECT(rect: rectangle, radiusX: radius, radiusY: radius)
  setColor(stage.brush, rgb(0, 0.85)); drawRoundedRect(stage.rt, box, stage.brush, 2)
  setColor(stage.brush, rgb(Sub, 0.35)); drawRoundedRect(stage.rt, box, stage.brush, 0.8)

proc drawConsole(stage: Stage) =
  ## Header plate with wordmark, picture tube, footer plate with hotkey.
  stage.drawPlate(rect(2, 2, 238, 41))
  stage.drawPlate(rect(2, 42, 238, 215))
  stage.drawPlate(rect(2, 216, 238, 238))
  stage.text(+$"LAUNCHONE", stage.wordFmt, rect(0, 5, TileDip, 27), rgb(Accent))
  stage.text(+$look.subtitle, stage.microFmt, rect(0, 26, TileDip, 37), rgb(Sub))
  for x in [24.0, 216.0]:
    setColor(stage.brush, rgb(Sub, 0.7))
    drawLine(stage.rt, pt(x - 8, 21), pt(x + 8, 21), stage.brush, 0.8)
    drawLine(stage.rt, pt(x, 13), pt(x, 29), stage.brush, 0.8)
    drawEllipse(stage.rt, circle(x, 21, 4), stage.brush, 0.8)
  stage.text(+$("HOTKEY • " & stage.hotkey), stage.hintFmt, rect(0, 217, TileDip, 237), rgb(Sub))
  stage.drawScreen(inner(), 15)

proc drawTitle(stage: Stage, line: wstring, icon: ptr ID2D1Bitmap, color: D2D1_COLOR_F) =
  ## Wordmark and status line at the bottom edge of the tile, with the icon next to it on the left.
  let bounds = inner()
  if styled():             # the wordmark sits in the header
    if icon == nil: stage.text(+$caps($line), stage.hintFmt, rect(bounds.left, 190, bounds.right, 210), color)
    else:
      stage.drawIcon(icon, bounds.left + 12, 168, 38)
      stage.text(+$caps($line), stage.lineLeftFmt, rect(bounds.left + 60, 177, bounds.right - 8, 199), color)
  elif not look.title: stage.text(line, stage.hintFmt, rect(0, TileDip - 36, TileDip, TileDip - 12), color)
  elif icon == nil:
    stage.text(+$"LAUNCHONE", stage.wordFmt, rect(0, 174, TileDip, 198), mix(rgb(Accent), rgb(Fg), 0.6))
    stage.text(line, stage.hintFmt, rect(14, 198, TileDip - 14, 216), color)
  else:
    stage.drawIcon(icon, 28, 176, 38)
    stage.text(+$"LAUNCHONE", stage.wordLeftFmt, rect(76, 174, TileDip - 12, 198), mix(rgb(Accent), rgb(Fg), 0.6))
    stage.text(line, stage.lineLeftFmt, rect(76, 198, TileDip - 14, 216), color)

proc drawLaunchInfo(stage: Stage, zoom: float) =
  ## "[T]" with a glow fringe, scaled around the centre, plus icon and program name.
  setTransform(stage.rt, stage.transform(zoom, 0))
  if not look.title and not styled():   # without a wordmark: key, icon and name stacked
    stage.text(stage.trigKey, stage.keyFmt, rect(0, 28, TileDip, 100), mix(rgb(Accent), rgb(Fg), 0.35))
    stage.drawIcon(stage.trigIcon, Center - IconDip / 2, 104, IconDip)
    stage.text(stage.trigLabel, stage.labelFmt, rect(8, 152, TileDip - 8, 182), rgb(Fg))
    setTransform(stage.rt, stage.transform(1, 0))
    return
  let key = +$("[ " & $stage.trigKey & " ]")
  for copyIndex in 0 ..< 8:
    let (offsetX, offsetY) = (2.4 * cos(copyIndex.float * PI / 4), 2.4 * sin(copyIndex.float * PI / 4))
    stage.text(key, stage.keyFmt, rect(offsetX, CoreY - 44 + offsetY, TileDip + offsetX, CoreY + 44 + offsetY), glow(0.1))
  stage.text(key, stage.keyFmt, rect(0, CoreY - 44, TileDip, CoreY + 44), mix(rgb(Accent), rgb(Fg), 0.75))
  setTransform(stage.rt, stage.transform(1, 0))
  stage.drawTitle(stage.trigLabel, stage.trigIcon, rgb(Fg))

proc drawMacro(stage: Stage) =
  ## Every step fires its own wave that overlays the previous ones; red = step failed.
  for wave in stage.waves:
    let progress = (stage.t - wave.t) / (if wave.failed: 0.35 else: 0.7)
    if progress < 0 or progress >= 1: continue
    let eased = easeOutCubic(progress)
    if wave.failed: stage.ring(26 + 40 * eased, rgb(Warn, 0.9 * (1 - progress)), float32(1 + 2.5 * (1 - progress)))
    else: stage.ring(18 + 110 * eased, glow(0.85 * (1 - progress)), float32(0.5 + 2.5 * (1 - progress)))
  if stage.fired > 0:
    stage.drawLaunchInfo(0.9 + 0.1 * easeOutCubic((stage.t - stage.stepT) * 6))   # zoom in briefly at every step

proc drawPrompt(stage: Stage) =
  stage.drawIcon(stage.assignIcon, Center - IconDip / 2, 48, IconDip)
  stage.text(stage.assignName, stage.labelFmt, rect(14, 100, TileDip - 14, 130), rgb(Fg))
  stage.text(+$tr(mPromptKey), stage.hintFmt, rect(0, 140, TileDip, 164),
         rgb(Accent, 0.6 + 0.4 * breath(stage.t, 1.6)))
  stage.text(+$tr(mEscCancel), stage.hintFmt, (if styled(): rect(0, 184, TileDip, 208) else: rect(0, TileDip - 36, TileDip, TileDip - 12)), rgb(Sub, 0.4))

proc drawPeek(stage: Stage) =
  ## Ghost peek: compact overview of the key bindings above the animation.
  setColor(stage.brush, rgb(Bg, 0.92))
  fillGeometry(stage.rt, stage.outline, stage.brush)
  let itemCount = stage.peekItems.len
  if itemCount == 0:
    stage.text(+$tr(mNoBindings), stage.hintFmt, rect(0, 0, TileDip, TileDip), rgb(Sub, 0.6))
    return
  let cols = if itemCount <= 9: 1 elif itemCount <= 22: 2 else: 3
  let rows = (itemCount + cols - 1) div cols
  let bounds = if styled(): inner() else: rect(8, 14, TileDip - 8, TileDip - 14)
  let top = bounds.top + 6
  let rowH = min(20.0, (bounds.bottom - bounds.top - 12) / rows.float)
  let colW = (bounds.right - bounds.left - 20) / cols.float
  # shortcut: from ~48 bindings on the rows get unreadably tight; then move peek to a panel of its own.
  for index, item in stage.peekItems:
    let x = bounds.left + 10 + (index div rows).float * colW
    let y = top + (index mod rows).float * rowH
    stage.text(+$("[" & item.key & "]"), stage.peekFmt, rect(x, y, x + 26, y + rowH), rgb(Accent))
    stage.text(+$caps(item.label), stage.peekFmt, rect(x + 26, y, x + colW - 4, y + rowH), rgb(Fg, 0.9))

proc drawSideArcs(stage: Stage) =
  ## Light arcs left and right of the tile, fading out towards the ends.
  for side in [-1.0, 1.0]:
    for (baseRadius, lineWidth, alpha) in [(look.distance, 7.0, 0.10), (look.distance, 2.0, 0.75), (look.distance + 9, 1.0, 0.3)]:
      let radius = baseRadius * (1 - 0.4 * stage.fade)
      var prev: D2D1_POINT_2F
      for segmentIndex in 0 .. 40:
        let angle = (segmentIndex - 20) / 20 * 0.9
        let cur = pt(stage.hudX + side * radius * cos(angle), stage.hudY + radius * sin(angle))
        if segmentIndex > 0:
          setColor(stage.brush, rgb(Edge1, alpha * cos(angle / 0.95 * PI / 2)))
          drawLine(stage.rt, prev, cur, stage.brush, lineWidth.float32)
        prev = cur

proc drawCard(stage: Stage, cardIndex, side: int, x, y: float, key, label: string, icon: ptr ID2D1Bitmap, active: bool) =
  let box = D2D1_ROUNDED_RECT(rect: rect(x, y, x + look.cardW, y + look.cardH), radiusX: 8, radiusY: 8)
  let solid = look.cardColors.len > 0
  let screen = rect(x + 5, y + 5, x + look.cardW - 5, y + look.cardH - 5)
  let (fg, sub) = if solid: (rgb(look.onCard), rgb(look.onCard)) else: (rgb(Fg), rgb(Sub))
  if look.console:
    stage.drawPlate(box.rect)
    stage.drawScreen(screen, 8)
  else:
    let glass = mix(rgb(Bg, 0.82), rgb(Accent, 0.9), if active: 0.25 else: 0.04)
    stage.fill(box.rect, (if not solid: glass elif active: rgb(Accent) else: rgb(look.cardColors[cardIndex mod look.cardColors.len])), 8)
  if active:
    for (lineWidth, alpha) in [(12.0, 0.12), (7.0, 0.2), (2.0, 1.0)]:
      setColor(stage.brush, rgb(Accent, alpha))
      drawRoundedRect(stage.rt, box, stage.brush, lineWidth.float32)
  elif not (solid or look.console):
    setColor(stage.brush, rgb(Sub, 0.35))
    drawRoundedRect(stage.rt, box, stage.brush, 1)
  const IconW = 32.0
  let iconX = if side == 0: x + look.cardW - 12 - IconW else: x + 12   # icon always on the tile side
  let textLeft = if side == 0: x + 10 else: iconX + IconW + 10
  let textRight = if side == 0: iconX - 10 else: x + look.cardW - 10
  if key == "?":
    let markCenter = pt(iconX + IconW / 2, y + look.cardH / 2)
    setColor(stage.brush, sub)
    drawEllipse(stage.rt, circle(markCenter.x, markCenter.y, 14), stage.brush, 1.8)
    stage.text(+$"?", stage.labelFmt, rect(iconX, y, iconX + IconW, y + look.cardH), sub)
  elif icon != nil: stage.drawIcon(icon, iconX, y + (look.cardH - IconW) / 2, IconW)
  else:                    # addresses, ms-settings: and network drives have no icon
    let markCenter = circle(iconX + IconW / 2, y + look.cardH / 2, 13)
    setColor(stage.brush, if solid: fg else: rgb(Accent, 0.7))
    drawEllipse(stage.rt, markCenter, stage.brush, 1.8)
    fillEllipse(stage.rt, circle(markCenter.point.x, markCenter.point.y, 4), stage.brush)
  let mid = y + look.cardH / 2
  stage.text(+$("[ " & key & " ]"), stage.cardKeyFmt[side], rect(textLeft, mid - 23, textRight, mid + 4), fg)
  stage.text(+$caps(label), stage.cardFmt[side], rect(textLeft, mid + 3, textRight, mid + 22), sub)
  if look.console: stage.drawScanlines(screen, 8)

proc drawCards(stage: Stage) =
  ## Key bindings, the left column first, then the right; the last card is always "?".
  let shown = min(stage.peekItems.len, MaxCards - 1)
  let rows = (shown + 2) div 2
  let pitch = look.cardH + (if rows <= 4: 32.0 else: 20.0)
  let slide = 26 * (1 - easeOutCubic(stage.t / 0.22)) + 150 * stage.fade   # when opening: out of the tile, when fading out: beneath it
  let trig = if stage.state in {triggerLaunch, closing, macroSeq}: $stage.trigKey else: ""
  for cardIndex in 0 .. shown:
    let side = cardIndex div rows
    let offsetY = ((cardIndex mod rows).float - (rows - 1) / 2) * pitch
    let inner = max(look.distance * cos(arcsin(clamp(offsetY / look.distance, -1.0, 1.0))) - 30, Center * look.scale + 26) - slide
    let x = if side == 0: stage.hudX - inner - look.cardW else: stage.hudX + inner
    let y = stage.hudY + offsetY - look.cardH / 2
    if cardIndex < shown:
      let item = stage.peekItems[cardIndex]
      stage.drawCard(cardIndex, side, x, y, item.key, item.label, item.icon, item.key == trig)
    else:
      let more = stage.peekItems.len - shown
      stage.drawCard(cardIndex, side, x, y, "?", if more > 0: tr(mMoreKeys, more) else: tr(mAllKeys), nil, stage.state == peek)

proc drawFooter(stage: Stage) =
  let rectangle = rect(stage.hudX - 190, stage.hudH - 36, stage.hudX + 190, stage.hudH - 10)
  setColor(stage.brush, rgb(Bg, 0.8))
  fillRoundedRect(stage.rt, D2D1_ROUNDED_RECT(rect: rectangle, radiusX: 8, radiusY: 8), stage.brush)
  stage.text(+$tr(mFooter), stage.hintFmt, rectangle, rgb(Sub, 0.9))

proc drawFrame(stage: Stage, border: D2D1_COLOR_F) =
  ## Neon frame: wide, pale strokes as glow, then the outline and a fine inner line. `border` tints it per state.
  for (lineWidth, alpha) in [(16.0, 0.07), (10.0, 0.11), (5.0, 0.25), (1.8, 1.0)]:
    if styled() or (alpha < 1 and not look.glow): continue
    stage.edgeBrush.setOpacity(alpha * (0.8 + 0.2 * breath(stage.t, 2.4)))
    drawGeometry(stage.rt, stage.outline, stage.edgeBrush, lineWidth)
  if border.a > 0:
    setColor(stage.brush, border)
    drawGeometry(stage.rt, stage.outline, stage.brush, 2.2)
  if not look.glow: return
  setTransform(stage.rt, stage.transform(0.955, 0))
  stage.edgeBrush.setOpacity(0.55)
  drawGeometry(stage.rt, stage.outline, stage.edgeBrush, 0.8)
  setTransform(stage.rt, stage.transform(1, 0))

proc drawChip(stage: Stage) =
  ## Hotkey at the top right and hatching in the frame.
  if not look.chip: return
  let rectangle = rect(146, 18, 222, 36)
  setColor(stage.brush, rgb(Fg, 0.12))
  fillRoundedRect(stage.rt, D2D1_ROUNDED_RECT(rect: rectangle, radiusX: 4, radiusY: 4), stage.brush)
  stage.text(+$stage.hotkey, stage.chipFmt, rectangle, rgb(Fg))
  stage.text(+$"2044 // WIN32 · D2D", stage.microFmt, rect(140, 37, 226, 48), rgb(Sub, 0.7))
  setColor(stage.brush, rgb(Sub, 0.35))
  for hatchIndex in 0 .. 9:
    let hatchOffset = hatchIndex.float * 4
    drawLine(stage.rt, pt(30 + hatchOffset, 18), pt(33 + hatchOffset, 13), stage.brush, 1)
    drawLine(stage.rt, pt(170 + hatchOffset, 227), pt(173 + hatchOffset, 222), stage.brush, 1)

proc frame*(stage: var Stage, hwnd: HWND, x, y: int32): bool =
  ## Draw and output one frame. false = decay finished, hide the overlay.
  stage.advance()
  let stateAge = stage.t - stage.t0
  let progress = clamp(stateAge / stage.outroSec, 0.0, 1.0)
  stage.fade = case stage.state   # on launch show the feedback first, then fade out
    of dismissing: easeInQuad(stateAge / DismissSec)
    of closing: easeInQuad((progress - 0.4) / 0.6)
    of macroSeq: (if stage.macroCloses: easeInQuad((stage.macroProgress - 0.4) / 0.6) else: 0.0)
    else: 0.0
  let renderTarget = stage.rt
  stage.buildSkin()
  beginDraw(renderTarget)
  clear(renderTarget, D2D1_COLOR_F())
  setTransform(renderTarget, HudTransform)
  if look.arcs: drawSideArcs(stage)
  if look.cards: drawCards(stage)
  if look.footer: drawFooter(stage)
  setTransform(renderTarget, stage.transform(1, 0))
  fillGeometry(renderTarget, stage.outline, stage.glassBrush)
  if look.rail: drawRail(stage)
  elif look.console: drawConsole(stage)
  if styled(): pushClip(renderTarget, inner())

  var border = rgb(Accent, 0)   # transparent = only the gradient of the frame
  case stage.state
  of idle, peek, dismissing:
    drawCore(stage, 0.35 + 0.15 * breath(stage.t, 2.4))
    drawIdle(stage)
    if stage.state == peek: drawPeek(stage)
    else:
      drawChip(stage)
      drawTitle(stage, +$tr(mHint), nil, rgb(Sub, 0.8))
  of assign:
    drawPrompt(stage)          # no idle animation: it would lie over icon and name
    border = rgb(Accent, 0.5 + 0.5 * breath(stage.t, 1.6))
  of triggerLaunch, closing:
    drawCore(stage, 1 - 0.4 * progress)
    if stage.focused: drawFocus(stage, progress)
    else:
      drawBurst(stage, progress, stateAge)
      if look.sparks: drawSparks(stage, progress)
    drawChip(stage)
    drawLaunchInfo(stage, 0.85 + 0.15 * easeOutCubic(progress * 2.5))   # zooms from 0.85x to 1.0x
    border = mix(rgb(Accent), border, easeInQuad(progress))
  of macroSeq:
    drawCore(stage, 0.7)
    drawMacro(stage)
    drawChip(stage)
    border = mix(rgb(Accent), border, easeInQuad(stage.macroProgress))
  of triggerInvalid:
    let remaining = 1 - clamp(stateAge / InvalidSec, 0.0, 1.0)
    setTransform(renderTarget, stage.transform(1, shake(stateAge, InvalidSec, 6)))   # only the content shakes, not the frame
    drawIdle(stage)
    stage.text(stage.trigKey, stage.keyFmt, rect(0, CoreY - 44, TileDip, CoreY + 44), rgb(Warn, 0.8 * remaining))
    setTransform(renderTarget, stage.transform(1, 0))
    setColor(stage.brush, rgb(Warn, 0.16 * remaining))
    fillGeometry(renderTarget, stage.outline, stage.brush)
    border = rgb(Warn, remaining)

  if styled():
    popClip(renderTarget)
    if look.console: drawScanlines(stage, inner(), 15)
  drawFrame(stage, border)
  # shortcut: EndDraw-Fehler werden ignoriert; Software-RT kennt keinen Device-Lost. Bei GPU-RT neu anlegen.
  discard endDraw(renderTarget)

  let alpha = fadeIn(stage.t, FadeInSec, 0.35) * (1 - stage.fade)
  var destination = POINT(x: x, y: y)
  var source = POINT()
  var windowSize = SIZE(cx: stage.pxW, cy: stage.pxH)
  var blendFunction = BLENDFUNCTION(BlendOp: AC_SRC_OVER, AlphaFormat: AC_SRC_ALPHA, SourceConstantAlpha: byte(round(255 * alpha)))
  UpdateLayeredWindow(hwnd, 0, destination.addr, windowSize.addr, stage.memDc, source.addr, 0, blendFunction.addr, ULW_ALPHA)
  stage.fade < 1
