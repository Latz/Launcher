"""Erzeugt res/launchone.ico im Stil der Kachel. Jede Größe wird einzeln (8x überabgetastet) gezeichnet,
damit Linien auch bei 16 px scharf bleiben. Aufruf: python tools/make_icon.py"""
from pathlib import Path
from PIL import Image, ImageDraw

SIZES = [16, 20, 24, 32, 40, 48, 64, 128, 256]
BG, BORDER, ACCENT, CORE = (0x16, 0x18, 0x1D), (0x4C, 0x56, 0x6A), (0x88, 0xC0, 0xD0), (0xEC, 0xEF, 0xF4)
SS = 8


def render(s: int) -> Image.Image:
    S = s * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    m = 0 if s < 32 else S / 32
    d.rounded_rectangle([m, m, S - 1 - m, S - 1 - m], radius=S * 0.22, fill=BG,
                        outline=BORDER, width=max(SS, round(S / 40)))
    c = S / 2
    if s >= 48:   # Echo-Ring nur, wo er sichtbar ist
        r = S * 0.36
        d.ellipse([c - r, c - r, c + r, c + r], outline=ACCENT + (90,), width=max(SS, round(S * 0.02)))
    r = S * 0.25
    d.ellipse([c - r, c - r, c + r, c + r], outline=ACCENT, width=max(round(1.5 * SS), round(S * 0.065)))
    r = max(1.5 * SS, S * 0.085)
    d.ellipse([c - r, c - r, c + r, c + r], fill=CORE)
    return img.resize((s, s), Image.LANCZOS)


out = Path(__file__).resolve().parent.parent / "res" / "launchone.ico"
out.parent.mkdir(exist_ok=True)
imgs = [render(s) for s in SIZES]
imgs[-1].save(out, format="ICO", sizes=[(s, s) for s in SIZES], append_images=imgs[:-1])
print(out)
