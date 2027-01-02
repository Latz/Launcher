# LaunchPulse – Benutzerhandbuch

[English](MANUAL.md) | Deutsch

LaunchPulse ist ein kleiner Programmstarter für Windows, der deine Programme als Blasen um eine Mitte zeigt. Je öfter und je kürzlicher du ein Programm benutzt, desto größer ist seine Blase und desto näher liegt sie an der Mitte. Eine Taste öffnet es. Es gibt kein Suchfeld, und du musst nichts zuweisen.

![Die Blasen von dreizehn Programmen, ausgewählt ist der Editor](docs/images/de/pulse.png)

## Inhalt

1. [Installation](#1-installation)
2. [Erste Schritte](#2-erste-schritte)
3. [Die Blasen benutzen](#3-die-blasen-benutzen)
4. [So entstehen Größe und Position](#4-so-entstehen-größe-und-position)
5. [Tray-Menü](#5-tray-menü)
6. [Hotkey ändern](#6-hotkey-ändern)
7. [Einstellungen](#7-einstellungen)
8. [Sprache](#8-sprache)
9. [Nutzungsdaten und Datenschutz](#9-nutzungsdaten-und-datenschutz)
10. [Problemlösung](#10-problemlösung)

## 1. Installation

LaunchPulse braucht Windows 10 oder 11 in der 64-Bit-Version. Es gibt zwei Wege:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchpulse/launchpulse-setup.exe):** installiert für das aktuelle Benutzerkonto, ohne Administratorrechte, und legt einen Eintrag im Startmenü an.
- **[Portable Exe](https://github.com/Latz/Launcher/releases/download/launchpulse/launchpulse.exe):** eine einzelne Datei. Lege sie in einen beliebigen Ordner und starte sie.

Die Dateien sind nicht signiert, deshalb kann Windows SmartScreen beim ersten Start warnen. Wenn du die Datei über die Links oben geladen hast, wähle *Weitere Informationen* und dann *Trotzdem ausführen*.

Beide Varianten speichern Einstellungen und Nutzungsdaten im Ordner `%APPDATA%\LaunchPulse`.

**Mit Windows starten:** LaunchPulse kann Programme nur zählen, solange es läuft. Am besten startet es deshalb mit Windows. Wähle dazu im Installer *Mit Windows starten*. Bei der portablen Exe drückst du `Win + R`, gibst `shell:startup` ein und legst in den Ordner, der sich öffnet, eine Verknüpfung zur Exe.

**Aktualisieren:** Beende LaunchPulse (Tray-Icon → *Beenden*) und starte dann den neuen Installer oder ersetze die Exe. Einstellungen und Nutzungsdaten bleiben erhalten.

**Deinstallieren:** Deinstalliere das Programm in den Windows-Einstellungen. Bei der portablen Exe beendest du LaunchPulse und löschst die Datei und die Verknüpfung im Autostart-Ordner. Einstellungen und Nutzungsdaten bleiben in `%APPDATA%\LaunchPulse`; lösche diesen Ordner, wenn du ihn nicht mehr brauchst.

## 2. Erste Schritte

Nach dem Start zeigt LaunchPulse kein Fenster, nur ein Symbol im Infobereich neben der Uhr. Ist es nicht zu sehen, sieh hinter dem kleinen Pfeil `^` nach.

1. Benutze deine Programme wie gewohnt. LaunchPulse zählt im Hintergrund mit. Am Anfang siehst du nur drei Windows-Programme als Beispiele.
2. Drücke **Alt + P**. Die Blasen öffnen sich in der Mitte des Monitors, auf dem der Mauszeiger steht.
3. Drücke den **Buchstaben oder die Ziffer** an einer Blase. Läuft das Programm, kommt sein Fenster nach vorn, sonst wird es gestartet.

## 3. Die Blasen benutzen

Die Blase mit dem hellen Rahmen ist ausgewählt. Die Karte darunter zeigt den vollen Namen, wie oft und wann du das Programm zuletzt benutzt hast und seine Taste. Beim Öffnen ist das Programm ausgewählt, das du am meisten benutzt.

| Eingabe | Wirkung |
|---|---|
| Buchstabe oder Ziffer an der Blase | Öffnet das Programm sofort |
| Mauszeiger | Wählt die Blase darunter aus |
| Pfeiltasten | Wählen die nächste Blase in dieser Richtung |
| `Tab`, `Umschalt + Tab` | Nächste oder vorherige Blase, von innen nach außen |
| `Enter`, Linksklick | Öffnet das Programm |
| `Umschalt + Enter`, Mittelklick | Startet eine neue Instanz, auch wenn das Programm schon läuft |
| Rechtsklick | Heftet das Programm an oder löst es wieder |
| `Entf` | Entfernt das ausgewählte Programm |
| `Esc`, der Hotkey, Klick daneben | Schließt LaunchPulse |

**Tasten:** Jedes Programm bekommt seine Taste automatisch, möglichst einen Buchstaben aus seinem Namen, und behält sie, solange es angezeigt wird.

**Anheften:** Ein angeheftetes Programm hat oben rechts an der Blase einen kleinen Punkt. Es wird immer angezeigt, egal wie selten du es benutzt, und rutscht nie in den äußeren Bereich.

**Entfernen:** Ein entferntes Programm kommt wieder, sobald du es das nächste Mal benutzt, und beginnt dann wieder bei 1. Soll es dauerhaft draußen bleiben, trage es in den [Einstellungen](#7-einstellungen) unter `ignoreProcesses` ein.

Manche Programme erlauben nur eine Instanz. Sie entscheiden selbst, was beim zweiten Start passiert.

![Heller Modus, der Explorer ist ausgewählt](docs/images/de/pulse-light.png)

## 4. So entstehen Größe und Position

Eine Nutzung zählt, wenn das Fenster eines Programms 0,8 Sekunden lang vorn war oder wenn du das Programm mit LaunchPulse öffnest. Bleibst du im selben Programm, zählt das nicht noch einmal. Der Explorer und Teile von Windows wie die Suche und das Startmenü werden nicht automatisch gezählt.

Jede Nutzung verliert mit der Zeit an Gewicht: Nach einer Woche zählt sie die Hälfte, nach zwei Wochen ein Viertel. Programme, die du in den letzten 24 Stunden benutzt hast, bekommen einen kleinen Bonus. Das Ergebnis bestimmt Größe und Bereich:

| Bereich | Programme |
|---|---|
| **Häufig** (innen) | Die vier mit der höchsten Wertung |
| **Aktiv** | Bis zu zehn weitere, die du in der letzten Woche benutzt hast, und alle angehefteten |
| **Selten** (außen) | Alle anderen, kleiner und blasser |

In welcher Richtung eine Blase liegt, hängt vom Programm ab, nicht von seiner Wertung. Du findest sie deshalb meist an derselben Stelle, auch wenn sie wächst oder schrumpft.

## 5. Tray-Menü

Klicke mit der linken oder rechten Maustaste auf das Symbol von LaunchPulse im Infobereich:

| Eintrag | Wirkung |
|---|---|
| **Hotkey ändern …** | Öffnet ein kleines Fenster für eine neue Tastenkombination, siehe [unten](#6-hotkey-ändern) |
| **Konfiguration neu laden** | Übernimmt Änderungen, die du in der Konfigurationsdatei gemacht hast |
| **Konfiguration öffnen** | Öffnet die Konfigurationsdatei in dem Programm, das für `.json`-Dateien eingestellt ist, sonst im Editor |
| **Beenden** | Beendet LaunchPulse |

## 6. Hotkey ändern

Wähle im Tray-Menü **Hotkey ändern …** und drücke die neue Kombination. Sie ist gespeichert und aktiv, sobald du die Taste loslässt. **Esc** bricht ab.

![Das Fenster zum Ändern des Hotkeys](docs/images/de/hotkey.png)

- Möglich sind `A`–`Z`, `0`–`9`, `F1`–`F24`, Leertaste, Tab und Enter, jeweils zusammen mit mindestens einer der Tasten `Strg`, `Alt`, `Umschalt` und `Win`.
- `Umschalt` allein geht nur zusammen mit einer Funktionstaste. Jede andere Taste würde sonst beim Tippen fehlen.
- Ist die Kombination schon von Windows oder einem anderen Programm belegt, sagt LaunchPulse das. Drücke sie ein zweites Mal, um sie trotzdem zu nehmen, oder drücke eine andere.

## 7. Einstellungen

Die Einstellungen stehen in `%APPDATA%\LaunchPulse\launchpulse.json`. Wähle im Tray-Menü **Konfiguration öffnen**, bearbeite und speichere die Datei und wähle dann **Konfiguration neu laden**.

```json
{
  "hotkey": "Alt+P",
  "maxBubbles": 24,
  "halfLifeHours": 168,
  "passiveTracking": true,
  "debounceMs": 800,
  "theme": "auto",
  "language": "auto",
  "ignoreProcesses": ["launchpulse.exe", "explorer.exe", "searchhost.exe"],
  "seedItems": [
    { "path": "%SystemRoot%\\System32\\mspaint.exe", "name": "Paint", "key": "P" }
  ]
}
```

Für fehlende Einstellungen gilt der Standard.

| Einstellung | Standard | Bedeutung |
|---|---|---|
| `hotkey` | `"Alt+P"` | Tastenkombination, die LaunchPulse öffnet und schließt |
| `maxBubbles` | `24` | Höchstzahl der Blasen, `4` bis `40`. Angeheftete Programme werden immer angezeigt. |
| `halfLifeHours` | `168` | Nach wie vielen Stunden eine Nutzung nur noch halb zählt; `168` ist eine Woche. Kleinere Werte bevorzugen, was du zuletzt benutzt hast. |
| `passiveTracking` | `true` | `false`: Gezählt werden nur Programme, die du mit LaunchPulse öffnest |
| `debounceMs` | `800` | Wie lange ein Programm vorn sein muss, bevor es zählt, in Millisekunden, höchstens `10000` |
| `theme` | `"auto"` | `"auto"` folgt Windows, `"light"` oder `"dark"` legt die Darstellung fest |
| `language` | `"auto"` | Sprache des Programms, siehe [unten](#8-sprache) |
| `ignoreProcesses` | Explorer, Suche, Startmenü und andere | Dateinamen von Programmen, die nicht automatisch gezählt werden. Deine Liste ersetzt die vorgegebene. Ergänze also die vorhandenen Einträge, statt sie zu löschen. |
| `seedItems` | Editor, Paint, Eingabeaufforderung | Programme, die angezeigt werden, solange es keine Nutzungsdaten gibt |

Jeder Eintrag in `seedItems` hat einen `path` und kann außerdem `name`, `key` (Buchstabe oder Ziffer), `args` (Kommandozeilen-Argumente) und `workdir` (Ordner, in dem das Programm startet) haben. Variablen wie `%USERPROFILE%` funktionieren in `path`, `args` und `workdir`.

Schreibe jeden Backslash doppelt, wie in `C:\\Tools\\app.exe`, und setze zwischen die Einträge ein Komma, nach dem letzten aber keines.

## 8. Sprache

LaunchPulse ist nicht auf bestimmte Sprachen festgelegt. Deutsch und Englisch sind enthalten, weitere lassen sich ergänzen, ohne das Programm zu ändern.

Mit `"language": "auto"` folgt es der Anzeigesprache von Windows; gibt es dafür keine Übersetzung, erscheint alles auf Englisch. Um die Sprache selbst festzulegen, trage ihr Kürzel ein, zum Beispiel `"de"` oder `"en"`, und wähle **Konfiguration neu laden**.

Für eine weitere Sprache legst du ihre beiden Übersetzungsdateien, zum Beispiel `launchpulse-fr.mo` und `core-fr.mo`, in einen Ordner `lang` neben `launchpulse.exe` und startest neu. Bei `"auto"` wird die Sprache verwendet, wenn sie zu der von Windows passt, sonst trägst du `"language": "fr"` ein. Wie die Dateien entstehen, steht auf der [Projektseite](../README.md#übersetzungen).

Die Namen der Programme stammen von den Programmen selbst und werden nicht übersetzt.

## 9. Nutzungsdaten und Datenschutz

LaunchPulse speichert seine Daten in `%APPDATA%\LaunchPulse\usage.json`. Die Datei bleibt auf deinem Computer. Sie enthält für bis zu 200 Programme den Pfad, den Namen, wie oft und wann du sie zuletzt benutzt hast, und die Taste. Fenstertitel werden nicht gespeichert.

Um von vorn zu beginnen, beende LaunchPulse, lösche `usage.json` und starte es neu. Ein einzelnes Programm entfernst du, indem du es auswählst und `Entf` drückst.

Um einem Programm eine andere Taste zu geben, beende LaunchPulse, ändere `customKey` des Programms in `usage.json` und starte es neu. Jede Taste kann nur einmal vergeben werden.

## 10. Problemlösung

| Problem | Lösung |
|---|---|
| Nach dem Start scheint nichts zu passieren | LaunchPulse läuft im Hintergrund. Suche das Symbol neben der Uhr, notfalls hinter dem Pfeil `^`, und drücke den Hotkey. |
| „LaunchPulse läuft bereits“ | Das Programm wurde schon gestartet. Benutze den Hotkey oder das Tray-Icon. |
| „Hotkey … ist bereits belegt“ | Ein anderes Programm verwendet dieselbe Kombination. Wähle mit **Hotkey ändern …** eine andere. |
| „Standardwerte werden verwendet“ | Die Konfigurationsdatei enthält einen Fehler, oft ein fehlendes Komma oder einen einzelnen Backslash. Die Meldung nennt die Stelle. Deine Datei bleibt unverändert: Korrigiere sie und wähle **Konfiguration neu laden**. |
| Ein Programm erscheint nicht | Vielleicht steht es in `ignoreProcesses`, oder sein Fenster war zu kurz vorn, siehe `debounceMs`. Fenster ohne Titel werden nie gezählt. Gibt es mehr Programme als `maxBubbles`, entfallen die mit der niedrigsten Wertung. |
| `Alt + P` geht in einem anderen Programm nicht mehr | LaunchPulse belegt diese Kombination, solange es läuft. Wähle mit **Hotkey ändern …** eine andere. |
| Ein Programm startet ohne das gewohnte Dokument oder Profil | LaunchPulse kann nicht sehen, mit welchen Argumenten ein anderes Programm gestartet wurde. Trage das Programm mit seinen `args` in `seedItems` ein und lösche dann die Nutzungsdaten, siehe [oben](#9-nutzungsdaten-und-datenschutz). |
| Ein Programm startet noch einmal, obwohl es schon läuft | Fenster auf anderen virtuellen Desktops werden nicht gefunden. |
| Du willst die ursprünglichen Einstellungen zurück | Beende LaunchPulse, benenne `launchpulse.json` um oder lösche die Datei und starte das Programm neu. |
