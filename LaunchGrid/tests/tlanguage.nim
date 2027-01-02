import std/[json, os]
import gettext_i18n
import gettext_i18n/po
import ../src/[config, language]
import ../../core/catalog_check

useDomain "launchgrid"

# Switching at run time, unknown settings behave like "auto"
applyLanguage("de")
doAssert tr"Save" == "Speichern" and tr("Page $1", ["2"]) == "Seite 2"
doAssert defaultConfig().pages[0].name == "Alltag"
applyLanguage("en")
doAssert tr"Save" == "Save" and tr("Page $1", ["2"]) == "Page 2"
doAssert defaultConfig().pages[0].name == "Everyday"
applyLanguage("auto")
let automatic = getLocale()
applyLanguage("xx"); doAssert getLocale() == automatic

doAssert checkCatalogs("launchgrid", currentSourcePath().parentDir.parentDir / "lang") > 0

# Any further language only needs a catalog, then the settings offer it and the configuration accepts it
doAssert languages()[0 .. 1] == @["auto", "en"] and "de" in languages() and "pt_BR" notin languages()
embedCatalog("launchgrid", "pt_BR", compilePo("msgid \"\"\nmsgstr \"Language: pt_BR\\n\"\n\nmsgid \"Save\"\nmsgstr \"Salvar\"\n"))
doAssert "pt_BR" in languages()
let brazilian = fromJson(parseJson("""{"language": "pt-BR"}"""))
doAssert brazilian.language == "pt_BR" and fromJson(brazilian.toJson) == brazilian
applyLanguage(brazilian.language)
doAssert tr"Save" == "Salvar" and tr"Gap" == "Gap"   # missing texts stay English
doAssert languageName("auto") == "Auto" and languageName("en") == "English" and languageName("de") == "Deutsch"
echo "tlanguage ok"
