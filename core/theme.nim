## Hell/Dunkel nach dem Windows-App-Farbmodus (Einstellungen > Personalisierung > Farben).
import winim/lean
from config_util import Theme, themeAuto, themeDark

proc systemDark*(): bool =
  ## Liest AppsUseLightTheme; fehlt der Wert (vor Win10 1809), gilt dunkel.
  var v: DWORD
  var size = DWORD(sizeof(v))
  if RegGetValueW(HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize",
                  "AppsUseLightTheme", RRF_RT_REG_DWORD, nil, v.addr, size.addr) != ERROR_SUCCESS: return true
  v == 0

proc isThemeChangeMsg*(lp: LPARAM): bool =
  ## lParam einer WM_SETTINGCHANGE-Nachricht nach einem Wechsel des Farbmodus.
  lp != 0 and $cast[LPCWSTR](lp) == "ImmersiveColorSet"

proc isDark*(theme: Theme): bool =
  ## The theme from the configuration; "auto" follows Windows.
  if theme == themeAuto: systemDark() else: theme == themeDark
