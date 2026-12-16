# Wie Releases aus einem Monorepo funktionieren: Architektur, Mechanik und Workflow

Ein Monorepo vereint mehrere eigenständige Anwendungen und gemeinsamen Code unter einem Versionsverwaltungs-Dach. Das vereinfacht das gemeinsame Refaktorisieren von `core/`, stellt Entwickler aber vor eine typische Herausforderung: **Wie veröffentlicht man `LaunchOne`, ohne gleichzeitig `LaunchDaisy` neu bauen und releasen zu müssen – und wie weiß ein System, welches Programm gerade dran ist?**

Dieses Dokument erklärt Schritt für Schritt, wie dieser Mechanismus im Detail funktioniert – von der Git-Ebene über den Compiler bis zum fertigen Download für den Endnutzer.

---

## 1. Das Grundprinzip: Trennung von Code-Basis und Release-Trigger

In einem Monorepo teilt sich der gesamte Code eine gemeinsame Git-Historie (eine Folge von Commits). Ein Release ist jedoch kein Commit, sondern ein **Ereignis an einem bestimmten Punkt der Historie**, das eine spezifische Teilmenge des Repositories betrifft.

Damit Releases einzelner Programme unabhängig voneinander stattfinden können, benötigt man drei Säulen:
1. **Namensraum-Tags in Git**, um festzuhalten, *welches* Programm auf *welchem* Stand veröffentlicht wird.
2. **Eine zustandslose Bau-Pipeline (CI/CD)**, die auf diese Tags lauscht, die richtige Toolchain aufsetzt und nur das jeweilige Programm kompiliert.
3. **Ein Packaging-Prozess**, der die erzeugte Windows-Binary mitsamt ihren Metadaten, Icons und Begleitdateien in ein sauberes, portables Archiv schnürt.

---

## 2. Die Steuerung über Git: Namensraum-Tags (Prefixed Tags)

Normalerweise nutzt man in Git einfache Versions-Tags wie `v1.0.0`. In einem Monorepo mit fünf verschiedenen Programmen wäre das mehrdeutig: Welches Programm ist Version 1.0.0?

Die Lösung sind **Präfix-Tags**:
```text
launchone-v1.2.0
launchgrid-v0.9.1
launchdaisy-v0.3.0
launchwheel-v0.2.0
launchgate-v1.0.0
```

### Wie Git intern damit umgeht:
Ein Git-Tag ist technisch nichts anderes als eine 40-Zeichen-Textdatei im Verzeichnis `.git/refs/tags/`, die auf einen bestimmten Commit-Hash zeigt.
* Du kannst für **denselben** Commit sowohl `launchone-v1.2.0` als auch `launchgrid-v0.9.1` setzen, wenn sich eine gemeinsame Änderung in `core/` auf beide Programme auswirkt.
* Du kannst aber auch zwanzig Commits lang nur an `LaunchOne` arbeiten und am Ende nur einen einzigen `launchone-v1.2.1`-Tag pushen. Die anderen Programme bleiben davon völlig unberührt.

---

## 3. Die Automatisierung: Was passiert im Hintergrund (CI/CD)?

Das Herzstück der Veröffentlichung ist eine Automatisierungsplattform wie **GitHub Actions**. Das System arbeitet wie eine ereignisgesteuerte Maschine:

### Der Trigger-Filter
In der Workflow-Konfigurationsdatei (z. B. `.github/workflows/release-launchone.yml`) definiert man einen Filter:
```yaml
on:
  push:
    tags:
      - 'launchone-v*'
```
Sobald du `git push origin launchone-v1.2.0` in deiner Konsole ausführst, erkennt GitHub: *„Dieser Tag passt auf das Muster `launchone-v*` – starte den LaunchOne-Workflow!“* Alle anderen Workflows ignorieren das Ereignis.

### Der Runner
GitHub startet daraufhin eine frische, isolierte virtuelle Windows-Maschine (`windows-latest`). Auf dieser Maschine passiert folgendes:
1. **Checkout:** Das Repository wird auf den Commit geklont, auf den der Tag zeigt.
2. **Toolchain-Setup:** Nim, MinGW/MSVC und ggf. zusätzliche Werkzeuge werden in Sekundenschnelle installiert.
3. **Kompilierung:** Das Bau-Kommando wird ausgeführt.
4. **Verpackung:** Die Binaries werden gesammelt und gezippt.
5. **Upload:** GitHub erstellt den Release-Eintrag und hängt die ZIP-Datei an.

---

## 4. Vom Quellcode zur fertigen Windows-Binary

Damit die Programme sich auf Anwender-PCs wie professionelle native Windows-Software verhalten, müssen beim Kompilieren im Release-Modus bestimmte technische Details beachtet werden:

### A. Subsystem GUI statt Console (`--app:gui`)
Standardmäßig öffnet ein mit Nim erstelltes Programm beim Start ein schwarzes `cmd.exe`-Fenster. Für Werkzeuge wie `LaunchOne` oder `LaunchGrid` (die als Hotkey-Overlays oder Tray-Icons im Hintergrund laufen) ist das unerwünscht.
* Über `--app:gui` teilt Nim dem Linker mit, das PE-Header-Flag `IMAGE_SUBSYSTEM_WINDOWS_GUI` zu setzen. Das Programm startet lautlos ohne Shell-Fenster.

### B. Optimierung und Stripping (`-d:release`, `--opt:size`)
* `-d:release` deaktiviert Laufzeit-Assertions und Stacktraces, was die Performance massiv steigert.
* `--opt:size` und Linker-Stripping (`--passL:-s`) entfernen Debug-Symbole und ungenutzte Abschnitte aus der `.exe`. Eine typische Nim/Direct2D-Binary schrumpft dadurch von mehreren Megabytes auf oft unter 800 KB zusammen.

### C. Embedding von Icons und Manifesten (`.rc`-Dateien)
Windows zeigt im Datei-Explorer für eine `.exe` nur dann ein eigenes Icon an, wenn dieses fest in die PE-Ressourcentabelle der Datei eincompiliert wurde.
* Eine Datei wie `LaunchOne/res/launchone.rc` verweist auf die `.ico`-Datei.
* Vor oder während des Build-Schritts wandelt der Ressourcen-Compiler (`windres` oder `rc.exe`) diese Datei in eine `.res`-Objektdatei um.
* Nim bzw. der Linker bindet diese Ressource direkt in die finale `.exe` ein.

### D. Der Sonderfall `LaunchGate` (C++)
Da `LaunchGate` in C++ geschrieben ist, nutzt es einen eigenen Compiler-Pfad (z. B. MSVC `cl.exe` oder `g++`).
Hier ist die statische Verlinkung der C++-Runtime entscheidend (`/MT` bei MSVC): Anwender haben oft nicht die exakt passenden *Visual C++ Redistributable*-DLLs installiert. Durch `/MT` wird die Runtime in die `.exe` eingebacken, wodurch `LaunchGate.exe` auf jedem beliebigen Windows 10/11 PC ohne Abhängigkeiten startet.

---

## 5. Das Packaging: Was gehört in ein Release?

Ein rohes Executable reicht selten aus. Ein fertiges Release-Paket ist in der Regel ein ZIP-Archiv mit folgender Struktur:

```text
LaunchOne-v1.2.0-windows-x64.zip
├── LaunchOne.exe            (Die kompilierte, optimierte Binary)
├── README.md                (Kurzanleitung / Features)
├── MANUAL.md                (Dokumentation der Bedienung & Tastenkombinationen)
└── config.example.json      (Eine saubere Vorlage für Einstellungen)
```

**Warum ZIP statt Installer (.msi / .exe)?**
Launcher dieser Art sind Paradebeispiele für **portable Software**: Der Nutzer entpackt den Ordner irgendwo (z. B. unter `C:\Tools\LaunchOne` oder auf einem USB-Stick), startet das Programm, und es läuft. Keine Registry-Leichen, keine Administrator-Rechte erforderlich. (Optional kann später immer noch ein MSIX- oder InnoSetup-Installer vorgeschaltet werden).

---

## 6. Die Frage der Abhängigkeiten: Was passiert, wenn `core/` geändert wird?

Das ist die Gretchenfrage in jedem Monorepo: **Wenn ich einen Bug in `core/d2d_gfx.nim` behebe, wer bekommt ein Release?**

Hier gibt es zwei Herangehensweisen:

### Strategie 1: Manuelles Tagging nach Bedarf (Empfohlen)
Du änderst `core/`. Du testest alle Launcher lokal via `core_smoke.nim` und den jeweiligen Testsuiten.
* Wenn der Bugfix vor allem für `LaunchGrid` dringend ist, veröffentlichst du nur `launchgrid-v0.9.2`.
* Die anderen Launcher übernehmen die Änderung im Quellcode, aber du musst für sie nicht zwingend sofort neue Releases ausrollen, solange dort kein Handlungsbedarf besteht.

### Strategie 2: Synchrones Multi-Release
Wenn `core/` ein grundlegendes neues Feature bekommt (z. B. ein neues Theme-System oder Multimonitor-DPI-Support), von dem alle Launcher profitieren, kannst du am selben Commit fünf Tags auf einmal pushen:
```powershell
git tag launchone-v1.3.0
git tag launchgrid-v1.0.0
git tag launchdaisy-v0.4.0
git tag launchwheel-v0.3.0
git tag launchgate-v1.1.0
git push origin --tags
```
GitHub Actions startet daraufhin fünf parallele Jobs auf getrennten Runnern. Innerhalb von zwei Minuten stehen für alle fünf Programme aktualisierte ZIP-Dateien im jeweiligen GitHub-Release-Bereich bereit.

---

## 7. Der vollständige Ablauf im Alltag (End-to-End)

Stellen wir uns vor, du möchtest eine neue Version von **LaunchOne** veröffentlichen:

```text
Entwickler-PC                             GitHub Cloud                            Anwender
─────────────                             ────────────                            ────────
1. Code anpassen (src/ + core/)
2. Tests ausführen: nim r tests/...
3. Version in launchone.nimble erhöhen
4. Commit: "LaunchOne: Blur-Effekt hinzugefügt"
5. Tag setzen:
   git tag launchone-v1.2.0
   git push origin launchone-v1.2.0
                     ───────────────► 6. GitHub erkennt Tag "launchone-v*"
                                      7. Windows-Runner startet
                                      8. Nim kompiliert LaunchOne.exe
                                      9. ZIP wird gepackt
                                      10. "Release LaunchOne v1.2.0"
                                          wird auf GitHub veröffentlicht
                                                               ──────────────► 11. Lädt ZIP herunter,
                                                                                   entpackt & startet.
```

---

## Zusammenfassung

Das Monorepo ist für dein Projekt das beste beider Welten:
* **Entwicklungskomfort:** Ein einziger `git clone`, keine zerstreuten Repositories, sofortiges Testen von `core/`-Änderungen an echten Frontends.
* **Nutzerkomfort:** Vollkommen isolierte Releases. Wer nur `LaunchOne` möchte, bekommt eine schlanke, unabhängige ZIP-Datei ohne Altlasten der anderen vier Launcher.

Gesteuert wird diese Brücke ausschließlich über **präfixte Git-Tags** und eine **darauf abgestimmte CI-Konfiguration**.
