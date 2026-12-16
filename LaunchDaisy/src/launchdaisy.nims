switch("app", "gui")
switch("define", "release")
switch("opt", "size")
switch("mm", "orc")
switch("passL", "-static -s")

# app icon (assets/app.ico from scripts/build-icons.ps1) and version info (from launchdaisy.nimble) -> resource linked into the .exe
include "../../core/winres.nims"
embedResources(thisDir() & "/..", "launchdaisy")
