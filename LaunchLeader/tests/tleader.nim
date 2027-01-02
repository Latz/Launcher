import config, leader
import gettext_i18n

setLocale "en"

let root = parseConfig(defaultJson()).root
var leaderTree = initLeader(root)
doAssert leaderTree.press('d') == acIgnore                       # idle: nothing

leaderTree.start()
doAssert leaderTree.phase == phArmed and leaderTree.pathText == "LEADER  >  _"
doAssert leaderTree.press(RecentKey) == acIgnore                 # nothing launched yet
doAssert leaderTree.press('z') == acIgnore and leaderTree.stack.len == 1
doAssert leaderTree.press('d') == acLevel and leaderTree.level.label == "Coding"
doAssert leaderTree.pathText == "LEADER  >  d  >  _"
doAssert leaderTree.back() == acLevel and leaderTree.stack.len == 1
doAssert leaderTree.press('d') == acLevel
doAssert leaderTree.press('c') == acLaunch and leaderTree.launched.exec == "code"
doAssert leaderTree.phase == phIdle and leaderTree.stack.len == 0

# Backspace on the top level closes
leaderTree.start()
doAssert leaderTree.back() == acCancel and leaderTree.phase == phIdle

# Recently launched: newest first, without duplicates, via Space and digits
leaderTree.start(); discard leaderTree.press('f')
leaderTree.start(); discard leaderTree.press('d'); discard leaderTree.press('c')
leaderTree.start(); discard leaderTree.press('f')
doAssert leaderTree.recent.len == 2 and leaderTree.recent[0].exec == "explorer.exe"
leaderTree.start()
doAssert leaderTree.press(RecentKey) == acLevel and leaderTree.level.children.len == 2
doAssert leaderTree.pathText == "LEADER  >  Space  >  _"
doAssert leaderTree.press(RecentKey) == acIgnore                 # only on the top level
doAssert leaderTree.press('2') == acLaunch and leaderTree.launched.exec == "code"
echo "leader ok"
