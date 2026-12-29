# Launcher-Monorepo

Native Windows-Launcher (Nim + winim, Direct2D) mit gemeinsamem Kern.

| Ordner | Inhalt |
|---|---|
| `core/` | Gemeinsamer Kern: `spring`, `dpi_window`, `state_machine`, `d2d_gfx`, `icon_cache`, `launch_exec`, `focus` |
| `src/core_smoke.nim` | Smoke-Test für `core/` (Logik, Zeichnen, Icon-Cache, Async-Start) |
| `modes/` | Platzhalter für varianten-spezifisches Layout/Input |
| `LaunchDaisy`, `LaunchWheel`, `LaunchGrid`, `LaunchOne`, `LaunchStack` | Nim-Launcher; importieren `core/` über `../../core` |
| `LaunchGate` | C++-Launcher, unabhängig vom Kern |

## Programme

Fünf native Windows-Programmstarter, jeder mit einem eigenen Bedienkonzept. Ein Hotkey öffnet sie, sie laufen
sonst unsichtbar im Hintergrund (Symbol im Infobereich) und sind portabel.

| Programm | Bedienung |
|---|---|
| LaunchOne | Eine einzelne Kachel: ein Tastendruck startet das Programm, das du dieser Taste zugewiesen hast. [Handbuch](LaunchOne/docs/MANUAL.md) |
| LaunchGrid | Raster aus Kacheln auf mehreren Seiten: per Taste oder Klick starten, Kacheln per Drag & Drop belegen. [Handbuch](LaunchGrid/MANUAL.md) |
| LaunchDaisy | Ring aus Programmen: das Mausrad dreht ihn, ein Klick startet das Programm im Fokus. |
| LaunchWheel | Senkrechtes Rad am Bildschirmrand: das Mausrad dreht es, ein Klick startet. |
| LaunchGate | Kreuz aus vier Bereichen: ein Bereich öffnet seine Kacheln, ein Klick startet. |

Alle fünf öffnen sich standardmäßig mit `Alt + Leertaste`. Wer mehrere gleichzeitig nutzt, stellt für jeden einen
eigenen Hotkey ein: in LaunchOne und LaunchGrid in den Einstellungen, bei allen anderen per Rechtsklick auf das
Tray-Symbol über „Hotkey ändern …“.

## LaunchStack

Noch ohne Download, bitte selbst bauen (siehe unten). `Win + Alt + S` öffnet die zuletzt genutzten Programme als
Kartenstapel, das neueste liegt oben. Läuft das gewählte Programm schon, kommt sein Fenster nach vorn, sonst wird es
gestartet. Der Stapel füllt sich von selbst: Jedes Programm, das lange genug im Vordergrund bleibt, wandert nach oben.
Mehr dazu in der [README von LaunchStack](LaunchStack/README.md) (Englisch).

| Taste | Wirkung |
|---|---|
| `1`–`9`, `0` | Eintrag 1 bis 10 sofort öffnen |
| `↑` `↓`, Mausrad | Auswahl bewegen |
| `Enter`, Linksklick | Eintrag öffnen; `Win + Alt + S`, `Enter` springt zum vorherigen Programm |
| `Umschalt + Enter`, Mittelklick | Neue Instanz starten |
| `Entf`, `Backspace` | Eintrag aus dem Stapel entfernen |
| `Esc`, Klick daneben | Schließen |

Die Einstellungen stehen in `%APPDATA%\LaunchStack\launchstack.json`. Das Tray-Menü öffnet die Datei und lädt sie neu,
den Hotkey ändert man dort direkt über „Hotkey ändern …“.

| Schlüssel | Standard | Bedeutung |
|---|---|---|
| `hotkey` | `"Win+Alt+S"` | Tastenkombination zum Öffnen und Schließen |
| `maxItems` | `6` | Größe des Stapels, 3 bis 10 |
| `debounceMs` | `500` | So lange muss ein Programm im Vordergrund bleiben, bis es zählt |
| `theme` | `"auto"` | `"auto"` (wie Windows), `"light"` oder `"dark"` |
| `ignoreProcesses` | Explorer, Suche, Startmenü … | Programme, die nie im Stapel erscheinen |
| `seedItems` | Editor | Startliste, solange der Verlauf leer ist: `path`, `name`, optional `args` und `workdir` |

Der Verlauf liegt daneben in `history.json` und enthält auch die letzten Fenstertitel. Startargumente fremder Programme
kennt LaunchStack nicht; Neustarts laufen ohne Argumente, außer sie stehen in `seedItems`.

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
cd LaunchStack && nim c -o:launchstack.exe src/launchstack.nim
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
