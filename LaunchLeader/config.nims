include "../core/winres.nims"
switch("path", "$projectDir/../src")
switch("define", "release")
switch("opt", "size")
switch("mm", "orc")
switch("passL", "-static -s")
if projectName() == "launchleader":
  switch("app", "gui")
  embedResources(thisDir(), "launchleader")   # app icon and version info
