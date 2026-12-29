## The stack itself: order, duplicates, limit, filter, JSON. Pure Nim (no Win32), tested in tests/tstack.nim.
import std/[json, os, strutils]

type
  StackEntry* = object
    path*: string             ## identity: exe path, or shell:AppsFolder\<AUMID> for Store apps
    name*: string
    args*, workdir*: string   ## only known for entries that come from seedItems
    title*: string            ## window title when last used
    lastUsed*: int64          ## Unix time in seconds, 0 = never (seed entry)

proc sameApp*(firstPath, secondPath: string): bool =
  ## Windows paths are case-insensitive.
  cmpIgnoreCase(firstPath, secondPath) == 0

proc push*(entries: var seq[StackEntry], entry: StackEntry, maxItems: int) =
  ## Puts `entry` on top. An existing entry for the same program moves up instead of appearing twice.
  var topEntry = entry
  for entryIndex in countdown(entries.high, 0):
    if sameApp(entries[entryIndex].path, entry.path):
      # Arguments cannot be observed from outside, so keep the ones the seed entry brought along.
      if topEntry.args.len == 0: topEntry.args = entries[entryIndex].args
      if topEntry.workdir.len == 0: topEntry.workdir = entries[entryIndex].workdir
      entries.delete entryIndex
  entries.insert topEntry, 0
  if entries.len > maxItems: entries.setLen maxItems

proc isIgnored*(exeName, title: string, ignoreProcesses: openArray[string]): bool =
  ## `ignoreProcesses` holds lowercase file names. Windows without a title are never programs worth listing.
  title.strip.len == 0 or exeName.len == 0 or exeName.toLowerAscii in ignoreProcesses

proc initialSelection*(entries: openArray[StackEntry], foregroundPath: string): int =
  ## Like Alt+Tab: if the top entry is the program in front, preselect the one before it.
  if entries.len > 1 and sameApp(entries[0].path, foregroundPath): 1 else: 0

proc digitToIndex*(digit: int): int =
  ## Keys 1..9 are entries 0..8, key 0 is the tenth entry.
  if digit == 0: 9 else: digit - 1

proc relativeTime*(elapsedSeconds: int64): string =
  if elapsedSeconds < 60: "gerade eben"               # also covers a clock that was set back
  elif elapsedSeconds < 3600: "vor " & $(elapsedSeconds div 60) & " min"
  elif elapsedSeconds < 86400: "vor " & $(elapsedSeconds div 3600) & " h"
  elif elapsedSeconds < 2 * 86400: "vor 1 Tag"
  else: "vor " & $(elapsedSeconds div 86400) & " Tagen"

proc toJsonText*(entries: seq[StackEntry]): string = pretty(%entries)

proc parseEntries*(entryNodes: JsonNode): seq[StackEntry] =
  ## Used for history.json and seedItems. Entries without a path and duplicates are dropped.
  for entryNode in entryNodes.getElems:
    let path = entryNode{"path"}.getStr
    if path.len == 0: continue
    var isDuplicate = false
    for existingEntry in result:
      if sameApp(existingEntry.path, path): isDuplicate = true
    if isDuplicate: continue
    result.add StackEntry(path: path, name: entryNode{"name"}.getStr(path.splitFile.name), args: entryNode{"args"}.getStr,
                          workdir: entryNode{"workdir"}.getStr, title: entryNode{"title"}.getStr,
                          lastUsed: entryNode{"lastUsed"}.getBiggestInt)

proc parseHistory*(text: string): seq[StackEntry] =
  ## Raises on anything that is not a JSON array, so that the caller can keep a copy of the broken file.
  let rootNode = parseJson(text)
  if rootNode.kind != JArray: raise newException(ValueError, "Liste erwartet")
  parseEntries(rootNode)
