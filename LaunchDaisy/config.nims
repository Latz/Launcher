# Release-Profil gemäß Spezifikation (Binary < 1 MB).
if projectName() == "launchdaisy":
  switch("app", "gui")
  switch("define", "release")
  switch("opt", "size")
  switch("mm", "orc")
  switch("define", "strip")
  switch("passL", "-s")
