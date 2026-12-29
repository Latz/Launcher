version       = "0.1.0"
author        = "LaunchPulse"
description   = "Bubble-Launcher: Programme nach Häufigkeit und Aktualität um ein Zentrum angeordnet (Win32 + Direct2D)"
license       = "MIT"
srcDir        = "src"
bin           = @["launchpulse"]

requires "nim >= 2.0.0", "winim >= 3.9.0"

task test, "Tests":
  exec "nim r tests/tpulse.nim"
  exec "nim r tests/tconfig.nim"
