import std/[unittest, strutils]
import ../src/i18n

proc placeholders(s: string): int =
  for i in 1 .. 9:
    if ("$" & $i) in s: result = i

suite "i18n":
  test "Sprache aus Windows-LANGID":
    check langFromId(0x0407) == de     # de-DE
    check langFromId(0x0C07) == de     # de-AT
    check langFromId(0x0807) == de     # de-CH
    check langFromId(0x0409) == en     # en-US
    check langFromId(0x0809) == en     # en-GB
    check langFromId(0x040C) == en     # fr-FR → Englisch als Standard
    check langFromId(0) == en

  test "jeder Text ist in jeder Sprache vorhanden, mit gleichen Platzhaltern":
    for m in Txt:
      for l in Lang:
        check rawText(m, l).len > 0
      check placeholders(rawText(m, en)) == placeholders(rawText(m, de))

  test "tr ersetzt Platzhalter in der aktiven Sprache":
    let old = lang
    defer: lang = old
    lang = en
    check tr(mConfigLoaded, 7) == "Configuration loaded: 7 keys assigned."
    lang = de
    check tr(mConfigLoaded, 7) == "Konfiguration geladen: 7 Tasten belegt."
    check tr(mErrKeyDup, "x") == "Taste doppelt belegt: \"x\""
