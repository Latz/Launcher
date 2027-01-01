## Kinetic Stage: Animations-Zustand + Zeichnen der Kachel.
## Rendert per ID2D1DCRenderTarget in eine 32-bit-DIB und gibt sie mit UpdateLayeredWindow aus
## (HwndRenderTarget kann kein Per-Pixel-Alpha für runde Ecken / Fade).
import std/[math, random, sequtils], winim/lean
import gettext_i18n
import d2d, anim, config, theme

useDomain "launchone"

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
  IdleDots = 14
  BurstDots = 30

type
  StageState* = enum idle, triggerLaunch, triggerInvalid, peek, closing, assign, macroSeq
  AnimMode* = enum   # bei jedem Öffnen zufällig
    ripple, lissajous, particles, orbit, vortex, bars, polygon,
    waves, grid, sunflower, radar, pulse, helix, rays, rose, arcs, tunnel,
    stars, clock, pendulums, snow, spiro, honeycomb, bounce, infinity, cube, blob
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
    trigIcon: ptr ID2D1Bitmap      # gehört dem Aufrufer
    focused: bool                  # laufendes Fenster aktiviert statt neu gestartet
    macroSteps: seq[tuple[label: string, icon: ptr ID2D1Bitmap]]   # Icons gehören dem Aufrufer
    macroStagger, macroClose: float
    macroCloses: bool              # nach dem Ausklingen ausblenden (sonst zurück zu idle)
    fired: int                     # bereits ausgelöste Makro-Schritte
    stepT: float                   # Zeitpunkt des letzten Schritts (Einzoomen von Icon und Label)
    waves: seq[tuple[t: float, failed: bool]]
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

proc glow(a: float): D2D1_COLOR_F =
  ## Akzent für Animationen; auf hellem Grund braucht dieselbe Linie mehr Deckkraft.
  rgb(Accent, min(1.0, a * (if dark: 1.0 else: 2.2)))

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
  var f: LARGE_INTEGER
  QueryPerformanceFrequency(f.addr)
  s.freq = f.QuadPart
  QueryPerformanceCounter(f.addr)
  s.rng = initRand(f.QuadPart)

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
  if s.dib == 0: raise newException(OSError, tr("$1 failed", ["CreateDIBSection"]))
  s.oldBmp = SelectObject(s.memDc, s.dib)
  bindDC(s.rt, s.memDc, s.px, s.px)
  setDpi(s.rt, float32(dpi * TilePx / TileDip))   # 240er-Raster füllt genau TilePx

# --- Zustandswechsel ------------------------------------------------------------

proc enter(s: var Stage, st: StageState) =
  s.state = st
  s.t0 = s.t

proc shuffle*(s: var Stage) =
  ## Zufällig einen anderen Animationsmodus als den aktuellen wählen.
  let n = ord(AnimMode.high) + 1
  s.mode = AnimMode((ord(s.mode) + 1 + s.rng.rand(n - 2)) mod n)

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
  ## Während des Ausklingens und eines Makros werden keine Tasten angenommen, Fokusverlust schließt nicht.
  s.state in {closing, macroSeq}

proc macroProgress(s: Stage): float =
  ## 0 bis zum letzten Schritt, danach 0..1 über die Ausklingzeit.
  if s.fired < s.macroSteps.len: return 0
  clamp((s.t - s.t0 - (s.macroSteps.len - 1).float * s.macroStagger) / s.macroClose, 0.0, 1.0)

proc launchMacro*(s: var Stage, key, label: string, steps: seq[tuple[label: string, icon: ptr ID2D1Bitmap]],
                  staggerSec, closeSec: float, close: bool) =
  ## Sequenz starten; die Schritte selbst löst der Aufrufer aus, sobald dueStep sie freigibt.
  s.trigKey = +$key
  s.trigLabel = +$label
  s.trigIcon = nil
  s.focused = false
  s.macroSteps = steps
  s.macroStagger = staggerSec
  s.macroClose = max(closeSec, 0.01)
  s.macroCloses = close
  s.fired = 0
  s.waves.setLen(0)
  s.enter(macroSeq)

proc dueStep*(s: var Stage, all = false): int =
  ## Nächster fälliger Makro-Schritt oder -1. `all`: Rest sofort (die Kachel wird gerade geschlossen).
  if s.state != macroSeq or s.fired >= s.macroSteps.len: return -1
  if not all and s.t - s.t0 < s.fired.float * s.macroStagger: return -1
  result = s.fired
  inc s.fired

proc stepStarted*(s: var Stage, k: int, focused: bool) =
  ## Welle zünden, Icon und „k/n Label“ des Schritts zeigen.
  s.waves.add (s.t, false)
  s.stepT = s.t
  s.trigIcon = s.macroSteps[k].icon
  s.trigLabel = +$((if focused: "◎ " else: "") & $(k + 1) & "/" & $s.macroSteps.len & "  " & s.macroSteps[k].label)

proc stepFailed*(s: var Stage) =
  ## Kurzer roter Teil-Impuls; die übrigen Schritte laufen weiter.
  if s.state == macroSeq: s.waves.add (s.t, true)

proc launch*(s: var Stage, key, label: string, icon: ptr ID2D1Bitmap, close: bool, focused = false) =
  s.trigKey = +$key
  s.trigLabel = +$(if focused: "◎ " & label else: label)
  s.focused = focused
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
  of macroSeq:
    if not s.macroCloses and s.macroProgress >= 1: s.enter(idle)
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
    s.ring(30 + 60 * p, glow(0.22 * (1 - p)), 1.0)
    s.ring(30 + 6 * b, glow(0.35 + 0.3 * b), 1.5)
    setColor(s.brush, mix(rgb(Accent), rgb(Fg), b * 0.5))
    fillEllipse(s.rt, circle(Center, CoreY, 4.5 + 1.5 * b), s.brush)
  else:
    for i in 0 .. 2:
      let q = clamp((burst - i.float * 0.18) / 0.6, 0.0, 1.0)
      if q > 0 and q < 1:
        s.ring(18 + 110 * easeOutCubic(q), glow(0.85 * (1 - q)), float32(0.5 + 2.5 * (1 - q)))

proc drawLissajous(s: Stage, pluck: float) =
  ## Oszilloskop-Figur 3:2; `pluck` (0..1) zupft sie an: mehr Amplitude + hochfrequentes Zittern.
  const N = 140
  let amp = 1 + 0.35 * pluck
  let rx = 72 * amp
  let ry = 50 * amp
  let wob = 9 * pluck
  for layer in 0 .. 1:                        # Nachleuchten + Hauptspur
    let delta = s.t * 0.35 - layer.float * 0.22
    setColor(s.brush, glow(if layer == 0: 0.75 else: 0.18))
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
      setColor(s.brush, rgb(Accent, k).mix(rgb(Fg, k), 0.3))
    else:
      setColor(s.brush, glow(0.25 + 0.4 * breath(s.t + i.float * 0.7, 3.0)))
    fillEllipse(s.rt, circle(p.x, p.y, p.size * (if dark: 1.0 else: 1.6)), s.brush)   # hell: kleine Punkte gehen unter

proc polar(r, a: float): D2D1_POINT_2F = pt(Center + r * cos(a), CoreY + r * sin(a))

proc drawOrbit(s: Stage, burst: float) =
  ## Atom: drei gekippte Bahnen mit je einem Elektron. burst: Bahnen weiten sich und drehen schneller.
  let e = if burst < 0: 0.0 else: easeOutCubic(burst)
  let fade = if burst < 0: 1.0 else: 1 - burst
  let spin = s.t * 0.25 + e * 2.5
  for k in 0 .. 2:
    let phi = spin + k.float * PI / 3
    let (rx, ry) = (62 * (1 + 1.2 * e), 22 * (1 + 1.2 * e))
    proc at(th: float): D2D1_POINT_2F =
      let (x, y) = (rx * cos(th), ry * sin(th))
      pt(Center + x * cos(phi) - y * sin(phi), CoreY + x * sin(phi) + y * cos(phi))
    setColor(s.brush, glow(0.28 * fade))
    var prev = at(0)
    for i in 1 .. 48:
      let cur = at(2 * PI * i.float / 48)
      drawLine(s.rt, prev, cur, s.brush, 1.0)
      prev = cur
    setColor(s.brush, glow(0.9 * fade))
    fillEllipse(s.rt, circle(at(s.t * (1.3 + 0.4 * k.float) * (1 + 3 * e) + k.float * 2).x,
                             at(s.t * (1.3 + 0.4 * k.float) * (1 + 3 * e) + k.float * 2).y, 3.2), s.brush)
  setColor(s.brush, mix(rgb(Accent), rgb(Fg), 0.3 * breath(s.t, 2.4)))
  fillEllipse(s.rt, circle(Center, CoreY, (5 + 1.5 * breath(s.t, 2.4)) * fade), s.brush)

proc drawVortex(s: Stage, burst: float) =
  ## Drei Spiralarme aus Punkten, die sich langsam drehen. burst: Arme wickeln sich nach außen ab.
  let e = if burst < 0: 0.0 else: easeOutCubic(burst)
  let fade = if burst < 0: 1.0 else: 1 - burst
  for arm in 0 .. 2:
    for i in 0 .. 13:
      let r = (10 + i.float * 5.5) * (1 + 1.6 * e)
      let a = arm.float * 2 * PI / 3 + i.float * 0.32 * (1 - 0.7 * e) + s.t * 0.9
      let k = 1 - i / 14
      setColor(s.brush, glow((0.2 + 0.7 * k) * fade))
      let c = polar(r, a)
      fillEllipse(s.rt, circle(c.x, c.y, (1.0 + 2.2 * k) * (if dark: 1.0 else: 1.3)), s.brush)

proc drawBars(s: Stage, burst: float) =
  ## Equalizer: neun Balken, symmetrisch um die Mitte. burst: alle schlagen voll aus und verblassen.
  const N = 9
  let fade = if burst < 0: 1.0 else: 1 - burst
  for i in 0 ..< N:
    let x = Center + (i.float - (N - 1) / 2) * 15
    let wave = 0.5 + 0.5 * sin(s.t * (2.1 + 0.37 * i.float) + i.float * 1.7)
    let envelope = 1 - abs(i.float - (N - 1) / 2) / N           # außen etwas kürzer
    var h = (8 + 34 * wave) * envelope
    if burst >= 0: h = h + 70 * (1 - burst) * envelope * (0.7 + 0.3 * wave)
    setColor(s.brush, glow((0.35 + 0.45 * wave) * fade))
    fillRoundedRect(s.rt, D2D1_ROUNDED_RECT(rect: rect(x - 4, CoreY - h, x + 4, CoreY + h), radiusX: 4, radiusY: 4), s.brush)

proc drawPolygon(s: Stage, burst: float) =
  ## Dreieck, Quadrat und Sechseck, ineinander, gegenläufig drehend. burst: drehen auf und fliegen auseinander.
  let e = if burst < 0: 0.0 else: easeOutCubic(burst)
  let fade = if burst < 0: 1.0 else: 1 - burst
  let b = breath(s.t, 2.4)
  for (n, r, speed) in [(3, 26.0, 0.6), (4, 44.0, -0.4), (6, 62.0, 0.25)]:
    let rot = s.t * speed * (1 + 6 * e) - PI / 2
    let rr = (r + 3 * b) * (1 + 1.3 * e)
    setColor(s.brush, glow((0.3 + 0.35 * (1 - r / 70)) * fade))
    for i in 0 ..< n:
      drawLine(s.rt, polar(rr, rot + 2 * PI * i.float / n.float), polar(rr, rot + 2 * PI * (i + 1).float / n.float),
               s.brush, 1.5)

proc ease(burst: float): (float, float) =
  ## (Ausschlag, Deckkraft) zu burst; idle (<0) = (0, 1).
  if burst < 0: (0.0, 1.0) else: (easeOutCubic(burst), 1 - burst)

proc dot(s: Stage, c: D2D1_POINT_2F, r: float, col: D2D1_COLOR_F) =
  setColor(s.brush, col)
  fillEllipse(s.rt, circle(c.x, c.y, r * (if dark: 1.0 else: 1.3)), s.brush)

template curve(s: Stage, n: int, col: D2D1_COLOR_F, w: float, f: untyped) =
  ## Polylinie aus n Segmenten; `f` ist ein Punkt-Ausdruck in `u` ∈ 0..1.
  setColor(s.brush, col)
  var prev, cur: D2D1_POINT_2F
  for i in 0 .. n:
    let u {.inject.} = i / n
    cur = f
    if i > 0: drawLine(s.rt, prev, cur, s.brush, w.float32)
    prev = cur

proc drawWaves(s: Stage, burst: float) =
  ## Drei überlagerte Sinuswellen. burst: Amplitude schlägt hoch, Wellen laufen schneller.
  let (e, fade) = ease(burst)
  for k in 0 .. 2:
    let amp = (14 + 6 * k.float) * (1 + 2 * e)
    let ph = s.t * (1.2 + 0.5 * k.float) * (1 + 4 * e) + k.float * 2.1
    s.curve(60, glow((0.7 - 0.2 * k.float) * fade), 1.5):
      pt(40 + 160 * u, CoreY + amp * sin(2 * PI * (1.5 + 0.5 * k.float) * u + ph) * sin(PI * u))

proc drawGrid(s: Stage, burst: float) =
  ## 7×7-Punktraster, durch das eine Welle von der Mitte läuft. burst: Punkte werden nach außen gedrückt.
  let (e, fade) = ease(burst)
  for i in -3 .. 3:
    for j in -3 .. 3:
      let d = sqrt(float(i * i + j * j))
      let w = 0.5 + 0.5 * sin(s.t * 3 - d * 1.2)
      let push = 1 + 0.8 * e * (1 + d / 4)
      s.dot(pt(Center + i.float * 18 * push, CoreY + j.float * 15 * push), 1.2 + 1.6 * w,
            glow((0.15 + 0.6 * w) * fade))

proc drawSunflower(s: Stage, burst: float) =
  ## Phyllotaxis: Punkte im goldenen Winkel, langsam drehend. burst: die Blüte öffnet sich.
  let (e, fade) = ease(burst)
  let golden = PI * (3 - sqrt(5.0))
  for i in 1 .. 90:
    let k = 1 - i / 90
    let b = breath(s.t - i.float * 0.03, 2.4)
    s.dot(polar(6.5 * sqrt(i.float) * (1 + 1.2 * e), i.float * golden + s.t * 0.3),
          0.8 + 1.4 * k * (0.7 + 0.3 * b), glow((0.2 + 0.6 * k) * fade))

proc drawRadar(s: Stage, burst: float) =
  ## Radarschirm: kreisender Zeiger mit Nachleuchten, Blips leuchten beim Überstreichen auf. burst: Ring blitzt nach außen.
  let (e, fade) = ease(burst)
  let a = s.t * 2.2 * (1 + 2 * e)
  for r in [30.0, 60.0]: s.ring(r, glow(0.15 * fade), 1.0)
  for i in 0 .. 11:
    let k = 1 - i / 12
    setColor(s.brush, glow(0.75 * k * k * fade))
    drawLine(s.rt, pt(Center, CoreY), polar(62, a - i.float * 0.07), s.brush, 1.5)
  for (r, at) in [(40.0, 1.0), (52.0, 3.7), (24.0, 5.1)]:
    s.dot(polar(r, at), 2.5, glow(0.9 * exp(-1.2 * floorMod(a - at, 2 * PI)) * fade))
  if burst >= 0: s.ring(20 + 100 * e, glow(0.8 * fade), 2.0)

proc heartbeat(x: float): float =
  ## Ein Herzschlag auf x ∈ 0..1: P-Welle, QRS-Zacken, T-Welle.
  proc g(c, w: float): float = exp(-(((x - c) / w) ^ 2))   # unäres Minus bindet stärker als ^
  0.12 * g(0.2, 0.04) - 0.15 * g(0.36, 0.012) + g(0.4, 0.015) - 0.3 * g(0.44, 0.015) + 0.25 * g(0.65, 0.06)

proc drawPulse(s: Stage, burst: float) =
  ## EKG-Linie, die von links nach rechts geschrieben wird. burst: starker Ausschlag auf ganzer Breite.
  let (e, fade) = ease(burst)
  let head = (s.t * 0.6) mod 1.0
  let amp = 45 * (1 + 0.8 * e)
  var prev = pt(30, CoreY)
  for i in 1 .. 90:
    let u = i / 90
    let behind = 1 - floorMod(head - u, 1.0)
    let cur = pt(30 + 180 * u, CoreY - amp * heartbeat((u * 2) mod 1.0))
    setColor(s.brush, glow(min(1.0, 0.85 * behind * behind + 0.6 * e) * fade))
    drawLine(s.rt, prev, cur, s.brush, 1.5)
    prev = cur
  s.dot(pt(30 + 180 * head, CoreY - amp * heartbeat((head * 2) mod 1.0)), 2.5, glow(0.9 * fade))

proc drawHelix(s: Stage, burst: float) =
  ## DNA-Doppelhelix, um die Längsachse drehend. burst: die Stränge reißen auseinander.
  let (e, fade) = ease(burst)
  const N = 16
  for i in 0 ..< N:
    let x = 45 + 150 * i / (N - 1)
    let ph = i.float * 0.5 + s.t * 1.6
    let amp = 34 * (1 + 1.5 * e)
    let (y1, y2) = (CoreY + amp * sin(ph), CoreY - amp * sin(ph))
    let depth = 0.5 + 0.5 * cos(ph)   # vorne heller und größer
    setColor(s.brush, glow(0.18 * fade * (1 - e)))
    drawLine(s.rt, pt(x, y1), pt(x, y2), s.brush, 1.0)
    s.dot(pt(x, y1), 1.5 + 1.5 * depth, glow((0.3 + 0.6 * depth) * fade))
    s.dot(pt(x, y2), 1.5 + 1.5 * (1 - depth), glow((0.3 + 0.6 * (1 - depth)) * fade))

proc drawRays(s: Stage, burst: float) =
  ## Strahlenkranz, jeder Strahl atmet versetzt. burst: Strahlen schießen bis zum Rand.
  let (e, fade) = ease(burst)
  const N = 24
  for i in 0 ..< N:
    let a = 2 * PI * i.float / N + s.t * 0.15
    let w = 0.5 + 0.5 * sin(s.t * 2.2 + i.float * 0.9)
    let r0 = 18 + 60 * e
    setColor(s.brush, glow((0.25 + 0.55 * w) * fade))
    drawLine(s.rt, polar(r0, a), polar(r0 + (10 + 28 * w) * (1 + 1.5 * e), a), s.brush, 2.0)

proc drawRose(s: Stage, burst: float) =
  ## Rosenkurve r = cos(2,5·θ) mit Nachleuchten, langsam drehend. burst: Blüte wächst und dreht auf.
  let (e, fade) = ease(burst)
  let rot = s.t * 0.3 * (1 + 5 * e)
  let r = 62 * (1 + 0.8 * e) * (0.9 + 0.1 * breath(s.t, 2.4))
  for layer in 0 .. 1:
    let lag = layer.float * 0.12
    s.curve(200, glow((if layer == 0: 0.7 else: 0.18) * fade), (if layer == 0: 1.5 else: 1.0)):
      polar(r * cos(2.5 * 4 * PI * u), 4 * PI * u + rot - lag)

proc drawArcs(s: Stage, burst: float) =
  ## Drei konzentrische Bögen, gegenläufig kreisend. burst: Bögen schließen sich zum Ring und weiten sich.
  let (e, fade) = ease(burst)
  for k in 0 .. 2:
    let r = (26 + 18 * k.float) * (1 + 0.8 * e)
    let len = (0.9 + 0.5 * sin(s.t * 1.3 + k.float)) * (1 - e) + 2 * PI * e
    let start = s.t * (if k mod 2 == 0: 1.4 else: -1.0) * (1 + 0.3 * k.float)
    s.curve(40, glow((0.75 - 0.15 * k.float) * fade), 3.0 - 0.6 * k.float):
      polar(r, start + len * u)

proc drawTunnel(s: Stage, burst: float) =
  ## Quadrate fliegen aus der Tiefe nach vorn. burst: der Flug beschleunigt stark.
  let (e, fade) = ease(burst)
  const N = 6
  let travel = s.t * 0.35 + e * 1.5
  for i in 0 ..< N:
    let z = floorMod(i / N + travel, 1.0)    # 0 = fern, 1 = nah
    let r = 8 + 80 * z * z
    let rot = z * 1.2 + s.t * 0.2
    setColor(s.brush, glow(sin(PI * z) * 0.7 * fade))
    for j in 0 .. 3:
      drawLine(s.rt, polar(r, rot + j.float * PI / 2), polar(r, rot + (j + 1).float * PI / 2),
               s.brush, float32(0.8 + 1.5 * z))

proc noise(i: int, k: float): float =
  ## Fester Pseudozufall 0..1 je Index: Animationen ohne gespeicherten Zustand.
  let v = sin(i.float * 12.9898 + k * 78.233) * 43758.5453
  v - floor(v)

proc drawStars(s: Stage, burst: float) =
  ## Sternenfeld: Sterne fliegen aus der Mitte heran. burst: Warp, Sterne ziehen Schweife.
  let (e, fade) = ease(burst)
  for i in 0 ..< 40:
    let a = 2 * PI * noise(i, 1)
    let z = floorMod(noise(i, 2) + s.t * 0.25 + e * 0.8, 1.0)    # 0 = fern, 1 = nah
    let r = 4 + 110 * z * z
    if e > 0:
      setColor(s.brush, glow(0.7 * z * fade))
      drawLine(s.rt, polar(r * (1 - 0.4 * e), a), polar(r, a), s.brush, float32(0.6 + 1.5 * z))
    s.dot(polar(r, a), 0.5 + 1.8 * z, glow((0.2 + 0.7 * z) * fade))

proc drawClock(s: Stage, burst: float) =
  ## Ziffernblatt mit zwölf Strichen und zwei Zeigern. burst: Zeiger wirbeln, das Blatt weitet sich.
  let (e, fade) = ease(burst)
  let r = 58 * (1 + 0.6 * e)
  for i in 0 ..< 12:
    let a = 2 * PI * i.float / 12
    setColor(s.brush, glow((if i mod 3 == 0: 0.6 else: 0.3) * fade))
    drawLine(s.rt, polar(r - (if i mod 3 == 0: 9.0 else: 5.0), a), polar(r, a), s.brush, 1.5)
  let m = s.t * 1.2 + e * 12 - PI / 2
  setColor(s.brush, glow(0.8 * fade))
  drawLine(s.rt, pt(Center, CoreY), polar(r * 0.8, m), s.brush, 1.5)
  setColor(s.brush, glow(0.6 * fade))
  drawLine(s.rt, pt(Center, CoreY), polar(r * 0.5, s.t * 0.1 + e * 2 - PI / 2), s.brush, 2.5)
  s.dot(pt(Center, CoreY), 3.5, glow(0.9 * fade))

proc drawPendulums(s: Stage, burst: float) =
  ## Pendelwelle: zwölf Pendel mit leicht verschiedener Frequenz laufen aus und wieder zusammen. burst: großer Ausschlag.
  let (e, fade) = ease(burst)
  const N = 12
  for i in 0 ..< N:
    let x = 42 + 156 * i / (N - 1)
    let y = CoreY + 10 + 32 * (1 + 1.2 * e) * sin(s.t * (1.2 + 0.12 * i.float))
    setColor(s.brush, glow(0.15 * fade))
    drawLine(s.rt, pt(x, CoreY - 50), pt(x, y), s.brush, 1.0)
    s.dot(pt(x, y), 3.5, glow(0.75 * fade))

proc drawSnow(s: Stage, burst: float) =
  ## Schneefall mit seitlichem Taumeln. burst: Flocken werden aus der Mitte weggeblasen.
  let (e, fade) = ease(burst)
  for i in 0 ..< 36:
    var y = 30 + floorMod(noise(i, 4) * 160 + s.t * (12 + 14 * noise(i, 3)), 160.0)
    var x = 30 + 180 * noise(i, 5) + 6 * sin(s.t * 1.3 + i.float)
    let (dx, dy) = (x - Center, y - CoreY)
    let d = max(1.0, sqrt(dx * dx + dy * dy))
    x += dx / d * 90 * e
    y += dy / d * 90 * e
    s.dot(pt(x, y), 0.8 + 1.4 * noise(i, 6), glow((0.25 + 0.5 * noise(i, 6)) * fade))

proc spiroPt(th, d, k, rot: float): D2D1_POINT_2F =
  ## Hypotrochoide (R=5, r=3), auf Radius k normiert und um rot gedreht.
  let (x, y) = ((2 * cos(th) + 1.6 * d * cos(2 / 3 * th)) / (2 + 1.6 * d),
                (2 * sin(th) - 1.6 * d * sin(2 / 3 * th)) / (2 + 1.6 * d))
  pt(Center + k * (x * cos(rot) - y * sin(rot)), CoreY + k * (x * sin(rot) + y * cos(rot)))

proc drawSpiro(s: Stage, burst: float) =
  ## Spirograph, der sich langsam verformt. burst: wächst und dreht auf.
  let (e, fade) = ease(burst)
  let d = 0.6 + 0.25 * sin(s.t * 0.4)
  let rot = s.t * 0.2 + 3 * e
  let k = 62 * (1 + 0.7 * e)
  s.curve(300, glow(0.55 * fade), 1.0):
    spiroPt(6 * PI * u, d, k, rot)

proc drawHoneycomb(s: Stage, burst: float) =
  ## Sieben Waben, die nacheinander aufleuchten. burst: die Waben fliegen auseinander.
  let (e, fade) = ease(burst)
  const R = 20.0
  for k in 0 .. 6:
    let c = if k == 0: pt(Center, CoreY)
            else: polar(R * sqrt(3.0) * (1 + 1.5 * e), PI / 6 + (k - 1).float * PI / 3)
    let w = 0.5 + 0.5 * sin(s.t * 2 - k.float * 0.9)
    setColor(s.brush, glow((0.2 + 0.6 * w) * fade))
    for j in 0 ..< 6:
      let (a0, a1) = (j.float * PI / 3, (j + 1).float * PI / 3)
      drawLine(s.rt, pt(c.x + (R - 2) * cos(a0), c.y + (R - 2) * sin(a0)),
               pt(c.x + (R - 2) * cos(a1), c.y + (R - 2) * sin(a1)), s.brush, 1.5)

proc drawBounce(s: Stage, burst: float) =
  ## Fünf Bälle hüpfen versetzt auf einer Linie. burst: alle springen aus dem Bild.
  let (e, fade) = ease(burst)
  let ground = CoreY + 40
  setColor(s.brush, glow(0.2 * fade))
  drawLine(s.rt, pt(50, ground + 5), pt(190, ground + 5), s.brush, 1.0)
  for i in 0 ..< 5:
    let ph = (s.t * 1.1 + i.float * 0.2) mod 1.0
    let h = 4 * ph * (1 - ph) * 55
    s.dot(pt(64 + i.float * 28, ground - h - 150 * e), 4.5, glow((0.4 + 0.4 * h / 55) * fade))

proc drawInfinity(s: Stage, burst: float) =
  ## Ein Komet zieht eine liegende Acht mit leuchtendem Schweif. burst: die Acht weitet sich, der Komet rast.
  let (e, fade) = ease(burst)
  let k = 70 * (1 + 0.6 * e)
  let head = s.t * 1.1 + 6 * e
  proc lem(a: float): D2D1_POINT_2F =
    let d = 1 + sin(a) * sin(a)
    pt(Center + k * cos(a) / d, CoreY + k * sin(a) * cos(a) / d)
  s.curve(80, glow(0.12 * fade), 1.0):
    lem(2 * PI * u)
  for i in 0 ..< 24:
    let q = 1 - i / 24
    s.dot(lem(head - i.float * 0.06), 0.6 + 2.6 * q, glow(0.85 * q * fade))

proc drawCube(s: Stage, burst: float) =
  ## Drahtgitter-Würfel, der um zwei Achsen rotiert. burst: dreht auf und wächst.
  let (e, fade) = ease(burst)
  let (ay, ax) = (s.t * 0.7 + 4 * e, s.t * 0.45 + 2 * e)
  let size = 30 * (1 + 0.9 * e)
  var p: array[8, D2D1_POINT_2F]
  var depth: array[8, float]
  for i in 0 ..< 8:
    var (x, y, z) = (float((i and 1) * 2 - 1), float((i shr 1 and 1) * 2 - 1), float((i shr 2 and 1) * 2 - 1))
    (x, z) = (x * cos(ay) + z * sin(ay), z * cos(ay) - x * sin(ay))
    (y, z) = (y * cos(ax) - z * sin(ax), y * sin(ax) + z * cos(ax))
    let persp = 4 / (4 + z)
    p[i] = pt(Center + x * size * persp, CoreY + y * size * persp)
    depth[i] = z
  for a in 0 ..< 8:
    for bit in [1, 2, 4]:
      if (a and bit) == 0:
        let b = a or bit
        setColor(s.brush, glow((0.5 - 0.1 * (depth[a] + depth[b])) * fade))   # hinten dunkler
        drawLine(s.rt, p[a], p[b], s.brush, 1.5)

proc blobR(th, t, e: float): float =
  (44 + 60 * e) * (1 + (0.08 + 0.25 * e) *
    (sin(3 * th + t * 1.3) + 0.6 * sin(5 * th - t * 1.9) + 0.4 * sin(7 * th + t * 0.7)) / 2)

proc drawBlob(s: Stage, burst: float) =
  ## Weicher Ring, dessen Rand von drei Wellen verformt wird. burst: der Rand schlägt aus und weitet sich.
  let (e, fade) = ease(burst)
  for layer in 0 .. 1:
    let tt = s.t - layer.float * 0.25
    s.curve(120, glow((if layer == 0: 0.7 else: 0.2) * fade), (if layer == 0: 1.5 else: 1.0)):
      polar(blobR(2 * PI * u, tt, e), 2 * PI * u)

proc drawShape(s: Stage, burst: float) =
  ## Gemeinsamer Verteiler für alle Modi mit burst-Parameter (<0 = idle).
  case s.mode
  of ripple: s.drawRipple(burst)
  of orbit: s.drawOrbit(burst)
  of vortex: s.drawVortex(burst)
  of bars: s.drawBars(burst)
  of polygon: s.drawPolygon(burst)
  of waves: s.drawWaves(burst)
  of grid: s.drawGrid(burst)
  of sunflower: s.drawSunflower(burst)
  of radar: s.drawRadar(burst)
  of pulse: s.drawPulse(burst)
  of helix: s.drawHelix(burst)
  of rays: s.drawRays(burst)
  of rose: s.drawRose(burst)
  of arcs: s.drawArcs(burst)
  of tunnel: s.drawTunnel(burst)
  of stars: s.drawStars(burst)
  of clock: s.drawClock(burst)
  of pendulums: s.drawPendulums(burst)
  of snow: s.drawSnow(burst)
  of spiro: s.drawSpiro(burst)
  of honeycomb: s.drawHoneycomb(burst)
  of bounce: s.drawBounce(burst)
  of infinity: s.drawInfinity(burst)
  of cube: s.drawCube(burst)
  of blob: s.drawBlob(burst)
  of lissajous, particles: discard

proc drawIdle(s: Stage) =
  case s.mode
  of lissajous: s.drawLissajous(0)
  of particles: s.drawParticles()
  else: s.drawShape(-1)

proc drawBurst(s: Stage, p, dt: float) =
  case s.mode
  of lissajous: s.drawLissajous(exp(-7 * dt))
  of particles: s.drawParticles()
  else: s.drawShape(p)

proc drawFocus(s: Stage, p: float) =
  ## Fokus statt Start: ein Rahmen zieht sich vom Kachelrand nach innen und rastet ein (Gegenstück zum Impuls nach außen).
  let e = easeOutCubic(min(1.0, p * 1.6))
  let inset = 4 + 18 * e
  setColor(s.brush, glow(0.95 * (1 - p)))
  drawRoundedRect(s.rt, D2D1_ROUNDED_RECT(rect: rect(inset, inset, TileDip - inset, TileDip - inset),
                  radiusX: RadiusDip - inset / 3, radiusY: RadiusDip - inset / 3), s.brush, float32(1 + 2.5 * (1 - e)))

proc drawIcon(s: Stage, icon: ptr ID2D1Bitmap, top: float, opacity = 1.0) =
  if icon != nil:
    drawBitmap(s.rt, icon, rect(Center - IconDip / 2, top, Center + IconDip / 2, top + IconDip), opacity)

proc drawLaunchInfo(s: Stage, zoom: float) =
  ## Tasten-Badge, Icon und Programmname, um die Mitte skaliert.
  setTransform(s.rt, transform(zoom, 0))
  s.text(s.trigKey, s.keyFmt, rect(0, 28, TileDip, 100), mix(rgb(Accent), rgb(Fg), 0.35))
  s.drawIcon(s.trigIcon, 104)
  s.text(s.trigLabel, s.labelFmt, rect(8, 152, TileDip - 8, 182), rgb(Fg))
  setTransform(s.rt, transform(1, 0))

proc drawMacro(s: Stage) =
  ## Jeder Schritt zündet eine eigene Welle, die sich mit den vorigen überlagert; rot = Schritt fehlgeschlagen.
  for w in s.waves:
    let q = (s.t - w.t) / (if w.failed: 0.35 else: 0.7)
    if q < 0 or q >= 1: continue
    let e = easeOutCubic(q)
    if w.failed: s.ring(26 + 40 * e, rgb(Warn, 0.9 * (1 - q)), float32(1 + 2.5 * (1 - q)))
    else: s.ring(18 + 110 * e, glow(0.85 * (1 - q)), float32(0.5 + 2.5 * (1 - q)))
  if s.fired > 0:
    s.drawLaunchInfo(0.9 + 0.1 * easeOutCubic((s.t - s.stepT) * 6))   # bei jedem Schritt kurz einzoomen

proc drawPrompt(s: Stage) =
  s.drawIcon(s.assignIcon, 34)
  s.text(s.assignName, s.labelFmt, rect(10, 88, TileDip - 10, 118), rgb(Fg))
  s.text(+$tr"Press the desired key …", s.hintFmt, rect(0, 136, TileDip, 160),
         rgb(Accent, 0.6 + 0.4 * breath(s.t, 1.6)))
  s.text(+$tr"Esc = cancel", s.hintFmt, rect(0, TileDip - 36, TileDip, TileDip - 12), rgb(Sub, 0.4))

proc drawPeek(s: Stage) =
  ## Ghost-Peek: kompakte Belegungsübersicht über der Animation.
  setColor(s.brush, rgb(Bg, 0.88))
  fillRoundedRect(s.rt, D2D1_ROUNDED_RECT(rect: rect(6, 6, TileDip - 6, TileDip - 6), radiusX: 16, radiusY: 16), s.brush)
  let n = s.peekItems.len
  if n == 0:
    s.text(+$tr"No keys assigned", s.hintFmt, rect(0, 0, TileDip, TileDip), rgb(Sub, 0.6))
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
    s.text(+$it.label, s.peekFmt, rect(x + 26, y, x + colW - 4, y + rowH), rgb(Fg, 0.9))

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
  setColor(s.brush, rgb(Bg))
  fillRoundedRect(rt, tile, s.brush)

  var border = mix(rgb(Edge1), rgb(Edge2), breath(s.t, 2.4))
  case s.state
  of idle, peek:
    drawIdle(s)
    if s.state == peek: drawPeek(s)
    else: s.text(+$tr"Press a key · ? for overview", s.hintFmt, rect(0, TileDip - 36, TileDip, TileDip - 12), rgb(Sub, 0.45))
  of assign:
    drawPrompt(s)          # ohne Idle-Animation: sie läge über Icon und Name
    border = rgb(Accent, 0.5 + 0.5 * breath(s.t, 1.6))
  of triggerLaunch, closing:
    if s.focused: drawFocus(s, p) else: drawBurst(s, p, dt)
    drawLaunchInfo(s, 0.85 + 0.15 * easeOutCubic(p * 2.5))   # zoomt von 0.85× auf 1.0×
    border = mix(rgb(Accent), border, easeInQuad(p))
  of macroSeq:
    drawMacro(s)
    border = mix(rgb(Accent), border, easeInQuad(s.macroProgress))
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
  if s.state == macroSeq and s.macroCloses: alpha *= 1 - easeInQuad((s.macroProgress - 0.4) / 0.6)
  var dst = POINT(x: x, y: y)
  var src = POINT()
  var sz = SIZE(cx: s.px, cy: s.px)
  var bf = BLENDFUNCTION(BlendOp: AC_SRC_OVER, AlphaFormat: AC_SRC_ALPHA, SourceConstantAlpha: byte(round(255 * alpha)))
  UpdateLayeredWindow(hwnd, 0, dst.addr, sz.addr, s.memDc, src.addr, 0, bf.addr, ULW_ALPHA)
  not (s.state == closing and p >= 1) and not (s.state == macroSeq and s.macroCloses and s.macroProgress >= 1)
