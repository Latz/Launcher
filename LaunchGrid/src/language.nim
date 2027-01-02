## Language of the user interface: English is built into the source, all others come from the catalogs in lang/.
import std/os
import ../../core/core_text
import ../../core/language as core_language
export languageName

const Domain = "launchgrid"

proc applyLanguage*(setting: string) = applyLanguage(setting, Domain)
proc languages*(): seq[string] = languagesOf(Domain)   ## values for the setting

embedCatalogs(Domain, currentSourcePath().parentDir.parentDir / "lang")
