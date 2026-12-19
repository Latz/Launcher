## Active skin and light/dark: colours for the tile, settings and hint windows.
## `dark` follows the Windows setting ("theme": "system") or the choice in the tray menu.
import config, skin
from ../../core/theme import systemDark

var
  dark* = true
  look* = defaultSkin()   # nach einem Wechsel Stage.applySkin aufrufen

template Bg*: uint32 = look.colors[dark].bg               # surface
template onLight*: bool = ((Bg shr 8) and 0xFF) > 0x80   # skins such as LCARS are dark even in light mode
template pick(darkValue, lightValue: uint32): uint32 = (if onLight: lightValue else: darkValue)
template Fg*: uint32 = look.colors[dark].fg               # text; with alpha also hover/lines
template Sub*: uint32 = look.colors[dark].sub             # Nebentext
template Accent*: uint32 = look.colors[dark].accent
template OnAccent*: uint32 = look.colors[dark].onAccent   # text on the accent surface
template Warn*: uint32 = 0xBF616A'u32
template Caution*: uint32 = pick(0xEBCB8B, 0xD08770)     # Warnsymbol
template Edge1*: uint32 = look.colors[dark].edge1         # Neonrahmen: Verlauf Edge1 → Edge2 → Edge3
template Edge2*: uint32 = look.colors[dark].edge2
template Edge3*: uint32 = look.colors[dark].edge3
template Glass1*: uint32 = look.colors[dark].glass1       # glass surface of the tile: gradient Glass1 -> Bg -> Glass2
template Glass2*: uint32 = look.colors[dark].glass2
template Well*: uint32 = pick(0x000000, 0xFFFFFF)        # Eingabefelder
template WellAlpha*: float = (if onLight: 0.75 else: 0.28)

template Tint*: uint32 =
  ## Acrylic tint of the windows: surface colour as ABGR with 80 % opacity.
  0xCC000000'u32 or ((Bg and 0xFF) shl 16) or (Bg and 0xFF00) or (Bg shr 16)

proc applyTheme*(m: ThemeMode) =
  dark = case m
    of tmSystem: systemDark()
    of tmDark: true
    of tmLight: false
