## Language of the user interface: English is built into the source, all others come from the catalogs in lang/.
import std/os
import ../../core/core_text
import ../../core/language as core_language

const Domain = "launchgridmini"

proc applyLanguage*(setting: string) = applyLanguage(setting, Domain)

embedCatalogs(Domain, currentSourcePath().parentDir.parentDir / "lang")
