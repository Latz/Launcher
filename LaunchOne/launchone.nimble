version       = "0.2.0"
author        = "LaunchOne"
description   = "Single-Tile Kinetic Key-Launcher für Windows"
license       = "MIT"
srcDir        = "src"
bin           = @["launchone"]

requires "nim >= 2.0.0", "winim >= 3.9.4", "https://github.com/Latz/nim_gettext_i18n >= 0.6.0"

task test, "Tests ausführen":
  exec "nim r --hints:off tests/test_anim.nim"
  exec "nim r --hints:off tests/test_config.nim"
  exec "nim r --hints:off tests/test_textedit.nim"
  exec "nim r --hints:off tests/test_i18n.nim"
  exec "nim r --hints:off tests/test_shell.nim"
  exec "nim r --hints:off tests/test_focus.nim"
  exec "nim r --hints:off tests/test_render.nim"

task icon, "App-Icon neu erzeugen (braucht Python + Pillow; die .res entsteht beim Bauen)":
  exec "python tools/make_icon.py"
