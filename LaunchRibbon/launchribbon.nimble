version       = "0.1.0"
author        = "LaunchRibbon"
description   = "Band-Launcher: Programme auf einer Welle, die sich unter dem Mauszeiger hebt (Win32 + Direct2D)"
license       = "MIT"
srcDir        = "src"
bin           = @["launchribbon"]

requires "nim >= 2.0.0", "winim >= 3.9.0", "https://github.com/Latz/nim_gettext_i18n >= 0.6.0"

task test, "Tests":
  exec "nim r tests/tribbon.nim"
  exec "nim r tests/tconfig.nim"
  exec "nim r tests/tlanguage.nim"
