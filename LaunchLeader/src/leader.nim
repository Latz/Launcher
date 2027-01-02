## State machine of the leader tree. Pure Nim (no Win32), tested in tests/tleader.nim.
## launchleader.nim drives timer and window based on the returned action.
import gettext_i18n
import config

useDomain "launchleader"

const
  RecentKey* = ' '
  MaxRecent = 9

type
  Phase* = enum phIdle, phArmed, phVisible      ## Armed = active, window still invisible
  Action* = enum
    acIgnore      ## key without an entry
    acLevel       ## level changed: restart the timer or redraw
    acLaunch      ## start `launched`, back to Idle
    acCancel      ## back to Idle
  Leader* = object
    root*: Node
    stack*: seq[Node]        ## path from root; stack[^1] = current level
    phase*: Phase
    recent*: seq[Node]       ## recently launched, newest first
    launched*: Node

proc initLeader*(root: Node): Leader = Leader(root: root)

proc level*(leader: Leader): Node = leader.stack[^1]

proc start*(leader: var Leader) =
  leader.stack = @[leader.root]
  leader.phase = phArmed

proc cancel*(leader: var Leader) =
  leader.stack.setLen 0
  leader.phase = phIdle

proc remember(leader: var Leader, node: Node) =
  for recentIndex in countdown(leader.recent.high, 0):
    if leader.recent[recentIndex].exec == node.exec and leader.recent[recentIndex].args == node.args: leader.recent.delete recentIndex
  leader.recent.insert node, 0
  if leader.recent.len > MaxRecent: leader.recent.setLen MaxRecent

proc recentLevel(leader: Leader): Node =
  ## Virtual level: digits 1..9 for the most recently launched entries.
  result = Node(key: RecentKey)
  for recentIndex, recentNode in leader.recent:
    result.children.add Node(key: char(ord('1') + recentIndex), label: recentNode.label, exec: recentNode.exec, args: recentNode.args, workdir: recentNode.workdir)

proc press*(leader: var Leader, key: char): Action =
  ## key: 'a'..'z', '0'..'9' or RecentKey.
  if leader.phase == phIdle: return acIgnore
  if key == RecentKey:
    if leader.stack.len != 1 or leader.recent.len == 0: return acIgnore
    leader.stack.add leader.recentLevel
    return acLevel
  for child in leader.level.children:
    if child.key == key:
      if child.children.len > 0:
        leader.stack.add child
        return acLevel
      leader.launched = child
      leader.remember child
      leader.cancel()
      return acLaunch
  acIgnore

proc back*(leader: var Leader): Action =
  ## One level back; on the top level Backspace closes.
  if leader.phase == phIdle: return acIgnore
  if leader.stack.len <= 1:
    leader.cancel()
    return acCancel
  discard leader.stack.pop
  acLevel

proc pathText*(leader: Leader): string =
  ## "LEADER > d > _"
  result = "LEADER"
  for node in leader.stack[1 .. ^1]: result.add "  >  " & (if node.key == RecentKey: tr"Space" else: $node.key)
  result.add "  >  _"
