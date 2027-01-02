## Kleine Konfigurations-Helfer, die jeder Launcher braucht. Kein Win32.
import std/[json, os, strutils]
import gettext_i18n
import core_text

useDomain "core"

proc parseHexColor*(s: string): int =
  ## "#RRGGBB" oder "RRGGBB" -> 0xRRGGBB; -1 bei ungültiger Eingabe.
  let h = s.strip.strip(trailing = false, chars = {'#'})
  if h.len != 6 or not h.allCharsInSet(HexDigits): return -1
  parseHexInt(h)

proc appDataConfigPath*(dirName: string): string =
  ## %APPDATA%\<dirName>\config.json
  getEnv("APPDATA") / dirName / "config.json"

proc portableConfigPath*(dirName: string): string =
  ## Neben der .exe, falls dort eine config.json liegt (portabel); sonst %APPDATA%\<dirName>\config.json.
  let local = getAppDir() / "config.json"
  if fileExists(local): local else: appDataConfigPath(dirName)

proc expandVars*(s: string): string =
  ## %VAR% wie in Windows ersetzen; unbekannte Variablen und einzelne % bleiben stehen.
  var i = 0
  while i < s.len:
    let j = if s[i] == '%': s.find('%', i + 1) else: -1
    if j > i + 1 and existsEnv(s[i + 1 ..< j]):
      result.add getEnv(s[i + 1 ..< j])
      i = j + 1
    else:
      result.add s[i]
      inc i

proc saveTextAtomic*(path, text: string; keepBackup = false) =
  ## Erst daneben schreiben, dann ersetzen: ein Abbruch mitten im Schreiben lässt die alte Datei heil.
  ## Mit `keepBackup` bleibt die vorige Fassung als <path>.bak erhalten (z. B. händische Änderungen).
  createDir(parentDir(path))
  if keepBackup and fileExists(path): copyFile(path, path & ".bak")
  let tmp = path & ".tmp"
  writeFile(tmp, text)
  moveFile(tmp, path)

proc withHotkey*(text, hotkey: string, section = ""): string =
  ## Config `text` with a new "hotkey" value (inside the object `section`, if given). Only the value is replaced, so the
  ## user's own formatting survives; if the key is missing, the file is rebuilt. Raises if `text` is not a JSON object.
  let rootNode = parseJson(text)
  if rootNode.kind != JObject: raise newException(ValueError, tr"Object expected")
  proc storedHotkey(node: JsonNode): string =
    (if section.len > 0: node{section} else: node){"hotkey"}.getStr
  const Key = "\"hotkey\""
  let keyStart = text.find(Key)
  if keyStart >= 0:
    let colon = text.find(':', keyStart + Key.len)
    let valueStart = text.find('"', colon + 1)
    let valueEnd = text.find('"', valueStart + 1)
    if colon > 0 and valueStart > 0 and valueEnd > 0:
      result = text[0 .. valueStart] & hotkey & text[valueEnd .. ^1]
      # The search above is naive, so accept the result only if exactly this value has changed.
      try:
        let changedNode = parseJson(result)
        if storedHotkey(changedNode) == hotkey and changedNode.len == rootNode.len: return
      except ValueError: discard
  var target = rootNode
  if section.len > 0:
    if rootNode{section} == nil or rootNode[section].kind != JObject: rootNode[section] = newJObject()
    target = rootNode[section]
  target["hotkey"] = %hotkey
  result = pretty(rootNode) & "\n"

type
  LoadError* = enum leNone, leCreateFailed, leBroken
  LoadResult*[T] = object
    cfg*: T
    err*: LoadError       ## leCreateFailed: Standarddatei nicht schreibbar; leBroken: vorhandene Datei ungültig
    msg*: string          ## Fehlertext der Ausnahme

proc loadConfigFile*[T](path, defaultText: string; parse: proc (text: string): T; defaults: proc (): T;
                        backupBroken = false): LoadResult[T] =
  ## Fehlt die Datei, wird `defaultText` angelegt (Fehler beim Anlegen sind kein Abbruch). Eine ungültige Datei wird
  ## nie überschrieben: es gelten die Standardwerte (`err` = leBroken), auf Wunsch bleibt eine Kopie als .broken.
  if not fileExists(path):
    result.cfg = defaults()
    try: saveTextAtomic(path, defaultText)
    except CatchableError as e: (result.err = leCreateFailed; result.msg = e.msg)
    return
  try: result.cfg = parse(readFile(path))
  except CatchableError as e:
    result.err = leBroken
    result.msg = e.msg
    if backupBroken:
      try: copyFile(path, path & ".broken")
      except CatchableError: discard
    result.cfg = defaults()

# --- Shared by the launchers with their own <program>.json ----------------------

type Theme* = enum themeAuto = "auto", themeLight = "light", themeDark = "dark"

proc programConfigPath*(program: string): string =
  ## %APPDATA%\LaunchX\launchx.json
  getEnv("APPDATA") / program / program.toLowerAscii & ".json"

proc loadConfigOrDefaults*[T](path, defaultJson: string, parse: proc (text: string): T): tuple[cfg: T, error: string] =
  ## Writes the defaults on first start; a broken file is left untouched (defaults + error text for the user).
  let loadResult = loadConfigFile(path, defaultJson, parse, proc (): T = parse(defaultJson))
  result.cfg = loadResult.cfg
  # Explicit domain: in a generic the short form would clash with that of the calling module.
  case loadResult.err
  of leNone: discard
  of leCreateFailed: result.error = tr("core", "Could not create $1: $2", path, loadResult.msg)
  of leBroken: result.error = tr("core", "$1: $2\nThe default settings are used.", path, loadResult.msg)

proc parseTheme*(rootNode: JsonNode, warnings: var seq[string]): Theme =
  let themeName = rootNode{"theme"}.getStr("auto")
  try: result = parseEnum[Theme](themeName)
  except ValueError: warnings.add tr("theme \"$1\" is unknown (auto, light, dark)", [themeName])

proc parseIgnoreList*(rootNode: JsonNode, defaultJson: string): seq[string] =
  ## Lowercase file names. A missing key means the list in `defaultJson`, an empty list is respected.
  let ignoreNode = if rootNode.hasKey("ignoreProcesses"): rootNode["ignoreProcesses"]
                   else: parseJson(defaultJson)["ignoreProcesses"]
  for processNode in ignoreNode.getElems: result.add processNode.getStr.toLowerAscii
