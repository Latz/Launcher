## Language choice of the programs that are translated with gettext_i18n.
import winim/lean
import gettext_i18n

proc applyLanguage*(setting: string) =
  ## "en" or "de"; anything else follows the display language of Windows (German, otherwise English).
  ## The library's own detection is not used: it prefers LANG and the regional format over the display language.
  setLocale(
    if setting in ["en", "de"]: setting
    elif (GetUserDefaultUILanguage() and 0x3FF) == LANG_GERMAN: "de"
    else: "en")
