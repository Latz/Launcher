## For the tests of the translated programs: checks every catalog in a folder.
import std/[os, strutils]
import gettext_i18n
import gettext_i18n/po

proc texts(poText: string): seq[string] =
  for entry in parsePo(poText):
    if entry.singular.len > 0: result.add entry.singular

proc checkCatalogs*(domain, directory: string): int =
  ## Every language is complete, its placeholders match, and the embedded .mo belongs to the .po. Returns their number.
  ## Changes the active language.
  let templateTexts = texts(readFile(directory / domain & ".pot"))
  for path in walkFiles(directory / domain & "-*.po"):
    inc result
    let poText = readFile(path)
    doAssert texts(poText) == templateTexts, path & ": run i18n_tool merge"
    doAssert placeholderWarnings(poText).len == 0, path
    doAssert compilePo(poText) == readFile(path.changeFileExt("mo")), path & ": run i18n_tool compile"
    setLocale(path.splitFile.name[domain.len + 1 .. ^1])
    for msgid in templateTexts: doAssert hasTranslation(domain, msgid), path & ": not translated: " & msgid
