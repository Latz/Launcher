## Language choice of the programs that are translated with gettext_i18n. Any language with a catalog can be used.
import std/[algorithm, os, sequtils, strutils, tables]
from std/unicode import capitalize
import winim/lean
import gettext_i18n

proc windowsLanguage(): string =
  ## Display language of Windows, such as "de-DE". The library's own detection prefers LANG and the regional format.
  var localeName: array[LOCALE_NAME_MAX_LENGTH, WCHAR]
  if LCIDToLocaleName(LCID GetUserDefaultUILanguage(), addr localeName[0], LOCALE_NAME_MAX_LENGTH, 0) > 0:
    result = $cast[LPWSTR](addr localeName[0])

proc applyLanguage*(setting, domain: string) =
  ## "en" or any language with a catalog ("de", "pt-BR"); anything else follows the display language of Windows.
  ## Without a catalog for that one the texts stay English.
  for language in [setting.strip, windowsLanguage()]:
    if language.len == 0: continue
    setLocale(language)
    if language.toLowerAscii.split({'-', '_'})[0] == "en" or translationHeaders(domain).len > 0: return
  setLocale("en")

proc languagesOf*(domain: string): seq[string] =
  ## Values for the language setting: "auto", "en" and every language with a catalog, embedded or next to the .exe.
  result = availableLanguages(getAppDir() / "lang", domain)
  result.keepItIf(it != "en")
  result.sort()
  result = @["auto", "en"] & result

proc languageName*(language: string): string =
  ## Every language by its own name: "Deutsch", "Français".
  if language == "auto": return "Auto"
  var nativeName: array[128, WCHAR]
  let localeName = +$language.replace('_', '-')
  if GetLocaleInfoEx(&localeName, LOCALE_SNATIVEDISPLAYNAME, addr nativeName[0], nativeName.len.int32) > 0:
    result = capitalize($cast[LPWSTR](addr nativeName[0]))
  if result.len == 0: result = language
