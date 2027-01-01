import std/strutils
import gettext_i18n
import gettext_i18n/po
import ../src/[config, language]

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
doAssert automatic in ["en", "de"]
applyLanguage("xx"); doAssert getLocale() == automatic

# German is complete, its placeholders match, and the embedded .mo belongs to the .po
const
  GermanPo = staticRead("../lang/launchgrid-de.po")
  GermanMo = staticRead("../lang/launchgrid-de.mo")
  Template = staticRead("../lang/launchgrid.pot")
proc texts(poText: string): seq[string] =
  for entry in parsePo(poText):
    if entry.singular.len > 0: result.add entry.singular
doAssert texts(GermanPo) == texts(Template), "run i18n_tool merge"
applyLanguage("de")
for msgid in texts(GermanPo): doAssert hasTranslation(msgid), "not translated: " & msgid
doAssert placeholderWarnings(GermanPo).len == 0
doAssert compilePo(GermanPo) == GermanMo, "run i18n_tool compile"
echo "tlanguage ok"
