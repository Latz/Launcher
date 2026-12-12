switch("app", "gui")
switch("define", "release")
switch("opt", "size")
switch("mm", "orc")
switch("passL", "-static -s")

# app icon (assets/app.ico from scripts/build-icons.ps1) -> resource linked into the .exe
let assets = projectDir() & "/../assets"
if fileExists(assets & "/app.ico"):
  exec "windres --include-dir \"" & assets & "\" \"" & assets & "/app.rc\" -O coff -o \"" & assets & "/app.res\""
  switch("passL", "\"" & assets & "/app.res\"")
