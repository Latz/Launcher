import std/unittest
import gettext_i18n
import gettext_i18n/po
import ../src/language

useDomain "launchone"

const
  GermanPo = staticRead("../lang/launchone-de.po")
  GermanMo = staticRead("../lang/launchone-de.mo")
  Template = staticRead("../lang/launchone.pot")

proc texts(poText: string): seq[string] =
  for entry in parsePo(poText):
    if entry.singular.len > 0: result.add entry.singular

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
    check automatic in ["en", "de"]
    applyLanguage("xx")
    check getLocale() == automatic

  test "German is complete, placeholders match, the .mo belongs to the .po":
    check texts(GermanPo) == texts(Template)   # otherwise: i18n_tool merge
    applyLanguage("de")
    for msgid in texts(GermanPo):
      checkpoint msgid
      check hasTranslation(msgid)
    check placeholderWarnings(GermanPo).len == 0
    check compilePo(GermanPo) == GermanMo       # otherwise: i18n_tool compile
