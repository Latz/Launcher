import std/[os, strutils]
import ../src/shell

# Pfadsuche
doAssert findOnPath("notepad.exe").toLowerAscii.endsWith("notepad.exe")
doAssert findOnPath("gibt-es-nicht-xyz.exe") == ""

# Programmname aus der Versions-Ressource
doAssert exeDescription(findOnPath("notepad.exe")).len > 0   # "Editor" / "Notepad", je nach Sprache
doAssert exeDescription("C:\\nirgendwo\\x.exe") == ""
doAssert findOnPath(getTempDir()) != ""                  # Ordner zählen als vorhanden

# Netzpfad-Erkennung (kein Plattenzugriff nötig)
doAssert isRemote("\\\\server\\share\\x.exe")
doAssert not isRemote("C:\\Windows\\notepad.exe") and not isRemote("notepad.exe") and not isRemote("")

# .lnk auflösen: echte Verknüpfung per PowerShell anlegen
doAssert coInit(nil, 2) >= 0
doAssert resolveLnk("C:\\nirgendwo\\x.lnk").path == ""
let lnk = getTempDir() / "sl_test.lnk"
removeFile lnk
let ps = "powershell -NoProfile -Command \"$s=(New-Object -ComObject WScript.Shell).CreateShortcut('" & lnk &
         "'); $s.TargetPath='C:\\Windows\\System32\\notepad.exe'; $s.Arguments='-x'; $s.WorkingDirectory='C:\\Windows'; $s.Save()\""
doAssert execShellCmd(ps) == 0
let r = resolveLnk(lnk)
doAssert r.path.toLowerAscii.endsWith("notepad.exe") and r.args == "-x" and r.dir == "C:\\Windows"
removeFile lnk
