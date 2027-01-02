import std/os
import gettext_i18n
import gettext_i18n/po
import language
import ../../core/catalog_check

useDomain "launchdaisy"

# Switching at run time, unknown settings behave like "auto"
applyLanguage("de")
doAssert tr"Settings" == "Einstellungen" and tr("core", "Quit") == "Beenden"
applyLanguage("en")
doAssert tr"Settings" == "Settings" and tr("core", "Quit") == "Quit"
applyLanguage("auto")
let automatic = getLocale()
for setting in ["xx", ""]:
  applyLanguage(setting); doAssert getLocale() == automatic, setting
applyLanguage("de-AT"); doAssert tr"Settings" == "Einstellungen"   # regional variant uses the language

# Any further language only needs a catalog
embedCatalog("launchdaisy", "fr", compilePo("msgid \"\"\nmsgstr \"Language: fr\\n\"\n\nmsgid \"Settings\"\nmsgstr \"Paramètres\"\n"))
applyLanguage("fr")
doAssert tr"Settings" == "Paramètres" and tr"Calculator" == "Calculator"   # missing texts stay English

let programDir = currentSourcePath().parentDir.parentDir
let languageCount = checkCatalogs("launchdaisy", programDir / "lang")
doAssert languageCount > 0 and checkCatalogs("core", programDir.parentDir / "core" / "lang") == languageCount,
  "every language needs a catalog in LaunchDaisy/lang and in core/lang"
echo "tlanguage ok"
