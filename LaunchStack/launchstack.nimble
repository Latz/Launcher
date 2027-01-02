version       = "0.1.0"
author        = "LaunchStack"
description   = "LIFO-Launcher: die zuletzt genutzten Programme als Kartenstapel (Win32 + Direct2D)"
license       = "MIT"
srcDir        = "src"
bin           = @["launchstack"]

requires "nim >= 2.0.0", "winim >= 3.9.0", "https://github.com/Latz/nim_gettext_i18n >= 0.6.0"

task test, "Tests":
  exec "nim r tests/tstack.nim"
  exec "nim r tests/tconfig.nim"
  exec "nim r tests/tlanguage.nim"
