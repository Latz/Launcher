switch("define", "release")
switch("opt", "size")
switch("define", "strip")
switch("passL", "-s")
switch("threads", "off")
switch("mm", "arc")              # kein Zyklensammler nötig: keine zyklischen ref-Strukturen
switch("define", "useMalloc")    # System-Heap statt eigener Nim-Speicherblöcke
switch("passC", "-flto"); switch("passL", "-flto")
switch("passC", "-ffunction-sections"); switch("passC", "-fdata-sections"); switch("passL", "-Wl,--gc-sections")
include "../core/winres.nims"
if projectName() == "launchgrid":
  switch("app", "gui")
  embedResources(thisDir(), "launchgrid")   # App-Icon und Versionsangaben in die Exe
