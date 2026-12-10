## Hell/Dunkel: Farben für Kachel, Einstellungen und Hinweisfenster.
## `dark` folgt der Windows-Einstellung ("theme": "system") oder der Wahl im Tray-Menü.
import winim/lean
import config

var dark* = true

template pick(d, l: uint32): uint32 = (if dark: d else: l)
template Bg*: uint32 = pick(0x16181D, 0xF3F4F7)          # Fläche
template Fg*: uint32 = pick(0xECEFF4, 0x2E3440)          # Text; mit Alpha auch Hover/Linien
template Sub*: uint32 = pick(0xD8DEE9, 0x4C566A)         # Nebentext
template Accent*: uint32 = pick(0x88C0D0, 0x5E81AC)
template OnAccent*: uint32 = pick(0x16181D, 0xFFFFFF)    # Text auf Akzentfläche
template Warn*: uint32 = 0xBF616A'u32
template Caution*: uint32 = pick(0xEBCB8B, 0xD08770)     # Warnsymbol
template Edge1*: uint32 = pick(0x3B4252, 0xD8DEE9)       # Kachelrand, atmet zwischen Edge1 und Edge2
template Edge2*: uint32 = pick(0x4C566A, 0xC2C9D6)
template Well*: uint32 = pick(0x000000, 0xFFFFFF)        # Eingabefelder
template WellAlpha*: float = (if dark: 0.28 else: 0.75)
template Tint*: uint32 = pick(0xCC1F1A18'u32, 0xCCF7F4F3'u32)   # Acrylic-Tönung, ABGR mit 80 % Deckkraft

proc systemDark*(): bool =
  ## Windows: Einstellungen > Personalisierung > Farben > App-Modus. Fehlt der Wert (vor Win10 1809): dunkel.
  var v: DWORD
  var size = DWORD(sizeof(v))
  if RegGetValueW(HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize",
                  "AppsUseLightTheme", RRF_RT_REG_DWORD, nil, v.addr, size.addr) != ERROR_SUCCESS: return true
  v == 0

proc applyTheme*(m: ThemeMode) =
  dark = case m
    of tmSystem: systemDark()
    of tmDark: true
    of tmLight: false
