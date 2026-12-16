include "../core/winres.nims"
# Release-Profil gemäß Spezifikation (Binary < 1 MB).
if projectName() == "launchone":
  switch("app", "gui")
  switch("define", "release")
  switch("opt", "size")
  switch("mm", "orc")
  switch("define", "strip")
  switch("passL", "-s")
  embedResources(thisDir(), "launchone", "res", "launchone.rc")   # App-Icon und Versionsangaben in die Exe
