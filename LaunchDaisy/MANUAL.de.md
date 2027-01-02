# LaunchDaisy – Benutzerhandbuch

[English](MANUAL.md) | Deutsch

LaunchDaisy ist ein kleiner Programmstarter für Windows, der im Hintergrund läuft. Ein Druck auf den Hotkey öffnet einen Ring aus Programmen um den Mauszeiger. Drehe ihn mit dem Mausrad und klicke, oder klicke direkt auf ein Programm.

![Der Ring mit acht Programmen, oben im Fokus der Editor](docs/images/de/ring.png)

## Inhalt

1. [Installation](#1-installation)
2. [Erste Schritte](#2-erste-schritte)
3. [Den Ring benutzen](#3-den-ring-benutzen)
4. [Tray-Menü](#4-tray-menü)
5. [Hotkey ändern](#5-hotkey-ändern)
6. [Eigene Programme eintragen](#6-eigene-programme-eintragen)
7. [Optionen](#7-optionen)
8. [Sprache](#8-sprache)
9. [Problemlösung](#9-problemlösung)

## 1. Installation

LaunchDaisy braucht Windows 10 oder 11 in der 64-Bit-Version. Es gibt zwei Wege:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchdaisy/launchdaisy-setup.exe):** installiert für das aktuelle Benutzerkonto, ohne Administratorrechte, und legt einen Eintrag im Startmenü an.
- **[Portable Exe](https://github.com/Latz/Launcher/releases/download/launchdaisy/launchdaisy.exe):** eine einzelne Datei. Lege sie in einen beliebigen Ordner und starte sie.

Die Dateien sind nicht signiert, deshalb kann Windows SmartScreen beim ersten Start warnen. Wenn du die Datei über die Links oben geladen hast, wähle *Weitere Informationen* und dann *Trotzdem ausführen*.

Beide Varianten speichern ihre Konfiguration in `%APPDATA%\LaunchDaisy\config.json`.

**Mit Windows starten:** Wähle im Installer *Mit Windows starten*. Bei der portablen Exe drückst du `Win + R`, gibst `shell:startup` ein und legst in den Ordner, der sich öffnet, eine Verknüpfung zur Exe.

**Aktualisieren:** Beende LaunchDaisy (Tray-Icon → *Beenden*) und starte dann den neuen Installer oder ersetze die Exe. Deine Konfiguration bleibt erhalten.

**Deinstallieren:** Deinstalliere das Programm in den Windows-Einstellungen. Bei der portablen Exe beendest du LaunchDaisy und löschst die Datei und die Verknüpfung im Autostart-Ordner. Die Konfiguration bleibt in `%APPDATA%\LaunchDaisy`; lösche diesen Ordner, wenn du ihn nicht mehr brauchst.

## 2. Erste Schritte

Nach dem Start zeigt LaunchDaisy kein Fenster, nur ein Symbol im Infobereich neben der Uhr. Ist es nicht zu sehen, sieh hinter dem kleinen Pfeil `^` nach.

1. Drücke **Alt + Leertaste**. Der Ring öffnet sich um den Mauszeiger.
2. Drehe das **Mausrad**, bis das gewünschte Programm oben steht. Sein Name erscheint in der Mitte des Rings.
3. **Klicke** in die Mitte. Das Programm startet, und der Ring verschwindet.

Drehen musst du nicht: Ein Klick auf ein beliebiges Programm im Ring startet es direkt.

Beim ersten Start enthält der Ring acht Windows-Programme. [Abschnitt 6](#6-eigene-programme-eintragen) zeigt, wie du sie durch deine eigenen ersetzt.

## 3. Den Ring benutzen

### Programm auswählen

Der Kreis ganz oben ist das Programm im Fokus. Drehst du das Mausrad eine Raste nach unten, kommt das nächste Programm im Uhrzeigersinn in den Fokus, nach oben geht es zurück. Der Ring hat kein Ende, du kannst in beide Richtungen beliebig weiterdrehen.

![Der Ring nach zwei Rasten nach unten: Jetzt ist der Rechner im Fokus](docs/images/de/ring-turned.png)

Ein Klick auf ein Programm meint immer dieses Programm. Ein Klick an eine andere Stelle der Scheibe meint das Programm im Fokus.

| Maustaste | Wirkung |
|---|---|
| **Links** | Startet das Programm |
| **Mitte** (Rad drücken) | Startet es als Administrator; Windows fragt nach |
| **Rechts** | Zeigt die Datei im Explorer. Einträge, die keine Datei und kein Ordner mit vollem Pfad sind, etwa Web-Adressen, werden stattdessen geöffnet. |

Der Ring merkt sich das Programm im Fokus. Beim nächsten Öffnen steht es wieder oben, bis du LaunchDaisy beendest.

### Schließen, ohne etwas zu starten

Drücke **Esc** oder noch einmal den Hotkey, oder klicke neben die Scheibe. Dieser Klick erreicht auch das Fenster unter dem Zeiger. Der Ring schließt sich außerdem, wenn ein anderes Fenster aktiv wird.

## 4. Tray-Menü

Klicke mit der linken oder rechten Maustaste auf das Symbol von LaunchDaisy im Infobereich:

| Eintrag | Wirkung |
|---|---|
| **Hotkey ändern …** | Öffnet ein kleines Fenster für eine neue Tastenkombination, siehe [unten](#5-hotkey-ändern) |
| **Konfiguration neu laden** | Übernimmt Änderungen, die du in der Konfigurationsdatei gemacht hast |
| **Konfiguration öffnen** | Öffnet die Konfigurationsdatei in dem Programm, das für `.json`-Dateien eingestellt ist, sonst im Editor |
| **Beenden** | Beendet LaunchDaisy |

## 5. Hotkey ändern

Wähle im Tray-Menü **Hotkey ändern …** und drücke die neue Kombination. Sie ist gespeichert und aktiv, sobald du die Taste loslässt. **Esc** bricht ab.

![Das Fenster zum Ändern des Hotkeys](docs/images/de/hotkey.png)

- Möglich sind `A`–`Z`, `0`–`9`, `F1`–`F24`, Leertaste, Tab und Enter, jeweils zusammen mit mindestens einer der Tasten `Strg`, `Alt`, `Umschalt` und `Win`.
- `Umschalt` allein geht nur zusammen mit einer Funktionstaste. Jede andere Taste würde sonst beim Tippen fehlen.
- Ist die Kombination schon von Windows oder einem anderen Programm belegt, sagt LaunchDaisy das. Drücke sie ein zweites Mal, um sie trotzdem zu nehmen, oder drücke eine andere.

Wenn du mehrere Launcher aus dieser Sammlung verwendest, gib jedem einen eigenen Hotkey. Sie beginnen alle mit `Alt + Leertaste`.

## 6. Eigene Programme eintragen

Die Programme stehen in der Konfigurationsdatei. Wähle im Tray-Menü **Konfiguration öffnen**, bearbeite den Abschnitt `slots`, speichere die Datei und wähle dann **Konfiguration neu laden**.

```json
{
  "hotkey": "Alt+Space",
  "slots": [
    {"label": "Editor", "target": "%SystemRoot%\\System32\\notepad.exe", "color": "#4C8BF5"},
    {"label": "Projekte", "target": "D:\\Projekte", "color": "#F2B134"},
    {"label": "Wikipedia", "target": "https://de.wikipedia.org", "color": "#6C6C80"}
  ]
}
```

Der erste Eintrag steht nach dem Start von LaunchDaisy oben, die anderen folgen im Uhrzeigersinn. Du kannst beliebig viele eintragen oder entfernen, mindestens einer muss bleiben. Ab etwa zwölf Einträgen beginnen sich die Kreise zu überlappen.

| Feld | Bedeutung |
|---|---|
| `target` | Was gestartet wird: Programm, Dokument, Ordner, Verknüpfung (`.lnk`), Web-Adresse oder Windows-Adresse wie `ms-settings:`. Pflicht; Einträge ohne `target` werden übersprungen. |
| `label` | Name in der Mitte des Rings. Fehlt er, wird der Dateiname verwendet. |
| `args` | Kommandozeilen-Argumente für das Programm |
| `workdir` | Ordner, in dem das Programm startet. Fehlt er, wird der Ordner der Programmdatei verwendet. |
| `color` | Farbe des Kreises als `#RRGGBB`. Fehlt sie oder ist sie ungültig, ist der Kreis blau. |

Das solltest du über die Datei wissen:

- Schreibe jeden Backslash doppelt: `C:\\Tools\\app.exe`.
- Setze zwischen die Einträge ein Komma, nach dem letzten aber keines.
- Variablen wie `%USERPROFILE%` funktionieren in `target`, `args` und `workdir`.
- Bei einer Verknüpfung übernimmt LaunchDaisy deren Ziel, Argumente und Ordner. `args` und `workdir` in der Konfiguration haben Vorrang.
- Das Icon kommt vom Ziel. Gibt es keines, zeigt der Kreis den ersten Buchstaben der Bezeichnung.

Beispiel mit Argumenten und Arbeitsordner:

```json
{"label": "Server-Log", "target": "powershell.exe", "args": "-NoExit -Command Get-Content server.log -Wait", "workdir": "D:\\Server", "color": "#3A5BC7"}
```

## 7. Optionen

Diese Optionen stehen auf der obersten Ebene der Konfigurationsdatei, neben `slots`. Für fehlende Optionen gilt der Standard.

| Option | Standard | Bedeutung |
|---|---|---|
| `hotkey` | `"Alt+Space"` | Tastenkombination, die den Ring öffnet und schließt, zum Beispiel `"Ctrl+Shift+F9"` |
| `open_at_cursor` | `true` | `true`: Der Ring öffnet sich um den Mauszeiger. `false`: Er öffnet sich in der Mitte des Bildschirms, auf dem der Zeiger steht. |
| `animation_speed` | `1.0` | Wie schnell sich der Ring dreht, von `0.25` (langsam) bis `4.0` (schnell) |
| `mouse_trigger` | `""` | `"XButton1"` oder `"XButton2"`: Diese Daumentaste der Maus öffnet und schließt den Ring ebenfalls. In anderen Programmen wirkt sie dann nicht mehr, zum Beispiel als *Zurück* im Browser. Leer: aus. |
| `language` | `"auto"` | Sprache der Menüs und Meldungen, siehe [unten](#8-sprache) |

## 8. Sprache

LaunchDaisy ist nicht auf bestimmte Sprachen festgelegt. Deutsch und Englisch sind enthalten, weitere lassen sich ergänzen, ohne das Programm zu ändern.

Mit `"language": "auto"` folgt es der Anzeigesprache von Windows; gibt es dafür keine Übersetzung, erscheint alles auf Englisch. Um die Sprache selbst festzulegen, trage ihr Kürzel ein, zum Beispiel `"de"` oder `"en"`, und wähle **Konfiguration neu laden**.

Für eine weitere Sprache legst du ihre beiden Übersetzungsdateien, zum Beispiel `launchdaisy-fr.mo` und `core-fr.mo`, in einen Ordner `lang` neben `launchdaisy.exe` und startest neu. Bei `"auto"` wird die Sprache verwendet, wenn sie zu der von Windows passt, sonst trägst du `"language": "fr"` ein. Wie die Dateien entstehen, steht auf der [Projektseite](../README.md#übersetzungen).

Die Namen im Ring sind deine eigenen Bezeichnungen aus der Konfigurationsdatei und werden nicht übersetzt. Nur wenn LaunchDaisy die Datei zum ersten Mal anlegt, schreibt es sie in der aktuellen Sprache.

## 9. Problemlösung

| Problem | Lösung |
|---|---|
| Nach dem Start scheint nichts zu passieren | LaunchDaisy läuft im Hintergrund. Suche das Symbol neben der Uhr, notfalls hinter dem Pfeil `^`, und drücke den Hotkey. |
| „LaunchDaisy läuft bereits“ | Das Programm wurde schon gestartet. Benutze den Hotkey oder das Tray-Icon. |
| Der Hotkey öffnet ein anderes Programm oder gar nichts | Ein anderes Programm verwendet dieselbe Kombination. Wähle mit **Hotkey ändern …** eine andere. |
| „Standardwerte werden verwendet“ | Die Konfigurationsdatei enthält einen Fehler, oft ein fehlendes Komma oder einen einzelnen Backslash. Die Meldung nennt die Stelle. Deine Datei bleibt unverändert: Korrigiere sie und wähle **Konfiguration neu laden**. |
| Änderungen in der Konfigurationsdatei haben keine Wirkung | Speichere die Datei und wähle **Konfiguration neu laden**. |
| „Start fehlgeschlagen“ | Das Ziel gibt es nicht, oder es lässt sich nicht öffnen. Prüfe `target` in der Konfigurationsdatei. |
| Ein Kreis zeigt einen Buchstaben statt eines Icons | Windows liefert für das Ziel kein Icon. Prüfe den Pfad; bei Web-Adressen kann das normal sein. |
| Die Taste *Zurück* der Maus geht nicht mehr | Sie ist als `mouse_trigger` eingetragen. Setze die Option auf `""` und lade neu. |
| Du willst die ursprünglichen Programme zurück | Beende LaunchDaisy, benenne `%APPDATA%\LaunchDaisy\config.json` um oder lösche die Datei und starte das Programm neu. Damit werden auch alle anderen Einstellungen zurückgesetzt. |
