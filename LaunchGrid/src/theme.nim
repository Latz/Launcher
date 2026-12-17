## Aktiver Skin und Hell/Dunkel nach dem Windows-App-Farbmodus (Erkennung in core/theme.nim).
import winim/lean
import ../../core/theme as coretheme
import skin

var
  dark* = true
  look* = defaultSkin()

template CBg*: int = int look.colors[dark].bg            # Fläche des Overlays
template CMenu*: int = int look.colors[dark].menu
template CDialog*: int = int look.colors[dark].dialog    # Einstellungen, Kacheleditor
template CTile*: int = int look.colors[dark].tile
template CRow*: int = int look.colors[dark].row          # Zeilen und Textfelder der Dialoge
template CHover*: int = int look.colors[dark].hover      # hervorgehobene Kachel, feine Linien im Overlay
template CRaised*: int = int look.colors[dark].raised    # Knöpfe und Linien in Dialogen und Menüs
template CHi*: int = int look.colors[dark].high
template CText*: int = int look.colors[dark].text
template CMuted*: int = int look.colors[dark].muted
template CControl*: int = int look.colors[dark].control  # Bedienelemente der Dialoge
template CControlHov*: int = int look.colors[dark].controlHover
template COnControl*: int = int look.colors[dark].onControl
template CEdge1*: int = int look.colors[dark].edge1      # Neonrahmen: Verlauf CEdge1 → CEdge2 → CEdge3
template CEdge2*: int = int look.colors[dark].edge2
template CEdge3*: int = int look.colors[dark].edge3
template CGlass1*: int = int look.colors[dark].glass1    # Verlauf der Fläche: CGlass1 → CBg → CGlass2
template CGlass2*: int = int look.colors[dark].glass2

proc accentColor*(name: string): int =
  ## Farbton des Skins für die Akzent-Einstellung (config.Accents).
  int(case name
    of "cyan": look.colors[dark].cyan
    of "amber": look.colors[dark].amber
    of "slate": look.colors[dark].slate
    else: look.colors[dark].blue)

proc refreshTheme*() =
  dark = coretheme.systemDark()

proc isThemeMsg*(lp: LPARAM): bool =
  ## WM_SETTINGCHANGE nach Wechsel des Farbmodus.
  coretheme.isThemeChangeMsg(lp)
