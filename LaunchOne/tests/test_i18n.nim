import std/[os, unittest]
import gettext_i18n
import gettext_i18n/po
import ../src/[config, language]
import ../../core/catalog_check

useDomain "launchone"

suite "i18n":
  test "switching at run time, unknown settings behave like auto":
    applyLanguage("de")
    check tr"Save" == "Speichern"
    check tr("Configuration loaded: $1 keys assigned.", ["7"]) == "Konfiguration geladen: 7 Tasten belegt."
    applyLanguage("en")
    check tr"Save" == "Save"
    check tr("Configuration loaded: $1 keys assigned.", ["7"]) == "Configuration loaded: 7 keys assigned."
    applyLanguage("auto")
    let automatic = getLocale()
    applyLanguage("xx")
    check getLocale() == automatic

  test "every language is complete, placeholders match, the .mo belongs to the .po":
    check checkCatalogs("launchone", currentSourcePath().parentDir.parentDir / "lang") > 0

  test "any further language only needs a catalog":
    check languages()[0 .. 1] == @["auto", "en"]
    check "de" in languages()
    expect ValueError: discard parseConfig("""{"language": "pt-BR"}""")
    embedCatalog("launchone", "pt_BR", compilePo("msgid \"\"\nmsgstr \"Language: pt_BR\\n\"\n\nmsgid \"Save\"\nmsgstr \"Salvar\"\n"))
    check "pt_BR" in languages()
    let brazilian = parseConfig("""{"language": "pt-BR"}""")
    check brazilian.language == "pt_BR"
    applyLanguage(brazilian.language)
    check tr"Save" == "Salvar"
    check tr"Cancel" == "Cancel"   # missing texts stay English
