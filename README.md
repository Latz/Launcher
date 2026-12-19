# Launcher-Monorepo

Native Windows-Launcher (Nim + winim, Direct2D) mit gemeinsamem Kern.

| Ordner | Inhalt |
|---|---|
| `core/` | Gemeinsamer Kern: `spring`, `dpi_window`, `state_machine`, `d2d_gfx`, `icon_cache`, `launch_exec` |
| `src/core_smoke.nim` | Smoke-Test für `core/` (Logik, Zeichnen, Icon-Cache, Async-Start) |
| `modes/` | Platzhalter für varianten-spezifisches Layout/Input |
| `LaunchDaisy`, `LaunchWheel`, `LaunchGrid`, `LaunchOne` | Nim-Launcher; importieren `core/` über `../../core` |
| `LaunchGate` | C++-Launcher, unabhängig vom Kern |

## Programme

Fünf native Windows-Programmstarter, jeder mit einem eigenen Bedienkonzept. Ein Hotkey öffnet sie, sie laufen
sonst unsichtbar im Hintergrund (Symbol im Infobereich) und sind portabel.

| Programm | Bedienung |
|---|---|
| LaunchOne | Eine einzelne Kachel: ein Tastendruck startet das Programm, das du dieser Taste zugewiesen hast. [Handbuch](LaunchOne/docs/MANUAL.md) |
| LaunchGrid | Raster aus Kacheln auf mehreren Seiten: per Taste oder Klick starten, Kacheln per Drag & Drop belegen. [Handbuch](LaunchGrid/MANUAL.md) |
| LaunchDaisy | Ring aus Programmen: das Mausrad dreht ihn, ein Klick startet das Programm im Fokus. Skins `Klassisch`, `2044`, `LCARS` und `Blade Runner` im Tray-Menü. |
| LaunchWheel | Senkrechtes Rad am Bildschirmrand: das Mausrad dreht es, ein Klick startet. |
| LaunchGate | Kreuz aus vier Bereichen: ein Bereich öffnet seine Kacheln, ein Klick startet. |

Alle fünf öffnen sich standardmäßig mit `Alt + Leertaste`. Wer mehrere gleichzeitig nutzt, stellt für jeden einen
eigenen Hotkey in der `config.json` ein (LaunchOne und LaunchGrid auch in den Einstellungen).

## Screenshots

| LaunchOne | LaunchGrid |
|---|---|
| ![LaunchOne](docs/screenshots/launchone.png) | ![LaunchGrid](docs/screenshots/launchgrid.png) |

| LaunchDaisy | LaunchGate |
|---|---|
| ![LaunchDaisy](docs/screenshots/launchdaisy.png) | ![LaunchGate](docs/screenshots/launchgate.png) |

| LaunchWheel | LaunchWheel, gedreht |
|---|---|
| ![LaunchWheel](docs/screenshots/launchwheel.png) | ![LaunchWheel gedreht](docs/screenshots/launchwheel-drehen.png) |

## Download

Windows 10/11, 64 Bit. Der Installer braucht keine Administratorrechte, installiert nach
`%LOCALAPPDATA%\Programs` und bietet „Mit Windows starten“ an. Die portable Exe läuft ohne Installation.
Die Links zeigen immer auf die neueste Version.

| Programm | Installer | Portabel |
|---|---|---|
| LaunchOne | [launchone-setup.exe](https://github.com/Latz/Launcher/releases/download/launchone/launchone-setup.exe) | [launchone.exe](https://github.com/Latz/Launcher/releases/download/launchone/launchone.exe) |
| LaunchGrid | [launchgrid-setup.exe](https://github.com/Latz/Launcher/releases/download/launchgrid/launchgrid-setup.exe) | [launchgrid.exe](https://github.com/Latz/Launcher/releases/download/launchgrid/launchgrid.exe) |
| LaunchDaisy | [launchdaisy-setup.exe](https://github.com/Latz/Launcher/releases/download/launchdaisy/launchdaisy-setup.exe) | [launchdaisy.exe](https://github.com/Latz/Launcher/releases/download/launchdaisy/launchdaisy.exe) |
| LaunchWheel | [launchwheel-setup.exe](https://github.com/Latz/Launcher/releases/download/launchwheel/launchwheel-setup.exe) | [launchwheel.exe](https://github.com/Latz/Launcher/releases/download/launchwheel/launchwheel.exe) |
| LaunchGate | [launchgate-setup.exe](https://github.com/Latz/Launcher/releases/download/launchgate/launchgate-setup.exe) | [launchgate.exe](https://github.com/Latz/Launcher/releases/download/launchgate/launchgate.exe) |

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
3. `.\release.ps1 LaunchOne` testet, baut Exe und Installer und ersetzt beide im Release des Programms.
   Mit `-BuildOnly` wird nur getestet und gebaut (nach `build\release`), ohne Veröffentlichung.

Voraussetzung für den Installer: [Inno Setup 6](https://jrsoftware.org/isinfo.php)
(`winget install JRSoftware.InnoSetup`). Die Vorlage für alle Programme ist `installer.iss`.

## Lizenz

[MIT](LICENSE)
