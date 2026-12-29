## Assign two-letter abbreviations and match the input to them. Pure Nim, tested in tests/thints.nim.
import std/[sets, strutils]

proc candidates(label: string): seq[string] =
  ## In this order: initials of the first two words, first + every further letter,
  ## first + any letter. Only a-z count (umlauts and digits are dropped).
  var words: seq[string]
  for rawWord in label.toLowerAscii.split({' ', '-', '_', '.', '/'}):
    var cleanWord = ""
    for character in rawWord:
      if character in {'a' .. 'z'}: cleanWord.add character
    if cleanWord.len > 0: words.add cleanWord
  if words.len == 0: return
  let letters = words.join
  let firstLetter = letters[0]
  if words.len >= 2: result.add firstLetter & words[1][0]
  for letter in letters[1 .. ^1]: result.add firstLetter & letter
  for letter in 'a' .. 'z': result.add firstLetter & letter

proc assignHints*(labels, fixed: openArray[string]): seq[string] =
  ## Unique abbreviation per entry. Fixed abbreviations (`fixed[entryIndex]` not empty) take precedence, at their first occurrence.
  ## shortcut: at most 26 * 26 = 676 entries, after that the abbreviation stays empty; extend to three letters if needed.
  result = newSeq[string](labels.len)
  var used: HashSet[string]
  for entryIndex, fixedHint in fixed:
    if fixedHint.len == 2 and fixedHint notin used: (result[entryIndex] = fixedHint; used.incl fixedHint)
  for entryIndex, label in labels:
    if result[entryIndex].len > 0: continue
    for candidate in candidates(label):
      if candidate notin used: (result[entryIndex] = candidate; used.incl candidate; break)
    if result[entryIndex].len == 0:
      block search:
        for firstChar in 'a' .. 'z':
          for secondChar in 'a' .. 'z':
            if firstChar & secondChar notin used: (result[entryIndex] = firstChar & secondChar; used.incl result[entryIndex]; break search)

proc matches*(hints: openArray[string], typed: string): seq[int] =
  ## Indices whose abbreviation starts with `typed`.
  for entryIndex, hint in hints:
    if hint.len > 0 and hint.startsWith(typed): result.add entryIndex
