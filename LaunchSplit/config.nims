include "../core/winres.nims"
switch("path", "$projectDir/../src")
switch("define", "release")
switch("opt", "size")
switch("mm", "orc")
switch("passL", "-static -s")
if projectName() == "launchsplit":
  switch("app", "gui")
  embedResources(thisDir(), "launchsplit")   # app icon and version info
