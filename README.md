# Launcher-Monorepo

Native Windows-Launcher (Nim + winim, Direct2D) mit gemeinsamem Kern.

| Ordner | Inhalt |
|---|---|
| `core/` | Gemeinsamer Kern: `spring`, `dpi_window`, `state_machine`, `d2d_gfx`, `icon_cache`, `launch_exec` |
| `src/core_smoke.nim` | Smoke-Test für `core/` (Logik, Zeichnen, Icon-Cache, Async-Start) |
| `modes/` | Platzhalter für varianten-spezifisches Layout/Input |
| `LaunchDaisy`, `LaunchWheel`, `LaunchGrid`, `LaunchOne` | Nim-Launcher; importieren `core/` über `../../core` |
| `LaunchGate` | C++-Launcher, unabhängig vom Kern |

## Download

Windows 10/11, 64 Bit, ohne Installation. Die Links zeigen immer auf die neueste Version.

| Programm | Datei |
|---|---|
| LaunchOne | [launchone.exe](https://github.com/Latz/Launcher/releases/download/launchone/launchone.exe) |
| LaunchGrid | [launchgrid.exe](https://github.com/Latz/Launcher/releases/download/launchgrid/launchgrid.exe) |
| LaunchDaisy | [launchdaisy.exe](https://github.com/Latz/Launcher/releases/download/launchdaisy/launchdaisy.exe) |
| LaunchWheel | [launchwheel.exe](https://github.com/Latz/Launcher/releases/download/launchwheel/launchwheel.exe) |
| LaunchGate | [launchgate.exe](https://github.com/Latz/Launcher/releases/download/launchgate/launchgate.exe) |

Die Dateien sind nicht signiert, SmartScreen kann beim ersten Start warnen.

## Bauen und testen

```
nim c -r -d:release --opt:size --mm:orc -o:build/core_smoke.exe src/core_smoke.nim   # Kern
cd LaunchDaisy && nim c src/launchdaisy.nim        # Release-Profil steht in config.nims
cd LaunchWheel && nim c src/launchwheel.nim
cd LaunchGrid  && nim c src/launchgrid.nim
cd LaunchOne   && nim c src/launchone.nim
```

Tests je Launcher: `nim r tests/<datei>.nim` (Listen stehen in den `.nimble`-Dateien bzw. unter `tests/`).

## Release machen

1. Version in der `.nimble`-Datei erhöhen (LaunchGate: `LaunchGate/VERSION`).
2. Committen und `main` pushen.
3. `.\release.ps1 LaunchOne` testet, baut und ersetzt die Exe im Release des Programms.

## Lizenz

[MIT](LICENSE)
