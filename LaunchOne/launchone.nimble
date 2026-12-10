version       = "0.1.0"
author        = "LaunchOne"
description   = "Single-Tile Kinetic Key-Launcher für Windows"
license       = "MIT"
srcDir        = "src"
bin           = @["launchone"]

requires "nim >= 2.0.0", "winim >= 3.9.4"

task test, "Tests ausführen":
  exec "nim r --hints:off tests/test_anim.nim"
  exec "nim r --hints:off tests/test_config.nim"
  exec "nim r --hints:off tests/test_textedit.nim"
  exec "nim r --hints:off tests/test_i18n.nim"
  exec "nim r --hints:off tests/test_shell.nim"
  exec "nim r --hints:off tests/test_focus.nim"
  exec "nim r --hints:off tests/test_render.nim"

task icon, "App-Icon neu erzeugen (braucht Python + Pillow, windres)":
  exec "python tools/make_icon.py"
  exec "windres res/launchone.rc -O coff -o res/launchone.res"
