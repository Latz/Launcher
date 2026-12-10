## Hell/Dunkel nach dem Windows-App-Farbmodus.
import winim/lean

var dark* = true

proc refreshTheme*() =
  ## Liest AppsUseLightTheme; fehlt der Wert (alte Windows-Versionen), bleibt es dunkel.
  var v, n = DWORD sizeof(DWORD)
  if RegGetValueW(HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize",
                  "AppsUseLightTheme", RRF_RT_REG_DWORD, nil, addr v, addr n) == ERROR_SUCCESS:
    dark = v == 0

proc isThemeMsg*(lp: LPARAM): bool =
  ## WM_SETTINGCHANGE nach Wechsel des Farbmodus.
  lp != 0 and $cast[LPCWSTR](lp) == "ImmersiveColorSet"
