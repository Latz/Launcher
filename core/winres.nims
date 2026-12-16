## Gemeinsam für die .nims-Dateien der Nim-Launcher (per include): übersetzt die App-Ressourcen (Icon und
## Versionsangaben aus core/versioninfo.rc) mit windres und linkt sie in die Exe.
## Die Version kommt aus der .nimble-Datei des Programms, damit sie nur dort gepflegt wird.
import std/strutils

proc embedResources(progDir, name: string, resDir = "assets", rc = "app.rc") =
  var ver = ""
  for l in readFile(progDir & "/" & name & ".nimble").splitLines:
    if l.startsWith("version"): ver = l.split('"')[1]
  doAssert ver.count('.') == 2, "Version in " & name & ".nimble nicht lesbar"
  let res = progDir & "/" & resDir
  let outFile = res & "/" & rc.replace(".rc", ".res")
  exec "windres --include-dir \"" & res & "\" --include-dir \"" & progDir & "/../core\" -DVER_STR=" & ver &
       " -DVER_NUM=" & ver.replace('.', ',') & ",0 \"" & res & "/" & rc & "\" -O coff -o \"" & outFile & "\""
  switch("passL", "\"" & outFile & "\"")
