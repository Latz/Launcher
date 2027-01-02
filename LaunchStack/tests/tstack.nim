import std/sequtils, stack
import gettext_i18n

proc app(path: string, lastUsed = 0'i64): StackEntry = StackEntry(path: path, name: path, lastUsed: lastUsed)
proc paths(entries: seq[StackEntry]): seq[string] = entries.mapIt(it.path)

# LIFO order
var entries: seq[StackEntry]
for path in ["a.exe", "b.exe", "c.exe"]: entries.push(app(path), 3)
doAssert entries.paths == @["c.exe", "b.exe", "a.exe"]

# no duplicates: a known program moves up, regardless of case, with the fresh values
entries.push(app("A.EXE", 42), 3)
doAssert entries.paths == @["A.EXE", "c.exe", "b.exe"] and entries[0].lastUsed == 42

# limit: the oldest drops out; a smaller limit takes effect at once
entries.push(app("d.exe"), 3)
doAssert entries.paths == @["d.exe", "A.EXE", "c.exe"]
entries.push(app("d.exe"), 2)
doAssert entries.paths == @["d.exe", "A.EXE"]

# arguments from a seed entry survive an observed use
var seeded = @[StackEntry(path: "x.exe", args: "--profile a", workdir: "C:\\w")]
seeded.push(app("x.exe"), 6)
doAssert seeded.len == 1 and seeded[0].args == "--profile a" and seeded[0].workdir == "C:\\w"

# filter
doAssert isIgnored("Explorer.EXE", "Downloads", ["explorer.exe"])
doAssert isIgnored("editor.exe", "  ", []) and isIgnored("", "Titel", [])
doAssert not isIgnored("editor.exe", "Text", ["explorer.exe"])

# preselection
doAssert initialSelection(entries, "D.exe") == 1 and initialSelection(entries, "other.exe") == 0
doAssert initialSelection([app("a")], "a") == 0 and initialSelection([], "a") == 0
doAssert digitToIndex(1) == 0 and digitToIndex(9) == 8 and digitToIndex(0) == 9

# times
setLocale "en"
doAssert relativeTime(-5) == "just now" and relativeTime(3600) == "1 h ago"
doAssert relativeTime(86400) == "1 day ago" and relativeTime(3 * 86400) == "3 days ago"
setLocale "de"
doAssert relativeTime(-5) == "gerade eben" and relativeTime(59) == "gerade eben" and relativeTime(60) == "vor 1 min"
doAssert relativeTime(3600) == "vor 1 h" and relativeTime(86400) == "vor 1 Tag" and relativeTime(3 * 86400) == "vor 3 Tagen"

# JSON round trip
let saved = @[StackEntry(path: "C:\\ä\\b.exe", name: "B \"q\"", args: "-x", workdir: "C:\\", title: "Übersicht", lastUsed: 1_800_000_000)]
doAssert parseHistory(toJsonText(saved)) == saved and parseHistory("[]").len == 0
doAssert parseHistory("""[{"path": "C:\\b.exe"}, {"name": "ohne Pfad"}, 5, {"path": "c:\\B.exe"}]""") ==
         @[StackEntry(path: "C:\\b.exe", name: "b")]
doAssertRaises(ValueError): discard parseHistory("{}")
echo "stack ok"
