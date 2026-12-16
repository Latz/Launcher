# Wie Releases aus diesem Monorepo funktionieren

Dieses Repository enthält fünf eigenständige Programme (`LaunchOne`, `LaunchGrid`, `LaunchDaisy`, `LaunchWheel`, `LaunchGate`) und gemeinsamen Code in `core/`. Jedes Programm hat sein **eigenes GitHub-Release** mit einem **festen Download-Link**. Dieses Dokument erklärt, wie das zusammenspielt.

---

## 1. Das Grundprinzip

Ein Release ist kein Commit, sondern ein Ereignis an einem bestimmten Stand der Historie. Damit jedes Programm unabhängig veröffentlicht werden kann, gilt:

1. **Ein Tag je Programm**, ohne Versionsnummer: `launchone`, `launchgrid`, `launchdaisy`, `launchwheel`, `launchgate`.
2. **Ein lokales Skript** (`release.ps1`) testet, baut und veröffentlicht genau ein Programm.
3. **Zwei Dateien je Release**: der Installer und die portable Exe.

Die Versionsnummer steht nicht im Tag, sondern in der Exe (Dateieigenschaften) und in den Release-Notizen. Sie kommt aus `<Programm>.nimble` bzw. `LaunchGate/VERSION`.

## 2. Feste Links

Neue Dateien ersetzen die alten im selben Release. Dadurch ändert sich der Link nie, und die Webseite muss nicht angepasst werden:

```text
https://github.com/Latz/Launcher/releases/download/launchone/launchone-setup.exe   (Installer)
https://github.com/Latz/Launcher/releases/download/launchone/launchone.exe         (portabel)
```

Für die anderen Programme steht der jeweilige Name an beiden Stellen. Das Repository ist öffentlich, sonst lieferten diese Links Besuchern einen 404-Fehler.

## 3. Der Ablauf von `release.ps1`

```powershell
.\release.ps1 LaunchOne            # testen, bauen, veröffentlichen
.\release.ps1 LaunchOne -BuildOnly # nur bauen, nichts veröffentlichen
```

1. **Sperren:** Das Arbeitsverzeichnis muss sauber sein (`docs/` ausgenommen) und `HEAD` muss `origin/main` entsprechen. So landet nur Code im Release, der auch auf GitHub liegt.
2. **Version** aus `<Programm>.nimble` bzw. `LaunchGate/VERSION` lesen.
3. **Tests:** jede `tests/t*.nim` per `nim r`, bei LaunchGate `test.bat`. Ein Fehlschlag bricht ab.
4. **Bauen** nach `build\release\<name>.exe`. Danach wird geprüft, dass die Version in der Exe zur Version aus der Quelldatei passt.
5. **Installer bauen:** Inno Setup (`ISCC`) erzeugt `build\release\<name>-setup.exe`. Der Name des Einzelinstanz-Mutex wird dafür aus dem Quellcode geprüft.
6. **Veröffentlichen:** Existiert der Tag, wird er auf `HEAD` verschoben, und beide Dateien ersetzen die alten (`gh release upload --clobber`). Sonst entsteht ein neues Release. Die Notizen enthalten beide SHA-256-Prüfsummen und den Commit.

## 4. Vom Quellcode zur Exe

Alle Programme sind native Windows-Anwendungen und brauchen nur Windows-eigene DLLs.

* **Kein Konsolenfenster:** Die Nim-Programme werden mit `--app:gui` gebaut.
* **Klein:** `-d:release`, `--opt:size`, Stripping und Linker-Optimierung; die Exen bleiben im Bereich von unter einem bis wenigen Megabyte.
* **Icon und Versionsangaben:** Windows zeigt ein Icon im Explorer nur, wenn es in der Exe steckt. Jedes Programm hat eine `.rc`-Datei mit Icon, Produktname und Beschreibung. Sie bindet die gemeinsame Vorlage `core/versioninfo.rc` ein. `windres` macht daraus eine `.res`, die der Linker einbindet. Die Version wird dabei aus der `.nimble`-Datei eingesetzt (`core/winres.nims`).
* **LaunchGate (C++):** Es wird mit `build.bat` und `g++` gebaut, statisch gelinkt (`-static`), damit keine Laufzeit-DLLs nötig sind.

## 5. Installer und portable Exe

Beides gibt es für jedes Programm:

| | Installer | Portabel |
|---|---|---|
| Datei | `<name>-setup.exe` | `<name>.exe` |
| Rechte | keine Administratorrechte | keine |
| Ziel | `%LOCALAPPDATA%\Programs\<Programm>` | beliebiger Ordner |
| Zusätze | Startmenü, Eintrag unter „Apps & Features“, optional „Mit Windows starten“ | nichts, kein Eintrag in Registry oder Startmenü |

Der Installer wird mit **Inno Setup** aus der gemeinsamen Vorlage `installer.iss` gebaut. Läuft das Programm bei der Installation noch, bittet der Installer darum, es zu beenden. Einstellungen unter `%APPDATA%` bleiben bei einer Deinstallation erhalten.

**Nicht signiert:** Die Dateien tragen keine Code-Signatur. Windows SmartScreen kann beim ersten Start warnen. Eine Signierung ist bisher nicht eingerichtet.

## 6. Was passiert, wenn `core/` geändert wird?

Ein Fehler in `core/` betrifft potenziell alle Programme, ein Release entsteht aber nur, wenn man es anstößt:

* Man testet alle betroffenen Programme lokal (`core_smoke.nim` und die Tests je Programm).
* Dann veröffentlicht man nur die Programme, bei denen die Änderung nötig ist, oder alle fünf nacheinander:

```powershell
foreach ($p in 'LaunchOne','LaunchGrid','LaunchDaisy','LaunchWheel','LaunchGate') { .\release.ps1 $p }
```

Vorher sollte die Version des jeweiligen Programms erhöht werden. Sonst trägt die neue Exe dieselbe Nummer wie die alte.

## 7. Der Ablauf im Alltag

```text
Entwickler-PC                                               GitHub
─────────────                                               ──────
1. Code anpassen (Programm und/oder core/)
2. Version in <Programm>.nimble erhöhen
3. Commit, git push origin main            ─────────────►   main aktualisiert
4. .\release.ps1 LaunchOne
   · Tests, Build, Installer lokal
   · Tag "launchone" auf HEAD verschieben  ─────────────►   Tag zeigt auf den neuen Stand
   · Exe und Setup hochladen               ─────────────►   Release "launchone" ersetzt die Dateien
                                                            Link auf der Webseite lädt sofort die neue Version
```

## 8. Warum es keine CI und keine Versions-Tags gibt

Üblich sind Tags wie `launchone-v1.2.0` und eine Pipeline, die bei jedem Tag baut. Hier ist es bewusst einfacher:

* **Feste Links** sind wichtiger als eine Release-Liste je Version. Die Webseite verweist immer auf die aktuelle Fassung.
* **Lokal bauen** reicht für einen Entwickler, braucht keine Runner-Konfiguration, und die Tests laufen auf der Maschine, auf der auch die Fenster und Hotkeys echt funktionieren.
* **Nachteil:** Ältere Versionen sind als Download nicht mehr verfügbar. Wer sie braucht, baut sie aus dem Commit, der in den Release-Notizen steht.

Zusammengefasst: **ein fester Tag je Programm, ein lokales Skript und zwei Dateien je Release.**
