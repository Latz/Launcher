## Language of the user interface: English is built into the source, German comes from the embedded catalog.
import winim/lean
import gettext_i18n

const
  Domain = "launchgrid"
  German = staticRead("../lang/launchgrid-de.mo")   # compiled from the .po file, see README

proc applyLanguage*(setting: string) =
  ## "en" or "de"; anything else follows the display language of Windows (German, otherwise English).
  ## The library's own detection is not used: it prefers LANG and the regional format over the display language.
  setLocale(
    if setting in ["en", "de"]: setting
    elif (GetUserDefaultUILanguage() and 0x3FF) == LANG_GERMAN: "de"
    else: "en")

initI18n(Domain, "en")
embedCatalog(Domain, "de", German)
