# Release-Profil gemäß Spezifikation (Binary < 1 MB).
if projectName() == "launchwheel":
  switch("app", "gui")
  switch("define", "release")
  switch("opt", "size")
  switch("mm", "orc")
  switch("define", "strip")
  switch("passL", "-s")
  # App-Icon (assets/app.ico, erzeugt mit LaunchDaisy/scripts/build-icons.ps1) als Ressource in die Exe
  let assets = thisDir() & "/assets"
  exec "windres --include-dir \"" & assets & "\" \"" & assets & "/app.rc\" -O coff -o \"" & assets & "/app.res\""
  switch("passL", "\"" & assets & "/app.res\"")
