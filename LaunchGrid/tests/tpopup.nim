import ../src/popup

let m = @[item(1, "A"), sep(), item(2, "B")]   # Pad 6, Zeilen 30 / 9 / 30
doAssert menuH(m) == 6 + 30 + 9 + 30 + 6
doAssert rowAt(m, 0) == -1      # oberer Rand
doAssert rowAt(m, 6) == 0
doAssert rowAt(m, 40) == -1     # Trennlinie ist nicht wählbar
doAssert rowAt(m, 45) == 2
doAssert rowAt(m, 80) == -1     # unterer Rand
echo "tpopup ok"
