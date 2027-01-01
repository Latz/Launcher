## Language of the user interface: English is built into the source, German comes from the embedded catalog.
import gettext_i18n
import ../../core/language as core_language
export applyLanguage

const
  Domain = "launchgrid"
  German = staticRead("../lang/launchgrid-de.mo")   # compiled from the .po file, see README

initI18n(Domain, "en")
embedCatalog(Domain, "de", German)
