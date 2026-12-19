## Check the Direct2D bindings (hand-written vtable indices) against real pixels + the Stage state machine.
import std/[unittest, os, times]
import winim/lean
import ../src/[d2d, stage, skin, theme]

const N = 100

var
  d2dFactory = createD2DFactory()
  dwriteFactory = createDWriteFactory()
  renderTarget = createDCRenderTarget(d2dFactory)
  brush = createSolidBrush(renderTarget)
  deviceContext = CreateCompatibleDC(0)
  pixelBits: ptr UncheckedArray[uint32]

block:
  var bitmapInfo = BITMAPINFO()
  bitmapInfo.bmiHeader = BITMAPINFOHEADER(biSize: sizeof(BITMAPINFOHEADER).DWORD, biWidth: N, biHeight: -N,
                                  biPlanes: 1, biBitCount: 32)
  let dibSection = CreateDIBSection(deviceContext, bitmapInfo.addr, DIB_RGB_COLORS, cast[ptr pointer](pixelBits.addr), 0, 0)
  doAssert dibSection != 0
  SelectObject(deviceContext, dibSection)
  bindDC(renderTarget, deviceContext, N, N)

const
  Red = 0xFFFF0000'u32      # BGRA in memory = 0xAARRGGBB as uint32
  Green = 0xFF00FF00'u32
  Blue = 0xFF0000FF'u32

proc col(hexColor: uint32): D2D1_COLOR_F =
  D2D1_COLOR_F(r: float32((hexColor shr 16) and 0xFF) / 255, g: float32((hexColor shr 8) and 0xFF) / 255,
               b: float32(hexColor and 0xFF) / 255, a: float32(hexColor shr 24) / 255)

proc px(x, y: int): uint32 = pixelBits[y * N + x]

template draw(dpi: float32, body: untyped) =
  setDpi(renderTarget, dpi)
  beginDraw(renderTarget)
  clear(renderTarget, D2D1_COLOR_F())
  setTransform(renderTarget, D2D1_MATRIX_3X2_F(m11: 1, m22: 1))
  body
  check endDraw(renderTarget) == S_OK
  GdiFlush()

proc paint(hexColor: uint32) = setColor(brush, col(hexColor))
proc r(left, top, right, bottom: float32): D2D1_RECT_F = D2D1_RECT_F(left: left, top: top, right: right, bottom: bottom)
proc rr(left, top, right, bottom: float32): D2D1_ROUNDED_RECT = D2D1_ROUNDED_RECT(rect: r(left, top, right, bottom))
proc circ(x, y, radius: float32): D2D1_ELLIPSE =
  D2D1_ELLIPSE(point: D2D1_POINT_2F(x: x, y: y), radiusX: radius, radiusY: radius)

suite "Direct2D-Bindings":
  test "clear, fillEllipse, fillRoundedRect":
    draw(96):
      paint(Blue); fillRoundedRect(renderTarget, rr(0, 0, 50, 100), brush)
      paint(Red); fillEllipse(renderTarget, circ(75, 50, 10), brush)
    check px(10, 10) == Blue
    check px(75, 50) == Red
    check px(95, 5) == 0              # transparent geblieben

  test "drawEllipse, drawRoundedRect, drawLine zeichnen nur Konturen":
    draw(96):
      paint(Red); drawEllipse(renderTarget, circ(50, 50, 30), brush, 4)
      paint(Green); drawRoundedRect(renderTarget, rr(4, 4, 96, 96), brush, 4)
      paint(Blue); drawLine(renderTarget, D2D1_POINT_2F(x: 20, y: 50), D2D1_POINT_2F(x: 30, y: 50), brush, 4)
    check px(80, 50) == Red           # on the ring
    check px(50, 50) == 0             # the ring is empty inside
    check px(4, 50) == Green          # Rahmen
    check px(25, 50) == Blue          # Linie

  test "setTransform verschiebt":
    draw(96):
      setTransform(renderTarget, D2D1_MATRIX_3X2_F(m11: 1, m22: 1, dx: 40, dy: 0))
      paint(Red); fillEllipse(renderTarget, circ(10, 50, 5), brush)
    check px(50, 50) == Red
    check px(10, 50) == 0

  test "pushClip / popClip":
    draw(96):
      pushClip(renderTarget, r(0, 0, 50, 100))
      paint(Green); fillRoundedRect(renderTarget, rr(0, 0, 100, 100), brush)
      popClip(renderTarget)
      paint(Blue); fillEllipse(renderTarget, circ(90, 90, 4), brush)   # everywhere again after popClip
    check px(25, 50) == Green
    check px(75, 50) == 0
    check px(90, 90) == Blue

  test "setDpi skaliert DIPs":
    draw(192):
      paint(Red); fillEllipse(renderTarget, circ(25, 25, 4), brush)  # 25 DIP = 50 px
    check px(50, 50) == Red
    check px(25, 25) == 0

  test "Polygon und Verläufe":
    var triangle = createPolygon(d2dFactory, [D2D1_POINT_2F(x: 0, y: 0), D2D1_POINT_2F(x: 100, y: 0), D2D1_POINT_2F(x: 0, y: 100)])
    var linearGradient = createLinearGradient(renderTarget, D2D1_POINT_2F(x: 0, y: 0), D2D1_POINT_2F(x: 100, y: 0),
                                   [GradientStop(pos: 0, color: col(Red)), GradientStop(pos: 1, color: col(Blue))])
    var radialGradient = createRadialGradient(renderTarget, D2D1_POINT_2F(x: 80, y: 80), 10,
                                   [GradientStop(pos: 0, color: col(Green)), GradientStop(pos: 1, color: col(Green))])
    defer:
      release(triangle)
      release(linearGradient)
      release(radialGradient)
    draw(96):
      fillGeometry(renderTarget, triangle, linearGradient)
      fillEllipse(renderTarget, circ(80, 80, 5), radialGradient)
    check (px(5, 5) and 0xFF) < 40 and ((px(5, 5) shr 16) and 0xFF) > 200     # links rot
    check (px(90, 2) and 0xFF) > 200                                          # rechts blau
    check px(80, 80) == Green
    check px(60, 60) == 0                                                     # outside the triangle
    draw(96):
      linearGradient.setOpacity(0)
      fillGeometry(renderTarget, triangle, linearGradient)
      paint(Green); drawGeometry(renderTarget, triangle, brush, 4)
    check px(20, 20) == 0
    check px(30, 0) == Green

  test "createBitmap / drawBitmap":
    var pixels = [Green, Green, Green, Green]
    var bitmap = createBitmap(renderTarget, 2, 2, pixels[0].addr)
    defer: release(bitmap)
    draw(96):
      drawBitmap(renderTarget, bitmap, r(10, 10, 40, 40), 1)
    check px(25, 25) == Green
    check px(60, 60) == 0

  test "drawText erzeugt sichtbare Pixel":
    var textFormat = createTextFormat(dwriteFactory, "Segoe UI", 40, weight = 700)
    defer: release(textFormat)
    draw(96):
      paint(0xFFFFFFFF'u32); drawText(renderTarget, +$"M", textFormat, r(0, 0, N, N), brush)
    var litPixels = 0
    for pixelIndex in 0 ..< N * N:
      if (pixelBits[pixelIndex] shr 24) > 128: inc litPixels
    check litPixels > 100

  test "Text-Layout: Cursorpositionen und Treffertest":
    var textFormat = createTextFormat(dwriteFactory, "Segoe UI", 13, leading = true)
    var textLayout = createTextLayout(dwriteFactory, +$"abcdef", textFormat, 10000, 30)
    defer:
      release(textLayout)
      release(textFormat)
    check textLayout.caretX(0) == 0
    check textLayout.caretX(1) > 0
    check textLayout.caretX(3) > textLayout.caretX(1)
    check textLayout.hitTest(textLayout.caretX(2) + 0.5, 15) == 2      # Klick knapp hinter Zeichen 2
    check textLayout.hitTest(-20, 15) == 0
    check textLayout.hitTest(5000, 15) == 6                      # rechts daneben → Ende

proc run(stage: var Stage, secs: float) =
  ## Frames like the 16 ms timer; time runs for real (QueryPerformanceCounter).
  for _ in 0 .. int(secs / 0.016) + 2:
    sleep(16)
    discard stage.frame(0, 0, 0)

suite "Stage-Zustände":
  var stage: Stage
  stage.init()
  stage.resize(96)
  stage.outroSec = 0.05

  test "idle ⇄ peek":
    stage.start()
    check stage.state == idle
    check stage.frame(0, 0, 0)
    stage.setPeek(true)
    check stage.state == peek
    stage.setPeek(false)
    check stage.state == idle

  test "unbelegte Taste: Shake, dann zurück zu idle":
    stage.start()
    stage.invalid("X")
    check stage.state == triggerInvalid
    stage.run(0.25)
    check stage.state == idle

  test "Umschalt-Start bleibt offen und kehrt zu idle zurück":
    stage.start()
    stage.launch("N", "Notepad", nil, close = false)
    check stage.state == triggerLaunch and not stage.busy
    stage.run(0.5)
    check stage.state == idle

  test "normaler Start klingt aus und meldet Ende":
    stage.start()
    stage.launch("N", "Notepad", nil, close = true)
    check stage.busy
    var ended = false
    for _ in 1 .. 40:
      sleep(16)
      if not stage.frame(0, 0, 0): (ended = true; break)
    check ended

  test "Schließen ohne Start blendet animiert aus; erneutes Öffnen bricht das ab":
    stage.start()
    stage.dismiss()
    check stage.busy and stage.frame(0, 0, 0)     # not gone immediately
    stage.start()
    check stage.state == idle and not stage.busy
    stage.dismiss()
    var ended = false
    for _ in 1 .. 40:
      sleep(16)
      if not stage.frame(0, 0, 0): (ended = true; break)
    check ended

  test "Zuweisen: Shake kehrt zum Prompt zurück, Peek gesperrt, Abbrechen":
    stage.start()
    stage.prompt("mspaint", nil)
    check stage.state == assign
    stage.setPeek(true)
    check stage.state == assign
    stage.invalid("E")
    stage.run(0.25)
    check stage.state == assign
    stage.cancelPrompt()
    check stage.state == idle

  let noIcon: ptr ID2D1Bitmap = nil
  let steps = @[(label: "Browser", icon: noIcon), (label: "Editor", icon: noIcon), (label: "Terminal", icon: noIcon)]

  test "Makro: Schritte im Takt von stagger, dann Ausklingen und Ende":
    stage.start()
    discard stage.frame(0, 0, 0)
    stage.launchMacro("W", "Work", steps, staggerSec = 0.1, closeSec = 0.1, close = true)
    check stage.busy
    var fired: seq[(int, float)]
    let startTime = epochTime()
    var ended = false
    for _ in 1 .. 60:
      while (let stepIndex = stage.dueStep(); stepIndex >= 0):
        fired.add (stepIndex, epochTime() - startTime)
        stage.stepStarted(stepIndex, focused = stepIndex == 0)
        if stepIndex == 1: stage.stepFailed()               # failed step: red wave, the rest carries on
      sleep(16)
      if not stage.frame(0, 0, 0): (ended = true; break)
    check fired.len == 3
    check fired[0][0] == 0 and fired[1][0] == 1 and fired[2][0] == 2
    check fired[0][1] < 0.05                     # erster Schritt sofort
    check fired[1][1] >= 0.09 and fired[2][1] >= 0.19   # then at intervals of stagger
    check ended

  test "Makro mit Umschalt kehrt zu idle zurück, Schließen startet den Rest sofort":
    stage.start()
    stage.launchMacro("W", "Work", steps, staggerSec = 0.05, closeSec = 0.05, close = false)
    for _ in 1 .. 20:                            # like the timer: fetch due steps, draw a frame
      while stage.dueStep() >= 0: discard
      sleep(16)
      discard stage.frame(0, 0, 0)
    check stage.state == idle and stage.dueStep() == -1
    stage.launchMacro("W", "Work", steps, staggerSec = 10, closeSec = 0.05, close = true)
    check stage.dueStep() == 0 and stage.dueStep() == -1  # zweiter Schritt erst in 10 stage
    check stage.dueStep(all = true) == 1 and stage.dueStep(all = true) == 2 and stage.dueStep(all = true) == -1

  test "alle Animationsmodi zeichnen fehlerfrei":
    for mode in AnimMode:
      stage.mode = mode
      stage.start()
      stage.run(0.05)
      stage.launch("A", "Test", nil, close = false)
      stage.run(0.1)
      stage.invalid("B")
      stage.run(0.05)
      check stage.state in {triggerInvalid, idle}

  test "Karten: jede Anzahl von Belegungen zeichnet, gestartete Taste ist markiert":
    for peekCount in [0, 1, 7, 9, 10, 40]:
      stage.peekItems.setLen(0)
      for itemNumber in 1 .. peekCount: stage.peekItems.add(($itemNumber, "Programm " & $itemNumber, noIcon))
      stage.start()
      check stage.frame(0, 0, 0)
      stage.launch("1", "Programm 1", nil, close = false)
      check stage.frame(0, 0, 0)

  test "Skin im Betrieb wechseln: Fenster passt sich an, alle Zustände zeichnen":
    let (windowWidth, windowHeight) = (stage.pxW, stage.pxH)
    check (windowWidth, windowHeight) == (840'i32, 450'i32)
    for skinUnderTest in [parseSkin(builtinText("Klassisch"), defaultSkin()), parseSkin(builtinText("LCARS"), defaultSkin()),
               parseSkin(builtinText("Blade Runner"), defaultSkin()), parseSkin("""{"tile": {"scale": 2}, "cards": {"height": 100, "distance": 150}}""", defaultSkin()), defaultSkin()]:
      look = skinUnderTest
      stage.applySkin()
      for darkMode in [true, false]:
        dark = darkMode
        stage.start()
        check stage.frame(0, 0, 0)
        stage.setPeek(true)
        check stage.frame(0, 0, 0)
        stage.launch("1", "Programm 1", nil, close = false)
        check stage.frame(0, 0, 0)
        stage.invalid("X")
        check stage.frame(0, 0, 0)
        stage.start()
        stage.prompt("x", nil)
        check stage.frame(0, 0, 0)
      dark = true
    check (stage.pxW, stage.pxH) == (windowWidth, windowHeight)

  test "shuffle wählt nie zweimal denselben Modus, erreicht aber alle":
    var seen: set[AnimMode]
    for _ in 1 .. 1000:   # with 27 modes practically none stays unseen by chance
      let before = stage.mode
      stage.shuffle()
      check stage.mode != before
      seen.incl stage.mode
    check seen == {AnimMode.low .. AnimMode.high}
