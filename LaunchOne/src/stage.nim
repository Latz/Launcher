## Kinetic Stage: Animations-Zustand + Zeichnen der Kachel.
## Rendert per ID2D1DCRenderTarget in eine 32-bit-DIB und gibt sie mit UpdateLayeredWindow aus
## (HwndRenderTarget kann kein Per-Pixel-Alpha für runde Ecken / Fade).
import std/[math, random, sequtils], winim/lean
import d2d, anim, config, i18n

const
  TileDip* = 240        # Zeichenraster: alle Maße unten beziehen sich auf eine 240er-Kachel
  TilePx = 200          # tatsächliche Kachelgröße bei 96 dpi; das Raster wird darauf skaliert
  IconDip* = 48
  RadiusDip = 20'f32
  BorderDip = 1.5'f32
  FadeInSec = 0.09
  InvalidSec = 0.18
  KeepOpenHoldSec = 0.35   # nach Umschalt+Taste: Feedback kurz stehen lassen, dann zurück zu idle
  Center = TileDip / 2
  CoreY = Center - 8       # Mittelpunkt der Animationen (etwas über der Mitte, Platz für den Hinweis)
  Accent = 0x88C0D0'u32
  Warn = 0xBF616A'u32
  Light = 0xECEFF4'u32
  IdleDots = 14
  BurstDots = 30

type
  StageState* = enum idle, triggerLaunch, triggerInvalid, peek, closing, assign
  PeekItem* = tuple[key, label: string]
  Stage* = object
    state*: StageState
    mode*: AnimMode
    dpi*: int
    px*: int32              # Kachelgröße in physischen Pixeln
    outroSec*: float
    peekItems*: seq[PeekItem]
    t: float                # Sekunden seit dem Öffnen
    t0: float               # Beginn des aktuellen Zustands
    dt: float
    back: StageState        # Rückkehrzustand nach dem Invalid-Shake
    last, freq: int64
    trigKey, trigLabel: wstring
    trigColor: uint32
    trigIcon: ptr ID2D1Bitmap      # gehört dem Aufrufer
    assignName: wstring
    assignIcon: ptr ID2D1Bitmap    # gehört dem Aufrufer
    parts: seq[Particle]
    rng: Rand
    memDc: HDC
    dib: HBITMAP
    oldBmp: HGDIOBJ
    d2f: ptr ID2D1Factory
    dwf: ptr IDWriteFactory
    rt: ptr ID2D1DCRenderTarget
    brush: ptr ID2D1SolidColorBrush
    hintFmt, keyFmt, labelFmt, peekFmt: ptr IDWriteTextFormat

proc rgb(hex: uint32, a = 1.0): D2D1_COLOR_F =
  D2D1_COLOR_F(r: float32((hex shr 16) and 0xFF) / 255, g: float32((hex shr 8) and 0xFF) / 255,
               b: float32(hex and 0xFF) / 255, a: a.float32)

proc mix(a, b: D2D1_COLOR_F, k: float): D2D1_COLOR_F =
  let k = k.float32
  D2D1_COLOR_F(r: a.r + (b.r - a.r) * k, g: a.g + (b.g - a.g) * k, b: a.b + (b.b - a.b) * k, a: a.a + (b.a - a.a) * k)

proc rect(l, t, r, b: float): D2D1_RECT_F =
  D2D1_RECT_F(left: l, top: t, right: r, bottom: b)

proc pt(x, y: float): D2D1_POINT_2F = D2D1_POINT_2F(x: x, y: y)

proc circle(cx, cy, r: float): D2D1_ELLIPSE =
  D2D1_ELLIPSE(point: pt(cx, cy), radiusX: r, radiusY: r)

proc transform(scale, dx: float): D2D1_MATRIX_3X2_F =
  ## Skalierung um die Kachelmitte plus horizontale Verschiebung.
  D2D1_MATRIX_3X2_F(m11: scale, m22: scale, dx: Center * (1 - scale) + dx, dy: Center * (1 - scale))

proc init*(s: var Stage) =
  ## Alles vorab anlegen, damit das Öffnen nur noch zeichnet (Latenz).
  s.d2f = createD2DFactory()
  s.dwf = createDWriteFactory()
  s.rt = createDCRenderTarget(s.d2f)
  s.brush = createSolidBrush(s.rt)
  s.hintFmt = createTextFormat(s.dwf, "Segoe UI", 12)               # 9 pt
  s.keyFmt = createTextFormat(s.dwf, "Segoe UI", 56, weight = 600)  # 42 pt
  s.labelFmt = createTextFormat(s.dwf, "Segoe UI", 18.67)           # 14 pt
  s.peekFmt = createTextFormat(s.dwf, "Segoe UI", 12, leading = true)
  s.memDc = CreateCompatibleDC(0)
  s.outroSec = 0.18
  s.rng = initRand(0x4C31)
  var f: LARGE_INTEGER
  QueryPerformanceFrequency(f.addr)
  s.freq = f.QuadPart

proc makeIcon*(s: Stage, size: int, px: seq[uint32]): ptr ID2D1Bitmap =
  ## Icon-Pixel → ID2D1Bitmap (Cache des Aufrufers). nil, wenn keine Pixel.
  if px.len == 0: return nil
  try: createBitmap(s.rt, size, size, px[0].unsafeAddr)
  except OSError: nil

proc resize*(s: var Stage, dpi: int) =
  ## DIB passend zur Monitor-DPI neu anlegen; gezeichnet wird danach in DIPs.
  if dpi == s.dpi: return
  s.dpi = dpi
  s.px = scale(TilePx, dpi).int32
  if s.dib != 0:
    SelectObject(s.memDc, s.oldBmp)
    DeleteObject(s.dib)
  var bi = BITMAPINFO()
  bi.bmiHeader.biSize = sizeof(BITMAPINFOHEADER).DWORD
  bi.bmiHeader.biWidth = s.px
  bi.bmiHeader.biHeight = -s.px      # top-down
  bi.bmiHeader.biPlanes = 1
  bi.bmiHeader.biBitCount = 32
  var bits: pointer
  s.dib = CreateDIBSection(s.memDc, bi.addr, DIB_RGB_COLORS, bits.addr, 0, 0)
  if s.dib == 0: raise newException(OSError, tr(mFailed, "CreateDIBSection"))
  s.oldBmp = SelectObject(s.memDc, s.dib)
  bindDC(s.rt, s.memDc, s.px, s.px)
  setDpi(s.rt, float32(dpi * TilePx / TileDip))   # 240er-Raster füllt genau TilePx

# --- Zustandswechsel ------------------------------------------------------------

proc enter(s: var Stage, st: StageState) =
  s.state = st
  s.t0 = s.t

proc start*(s: var Stage) =
  s.t = 0
  s.last = 0
  s.parts.setLen(0)
  if s.mode == particles:
    for _ in 1 .. IdleDots:
      let a = s.rng.rand(2 * PI)
      let v = s.rng.rand(4.0 .. 10.0)
      s.parts.add Particle(x: s.rng.rand(30.0 .. 210.0), y: s.rng.rand(30.0 .. 200.0),
                           vx: v * cos(a), vy: v * sin(a), size: s.rng.rand(1.2 .. 2.0))
  s.enter(idle)

proc busy*(s: Stage): bool =
  ## Während des Ausklingens werden keine Tasten mehr angenommen.
  s.state == closing

proc launch*(s: var Stage, key, label: string, color: uint32, icon: ptr ID2D1Bitmap, close: bool) =
  s.trigKey = +$key
  s.trigLabel = +$label
  s.trigColor = color
  s.trigIcon = icon
  if s.mode == particles:
    for i in 0 ..< BurstDots:
      let a = i.float * 2 * PI / BurstDots + s.rng.rand(-0.1 .. 0.1)
      let v = s.rng.rand(260.0 .. 420.0)
      s.parts.add Particle(x: Center, y: CoreY, vx: v * cos(a), vy: v * sin(a),
                           maxLife: s.rng.rand(0.45 .. 0.8), size: s.rng.rand(1.2 .. 2.4))
  s.enter(if close: closing else: triggerLaunch)

proc invalid*(s: var Stage, key: string) =
  s.trigKey = +$key
  s.back = if s.state == assign: assign else: idle
  s.enter(triggerInvalid)

proc setPeek*(s: var Stage, on: bool) =
  if on and s.state in {idle, triggerInvalid} and s.back != assign: s.enter(peek)
  elif not on and s.state == peek: s.enter(idle)

proc prompt*(s: var Stage, name: string, icon: ptr ID2D1Bitmap) =
  ## Drag-and-Drop: auf die Wunschtaste warten.
  s.assignName = +$name
  s.assignIcon = icon
  s.enter(assign)

proc cancelPrompt*(s: var Stage) =
  if s.state == assign or (s.state == triggerInvalid and s.back == assign):
    s.back = idle
    s.assignIcon = nil
    s.enter(idle)

proc advance(s: var Stage) =
  var now: LARGE_INTEGER
  QueryPerformanceCounter(now.addr)
  s.dt = if s.last != 0: min(float(now.QuadPart - s.last) / s.freq.float, 0.05) else: 0
  s.t += s.dt
  s.last = now.QuadPart
  let dt = s.t - s.t0
  case s.state
  of triggerInvalid:
    if dt >= InvalidSec: s.enter(s.back)
  of triggerLaunch:
    if dt >= s.outroSec + KeepOpenHoldSec: s.enter(idle)
  else: discard
  if s.parts.len > 0:
    for p in s.parts.mitems:
      p.step(s.dt, if p.maxLife > 0: 3.2 else: 0, 16, TileDip - 16)
    s.parts.keepItIf(it.alive)

# --- Zeichnen -------------------------------------------------------------------

proc ring(s: Stage, r: float, c: D2D1_COLOR_F, w: float32) =
  setColor(s.brush, c)
  drawEllipse(s.rt, circle(Center, CoreY, r), s.brush, w)

proc text(s: Stage, w: wstring, fmt: ptr IDWriteTextFormat, r: D2D1_RECT_F, c: D2D1_COLOR_F) =
  setColor(s.brush, c)
  drawText(s.rt, w, fmt, r, s.brush)

proc drawRipple(s: Stage, burst: float) =
  ## Idle: atmender Ring + Echo. burst (0..1, <0 = aus): 3 Schockwellen bis an den Kachelrand.
  let b = breath(s.t, 2.4)
  let p = (s.t / 2.4) mod 1.0
  if burst < 0:
    s.ring(30 + 60 * p, rgb(Accent, 0.22 * (1 - p)), 1.0)
    s.ring(30 + 6 * b, rgb(Accent, 0.35 + 0.3 * b), 1.5)
    setColor(s.brush, mix(rgb(Accent), rgb(Light), b * 0.5))
    fillEllipse(s.rt, circle(Center, CoreY, 4.5 + 1.5 * b), s.brush)
  else:
    for i in 0 .. 2:
      let q = clamp((burst - i.float * 0.18) / 0.6, 0.0, 1.0)
      if q > 0 and q < 1:
        s.ring(18 + 110 * easeOutCubic(q), rgb(s.trigColor, 0.85 * (1 - q)), float32(0.5 + 2.5 * (1 - q)))

proc drawLissajous(s: Stage, pluck: float, color: uint32) =
  ## Oszilloskop-Figur 3:2; `pluck` (0..1) zupft sie an: mehr Amplitude + hochfrequentes Zittern.
  const N = 140
  let amp = 1 + 0.35 * pluck
  let rx = 72 * amp
  let ry = 50 * amp
  let wob = 9 * pluck
  for layer in 0 .. 1:                        # Nachleuchten + Hauptspur
    let delta = s.t * 0.35 - layer.float * 0.22
    setColor(s.brush, rgb(color, if layer == 0: 0.75 else: 0.18))
    var prev = pt(0, 0)
    for i in 0 .. N:
      let th = 2 * PI * i.float / N
      let cur = pt(Center + rx * sin(3 * th + delta),
                   CoreY + ry * sin(2 * th) + wob * sin(13 * th + 38 * s.t))
      if i > 0: drawLine(s.rt, prev, cur, s.brush, if layer == 0: 1.5 else: 1.0)
      prev = cur

proc drawParticles(s: Stage) =
  for i, p in s.parts:
    if p.maxLife > 0:
      let k = 1 - p.life / p.maxLife
      setColor(s.brush, rgb(s.trigColor, k).mix(rgb(Light, k), 0.3))
    else:
      setColor(s.brush, rgb(Accent, 0.25 + 0.4 * breath(s.t + i.float * 0.7, 3.0)))
    fillEllipse(s.rt, circle(p.x, p.y, p.size), s.brush)

proc drawIdle(s: Stage) =
  case s.mode
  of ripple: s.drawRipple(-1)
  of lissajous: s.drawLissajous(0, Accent)
  of particles: s.drawParticles()

proc drawBurst(s: Stage, p, dt: float) =
  case s.mode
  of ripple: s.drawRipple(p)
  of lissajous: s.drawLissajous(exp(-7 * dt), s.trigColor)
  of particles: s.drawParticles()

proc drawIcon(s: Stage, icon: ptr ID2D1Bitmap, top: float, opacity = 1.0) =
  if icon != nil:
    drawBitmap(s.rt, icon, rect(Center - IconDip / 2, top, Center + IconDip / 2, top + IconDip), opacity)

proc drawLaunchInfo(s: Stage, p: float) =
  ## Tasten-Badge, Icon und Programmname; zoomen von 0.85× auf 1.0×.
  setTransform(s.rt, transform(0.85 + 0.15 * easeOutCubic(p * 2.5), 0))
  s.text(s.trigKey, s.keyFmt, rect(0, 28, TileDip, 100), mix(rgb(s.trigColor), rgb(Light), 0.35))
  s.drawIcon(s.trigIcon, 104)
  s.text(s.trigLabel, s.labelFmt, rect(8, 152, TileDip - 8, 182), rgb(0xE5E9F0))
  setTransform(s.rt, transform(1, 0))

proc drawPrompt(s: Stage) =
  s.drawIcon(s.assignIcon, 34)
  s.text(s.assignName, s.labelFmt, rect(10, 88, TileDip - 10, 118), rgb(0xE5E9F0))
  s.text(+$tr(mPromptKey), s.hintFmt, rect(0, 136, TileDip, 160),
         rgb(Accent, 0.6 + 0.4 * breath(s.t, 1.6)))
  s.text(+$tr(mEscCancel), s.hintFmt, rect(0, TileDip - 36, TileDip, TileDip - 12), rgb(0xD8DEE9, 0.4))

proc drawPeek(s: Stage) =
  ## Ghost-Peek: kompakte Belegungsübersicht über der Animation.
  setColor(s.brush, rgb(0x16181D, 0.88))
  fillRoundedRect(s.rt, D2D1_ROUNDED_RECT(rect: rect(6, 6, TileDip - 6, TileDip - 6), radiusX: 16, radiusY: 16), s.brush)
  let n = s.peekItems.len
  if n == 0:
    s.text(+$tr(mNoBindings), s.hintFmt, rect(0, 0, TileDip, TileDip), rgb(0xD8DEE9, 0.6))
    return
  let cols = if n <= 9: 1 elif n <= 22: 2 else: 3
  let rows = (n + cols - 1) div cols
  let top = 16.0
  let rowH = min(20.0, (TileDip - 2 * top) / rows.float)
  let colW = (TileDip - 24.0) / cols.float
  # shortcut: ab ~48 Belegungen werden die Zeilen unleserlich eng; dann Peek auf ein eigenes Panel umstellen.
  for i, it in s.peekItems:
    let x = 12 + (i div rows).float * colW
    let y = top + (i mod rows).float * rowH
    s.text(+$("[" & it.key & "]"), s.peekFmt, rect(x, y, x + 26, y + rowH), rgb(Accent))
    s.text(+$it.label, s.peekFmt, rect(x + 26, y, x + colW - 4, y + rowH), rgb(0xE5E9F0, 0.9))

proc frame*(s: var Stage, hwnd: HWND, x, y: int32): bool =
  ## Ein Frame zeichnen und ausgeben. false = Ausklingen beendet, Overlay ausblenden.
  s.advance()
  let dt = s.t - s.t0
  let p = clamp(dt / s.outroSec, 0.0, 1.0)
  let rt = s.rt
  beginDraw(rt)
  clear(rt, D2D1_COLOR_F())
  setTransform(rt, transform(1, 0))
  let inset = BorderDip / 2
  let tile = D2D1_ROUNDED_RECT(rect: rect(inset, inset, TileDip - inset, TileDip - inset),
                               radiusX: RadiusDip, radiusY: RadiusDip)
  setColor(s.brush, rgb(0x16181D))
  fillRoundedRect(rt, tile, s.brush)

  var border = mix(rgb(0x3B4252), rgb(0x4C566A), breath(s.t, 2.4))
  case s.state
  of idle, peek:
    drawIdle(s)
    if s.state == peek: drawPeek(s)
    else: s.text(+$tr(mHint), s.hintFmt, rect(0, TileDip - 36, TileDip, TileDip - 12), rgb(0xD8DEE9, 0.45))
  of assign:
    drawPrompt(s)          # ohne Idle-Animation: sie läge über Icon und Name
    border = rgb(Accent, 0.5 + 0.5 * breath(s.t, 1.6))
  of triggerLaunch, closing:
    drawBurst(s, p, dt)
    drawLaunchInfo(s, p)
    border = mix(rgb(s.trigColor), border, easeInQuad(p))
  of triggerInvalid:
    let k = 1 - clamp(dt / InvalidSec, 0.0, 1.0)
    setTransform(rt, transform(1, shake(dt, InvalidSec, 6)))   # nur der Inhalt wackelt, nicht der Rahmen
    drawIdle(s)
    s.text(s.trigKey, s.keyFmt, rect(0, 28, TileDip, 100), rgb(Warn, 0.8 * k))
    setTransform(rt, transform(1, 0))
    setColor(s.brush, rgb(Warn, 0.16 * k))
    fillRoundedRect(rt, tile, s.brush)
    border = mix(border, rgb(Warn), k)

  setColor(s.brush, border)
  drawRoundedRect(rt, tile, s.brush, BorderDip)
  # shortcut: EndDraw-Fehler werden ignoriert; Software-RT kennt keinen Device-Lost. Bei GPU-RT neu anlegen.
  discard endDraw(rt)

  var alpha = fadeIn(s.t, FadeInSec, 0.35)
  if s.state == closing: alpha *= 1 - easeInQuad((p - 0.4) / 0.6)   # erst Feedback zeigen, dann ausblenden
  var dst = POINT(x: x, y: y)
  var src = POINT()
  var sz = SIZE(cx: s.px, cy: s.px)
  var bf = BLENDFUNCTION(BlendOp: AC_SRC_OVER, AlphaFormat: AC_SRC_ALPHA, SourceConstantAlpha: byte(round(255 * alpha)))
  UpdateLayeredWindow(hwnd, 0, dst.addr, sz.addr, s.memDc, src.addr, 0, bf.addr, ULW_ALPHA)
  not (s.state == closing and p >= 1)
