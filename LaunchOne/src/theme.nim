## Aktiver Skin und Hell/Dunkel: Farben für Kachel, Einstellungen und Hinweisfenster.
## `dark` folgt der Windows-Einstellung ("theme": "system") oder der Wahl im Tray-Menü.
import config, skin
from ../../core/theme import systemDark

var
  dark* = true
  look* = defaultSkin()   # nach einem Wechsel Stage.applySkin aufrufen

template pick(d, l: uint32): uint32 = (if dark: d else: l)
template Bg*: uint32 = look.colors[dark].bg               # Fläche
template Fg*: uint32 = look.colors[dark].fg               # Text; mit Alpha auch Hover/Linien
template Sub*: uint32 = look.colors[dark].sub             # Nebentext
template Accent*: uint32 = look.colors[dark].accent
template OnAccent*: uint32 = look.colors[dark].onAccent   # Text auf Akzentfläche
template Warn*: uint32 = 0xBF616A'u32
template Caution*: uint32 = pick(0xEBCB8B, 0xD08770)     # Warnsymbol
template Edge1*: uint32 = look.colors[dark].edge1         # Neonrahmen: Verlauf Edge1 → Edge2 → Edge3
template Edge2*: uint32 = look.colors[dark].edge2
template Edge3*: uint32 = look.colors[dark].edge3
template Glass1*: uint32 = look.colors[dark].glass1       # Glasfläche der Kachel: Verlauf Glass1 → Bg → Glass2
template Glass2*: uint32 = look.colors[dark].glass2
template Well*: uint32 = pick(0x000000, 0xFFFFFF)        # Eingabefelder
template WellAlpha*: float = (if dark: 0.28 else: 0.75)

template Tint*: uint32 =
  ## Acrylic-Tönung der Fenster: Flächenfarbe als ABGR mit 80 % Deckkraft.
  0xCC000000'u32 or ((Bg and 0xFF) shl 16) or (Bg and 0xFF00) or (Bg shr 16)

proc applyTheme*(m: ThemeMode) =
  dark = case m
    of tmSystem: systemDark()
    of tmDark: true
    of tmLight: false
