import std/[json, os]
import gettext_i18n
import ../src/[config, language]
import ../../core/catalog_check

useDomain "launchwheel"

# Switching at run time, unknown settings behave like "auto"; the sample labels follow the language
applyLanguage("de")
assert defaults().slots[3].label == "Rechner" and tr("core", "Quit") == "Beenden"
applyLanguage("en")
assert defaults().slots[3].label == "Calculator" and tr("core", "Quit") == "Quit"
applyLanguage("auto")
let automatic = getLocale()
applyLanguage("xx"); assert getLocale() == automatic

# The setting survives loading and saving; files from before it existed mean "auto"
assert fromJson(parseJson("{}")).language == "auto"
assert fromJson(fromJson(parseJson("""{"language": "de"}""")).toJson).language == "de"

let programDir = currentSourcePath().parentDir.parentDir
let languageCount = checkCatalogs("launchwheel", programDir / "lang")
assert languageCount > 0 and checkCatalogs("core", programDir.parentDir / "core" / "lang") == languageCount,
  "every language needs a catalog in LaunchWheel/lang and in core/lang"
echo "test_language: ok"
