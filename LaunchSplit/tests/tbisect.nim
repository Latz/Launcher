import bisect_core

doAssert splitMid(0, 2) == 1 and splitMid(0, 4) == 2 and splitMid(0, 5) == 3 and splitMid(2, 9) == 6
doAssert splitMid(0, 3) == 1 and splitMid(4, 7) == 5   # 3er-Sonderfall

var bisectState = initBisect(5)           # [0,5) -> links [0,3), rechts [3,5)
doAssert bisectState.leftRange == (0, 3) and bisectState.rightRange == (3, 5)
doAssert bisectState.choose(sLeft) == -1 and (bisectState.lo, bisectState.hi) == (0, 3) and bisectState.depth == 1
doAssert bisectState.choose(sLeft) == 0            # 3er: erster Eintrag allein -> Auto-Launch
doAssert bisectState.choose(sRight) == -1 and (bisectState.lo, bisectState.hi) == (1, 3)
doAssert bisectState.choose(sRight) == 2
doAssert bisectState.back() and (bisectState.lo, bisectState.hi) == (0, 3) and bisectState.back() and (bisectState.lo, bisectState.hi) == (0, 5)
doAssert not bisectState.back()
discard bisectState.choose(sRight); bisectState.reset()
doAssert (bisectState.lo, bisectState.hi) == (0, 5) and bisectState.depth == 0

var evenBisect = initBisect(4)
doAssert evenBisect.choose(sRight) == -1 and evenBisect.choose(sLeft) == 2
var two = initBisect(2)
doAssert two.choose(sLeft) == 0 and two.choose(sRight) == 1
var one = initBisect(1)
doAssert one.choose(sLeft) == -1 and one.depth == 0   # nothing to split

doAssert filterItems(["Editor", "Explorer", "Paint"], "ex") == @[1]
doAssert filterItems(["Editor", "Explorer"], "E") == @[0, 1]
doAssert filterItems(["a"], "zz").len == 0
echo "bisect ok"
