import std/os
import gettext_i18n
import gettext_i18n/po
import language
import ../../core/catalog_check

useDomain "launchgridmini"

# Switching at run time, unknown settings behave like "auto"
applyLanguage("de")
doAssert tr"Notepad" == "Editor" and tr("core", "Quit") == "Beenden"
applyLanguage("en")
doAssert tr"Notepad" == "Notepad" and tr("core", "Quit") == "Quit"
applyLanguage("auto")
let automatic = getLocale()
for setting in ["xx", ""]:
  applyLanguage(setting); doAssert getLocale() == automatic, setting
applyLanguage("de-AT"); doAssert tr"Notepad" == "Editor"   # regional variant uses the language

# Any further language only needs a catalog
embedCatalog("launchgridmini", "fr", compilePo("msgid \"\"\nmsgstr \"Language: fr\\n\"\n\nmsgid \"Notepad\"\nmsgstr \"Bloc-notes\"\n"))
applyLanguage("fr")
doAssert tr"Notepad" == "Bloc-notes"   # missing texts stay English

let programDir = currentSourcePath().parentDir.parentDir
let languageCount = checkCatalogs("launchgridmini", programDir / "lang")
doAssert languageCount > 0 and checkCatalogs("core", programDir.parentDir / "core" / "lang") == languageCount,
  "every language needs a catalog in LaunchGridMini/lang and in core/lang"
echo "tlanguage ok"
