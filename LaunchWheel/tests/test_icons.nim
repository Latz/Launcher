import ../../core/icon_cache
import ../../core/d2d_gfx

var c = initIconCache()
for t in ["notepad.exe", "explorer.exe", "ms-settings:"]:
  let p = c.pixels(t)
  assert p.w == 96 and p.h == 96 and p.px.len == 96 * 96 * 4, t
  var opaque = 0
  for i in countup(3, p.px.high, 4):
    if p.px[i] > 200: inc opaque
  assert opaque > 96 * 96 div 10, t & ": Icon praktisch leer"   # sichtbarer Inhalt
assert c.resolve("C:\\Windows\\notepad.exe").path == "C:\\Windows\\notepad.exe"
echo "test_icons: ok"
