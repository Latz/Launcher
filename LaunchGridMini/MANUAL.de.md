# LaunchGridMini – Benutzerhandbuch

[English](MANUAL.md) | Deutsch

LaunchGridMini ist ein kleiner Programmstarter für Windows, der den Ziffernblock nachbildet. Ein Druck auf den Hotkey zeigt neun Kacheln, jede am Platz ihrer Taste. Ein weiterer Tastendruck öffnet das Programm. Es gibt nichts zu suchen und nichts zu scrollen, und nach ein paar Tagen weiß die Hand, wo alles liegt.

![Das Raster mit neun Kacheln](docs/images/de/grid.png)

## Inhalt

1. [Installation](#1-installation)
2. [Erste Schritte](#2-erste-schritte)
3. [Das Raster benutzen](#3-das-raster-benutzen)
4. [Eigene Programme eintragen](#4-eigene-programme-eintragen)
5. [Tray-Menü](#5-tray-menü)
6. [Hotkey ändern](#6-hotkey-ändern)
7. [Optionen](#7-optionen)
8. [Sprache](#8-sprache)
9. [Problemlösung](#9-problemlösung)

## 1. Installation

LaunchGridMini braucht Windows 10 oder 11 in der 64-Bit-Version. Es gibt zwei Wege:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchgridmini/launchgridmini-setup.exe):** installiert für das aktuelle Benutzerkonto, ohne Administratorrechte, und legt einen Eintrag im Startmenü an.
- **[Portable Exe](https://github.com/Latz/Launcher/releases/download/launchgridmini/launchgridmini.exe):** eine einzelne Datei. Lege sie in einen beliebigen Ordner und starte sie.

Die Dateien sind nicht signiert, deshalb kann Windows SmartScreen beim ersten Start warnen. Wenn du die Datei über die Links oben geladen hast, wähle *Weitere Informationen* und dann *Trotzdem ausführen*.

Beide Varianten speichern ihre Konfiguration in `%APPDATA%\LaunchGridMini\launchgridmini.json`.

**Mit Windows starten:** Wähle im Installer *Mit Windows starten*. Bei der portablen Exe drückst du `Win + R`, gibst `shell:startup` ein und legst in den Ordner, der sich öffnet, eine Verknüpfung zur Exe.

**Aktualisieren:** Beende LaunchGridMini (Tray-Icon → *Beenden*) und starte dann den neuen Installer oder ersetze die Exe. Deine Konfiguration bleibt erhalten.

**Deinstallieren:** Deinstalliere das Programm in den Windows-Einstellungen. Bei der portablen Exe beendest du LaunchGridMini und löschst die Datei und die Verknüpfung im Autostart-Ordner. Die Konfiguration bleibt in `%APPDATA%\LaunchGridMini`; lösche diesen Ordner, wenn du ihn nicht mehr brauchst.

## 2. Erste Schritte

Nach dem Start zeigt LaunchGridMini kein Fenster, nur ein Symbol im Infobereich neben der Uhr. Ist es nicht zu sehen, sieh hinter dem kleinen Pfeil `^` nach.

1. Drücke **Alt + N**. Das Raster öffnet sich in der Mitte des Monitors, auf dem der Mauszeiger steht.
2. Drücke die **Ziffer** einer Kachel, auf dem Ziffernblock oder in der Ziffernreihe. Läuft das Programm, kommt sein Fenster nach vorn, sonst wird es gestartet.

Beim ersten Start enthalten die Kacheln neun Windows-Programme. [Abschnitt 4](#4-eigene-programme-eintragen) zeigt, wie du sie durch deine eigenen ersetzt.

## 3. Das Raster benutzen

Die Kacheln sind angeordnet wie die Tasten des Ziffernblocks: `7`, `8`, `9` oben, `4`, `5`, `6` in der Mitte und `1`, `2`, `3` unten.

Ein Punkt oben links auf einer Kachel bedeutet, dass das Programm läuft. Die Kachel mit dem farbigen Rahmen ist ausgewählt; beim Öffnen ist das die `5` in der Mitte.

| Eingabe | Wirkung |
|---|---|
| `1`–`9`, Linksklick | Öffnet das Programm auf dieser Kachel |
| `Umschalt` + Ziffer, Mittelklick | Startet eine neue Instanz, auch wenn das Programm schon läuft |
| `0`, Klick auf die untere Leiste | Öffnet die Konfigurationsdatei |
| Pfeiltasten, Mauszeiger | Wählen eine Kachel aus |
| `Enter` | Öffnet die ausgewählte Kachel |
| `Umschalt + Enter` | Startet eine neue Instanz der ausgewählten Kachel |
| `Esc`, der Hotkey, Klick daneben | Schließt das Raster |

Der Ziffernblock funktioniert mit und ohne Num-Taste. Manche Programme erlauben nur eine Instanz. Sie entscheiden selbst, was beim zweiten Start passiert.

![Heller Modus, der Explorer ist ausgewählt](docs/images/de/grid-light.png)

## 4. Eigene Programme eintragen

Die Kacheln stehen in der Konfigurationsdatei. Drücke im Raster `0` oder wähle im Tray-Menü **Konfiguration öffnen**, bearbeite den Abschnitt `slots` und speichere die Datei. Wähle dann im Tray-Menü **Konfiguration neu laden**.

```json
{
  "hotkey": "Alt+N",
  "slots": {
    "7": { "name": "Edge", "subtitle": "Browser", "path": "msedge.exe" },
    "5": { "name": "Projekte", "path": "D:\\Projekte" },
    "3": { "name": "Shell", "path": "powershell.exe", "args": "-NoLogo", "workdir": "%USERPROFILE%" }
  }
}
```

Jeder Eintrag gehört zu der Taste, die davor steht, `"1"` bis `"9"`. Eine Taste, die du weglässt, ergibt eine leere Kachel.

| Feld | Bedeutung |
|---|---|
| `path` | Was geöffnet wird: Programm, Ordner, Dokument, Verknüpfung (`.lnk`) oder Windows-Adresse wie `ms-settings:`. Pflicht. |
| `name` | Name auf der Kachel. Fehlt er, wird der Dateiname verwendet. |
| `subtitle` | Kleine zweite Zeile unter dem Namen |
| `args` | Kommandozeilen-Argumente für das Programm |
| `workdir` | Ordner, in dem das Programm startet. Fehlt er, wird der Ordner des Programms verwendet. |
| `icon` | Datei, aus der das Icon kommt, falls du ein anderes möchtest |

Das solltest du über die Datei wissen:

- Schreibe jeden Backslash doppelt: `C:\\Tools\\app.exe`.
- Setze zwischen die Einträge ein Komma, nach dem letzten aber keines.
- Variablen wie `%USERPROFILE%` funktionieren in `path`, `args`, `workdir` und `icon`.
- Programme werden an ihrem Pfad erkannt, nicht an ihren Argumenten. Enthalten zwei Kacheln dasselbe Programm mit verschiedenen Argumenten, holen beide dasselbe Fenster nach vorn. Mit `Umschalt` + Ziffer startest du ein weiteres.
- Store-Apps werden nur dann als laufend erkannt, wenn `path` die Form `shell:AppsFolder\\<App-ID>` hat. Der Befehl `Get-StartApps` in der PowerShell listet die IDs auf.

## 5. Tray-Menü

Klicke mit der linken oder rechten Maustaste auf das Symbol von LaunchGridMini im Infobereich:

| Eintrag | Wirkung |
|---|---|
| **Hotkey ändern …** | Öffnet ein kleines Fenster für eine neue Tastenkombination, siehe [unten](#6-hotkey-ändern) |
| **Konfiguration neu laden** | Übernimmt Änderungen, die du in der Konfigurationsdatei gemacht hast |
| **Konfiguration öffnen** | Öffnet die Konfigurationsdatei in dem Programm, das für `.json`-Dateien eingestellt ist, sonst im Editor |
| **Beenden** | Beendet LaunchGridMini |

## 6. Hotkey ändern

Wähle im Tray-Menü **Hotkey ändern …** und drücke die neue Kombination. Sie ist gespeichert und aktiv, sobald du die Taste loslässt. **Esc** bricht ab.

![Das Fenster zum Ändern des Hotkeys](docs/images/de/hotkey.png)

- Möglich sind `A`–`Z`, `0`–`9`, `F1`–`F24`, Leertaste, Tab und Enter, jeweils zusammen mit mindestens einer der Tasten `Strg`, `Alt`, `Umschalt` und `Win`.
- `Umschalt` allein geht nur zusammen mit einer Funktionstaste. Jede andere Taste würde sonst beim Tippen fehlen.
- Ist die Kombination schon von Windows oder einem anderen Programm belegt, sagt LaunchGridMini das. Drücke sie ein zweites Mal, um sie trotzdem zu nehmen, oder drücke eine andere.

## 7. Optionen

Diese Optionen stehen auf der obersten Ebene der Konfigurationsdatei, neben `slots`. Für fehlende Optionen gilt der Standard.

| Option | Standard | Bedeutung |
|---|---|---|
| `hotkey` | `"Alt+N"` | Tastenkombination, die das Raster öffnet und schließt |
| `theme` | `"auto"` | `"auto"` folgt Windows, `"light"` oder `"dark"` legt die Darstellung fest |
| `language` | `"auto"` | Sprache des Programms, siehe [unten](#8-sprache) |
| `showSubtitles` | `true` | `false`: Die Kacheln zeigen ihre zweite Zeile nicht |
| `closeOnLaunch` | `true` | `false`: Das Raster bleibt offen, nachdem du ein Programm geöffnet hast |

## 8. Sprache

LaunchGridMini ist nicht auf bestimmte Sprachen festgelegt. Deutsch und Englisch sind enthalten, weitere lassen sich ergänzen, ohne das Programm zu ändern.

Mit `"language": "auto"` folgt es der Anzeigesprache von Windows; gibt es dafür keine Übersetzung, erscheint alles auf Englisch. Um die Sprache selbst festzulegen, trage ihr Kürzel ein, zum Beispiel `"de"` oder `"en"`, und wähle **Konfiguration neu laden**.

Für eine weitere Sprache legst du ihre beiden Übersetzungsdateien, zum Beispiel `launchgridmini-fr.mo` und `core-fr.mo`, in einen Ordner `lang` neben `launchgridmini.exe` und startest neu. Bei `"auto"` wird die Sprache verwendet, wenn sie zu der von Windows passt, sonst trägst du `"language": "fr"` ein. Wie die Dateien entstehen, steht auf der [Projektseite](../README.md#übersetzungen).

Die Namen auf den Kacheln sind deine eigenen Texte aus der Konfigurationsdatei und werden nicht übersetzt. Nur wenn LaunchGridMini die Datei zum ersten Mal anlegt, schreibt es sie in der aktuellen Sprache.

## 9. Problemlösung

| Problem | Lösung |
|---|---|
| Nach dem Start scheint nichts zu passieren | LaunchGridMini läuft im Hintergrund. Suche das Symbol neben der Uhr, notfalls hinter dem Pfeil `^`, und drücke den Hotkey. |
| „LaunchGridMini läuft bereits“ | Das Programm wurde schon gestartet. Benutze den Hotkey oder das Tray-Icon. |
| „Hotkey … ist bereits belegt“ | Ein anderes Programm verwendet dieselbe Kombination. Wähle mit **Hotkey ändern …** eine andere. |
| „Standardwerte werden verwendet“ | Die Konfigurationsdatei enthält einen Fehler, oft ein fehlendes Komma oder einen einzelnen Backslash. Die Meldung nennt die Stelle. Deine Datei bleibt unverändert: Korrigiere sie und wähle **Konfiguration neu laden**. |
| Ein Programm startet noch einmal, obwohl es schon läuft | Fenster auf anderen virtuellen Desktops werden nicht gefunden. |
| Eine Meldung nennt einen Eintrag, etwa `slots "2"` | Dieser Eintrag der Konfigurationsdatei enthält einen Fehler, zum Beispiel fehlt `path`. Die übrigen Kacheln funktionieren wie gewohnt. |
| „Start fehlgeschlagen“ | Das Ziel gibt es nicht, oder es lässt sich nicht öffnen. Prüfe den Eintrag in der Konfigurationsdatei. |
| Ein laufendes Programm hat keinen Punkt und wird noch einmal gestartet | Sein Pfad weicht von dem in der Konfiguration ab. Das kommt bei Store-Apps oft vor, siehe [oben](#4-eigene-programme-eintragen). |
| `Alt + N` geht in einem anderen Programm nicht mehr | LaunchGridMini belegt diese Kombination, solange es läuft. Wähle mit **Hotkey ändern …** eine andere. |
| Du willst die ursprünglichen Kacheln zurück | Beende LaunchGridMini, benenne `launchgridmini.json` um oder lösche die Datei und starte das Programm neu. Damit werden auch alle anderen Einstellungen zurückgesetzt. |
