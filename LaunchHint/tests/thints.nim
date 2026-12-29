import hints

# word initials first, then first + further letter
doAssert assignHints(["VS Code", "Task-Manager", "Firefox"], ["", "", ""]) == @["vc", "tm", "fi"]
# collision: the second one moves on to the next candidate
doAssert assignHints(["Editor", "Edge"], ["", ""]) == @["ed", "eg"]
# fixed abbreviations take precedence, even if they come later in the list
doAssert assignHints(["Firefox", "Fiddler"], ["", "fi"]) == @["fr", "fi"]
# duplicate fixed abbreviation: the first wins, the second gets an automatic one
doAssert assignHints(["A", "B"], ["xx", "xx"]) == @["xx", "ba"]
# umlauts/digits are dropped; without letters any free abbreviation is used
doAssert assignHints(["Über", "123"], ["", ""]) == @["be", "aa"]

# all unique, even with many names that start alike
var manyLabels: seq[string]
for labelNumber in 0 ..< 60: manyLabels.add "Programm " & $labelNumber
let assignedHints = assignHints(manyLabels, newSeq[string](60))
for hintIndex in 0 ..< assignedHints.len:
  doAssert assignedHints[hintIndex].len == 2
  for earlierIndex in 0 ..< hintIndex: doAssert assignedHints[hintIndex] != assignedHints[earlierIndex]

doAssert matches(["ff", "fi", "ed"], "f") == @[0, 1]
doAssert matches(["ff", "fi", "ed"], "fi") == @[1]
doAssert matches(["ff", "fi", "ed"], "") == @[0, 1, 2]
doAssert matches(["ff", ""], "x").len == 0
echo "hints ok"
