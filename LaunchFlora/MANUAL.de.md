# LaunchFlora – Benutzerhandbuch

[English](MANUAL.md) | Deutsch

LaunchFlora ist ein Programmstarter für Windows, der deine Programme als Blätter eines Baums zeigt. Je öfter und je kürzlicher du ein Programm benutzt, desto größer und heller ist sein Blatt und desto höher wächst es. Programme, die du nicht mehr benutzt, schrumpfen zu kleinen Knospen nah am Boden. Es gibt kein Suchfeld, und du musst nichts zuweisen.

![Der Baum mit elf Programmen](docs/images/de/tree.png)

## Inhalt

1. [Installation](#1-installation)
2. [Erste Schritte](#2-erste-schritte)
3. [Den Baum benutzen](#3-den-baum-benutzen)
4. [So wächst der Baum](#4-so-wächst-der-baum)
5. [Tray-Menü](#5-tray-menü)
6. [Hotkey ändern](#6-hotkey-ändern)
7. [Einstellungen](#7-einstellungen)
8. [Sprache](#8-sprache)
9. [Nutzungsdaten und Datenschutz](#9-nutzungsdaten-und-datenschutz)
10. [Problemlösung](#10-problemlösung)

## 1. Installation

LaunchFlora braucht Windows 10 oder 11 in der 64-Bit-Version. Es gibt zwei Wege:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchflora/launchflora-setup.exe):** installiert für das aktuelle Benutzerkonto, ohne Administratorrechte, und legt einen Eintrag im Startmenü an.
- **[Portable Exe](https://github.com/Latz/Launcher/releases/download/launchflora/launchflora.exe):** eine einzelne Datei. Lege sie in einen beliebigen Ordner und starte sie.

Die Dateien sind nicht signiert, deshalb kann Windows SmartScreen beim ersten Start warnen. Wenn du die Datei über die Links oben geladen hast, wähle *Weitere Informationen* und dann *Trotzdem ausführen*.

Beide Varianten speichern Einstellungen und Nutzungsdaten im Ordner `%APPDATA%\LaunchFlora`.

**Mit Windows starten:** LaunchFlora kann nur zählen, was du benutzt, solange es läuft. Am besten startet es deshalb mit Windows. Wähle dazu im Installer *Mit Windows starten*. Bei der portablen Exe drückst du `Win + R`, gibst `shell:startup` ein und legst in den Ordner, der sich öffnet, eine Verknüpfung zur Exe.

**Aktualisieren:** Beende LaunchFlora (Tray-Icon → *Beenden*) und starte dann den neuen Installer oder ersetze die Exe. Einstellungen und Nutzungsdaten bleiben erhalten.

**Deinstallieren:** Deinstalliere das Programm in den Windows-Einstellungen. Bei der portablen Exe beendest du LaunchFlora und löschst die Datei und die Verknüpfung im Autostart-Ordner. Einstellungen und Nutzungsdaten bleiben in `%APPDATA%\LaunchFlora`; lösche diesen Ordner, wenn du ihn nicht mehr brauchst.

## 2. Erste Schritte

Nach dem Start zeigt LaunchFlora kein Fenster, nur ein Symbol im Infobereich neben der Uhr. Ist es nicht zu sehen, sieh hinter dem kleinen Pfeil `^` nach.

1. Benutze deine Programme wie gewohnt. LaunchFlora zählt mit, und der Baum wächst von selbst. Am Anfang zeigt er einige Windows-Programme als Beispiele.
2. Drücke **Alt + G**. Der Baum füllt den Monitor, auf dem der Mauszeiger steht.
3. Drücke den **Buchstaben oder die Ziffer** auf einem Blatt. Läuft das Programm, kommt sein Fenster nach vorn, sonst wird es gestartet.

## 3. Den Baum benutzen

Beim Öffnen ist das Programm mit der höchsten Vitalität ausgewählt. Ein kleines Feld daneben zeigt Einzelheiten.

| Eingabe | Wirkung |
|---|---|
| Buchstabe oder Ziffer auf dem Blatt | Öffnet das Programm sofort |
| Linksklick | Öffnet das angeklickte Programm |
| Pfeiltasten | Wählen das nächste Blatt in dieser Richtung |
| `Tab`, `Umschalt + Tab` | Wählt das nächste oder vorherige Blatt, von der Krone abwärts |
| `Enter` | Öffnet das ausgewählte Programm |
| `Umschalt + Enter`, `Umschalt` + Klick, Mittelklick | Startet eine neue Instanz, auch wenn das Programm schon läuft |
| `Entf` | Beschneidet den Baum: Das ausgewählte Programm wird entfernt |
| `Esc`, der Hotkey, Klick neben die Blätter | Schließt den Baum |

Ein entferntes Programm kommt mit dem Zählerstand eins wieder, sobald du es erneut benutzt. Soll es draußen bleiben, trage es in den [Einstellungen](#7-einstellungen) unter `ignoreProcesses` ein.

Manche Programme erlauben nur eine Instanz. Sie entscheiden selbst, was beim zweiten Start passiert.

![Heller Modus](docs/images/de/tree-light.png)

## 4. So wächst der Baum

Mit jeder Nutzung bekommt ein Programm eine Blüte. Seine Vitalität ergibt sich aus der Zahl der Blüten und der Zeit seit der letzten: Ohne neue Nutzung halbiert sie sich jede Woche. Das kannst du in den [Einstellungen](#7-einstellungen) mit `halfLifeHours` ändern.

| Blatt | Vitalität | Platz |
|---|---|---|
| Haupttrieb | ab 50 % | Krone |
| Seitentrieb | ab 20 % | Mitte |
| Ruhend | unter 20 % | Nah am Boden |

- Bernsteinfarbene Blätter wurden in den letzten zwei Stunden benutzt.
- Ein Programm zählt, wenn sein Fenster 0,8 Sekunden lang vorn war. Programme, an denen du beim Fensterwechsel nur vorbeikommst, zählen nicht.
- Jedes Blatt behält seine Taste und bleibt in seinem Teil des Baums. So findest du es dort, wo du es erwartest.
- Der Explorer und Teile von Windows wie die Suche und das Startmenü bleiben außen vor.

## 5. Tray-Menü

Klicke mit der linken oder rechten Maustaste auf das Symbol von LaunchFlora im Infobereich:

| Eintrag | Wirkung |
|---|---|
| **Hotkey ändern …** | Öffnet ein kleines Fenster für eine neue Tastenkombination, siehe [unten](#6-hotkey-ändern) |
| **Konfiguration neu laden** | Übernimmt Änderungen, die du in der Konfigurationsdatei gemacht hast |
| **Konfiguration öffnen** | Öffnet die Konfigurationsdatei in dem Programm, das für `.json`-Dateien eingestellt ist, sonst im Editor |
| **Beenden** | Beendet LaunchFlora |

## 6. Hotkey ändern

Wähle im Tray-Menü **Hotkey ändern …** und drücke die neue Kombination. Sie ist gespeichert und aktiv, sobald du die Taste loslässt. **Esc** bricht ab.

![Das Fenster zum Ändern des Hotkeys](docs/images/de/hotkey.png)

- Möglich sind `A`–`Z`, `0`–`9`, `F1`–`F24`, Leertaste, Tab und Enter, jeweils zusammen mit mindestens einer der Tasten `Strg`, `Alt`, `Umschalt` und `Win`.
- `Umschalt` allein geht nur zusammen mit einer Funktionstaste. Jede andere Taste würde sonst beim Tippen fehlen.
- Ist die Kombination schon von Windows oder einem anderen Programm belegt, sagt LaunchFlora das. Drücke sie ein zweites Mal, um sie trotzdem zu nehmen, oder drücke eine andere.

## 7. Einstellungen

Die Einstellungen stehen in `%APPDATA%\LaunchFlora\launchflora.json`. Wähle im Tray-Menü **Konfiguration öffnen**, bearbeite und speichere die Datei und wähle dann **Konfiguration neu laden**.

```json
{
  "hotkey": "Alt+G",
  "maxSprouts": 18,
  "halfLifeHours": 168,
  "passiveTracking": true,
  "debounceMs": 800,
  "theme": "auto",
  "language": "auto",
  "ignoreProcesses": ["launchflora.exe", "explorer.exe", "searchhost.exe"],
  "seedItems": [
    { "path": "%SystemRoot%\\System32\\mspaint.exe", "name": "Paint", "key": "M", "category": "media" }
  ]
}
```

Für fehlende Einstellungen gilt der Standard.

| Einstellung | Standard | Bedeutung |
|---|---|---|
| `hotkey` | `"Alt+G"` | Tastenkombination, die den Baum öffnet und schließt |
| `maxSprouts` | `18` | Höchstzahl der Blätter, `4` bis `40` |
| `halfLifeHours` | `168` | Nach wie vielen Stunden sich die Vitalität halbiert; `168` ist eine Woche. Kleinere Werte bevorzugen, was du zuletzt benutzt hast. |
| `passiveTracking` | `true` | `false`: Gezählt werden nur Programme, die du mit LaunchFlora öffnest |
| `debounceMs` | `800` | Wie lange ein Programm vorn sein muss, bevor es zählt, in Millisekunden, höchstens `10000` |
| `theme` | `"auto"` | `"auto"` folgt Windows, `"light"` oder `"dark"` legt die Darstellung fest |
| `language` | `"auto"` | Sprache des Programms, siehe [unten](#8-sprache) |
| `ignoreProcesses` | Explorer, Suche, Startmenü und andere | Dateinamen von Programmen, die nicht automatisch gezählt werden. Deine Liste ersetzt die vorgegebene. Ergänze also die vorhandenen Einträge, statt sie zu löschen. |
| `seedItems` | elf Windows-Programme | Programme, die angezeigt werden, solange es keine Nutzungsdaten gibt |

Jeder Eintrag in `seedItems` hat einen `path` und kann außerdem `name`, `key` (Buchstabe oder Ziffer), `category`, `args` (Kommandozeilen-Argumente) und `workdir` (Ordner, in dem das Programm startet) haben. Variablen wie `%USERPROFILE%` funktionieren in `path`, `args` und `workdir`. Programme, die es auf deinem Computer nicht gibt, werden übersprungen.

Die Kategorie bestimmt, auf welcher Seite des Baums ein Programm wächst, von links nach rechts: `system`, `dev`, `media`, `browser`, `docs`. Ohne Kategorie entscheidet der Pfad.

Schreibe jeden Backslash doppelt, wie in `C:\\Tools\\app.exe`, und setze zwischen die Einträge ein Komma, nach dem letzten aber keines.

## 8. Sprache

LaunchFlora ist nicht auf bestimmte Sprachen festgelegt. Deutsch und Englisch sind enthalten, weitere lassen sich ergänzen, ohne das Programm zu ändern.

Mit `"language": "auto"` folgt es der Anzeigesprache von Windows; gibt es dafür keine Übersetzung, erscheint alles auf Englisch. Um die Sprache selbst festzulegen, trage ihr Kürzel ein, zum Beispiel `"de"` oder `"en"`, und wähle **Konfiguration neu laden**.

Für eine weitere Sprache legst du ihre beiden Übersetzungsdateien, zum Beispiel `launchflora-fr.mo` und `core-fr.mo`, in einen Ordner `lang` neben `launchflora.exe` und startest neu. Bei `"auto"` wird die Sprache verwendet, wenn sie zu der von Windows passt, sonst trägst du `"language": "fr"` ein. Wie die Dateien entstehen, steht auf der [Projektseite](../README.md#übersetzungen).

Die Namen deiner Programme stammen von den Programmen selbst und werden nicht übersetzt. Nur die Beispiele des ersten Starts sind in der aktuellen Sprache geschrieben.

## 9. Nutzungsdaten und Datenschutz

LaunchFlora speichert seine Daten in `%APPDATA%\LaunchFlora\usage.json`. Die Datei bleibt auf deinem Computer. Sie enthält für bis zu 200 Programme den Pfad, den Namen, wie oft und wann du sie zuletzt benutzt hast, die Taste und die Kategorie. Fenstertitel werden nicht gespeichert.

Um von vorn zu beginnen, beende LaunchFlora, lösche `usage.json` und starte es neu. Ein einzelnes Programm entfernst du, indem du es auswählst und `Entf` drückst.

Um einem Programm eine andere Taste oder Kategorie zu geben, beende LaunchFlora, ändere `customKey` oder `category` des Programms in `usage.json` und starte es neu. Jede Taste kann nur einmal vergeben werden.

## 10. Problemlösung

| Problem | Lösung |
|---|---|
| Nach dem Start scheint nichts zu passieren | LaunchFlora läuft im Hintergrund. Suche das Symbol neben der Uhr, notfalls hinter dem Pfeil `^`, und drücke den Hotkey. |
| „LaunchFlora läuft bereits“ | Das Programm wurde schon gestartet. Benutze den Hotkey oder das Tray-Icon. |
| „Hotkey … ist bereits belegt“ | Ein anderes Programm verwendet dieselbe Kombination. Wähle mit **Hotkey ändern …** eine andere. |
| „Standardwerte werden verwendet“ | Die Konfigurationsdatei enthält einen Fehler, oft ein fehlendes Komma oder einen einzelnen Backslash. Die Meldung nennt die Stelle. Deine Datei bleibt unverändert: Korrigiere sie und wähle **Konfiguration neu laden**. |
| Ein Programm startet noch einmal, obwohl es schon läuft | Fenster auf anderen virtuellen Desktops werden nicht gefunden. |
| „Start fehlgeschlagen“ | Das Ziel gibt es nicht, oder es lässt sich nicht öffnen. Prüfe den Eintrag in der Konfigurationsdatei. |
| Ein Programm erscheint nicht am Baum | Vielleicht steht es in `ignoreProcesses`, sein Fenster war zu kurz vorn, siehe `debounceMs`, oder es gibt mehr Programme, als `maxSprouts` erlaubt. |
| Ein Programm startet ohne das gewohnte Dokument oder Profil | LaunchFlora kann nicht sehen, mit welchen Argumenten ein anderes Programm gestartet wurde. Trage das Programm mit seinen `args` in `seedItems` ein und lösche dann die [Nutzungsdaten](#9-nutzungsdaten-und-datenschutz). |
| `Alt + G` geht in einem anderen Programm nicht mehr | LaunchFlora belegt diese Kombination, solange es läuft. Wähle mit **Hotkey ändern …** eine andere. |
| Du willst die ursprünglichen Einstellungen zurück | Beende LaunchFlora, benenne `launchflora.json` um oder lösche die Datei und starte das Programm neu. Damit werden auch alle anderen Einstellungen zurückgesetzt. |
