# Launcher-Monorepo

Native Windows-Launcher (Nim + winim, Direct2D) mit gemeinsamem Kern.

| Ordner | Inhalt |
|---|---|
| `core/` | Gemeinsamer Kern: `spring`, `dpi_window`, `state_machine`, `d2d_gfx`, `icon_cache`, `launch_exec` |
| `src/core_smoke.nim` | Smoke-Test für `core/` (Logik, Zeichnen, Icon-Cache, Async-Start) |
| `modes/` | Platzhalter für varianten-spezifisches Layout/Input |
| `LaunchDaisy`, `LaunchWheel`, `LaunchGrid`, `LaunchOne` | Nim-Launcher; importieren `core/` über `../../core` |
| `LaunchGate` | C++-Launcher, unabhängig vom Kern |

## Bauen und testen

```
nim c -r -d:release --opt:size --mm:orc -o:build/core_smoke.exe src/core_smoke.nim   # Kern
cd LaunchDaisy && nim c src/launchdaisy.nim        # Release-Profil steht in config.nims
cd LaunchWheel && nim c src/launchwheel.nim
cd LaunchGrid  && nim c src/launchgrid.nim
cd LaunchOne   && nim c src/launchone.nim
```

Tests je Launcher: `nim r tests/<datei>.nim` (Listen stehen in den `.nimble`-Dateien bzw. unter `tests/`).
