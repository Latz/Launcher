include "../core/winres.nims"
switch("path", "$projectDir/../src")
switch("define", "release")
switch("opt", "size")
switch("mm", "orc")
switch("passL", "-static -s")
if projectName() == "launchhint":
  switch("app", "gui")
  embedResources(thisDir(), "launchhint")   # app icon and version info
