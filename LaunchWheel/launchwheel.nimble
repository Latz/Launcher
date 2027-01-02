version       = "0.2.0"
author        = "LaunchWheel"
description   = "Vertikaler Seiten-Rad-Launcher für Windows (Win32/Direct2D)"
license       = "MIT"
srcDir        = "src"
bin           = @["launchwheel"]

requires "nim >= 2.0.0", "winim >= 3.9.4", "https://github.com/Latz/nim_gettext_i18n >= 0.6.0"

task test, "Tests ausführen":
  exec "nim r --hints:off tests/test_wheel.nim"
  exec "nim r --hints:off tests/test_config.nim"
  exec "nim r --hints:off tests/test_language.nim"
  exec "nim r --hints:off tests/test_icons.nim"
