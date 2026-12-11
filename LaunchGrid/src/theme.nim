## Hell/Dunkel nach dem Windows-App-Farbmodus (Erkennung in core/theme.nim).
import winim/lean
import ../../core/theme as coretheme

var dark* = true

proc refreshTheme*() =
  dark = coretheme.systemDark()

proc isThemeMsg*(lp: LPARAM): bool =
  ## WM_SETTINGCHANGE nach Wechsel des Farbmodus.
  coretheme.isThemeChangeMsg(lp)
