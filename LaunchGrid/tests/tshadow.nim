import ../src/shadow

# Fenster 100x50, Radius 10, Rand 20, Versatz 6, Stärke 0.5
template a(x, y: float): float = shadowAlpha(x, y, 100, 50, 10, 20, 6, 0.5)
doAssert a(70, 45) == 0                 # unter dem Fenster: nichts (Blur bleibt unverdunkelt)
doAssert a(70, 72) > 0.4                # direkt unterhalb (Versatz): fast volle Stärke
doAssert a(70, 72) > a(70, 80)          # fällt nach außen ab
doAssert a(70, 95) < 0.01               # am Bildrand ausgeblendet
doAssert a(1, 1) < a(18, 30)            # Ecke weicher als Seite
echo "tshadow ok"
