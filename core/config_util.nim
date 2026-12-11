## Kleine Konfigurations-Helfer, die jeder Launcher braucht. Kein Win32.
import std/[os, strutils]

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
