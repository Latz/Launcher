## Translations of the texts in core/: English is built into the source, all other languages come from embedded catalogs.
## Sets no language, that is up to the program (see app_shell and language).
import std/[os, strutils]
import gettext_i18n

proc readCatalogs(directory, domain: string): seq[tuple[locale, content: string]] {.compileTime.} =
  for kind, path in walkDir(directory):
    let (_, fileName, extension) = path.splitFile
    if extension == ".mo" and fileName.startsWith(domain & "-"):
      result.add (fileName[domain.len + 1 .. ^1], staticRead(path))

proc embedCatalogs*(domain, directory: static string) =
  ## Embeds every <domain>-<locale>.mo of `directory` (absolute path), so a new language needs no change in the source.
  ## Further languages can be placed in the folder "lang" next to the .exe.
  const catalogs = readCatalogs(directory, domain)
  registerTextDomain(domain, getAppDir() / "lang")
  for catalog in catalogs: embedCatalog(domain, catalog.locale, catalog.content)

embedCatalogs("core", currentSourcePath().parentDir / "lang")
