# LaunchWheel – Benutzerhandbuch

[English](MANUAL.md) | Deutsch

LaunchWheel ist ein kleiner Programmstarter für Windows, der im Hintergrund läuft. Ein Druck auf den Hotkey zeigt ein senkrechtes Rad aus Programmen am Bildschirmrand. Drehe es mit dem Mausrad und klicke auf das gewünschte Programm.

![Das Rad am rechten Bildschirmrand, im Fokus der Explorer](docs/images/de/wheel.png)

## Inhalt

1. [Installation](#1-installation)
2. [Erste Schritte](#2-erste-schritte)
3. [Das Rad benutzen](#3-das-rad-benutzen)
4. [Tray-Menü](#4-tray-menü)
5. [Hotkey ändern](#5-hotkey-ändern)
6. [Eigene Programme eintragen](#6-eigene-programme-eintragen)
7. [Optionen](#7-optionen)
8. [Sprache](#8-sprache)
9. [Problemlösung](#9-problemlösung)

## 1. Installation

LaunchWheel braucht Windows 10 oder 11 in der 64-Bit-Version. Es gibt zwei Wege:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchwheel/launchwheel-setup.exe):** installiert für das aktuelle Benutzerkonto, ohne Administratorrechte, und legt einen Eintrag im Startmenü an.
- **[Portable Exe](https://github.com/Latz/Launcher/releases/download/launchwheel/launchwheel.exe):** eine einzelne Datei. Lege sie in einen beliebigen Ordner und starte sie.

Die Dateien sind nicht signiert, deshalb kann Windows SmartScreen beim ersten Start warnen. Wenn du die Datei über die Links oben geladen hast, wähle *Weitere Informationen* und dann *Trotzdem ausführen*.

Die Konfiguration steht in `%APPDATA%\SideWheel\config.json`. Liegt neben der Exe eine `config.json`, verwendet LaunchWheel diese. So kannst du Programm und Konfiguration zusammen in einem Ordner mitnehmen.

**Mit Windows starten:** Wähle im Installer *Mit Windows starten*. Bei der portablen Exe drückst du `Win + R`, gibst `shell:startup` ein und legst in den Ordner, der sich öffnet, eine Verknüpfung zur Exe.

**Aktualisieren:** Beende LaunchWheel (Tray-Icon → *Beenden*) und starte dann den neuen Installer oder ersetze die Exe. Deine Konfiguration bleibt erhalten.

**Deinstallieren:** Deinstalliere das Programm in den Windows-Einstellungen. Bei der portablen Exe beendest du LaunchWheel und löschst die Datei und die Verknüpfung im Autostart-Ordner. Die Konfiguration bleibt in `%APPDATA%\SideWheel`; lösche diesen Ordner, wenn du ihn nicht mehr brauchst.

## 2. Erste Schritte

Nach dem Start zeigt LaunchWheel kein Fenster, nur ein Symbol im Infobereich neben der Uhr. Ist es nicht zu sehen, sieh hinter dem kleinen Pfeil `^` nach.

1. Drücke **Alt + Leertaste**. Das Rad erscheint am linken oder rechten Bildschirmrand, je nachdem, welcher näher am Mauszeiger liegt.
2. Drehe das **Mausrad**, bis das gewünschte Programm den weißen Ring hat. Sein Name steht unter dem Rad.
3. **Klicke** auf das Programm. Es startet, und das Rad verschwindet.

Du musst ein Programm nicht erst in den Fokus drehen: Ein Klick auf einen der beiden Nachbarn darüber und darunter geht auch.

Beim ersten Start enthält das Rad acht Windows-Programme. [Abschnitt 6](#6-eigene-programme-eintragen) zeigt, wie du sie durch deine eigenen ersetzt.

## 3. Das Rad benutzen

### Programm auswählen

Der große Kreis mit dem weißen Ring ist das Programm im Fokus. Er liegt auf der Höhe des Mauszeigers, außer der Zeiger steht nah am oberen oder unteren Bildschirmrand. Drehst du das Mausrad eine Raste nach unten, kommt das nächste Programm in den Fokus, nach oben geht es zurück. Das Rad hat kein Ende, du kannst in beide Richtungen beliebig weiterdrehen.

![Das Rad nach zwei Rasten nach unten: Jetzt ist der Editor im Fokus](docs/images/de/wheel-turned.png)

Drehen kannst du überall, egal wo der Mauszeiger steht. Zum Starten klickst du auf den Kreis. Das geht beim Programm im Fokus und bei den zwei Kreisen darüber und darunter. Die blassen Kreise weiter außen sind nur eine Vorschau: Drehe das Rad, um sie zu erreichen; ein Klick auf sie schließt das Rad.

| Maustaste | Wirkung |
|---|---|
| **Links** | Startet das Programm |
| **Mitte** (Rad drücken) | Startet es als Administrator; Windows fragt nach |
| **Rechts** | Zeigt die Datei im Explorer. Einträge, die keine Datei und kein Ordner sind, etwa Web-Adressen, werden stattdessen geöffnet. |

Das Rad merkt sich das Programm im Fokus. Beim nächsten Öffnen ist es wieder im Fokus, bis du LaunchWheel beendest oder die Konfiguration neu lädst.

### Schließen, ohne etwas zu starten

Drücke **Esc** oder noch einmal den Hotkey, oder klicke neben die Kreise. Das Rad schließt sich außerdem, wenn ein anderes Fenster aktiv wird.

## 4. Tray-Menü

Ein Linksklick auf das Symbol von LaunchWheel im Infobereich öffnet das Rad. Ein Rechtsklick öffnet das Menü:

| Eintrag | Wirkung |
|---|---|
| **Hotkey ändern …** | Öffnet ein kleines Fenster für eine neue Tastenkombination, siehe [unten](#5-hotkey-ändern) |
| **Konfiguration neu laden** | Übernimmt Änderungen, die du in der Konfigurationsdatei gemacht hast |
| **Konfiguration öffnen** | Öffnet die Konfigurationsdatei in dem Programm, das für `.json`-Dateien eingestellt ist, sonst im Editor |
| **Beenden** | Beendet LaunchWheel |

## 5. Hotkey ändern

Wähle im Tray-Menü **Hotkey ändern …** und drücke die neue Kombination. Sie ist gespeichert und aktiv, sobald du die Taste loslässt. **Esc** bricht ab.

![Das Fenster zum Ändern des Hotkeys](docs/images/de/hotkey.png)

- Möglich sind `A`–`Z`, `0`–`9`, `F1`–`F24`, Leertaste, Tab und Enter, jeweils zusammen mit mindestens einer der Tasten `Strg`, `Alt`, `Umschalt` und `Win`.
- `Umschalt` allein geht nur zusammen mit einer Funktionstaste. Jede andere Taste würde sonst beim Tippen fehlen.
- Ist die Kombination schon von Windows oder einem anderen Programm belegt, sagt LaunchWheel das. Drücke sie ein zweites Mal, um sie trotzdem zu nehmen, oder drücke eine andere.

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

Der erste Eintrag ist nach dem Start von LaunchWheel im Fokus, die anderen folgen darunter. Du kannst beliebig viele eintragen oder entfernen, mindestens einer muss bleiben. Sichtbar sind nur die Kreise nahe am Fokus; die übrigen erreichst du durch Drehen.

| Feld | Bedeutung |
|---|---|
| `target` | Was gestartet wird: Programm, Dokument, Ordner, Verknüpfung (`.lnk`), Web-Adresse oder Windows-Adresse wie `ms-settings:`. Pflicht; Einträge ohne `target` werden übersprungen. |
| `label` | Name unter dem Rad. Fehlt er, wird das Ziel angezeigt. |
| `args` | Kommandozeilen-Argumente für das Programm |
| `workdir` | Ordner, in dem das Programm startet. Fehlt er, startet es in dem Ordner, in dem LaunchWheel selbst gestartet wurde. |
| `color` | Farbe des Kreises als `#RRGGBB`. Fehlt sie oder ist sie ungültig, wählt LaunchWheel eine aus. |

Das solltest du über die Datei wissen:

- Schreibe jeden Backslash doppelt: `C:\\Tools\\app.exe`.
- Setze zwischen die Einträge ein Komma, nach dem letzten aber keines.
- Variablen wie `%USERPROFILE%` funktionieren in `target`, `args` und `workdir`.
- Bei einer Verknüpfung übernimmt LaunchWheel deren Ziel, Argumente und Ordner. `args` und `workdir` in der Konfiguration haben Vorrang.
- Das Icon kommt vom Ziel. Gibt es keines, zeigt der Kreis den ersten Buchstaben der Bezeichnung.

Beispiel mit Argumenten und Arbeitsordner:

```json
{"label": "Server-Log", "target": "powershell.exe", "args": "-NoExit -Command Get-Content server.log -Wait", "workdir": "D:\\Server", "color": "#3A5BC7"}
```

## 7. Optionen

Diese Optionen stehen auf der obersten Ebene der Konfigurationsdatei, neben `slots`. Für fehlende Optionen gilt der Standard.

| Option | Standard | Bedeutung |
|---|---|---|
| `hotkey` | `"Alt+Space"` | Tastenkombination, die das Rad öffnet und schließt, zum Beispiel `"Ctrl+Shift+F9"` |
| `side` | `"auto"` | `"left"` oder `"right"`: immer an diesem Rand. `"auto"`: am Rand der Bildschirmhälfte, in der der Mauszeiger steht. |
| `curve_dip` | `30` | Wie weit sich das Rad in den Bildschirm wölbt. `0` ordnet die Kreise in einer geraden Linie an. |
| `slot_spacing_dip` | `64` | Abstand zwischen den Kreisen, mindestens `16` |
| `visible_half_slots` | `4.5` | Wie weit das Rad über und unter den Fokus reicht, gemessen in Kreisen, mindestens `1`. Höhere Werte machen das Rad höher, und mehr Kreise reagieren auf Klicks. |
| `spring_omega` | `20` | Wie schnell sich das Rad dreht; höhere Werte sind schneller |
| `language` | `"auto"` | Sprache der Menüs und Meldungen, siehe [unten](#8-sprache) |

## 8. Sprache

LaunchWheel ist nicht auf bestimmte Sprachen festgelegt. Deutsch und Englisch sind enthalten, weitere lassen sich ergänzen, ohne das Programm zu ändern.

Mit `"language": "auto"` folgt es der Anzeigesprache von Windows; gibt es dafür keine Übersetzung, erscheint alles auf Englisch. Um die Sprache selbst festzulegen, trage ihr Kürzel ein, zum Beispiel `"de"` oder `"en"`, und wähle **Konfiguration neu laden**.

Für eine weitere Sprache legst du ihre beiden Übersetzungsdateien, zum Beispiel `launchwheel-fr.mo` und `core-fr.mo`, in einen Ordner `lang` neben `launchwheel.exe` und startest neu. Bei `"auto"` wird die Sprache verwendet, wenn sie zu der von Windows passt, sonst trägst du `"language": "fr"` ein. Wie die Dateien entstehen, steht auf der [Projektseite](../README.md#übersetzungen).

Die Namen im Rad sind deine eigenen Bezeichnungen aus der Konfigurationsdatei und werden nicht übersetzt. Nur wenn LaunchWheel die Datei zum ersten Mal anlegt, schreibt es sie in der aktuellen Sprache.

## 9. Problemlösung

| Problem | Lösung |
|---|---|
| Nach dem Start scheint nichts zu passieren | LaunchWheel läuft im Hintergrund. Suche das Symbol neben der Uhr, notfalls hinter dem Pfeil `^`, und drücke den Hotkey. |
| „Hotkey … ist bereits belegt“, und LaunchWheel startet nicht | Ein anderes Programm verwendet die Kombination. Beende es, oder trage in der Konfigurationsdatei einen anderen `hotkey` ein, und starte LaunchWheel dann noch einmal. |
| Der Hotkey öffnet ein anderes Programm oder gar nichts | Ein anderes Programm verwendet dieselbe Kombination. Wähle mit **Hotkey ändern …** eine andere. |
| „Standardwerte werden verwendet“ | Die Konfigurationsdatei enthält einen Fehler, oft ein fehlendes Komma oder einen einzelnen Backslash. Die Meldung nennt die Stelle. Deine Datei bleibt unverändert: Korrigiere sie und wähle **Konfiguration neu laden**. |
| Änderungen in der Konfigurationsdatei haben keine Wirkung | Speichere die Datei und wähle **Konfiguration neu laden**. |
| „Konnte nicht ausgeführt werden“ | Das Ziel gibt es nicht, oder es lässt sich nicht öffnen. Prüfe `target` in der Konfigurationsdatei. |
| Ein Kreis zeigt einen Buchstaben statt eines Icons | Windows liefert für das Ziel kein Icon. Prüfe den Pfad; bei Web-Adressen kann das normal sein. |
| Du willst die ursprünglichen Programme zurück | Beende LaunchWheel, benenne `%APPDATA%\SideWheel\config.json` um oder lösche die Datei und starte das Programm neu. Damit werden auch alle anderen Einstellungen zurückgesetzt. |
