## Gemeinsame Bausteine für Skins als JSON-Dateien: Dateien im Skin-Ordner finden, Felder geprüft lesen. Ohne Win32.
import std/[json, os, strutils]
import config_util

type SkinFieldError* = object of ValueError   ## msg = Name des ungültigen Feldes

proc badField*(field: string) {.noreturn.} = raise newException(SkinFieldError, field)

proc section*(j: JsonNode, name: string): JsonNode =
  ## Unterobjekt oder nil, wenn es fehlt.
  result = j{name}
  if result != nil and result.kind != JObject: badField(name)

proc read*(j: JsonNode, name: string, v: var float, lo, hi: float) =
  ## Fehlt das Feld, bleibt `v` unverändert (gilt für alle read-Varianten).
  let n = j{name}
  if n == nil: return
  if n.kind notin {JInt, JFloat}: badField(name)
  v = clamp(n.getFloat, lo, hi)

proc read*(j: JsonNode, name: string, v: var bool) =
  let n = j{name}
  if n == nil: return
  if n.kind != JBool: badField(name)
  v = n.getBool

proc read*(j: JsonNode, name: string, v: var string) =
  let n = j{name}
  if n == nil: return
  if n.kind != JString or n.getStr.len == 0: badField(name)
  v = n.getStr

proc readColor*(j: JsonNode, name: string, v: var uint32) =
  ## "#RRGGBB"
  let n = j{name}
  if n == nil: return
  let c = parseHexColor(n.getStr)
  if c < 0: badField(name)
  v = c.uint32

iterator skinFiles(dir: string): tuple[name, path: string] =
  for (kind, path) in walkDir(dir):
    let f = splitFile(path)
    if kind in {pcFile, pcLinkToFile} and cmpIgnoreCase(f.ext, ".json") == 0: yield (f.name, path)

proc skinFile*(dir, name: string): string =
  ## Datei zu einem Skin oder "". Verglichen wird nur mit den Namen im Ordner: ein Name wird nie zum Pfad.
  for (n, path) in skinFiles(dir):
    if cmpIgnoreCase(n, name) == 0: return path

proc listSkins*(dir: string, builtin: openArray[string]): seq[string] =
  ## Eingebaute Skins zuerst, dann die eigenen. Eine gleichnamige Datei ersetzt den eingebauten Skin.
  result = @builtin
  for (n, _) in skinFiles(dir):
    var known = false
    for b in builtin: known = known or cmpIgnoreCase(b, n) == 0
    if not known: result.add n
