# LaunchRibbon – Benutzerhandbuch

[English](MANUAL.md) | Deutsch

LaunchRibbon ist ein kleiner Programmstarter für Windows, der deine Programme auf einem geschwungenen Band auslegt. Ein Druck auf den Hotkey öffnet das Band am Mauszeiger. Unter dem Zeiger hebt es sich wie eine Welle, und ein Klick oder eine Taste öffnet das Programm.

![Das Band mit zehn Programmen](docs/images/de/ribbon.png)

## Inhalt

1. [Installation](#1-installation)
2. [Erste Schritte](#2-erste-schritte)
3. [Das Band benutzen](#3-das-band-benutzen)
4. [Eigene Programme eintragen](#4-eigene-programme-eintragen)
5. [Tray-Menü](#5-tray-menü)
6. [Hotkey ändern](#6-hotkey-ändern)
7. [Optionen](#7-optionen)
8. [Sprache](#8-sprache)
9. [Problemlösung](#9-problemlösung)

## 1. Installation

LaunchRibbon braucht Windows 10 oder 11 in der 64-Bit-Version. Es gibt zwei Wege:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchribbon/launchribbon-setup.exe):** installiert für das aktuelle Benutzerkonto, ohne Administratorrechte, und legt einen Eintrag im Startmenü an.
- **[Portable Exe](https://github.com/Latz/Launcher/releases/download/launchribbon/launchribbon.exe):** eine einzelne Datei. Lege sie in einen beliebigen Ordner und starte sie.

Die Dateien sind nicht signiert, deshalb kann Windows SmartScreen beim ersten Start warnen. Wenn du die Datei über die Links oben geladen hast, wähle *Weitere Informationen* und dann *Trotzdem ausführen*.

Beide Varianten speichern ihre Konfiguration in `%APPDATA%\LaunchRibbon\launchribbon.json`.

**Mit Windows starten:** Wähle im Installer *Mit Windows starten*. Bei der portablen Exe drückst du `Win + R`, gibst `shell:startup` ein und legst in den Ordner, der sich öffnet, eine Verknüpfung zur Exe.

**Aktualisieren:** Beende LaunchRibbon (Tray-Icon → *Beenden*) und starte dann den neuen Installer oder ersetze die Exe. Deine Konfiguration bleibt erhalten.

**Deinstallieren:** Deinstalliere das Programm in den Windows-Einstellungen. Bei der portablen Exe beendest du LaunchRibbon und löschst die Datei und die Verknüpfung im Autostart-Ordner. Die Konfiguration bleibt in `%APPDATA%\LaunchRibbon`; lösche diesen Ordner, wenn du ihn nicht mehr brauchst.

## 2. Erste Schritte

Nach dem Start zeigt LaunchRibbon kein Fenster, nur ein Symbol im Infobereich neben der Uhr. Ist es nicht zu sehen, sieh hinter dem kleinen Pfeil `^` nach.

1. Drücke **Alt + R**. Das Band öffnet sich am Mauszeiger.
2. Klicke auf eine Karte, oder drücke die **Ziffer oder den Buchstaben** in ihrer Ecke. Läuft das Programm, kommt sein Fenster nach vorn, sonst wird es gestartet.

Beim ersten Start enthält das Band zehn Windows-Programme. [Abschnitt 4](#4-eigene-programme-eintragen) zeigt, wie du sie durch deine eigenen ersetzt.

## 3. Das Band benutzen

Die Karte unter dem Mauszeiger ist ausgewählt: Sie ist größer und hat einen farbigen Rahmen. Die Beschriftung darüber zeigt den Pfad des Programms oder, wenn es läuft, den Titel seines Fensters. Auch ein grüner Punkt auf der Karte bedeutet, dass das Programm läuft.

| Eingabe | Wirkung |
|---|---|
| Ziffer oder Buchstabe auf der Karte | Öffnet das Programm sofort |
| Linksklick | Öffnet das angeklickte Programm |
| `Umschalt` + Taste, `Umschalt` + Klick, Mittelklick | Startet eine neue Instanz, auch wenn das Programm schon läuft |
| `←` `→`, Mausrad | Bewegt die Auswahl |
| `Enter` | Öffnet das ausgewählte Programm |
| `Umschalt + Enter` | Startet eine neue Instanz des ausgewählten Programms |
| `Esc`, der Hotkey, Klick daneben | Schließt das Band |

Gibt es mehr Programme, als auf das Band passen, zeigt ein kleiner Pfeil am Ende, dass auf dieser Seite noch weitere liegen. Bewege die Auswahl über die letzte sichtbare Karte hinaus, und das Band rollt weiter.

`Umschalt` + Ziffer geht nur mit der Ziffernreihe, nicht mit dem Ziffernblock. Manche Programme erlauben nur eine Instanz. Sie entscheiden selbst, was beim zweiten Start passiert.

![Heller Modus, der Task-Manager ist ausgewählt](docs/images/de/ribbon-light.png)

## 4. Eigene Programme eintragen

Die Karten stehen im Abschnitt `apps` der Konfigurationsdatei, in der Reihenfolge, in der sie auf dem Band liegen. Wähle im Tray-Menü **Konfiguration öffnen**, bearbeite die Datei und speichere sie. Wähle dann **Konfiguration neu laden**.

```json
{
  "hotkey": "Alt+R",
  "apps": [
    { "name": "Edge", "path": "msedge.exe" },
    { "name": "Projekte", "path": "D:\\Projekte", "shortcut": "P" },
    { "name": "Shell", "path": "powershell.exe", "args": "-NoLogo", "workdir": "%USERPROFILE%" }
  ]
}
```

| Feld | Bedeutung |
|---|---|
| `path` | Was geöffnet wird: Programm, Ordner, Dokument, Verknüpfung (`.lnk`) oder Windows-Adresse wie `ms-settings:`. Pflicht. |
| `name` | Name auf der Karte. Fehlt er, wird der Dateiname verwendet. |
| `shortcut` | Taste, die die Karte öffnet, `0` bis `9` oder `A` bis `Z`. Fehlt sie, bekommt die Karte die nächste freie Taste: `1` bis `9`, `0`, dann `A` bis `Z`. |
| `args` | Kommandozeilen-Argumente für das Programm |
| `workdir` | Ordner, in dem das Programm startet. Fehlt er, wird der Ordner des Programms verwendet. |

Das solltest du über die Datei wissen:

- Schreibe jeden Backslash doppelt: `C:\\Tools\\app.exe`.
- Setze zwischen die Einträge ein Komma, nach dem letzten aber keines.
- Variablen wie `%USERPROFILE%` funktionieren in `path`, `args` und `workdir`.
- Programme werden an ihrem Pfad erkannt, nicht an ihren Argumenten. Enthalten zwei Karten dasselbe Programm mit verschiedenen Argumenten, holen beide dasselbe Fenster nach vorn. Mit `Umschalt` startest du ein weiteres.
- Store-Apps werden nur dann als laufend erkannt, wenn `path` die Form `shell:AppsFolder\\<App-ID>` hat. Der Befehl `Get-StartApps` in der PowerShell listet die IDs auf.

## 5. Tray-Menü

Klicke mit der linken oder rechten Maustaste auf das Symbol von LaunchRibbon im Infobereich:

| Eintrag | Wirkung |
|---|---|
| **Hotkey ändern …** | Öffnet ein kleines Fenster für eine neue Tastenkombination, siehe [unten](#6-hotkey-ändern) |
| **Konfiguration neu laden** | Übernimmt Änderungen, die du in der Konfigurationsdatei gemacht hast |
| **Konfiguration öffnen** | Öffnet die Konfigurationsdatei in dem Programm, das für `.json`-Dateien eingestellt ist, sonst im Editor |
| **Beenden** | Beendet LaunchRibbon |

## 6. Hotkey ändern

Wähle im Tray-Menü **Hotkey ändern …** und drücke die neue Kombination. Sie ist gespeichert und aktiv, sobald du die Taste loslässt. **Esc** bricht ab.

![Das Fenster zum Ändern des Hotkeys](docs/images/de/hotkey.png)

- Möglich sind `A`–`Z`, `0`–`9`, `F1`–`F24`, Leertaste, Tab und Enter, jeweils zusammen mit mindestens einer der Tasten `Strg`, `Alt`, `Umschalt` und `Win`.
- `Umschalt` allein geht nur zusammen mit einer Funktionstaste. Jede andere Taste würde sonst beim Tippen fehlen.
- Ist die Kombination schon von Windows oder einem anderen Programm belegt, sagt LaunchRibbon das. Drücke sie ein zweites Mal, um sie trotzdem zu nehmen, oder drücke eine andere.

## 7. Optionen

Diese Optionen stehen auf der obersten Ebene der Konfigurationsdatei. Für fehlende Optionen gilt der Standard.

| Option | Standard | Bedeutung |
|---|---|---|
| `hotkey` | `"Alt+R"` | Tastenkombination, die das Band öffnet und schließt |
| `theme` | `"auto"` | `"auto"` folgt Windows, `"light"` oder `"dark"` legt die Darstellung fest |
| `language` | `"auto"` | Sprache des Programms, siehe [unten](#8-sprache) |
| `maxVisibleItems` | `10` | Zahl der gleichzeitig sichtbaren Karten, `3` bis `20`; auf schmalen Monitoren weniger |
| `liftAmount` | `25` | Höhe der Welle, `0` bis `60`. Bei `0` bleibt das Band flach. |
| `waveRadius` | `120` | Breite der Welle, `40` bis `400` |
| `closeOnLaunch` | `true` | `false`: Das Band bleibt offen, nachdem du ein Programm geöffnet hast |

## 8. Sprache

LaunchRibbon ist nicht auf bestimmte Sprachen festgelegt. Deutsch und Englisch sind enthalten, weitere lassen sich ergänzen, ohne das Programm zu ändern.

Mit `"language": "auto"` folgt es der Anzeigesprache von Windows; gibt es dafür keine Übersetzung, erscheint alles auf Englisch. Um die Sprache selbst festzulegen, trage ihr Kürzel ein, zum Beispiel `"de"` oder `"en"`, und wähle **Konfiguration neu laden**.

Für eine weitere Sprache legst du ihre beiden Übersetzungsdateien, zum Beispiel `launchribbon-fr.mo` und `core-fr.mo`, in einen Ordner `lang` neben `launchribbon.exe` und startest neu. Bei `"auto"` wird die Sprache verwendet, wenn sie zu der von Windows passt, sonst trägst du `"language": "fr"` ein. Wie die Dateien entstehen, steht auf der [Projektseite](../README.md#übersetzungen).

Die Namen in der Konfigurationsdatei sind deine eigenen Texte und werden nicht übersetzt. Nur wenn LaunchRibbon die Datei zum ersten Mal anlegt, schreibt es sie in der aktuellen Sprache.

## 9. Problemlösung

| Problem | Lösung |
|---|---|
| Nach dem Start scheint nichts zu passieren | LaunchRibbon läuft im Hintergrund. Suche das Symbol neben der Uhr, notfalls hinter dem Pfeil `^`, und drücke den Hotkey. |
| „LaunchRibbon läuft bereits“ | Das Programm wurde schon gestartet. Benutze den Hotkey oder das Tray-Icon. |
| „Hotkey … ist bereits belegt“ | Ein anderes Programm verwendet dieselbe Kombination. Wähle mit **Hotkey ändern …** eine andere. |
| „Standardwerte werden verwendet“ | Die Konfigurationsdatei enthält einen Fehler, oft ein fehlendes Komma oder einen einzelnen Backslash. Die Meldung nennt die Stelle. Deine Datei bleibt unverändert: Korrigiere sie und wähle **Konfiguration neu laden**. |
| Ein Programm startet noch einmal, obwohl es schon läuft | Fenster auf anderen virtuellen Desktops werden nicht gefunden. |
| Eine Meldung nennt einen Eintrag, etwa `apps, Eintrag 2` | Dieser Eintrag der Konfigurationsdatei enthält einen Fehler, zum Beispiel fehlt `path`. Die übrigen funktionieren wie gewohnt. |
| „Start fehlgeschlagen“ | Das Ziel gibt es nicht, oder es lässt sich nicht öffnen. Prüfe den Eintrag in der Konfigurationsdatei. |
| Ein laufendes Programm hat keinen Punkt und wird noch einmal gestartet | Sein Pfad weicht von dem in der Konfiguration ab. Das kommt bei Store-Apps oft vor, siehe [oben](#4-eigene-programme-eintragen). |
| `Alt + R` geht in einem anderen Programm nicht mehr | LaunchRibbon belegt diese Kombination, solange es läuft. Wähle mit **Hotkey ändern …** eine andere. |
| Du willst die ursprünglichen Karten zurück | Beende LaunchRibbon, benenne `launchribbon.json` um oder lösche die Datei und starte das Programm neu. Damit werden auch alle anderen Einstellungen zurückgesetzt. |
