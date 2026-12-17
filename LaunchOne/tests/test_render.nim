## Direct2D-Bindings (handgeschriebene vtable-Indizes) über echte Pixel prüfen + Stage-Zustandsmaschine.
import std/[unittest, os, times]
import winim/lean
import ../src/[d2d, stage, skin, theme]

const N = 100

var
  f = createD2DFactory()
  dw = createDWriteFactory()
  rt = createDCRenderTarget(f)
  brush = createSolidBrush(rt)
  dc = CreateCompatibleDC(0)
  bits: ptr UncheckedArray[uint32]

block:
  var bi = BITMAPINFO()
  bi.bmiHeader = BITMAPINFOHEADER(biSize: sizeof(BITMAPINFOHEADER).DWORD, biWidth: N, biHeight: -N,
                                  biPlanes: 1, biBitCount: 32)
  let dib = CreateDIBSection(dc, bi.addr, DIB_RGB_COLORS, cast[ptr pointer](bits.addr), 0, 0)
  doAssert dib != 0
  SelectObject(dc, dib)
  bindDC(rt, dc, N, N)

const
  Red = 0xFFFF0000'u32      # BGRA im Speicher = 0xAARRGGBB als uint32
  Green = 0xFF00FF00'u32
  Blue = 0xFF0000FF'u32

proc col(c: uint32): D2D1_COLOR_F =
  D2D1_COLOR_F(r: float32((c shr 16) and 0xFF) / 255, g: float32((c shr 8) and 0xFF) / 255,
               b: float32(c and 0xFF) / 255, a: float32(c shr 24) / 255)

proc px(x, y: int): uint32 = bits[y * N + x]

template draw(dpi: float32, body: untyped) =
  setDpi(rt, dpi)
  beginDraw(rt)
  clear(rt, D2D1_COLOR_F())
  setTransform(rt, D2D1_MATRIX_3X2_F(m11: 1, m22: 1))
  body
  check endDraw(rt) == S_OK
  GdiFlush()

proc paint(c: uint32) = setColor(brush, col(c))
proc r(l, t, rr, b: float32): D2D1_RECT_F = D2D1_RECT_F(left: l, top: t, right: rr, bottom: b)
proc rr(l, t, r2, b: float32): D2D1_ROUNDED_RECT = D2D1_ROUNDED_RECT(rect: r(l, t, r2, b))
proc circ(x, y, rad: float32): D2D1_ELLIPSE =
  D2D1_ELLIPSE(point: D2D1_POINT_2F(x: x, y: y), radiusX: rad, radiusY: rad)

suite "Direct2D-Bindings":
  test "clear, fillEllipse, fillRoundedRect":
    draw(96):
      paint(Blue); fillRoundedRect(rt, rr(0, 0, 50, 100), brush)
      paint(Red); fillEllipse(rt, circ(75, 50, 10), brush)
    check px(10, 10) == Blue
    check px(75, 50) == Red
    check px(95, 5) == 0              # transparent geblieben

  test "drawEllipse, drawRoundedRect, drawLine zeichnen nur Konturen":
    draw(96):
      paint(Red); drawEllipse(rt, circ(50, 50, 30), brush, 4)
      paint(Green); drawRoundedRect(rt, rr(4, 4, 96, 96), brush, 4)
      paint(Blue); drawLine(rt, D2D1_POINT_2F(x: 20, y: 50), D2D1_POINT_2F(x: 30, y: 50), brush, 4)
    check px(80, 50) == Red           # auf dem Ring
    check px(50, 50) == 0             # Ring ist innen leer
    check px(4, 50) == Green          # Rahmen
    check px(25, 50) == Blue          # Linie

  test "setTransform verschiebt":
    draw(96):
      setTransform(rt, D2D1_MATRIX_3X2_F(m11: 1, m22: 1, dx: 40, dy: 0))
      paint(Red); fillEllipse(rt, circ(10, 50, 5), brush)
    check px(50, 50) == Red
    check px(10, 50) == 0

  test "pushClip / popClip":
    draw(96):
      pushClip(rt, r(0, 0, 50, 100))
      paint(Green); fillRoundedRect(rt, rr(0, 0, 100, 100), brush)
      popClip(rt)
      paint(Blue); fillEllipse(rt, circ(90, 90, 4), brush)   # nach popClip wieder überall
    check px(25, 50) == Green
    check px(75, 50) == 0
    check px(90, 90) == Blue

  test "setDpi skaliert DIPs":
    draw(192):
      paint(Red); fillEllipse(rt, circ(25, 25, 4), brush)  # 25 DIP = 50 px
    check px(50, 50) == Red
    check px(25, 25) == 0

  test "Polygon und Verläufe":
    var tri = createPolygon(f, [D2D1_POINT_2F(x: 0, y: 0), D2D1_POINT_2F(x: 100, y: 0), D2D1_POINT_2F(x: 0, y: 100)])
    var lin = createLinearGradient(rt, D2D1_POINT_2F(x: 0, y: 0), D2D1_POINT_2F(x: 100, y: 0),
                                   [GradientStop(pos: 0, color: col(Red)), GradientStop(pos: 1, color: col(Blue))])
    var rad = createRadialGradient(rt, D2D1_POINT_2F(x: 80, y: 80), 10,
                                   [GradientStop(pos: 0, color: col(Green)), GradientStop(pos: 1, color: col(Green))])
    defer:
      release(tri)
      release(lin)
      release(rad)
    draw(96):
      fillGeometry(rt, tri, lin)
      fillEllipse(rt, circ(80, 80, 5), rad)
    check (px(5, 5) and 0xFF) < 40 and ((px(5, 5) shr 16) and 0xFF) > 200     # links rot
    check (px(90, 2) and 0xFF) > 200                                          # rechts blau
    check px(80, 80) == Green
    check px(60, 60) == 0                                                     # außerhalb des Dreiecks
    draw(96):
      lin.setOpacity(0)
      fillGeometry(rt, tri, lin)
      paint(Green); drawGeometry(rt, tri, brush, 4)
    check px(20, 20) == 0
    check px(30, 0) == Green

  test "createBitmap / drawBitmap":
    var pix = [Green, Green, Green, Green]
    var bmp = createBitmap(rt, 2, 2, pix[0].addr)
    defer: release(bmp)
    draw(96):
      drawBitmap(rt, bmp, r(10, 10, 40, 40), 1)
    check px(25, 25) == Green
    check px(60, 60) == 0

  test "drawText erzeugt sichtbare Pixel":
    var fmt = createTextFormat(dw, "Segoe UI", 40, weight = 700)
    defer: release(fmt)
    draw(96):
      paint(0xFFFFFFFF'u32); drawText(rt, +$"M", fmt, r(0, 0, N, N), brush)
    var lit = 0
    for i in 0 ..< N * N:
      if (bits[i] shr 24) > 128: inc lit
    check lit > 100

  test "Text-Layout: Cursorpositionen und Treffertest":
    var fmt = createTextFormat(dw, "Segoe UI", 13, leading = true)
    var lay = createTextLayout(dw, +$"abcdef", fmt, 10000, 30)
    defer:
      release(lay)
      release(fmt)
    check lay.caretX(0) == 0
    check lay.caretX(1) > 0
    check lay.caretX(3) > lay.caretX(1)
    check lay.hitTest(lay.caretX(2) + 0.5, 15) == 2      # Klick knapp hinter Zeichen 2
    check lay.hitTest(-20, 15) == 0
    check lay.hitTest(5000, 15) == 6                      # rechts daneben → Ende

proc run(s: var Stage, secs: float) =
  ## Frames wie der 16-ms-Timer; Zeit läuft echt (QueryPerformanceCounter).
  for _ in 0 .. int(secs / 0.016) + 2:
    sleep(16)
    discard s.frame(0, 0, 0)

suite "Stage-Zustände":
  var s: Stage
  s.init()
  s.resize(96)
  s.outroSec = 0.05

  test "idle ⇄ peek":
    s.start()
    check s.state == idle
    check s.frame(0, 0, 0)
    s.setPeek(true)
    check s.state == peek
    s.setPeek(false)
    check s.state == idle

  test "unbelegte Taste: Shake, dann zurück zu idle":
    s.start()
    s.invalid("X")
    check s.state == triggerInvalid
    s.run(0.25)
    check s.state == idle

  test "Umschalt-Start bleibt offen und kehrt zu idle zurück":
    s.start()
    s.launch("N", "Notepad", nil, close = false)
    check s.state == triggerLaunch and not s.busy
    s.run(0.5)
    check s.state == idle

  test "normaler Start klingt aus und meldet Ende":
    s.start()
    s.launch("N", "Notepad", nil, close = true)
    check s.busy
    var ended = false
    for _ in 1 .. 40:
      sleep(16)
      if not s.frame(0, 0, 0): (ended = true; break)
    check ended

  test "Schließen ohne Start blendet animiert aus; erneutes Öffnen bricht das ab":
    s.start()
    s.dismiss()
    check s.busy and s.frame(0, 0, 0)     # nicht sofort weg
    s.start()
    check s.state == idle and not s.busy
    s.dismiss()
    var ended = false
    for _ in 1 .. 40:
      sleep(16)
      if not s.frame(0, 0, 0): (ended = true; break)
    check ended

  test "Zuweisen: Shake kehrt zum Prompt zurück, Peek gesperrt, Abbrechen":
    s.start()
    s.prompt("mspaint", nil)
    check s.state == assign
    s.setPeek(true)
    check s.state == assign
    s.invalid("E")
    s.run(0.25)
    check s.state == assign
    s.cancelPrompt()
    check s.state == idle

  let noIcon: ptr ID2D1Bitmap = nil
  let steps = @[(label: "Browser", icon: noIcon), (label: "Editor", icon: noIcon), (label: "Terminal", icon: noIcon)]

  test "Makro: Schritte im Takt von stagger, dann Ausklingen und Ende":
    s.start()
    discard s.frame(0, 0, 0)
    s.launchMacro("W", "Work", steps, staggerSec = 0.1, closeSec = 0.1, close = true)
    check s.busy
    var fired: seq[(int, float)]
    let t0 = epochTime()
    var ended = false
    for _ in 1 .. 60:
      while (let k = s.dueStep(); k >= 0):
        fired.add (k, epochTime() - t0)
        s.stepStarted(k, focused = k == 0)
        if k == 1: s.stepFailed()               # fehlgeschlagener Schritt: rote Welle, Rest läuft weiter
      sleep(16)
      if not s.frame(0, 0, 0): (ended = true; break)
    check fired.len == 3
    check fired[0][0] == 0 and fired[1][0] == 1 and fired[2][0] == 2
    check fired[0][1] < 0.05                     # erster Schritt sofort
    check fired[1][1] >= 0.09 and fired[2][1] >= 0.19   # dann im Abstand von stagger
    check ended

  test "Makro mit Umschalt kehrt zu idle zurück, Schließen startet den Rest sofort":
    s.start()
    s.launchMacro("W", "Work", steps, staggerSec = 0.05, closeSec = 0.05, close = false)
    for _ in 1 .. 20:                            # wie der Timer: fällige Schritte holen, Frame zeichnen
      while s.dueStep() >= 0: discard
      sleep(16)
      discard s.frame(0, 0, 0)
    check s.state == idle and s.dueStep() == -1
    s.launchMacro("W", "Work", steps, staggerSec = 10, closeSec = 0.05, close = true)
    check s.dueStep() == 0 and s.dueStep() == -1  # zweiter Schritt erst in 10 s
    check s.dueStep(all = true) == 1 and s.dueStep(all = true) == 2 and s.dueStep(all = true) == -1

  test "alle Animationsmodi zeichnen fehlerfrei":
    for m in AnimMode:
      s.mode = m
      s.start()
      s.run(0.05)
      s.launch("A", "Test", nil, close = false)
      s.run(0.1)
      s.invalid("B")
      s.run(0.05)
      check s.state in {triggerInvalid, idle}

  test "Karten: jede Anzahl von Belegungen zeichnet, gestartete Taste ist markiert":
    for n in [0, 1, 7, 9, 10, 40]:
      s.peekItems.setLen(0)
      for i in 1 .. n: s.peekItems.add(($i, "Programm " & $i, noIcon))
      s.start()
      check s.frame(0, 0, 0)
      s.launch("1", "Programm 1", nil, close = false)
      check s.frame(0, 0, 0)

  test "Skin im Betrieb wechseln: Fenster passt sich an, alle Zustände zeichnen":
    let (w, h) = (s.pxW, s.pxH)
    check (w, h) == (840'i32, 450'i32)
    for sk in [parseSkin(builtinText("Klassisch"), defaultSkin()), parseSkin("""{"tile": {"scale": 2}, "cards": {"height": 100, "distance": 150}}""", defaultSkin()), defaultSkin()]:
      look = sk
      s.applySkin()
      for d in [true, false]:
        dark = d
        s.start()
        check s.frame(0, 0, 0)
        s.setPeek(true)
        check s.frame(0, 0, 0)
        s.launch("1", "Programm 1", nil, close = false)
        check s.frame(0, 0, 0)
        s.invalid("X")
        check s.frame(0, 0, 0)
        s.start()
        s.prompt("x", nil)
        check s.frame(0, 0, 0)
      dark = true
    check (s.pxW, s.pxH) == (w, h)

  test "shuffle wählt nie zweimal denselben Modus, erreicht aber alle":
    var seen: set[AnimMode]
    for _ in 1 .. 1000:   # bei 27 Modi bleibt so praktisch keiner zufällig ungesehen
      let before = s.mode
      s.shuffle()
      check s.mode != before
      seen.incl s.mode
    check seen == {AnimMode.low .. AnimMode.high}
