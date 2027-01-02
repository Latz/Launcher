version       = "0.1.0"
author        = "LaunchGridMini"
description   = "3x3-Launcher: neun Programme, angeordnet wie der Ziffernblock (Win32 + Direct2D)"
license       = "MIT"
srcDir        = "src"
bin           = @["launchgridmini"]

requires "nim >= 2.0.0", "winim >= 3.9.0", "https://github.com/Latz/nim_gettext_i18n >= 0.6.0"

task test, "Tests":
  exec "nim r tests/tnumpad.nim"
  exec "nim r tests/tconfig.nim"
  exec "nim r tests/tlanguage.nim"
