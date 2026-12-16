include "../core/winres.nims"
# Release-Profil gemäß Spezifikation (Binary < 1 MB).
if projectName() == "launchwheel":
  switch("app", "gui")
  switch("define", "release")
  switch("opt", "size")
  switch("mm", "orc")
  switch("define", "strip")
  switch("passL", "-s")
  embedResources(thisDir(), "launchwheel")   # App-Icon und Versionsangaben in die Exe
