## What was used how often and when: score, direct keys and JSON of the usage data. Pure Nim (no Win32), deterministic,
## tested in LaunchPulse/tests/tpulse.nim.
import std/[algorithm, json, math, os, strutils, unicode]
import gettext_i18n
import core_text
from config_util import loadConfigFile, saveTextAtomic

useDomain "core"

type
  UsageEntry* = object
    path*: string             ## identity: exe path, or shell:AppsFolder\<AUMID> for Store apps
    name*: string
    args*, workdir*: string   ## only known for entries that come from seedItems
    launchCount*: int
    lastUsedUnix*: int64      ## seconds, 0 = never (seed entry)
    customKey*: string        ## "A".."Z", "0".."9"; assigned automatically and then kept
    category*: string         ## only used by LaunchFlora (from seedItems)
    pinned*: bool             ## always shown

const
  MaxStoredEntries* = 200
  RecentBoost = 2.0           # score points for a program used this moment, gone after RecentHours
  RecentHours = 24.0

proc sameApp*(firstPath, secondPath: string): bool =
  ## Windows paths are case-insensitive.
  cmpIgnoreCase(firstPath, secondPath) == 0

# --- Scoring -----------------------------------------------------------------------

proc isIgnored*(exeName, title: string, ignoreProcesses: openArray[string]): bool =
  ## `ignoreProcesses` holds lowercase file names. Windows without a title are never programs worth listing.
  title.strip.len == 0 or exeName.len == 0 or strutils.toLowerAscii(exeName) in ignoreProcesses

type UseTracker* = object
  ## Decides whether a program that comes to the front counts as a new use.
  lastCountedPath: string      # coming back to the same program is not a new use
  launchedPath*: string        ## opened and counted by the launcher; its window coming to the front is not a second use

proc isNewUse*(tracker: var UseTracker, path: string): bool =
  # While a program starts, the previous one is in front again for a moment: the launched path has to wait until then.
  let wasLaunched = sameApp(path, tracker.launchedPath)
  result = not wasLaunched and not sameApp(path, tracker.lastCountedPath)
  if wasLaunched: tracker.launchedPath = ""
  tracker.lastCountedPath = path

proc ageHours(lastUsedUnix, now: int64): float =
  max(0'i64, now - lastUsedUnix).float / 3600       # a clock that was set back must not blow up the score

proc decay*(lastUsedUnix, now: int64, halfLifeHours: float): float =
  ## 1 = used just now, 0.5 = one half-life ago.
  exp(-ln(2.0) * ageHours(lastUsedUnix, now) / halfLifeHours)

proc score*(entry: UsageEntry, now: int64, halfLifeHours: float): float =
  let boostForRecent = RecentBoost * max(0.0, 1 - ageHours(entry.lastUsedUnix, now) / RecentHours)
  entry.launchCount.float * 0.5 * decay(entry.lastUsedUnix, now, halfLifeHours) + boostForRecent

proc rankedIndices*(entries: seq[UsageEntry], now: int64, halfLifeHours: float): seq[int] =
  ## Highest score first; equal scores (seed entries) keep their order.
  for entryIndex in 0 ..< entries.len: result.add entryIndex
  result.sort(proc (first, second: int): int =
    cmp(score(entries[second], now, halfLifeHours), score(entries[first], now, halfLifeHours)))

proc limitRanking*(entries: seq[UsageEntry], ranking: seq[int], maxCount: int): seq[int] =
  ## The first `maxCount` entries of `ranking`. Pinned ones take their places first and are never left out.
  var freePlaces = maxCount
  for entry in entries:
    if entry.pinned: dec freePlaces
  for entryIndex in ranking:
    if entries[entryIndex].pinned: result.add entryIndex
    elif freePlaces > 0:
      result.add entryIndex
      dec freePlaces

proc pathHash*(path: string): uint32 =
  ## FNV-1a. Not std/hashes: its values may change with the Nim version, and with them every position.
  result = 2166136261'u32
  for character in path.toLowerAscii: result = (result xor character.uint32) * 16777619'u32

# --- Usage data --------------------------------------------------------------------

proc recordUse*(entries: var seq[UsageEntry], path, name: string, now: int64, halfLifeHours: float) =
  ## Counts one use. The list is limited: the entry with the lowest score makes room, pinned ones stay.
  for entry in entries.mitems:
    if sameApp(entry.path, path):
      inc entry.launchCount
      entry.lastUsedUnix = now
      return
  if entries.len >= MaxStoredEntries:
    let ranking = rankedIndices(entries, now, halfLifeHours)
    for rank in countdown(ranking.high, 0):
      if not entries[ranking[rank]].pinned:
        entries.delete ranking[rank]
        break
  entries.add UsageEntry(path: path, name: name, launchCount: 1, lastUsedUnix: now)

proc normalizedKey(text: string): string =
  let key = text.strip.toUpperAscii
  if key.len == 1 and key[0] in {'A' .. 'Z', '0' .. '9'}: key else: ""

proc assignKeys*(entries: var seq[UsageEntry], ranking: seq[int]): bool =
  ## Unique direct keys for the visible entries: the stored one, else a letter of the name, else any free key.
  ## true if something changed and has to be saved.
  var usedKeys: set[char]
  var withoutKey: seq[int]
  for entryIndex in ranking:
    let key = normalizedKey(entries[entryIndex].customKey)
    if key.len == 1 and key[0] notin usedKeys: usedKeys.incl key[0]
    else: withoutKey.add entryIndex
  for entryIndex in withoutKey:
    var newKey = ""
    for candidate in entries[entryIndex].name.toUpperAscii & "ABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890":
      if candidate in {'A' .. 'Z', '0' .. '9'} and candidate notin usedKeys:
        newKey = $candidate
        usedKeys.incl candidate
        break
    if entries[entryIndex].customKey != newKey: (entries[entryIndex].customKey = newKey; result = true)

proc shortName*(name: string, maxCharacters: int): string =
  if name.runeLen <= maxCharacters: name else: name.runeSubStr(0, maxCharacters - 1).strip & "…"

proc relativeTime*(elapsedSeconds: int64): string =
  if elapsedSeconds < 60: tr"just now"
  elif elapsedSeconds < 3600: tr("$1 min ago", [$(elapsedSeconds div 60)])
  elif elapsedSeconds < 86400: tr("$1 h ago", [$(elapsedSeconds div 3600)])
  else:
    let days = int(elapsedSeconds div 86400)
    trn("$1 day ago", "$1 days ago", days, days)      # a plural form of its own: some languages have more than two

# --- JSON --------------------------------------------------------------------------

proc toJsonText*(entries: seq[UsageEntry]): string = pretty(%entries)

proc parseEntries*(entryNodes: JsonNode): seq[UsageEntry] =
  ## Used for usage.json and seedItems (there the key is called "key"). Drops entries without a path and duplicates.
  for entryNode in entryNodes.getElems:
    let path = entryNode{"path"}.getStr
    var isDuplicate = false
    for existingEntry in result:
      if sameApp(existingEntry.path, path): isDuplicate = true
    if path.len == 0 or isDuplicate: continue
    result.add UsageEntry(path: path, name: entryNode{"name"}.getStr(path.splitFile.name), args: entryNode{"args"}.getStr,
                          workdir: entryNode{"workdir"}.getStr, category: entryNode{"category"}.getStr.strip.toLowerAscii,
                          launchCount: max(0, entryNode{"launchCount"}.getInt), lastUsedUnix: max(0'i64, entryNode{"lastUsedUnix"}.getBiggestInt),
                          customKey: normalizedKey(entryNode{"customKey"}.getStr(entryNode{"key"}.getStr)),
                          pinned: entryNode{"pinned"}.getBool)

proc parseUsage*(text: string): seq[UsageEntry] =
  ## Raises on anything that is not a JSON array, so that the caller can keep a copy of the broken file.
  let rootNode = parseJson(text)
  if rootNode.kind != JArray: raise newException(ValueError, "Liste erwartet")
  parseEntries(rootNode)

proc loadUsage*(path: string): seq[UsageEntry] =
  ## Broken usage data is no reason to bother the user: start empty, keep a copy as <path>.broken.
  loadConfigFile(path, "[]", parseUsage, proc (): seq[UsageEntry] = @[], backupBroken = true).cfg

proc saveUsage*(path: string, entries: seq[UsageEntry]) =
  ## Losing one update (disk full, file locked) must not end the program; the next change writes again.
  try: saveTextAtomic(path, toJsonText(entries))
  except CatchableError: discard
