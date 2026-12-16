switch("define", "release")
switch("opt", "size")
switch("define", "strip")
switch("passL", "-s")
switch("threads", "off")
switch("mm", "arc")              # kein Zyklensammler nötig: keine zyklischen ref-Strukturen
switch("define", "useMalloc")    # System-Heap statt eigener Nim-Speicherblöcke
switch("passC", "-flto"); switch("passL", "-flto")
switch("passC", "-ffunction-sections"); switch("passC", "-fdata-sections"); switch("passL", "-Wl,--gc-sections")
if projectName() == "launchgrid":
  switch("app", "gui")
  # App-Icon (assets/app.ico, erzeugt mit LaunchDaisy/scripts/build-icons.ps1) als Ressource in die Exe
  let assets = thisDir() & "/assets"
  exec "windres --include-dir \"" & assets & "\" \"" & assets & "/app.rc\" -O coff -o \"" & assets & "/app.res\""
  switch("passL", "\"" & assets & "/app.res\"")
