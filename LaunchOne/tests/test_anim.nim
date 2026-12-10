import std/unittest
import ../src/anim

suite "anim":
  test "scale wie MulDiv":
    check scale(240, 96) == 240
    check scale(240, 120) == 300
    check scale(240, 144) == 360
    check scale(20, 168) == 35

  test "centerIn auf Arbeitsbereich mit Offset":
    check centerIn(240, 240, 0, 0, 1920, 1040) == (840, 400)
    check centerIn(300, 300, -1920, 0, 0, 1080) == (-1110, 390)

  test "easeOutCubic begrenzt":
    check easeOutCubic(-1) == 0
    check easeOutCubic(0) == 0
    check easeOutCubic(1) == 1
    check easeOutCubic(2) == 1
    check easeOutCubic(0.5) > 0.5

  test "breath 0..1..0":
    check abs(breath(0, 2)) < 1e-9
    check abs(breath(1, 2) - 1) < 1e-9
    check abs(breath(2, 2)) < 1e-9

  test "fadeIn start..1":
    check fadeIn(0, 0.09, 0.35) == 0.35
    check fadeIn(1, 0.09, 0.35) == 1

  test "clampInto hält Fenster im Arbeitsbereich":
    check clampInto(1800, 900, 240, 240, 0, 0, 1920, 1040) == (1680, 800)
    check clampInto(-50, -10, 240, 240, 0, 0, 1920, 1040) == (0, 0)
    check clampInto(500, 500, 240, 240, 0, 0, 1920, 1040) == (500, 500)

  test "shake gedämpft und begrenzt":
    check shake(0, 0.18, 6) == 0
    check shake(0.18, 0.18, 6) == 0
    for i in 1 .. 17:
      check abs(shake(i.float * 0.01, 0.18, 6)) <= 6
    check abs(shake(0.015, 0.18, 6)) > abs(shake(0.165, 0.18, 6))

  test "easeInQuad":
    check easeInQuad(-1) == 0
    check easeInQuad(0.5) == 0.25
    check easeInQuad(3) == 1

  test "Partikel: Dämpfung, Lebensdauer, Abprallen":
    var p = Particle(x: 120, y: 120, vx: 400, vy: 0, maxLife: 0.5)
    for _ in 1 .. 10: p.step(0.016, 3.2, 0, 240)
    check p.vx < 400 and p.vx > 0
    check p.x > 120
    for _ in 1 .. 40: p.step(0.016, 3.2, 0, 240)
    check not p.alive
    var d = Particle(x: 230, y: 100, vx: 20, vy: 0)
    for _ in 1 .. 100: d.step(0.016, 0, 16, 224)
    check d.alive
    check d.x >= 16 and d.x <= 224
    check d.vx < 0
