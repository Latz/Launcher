# LaunchStack – Benutzerhandbuch

[English](MANUAL.md) | Deutsch

LaunchStack ist ein kleiner Programmstarter für Windows, der sich merkt, was du zuletzt benutzt hast. Ein Druck auf den Hotkey zeigt deine letzten Programme als Kartenstapel, das neueste oben. Eine Taste holt ein Programm zurück. Es gibt kein Suchfeld, und du musst nichts zuweisen.

![Der Stapel mit fünf Programmen](docs/images/de/stack.png)

## Inhalt

1. [Installation](#1-installation)
2. [Erste Schritte](#2-erste-schritte)
3. [Den Stapel benutzen](#3-den-stapel-benutzen)
4. [So füllt sich der Stapel](#4-so-füllt-sich-der-stapel)
5. [Tray-Menü](#5-tray-menü)
6. [Hotkey ändern](#6-hotkey-ändern)
7. [Einstellungen](#7-einstellungen)
8. [Sprache](#8-sprache)
9. [Verlauf und Datenschutz](#9-verlauf-und-datenschutz)
10. [Problemlösung](#10-problemlösung)

## 1. Installation

LaunchStack braucht Windows 10 oder 11 in der 64-Bit-Version. Es gibt zwei Wege:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchstack/launchstack-setup.exe):** installiert für das aktuelle Benutzerkonto, ohne Administratorrechte, und legt einen Eintrag im Startmenü an.
- **[Portable Exe](https://github.com/Latz/Launcher/releases/download/launchstack/launchstack.exe):** eine einzelne Datei. Lege sie in einen beliebigen Ordner und starte sie.

Die Dateien sind nicht signiert, deshalb kann Windows SmartScreen beim ersten Start warnen. Wenn du die Datei über die Links oben geladen hast, wähle *Weitere Informationen* und dann *Trotzdem ausführen*.

Beide Varianten speichern Einstellungen und Verlauf im Ordner `%APPDATA%\LaunchStack`.

**Mit Windows starten:** LaunchStack kann sich Programme nur merken, solange es läuft. Am besten startet es deshalb mit Windows. Wähle dazu im Installer *Mit Windows starten*. Bei der portablen Exe drückst du `Win + R`, gibst `shell:startup` ein und legst in den Ordner, der sich öffnet, eine Verknüpfung zur Exe.

**Aktualisieren:** Beende LaunchStack (Tray-Icon → *Beenden*) und starte dann den neuen Installer oder ersetze die Exe. Einstellungen und Verlauf bleiben erhalten.

**Deinstallieren:** Deinstalliere das Programm in den Windows-Einstellungen. Bei der portablen Exe beendest du LaunchStack und löschst die Datei und die Verknüpfung im Autostart-Ordner. Einstellungen und Verlauf bleiben in `%APPDATA%\LaunchStack`; lösche diesen Ordner, wenn du ihn nicht mehr brauchst.

## 2. Erste Schritte

Nach dem Start zeigt LaunchStack kein Fenster, nur ein Symbol im Infobereich neben der Uhr. Ist es nicht zu sehen, sieh hinter dem kleinen Pfeil `^` nach.

1. Benutze deine Programme wie gewohnt. Jedes, mit dem du arbeitest, rückt im Stapel nach oben. Am Anfang enthält der Stapel nur den Editor als Beispiel.
2. Drücke **Win + Alt + S**. Der Stapel öffnet sich in der Mitte des Monitors, auf dem der Mauszeiger steht.
3. Drücke die **Ziffer** rechts auf einer Karte. Läuft das Programm, kommt sein Fenster nach vorn, sonst wird es gestartet.

Um zum vorherigen Programm zurückzuspringen, drücke **Win + Alt + S** und dann **Enter**.

## 3. Den Stapel benutzen

Jede Karte zeigt Icon und Name eines Programms, den Titel des zuletzt benutzten Fensters und wie lange das her ist. Die Karte mit dem farbigen Rahmen ist ausgewählt.

| Eingabe | Wirkung |
|---|---|
| `1`–`9`, `0` | Öffnet sofort Eintrag 1 bis 10, auch auf dem Ziffernblock |
| `↑` `↓`, Mausrad | Bewegt die Auswahl |
| `Enter` | Öffnet den ausgewählten Eintrag |
| Linksklick | Öffnet den angeklickten Eintrag |
| `Umschalt + Enter` | Startet eine neue Instanz des ausgewählten Eintrags, auch wenn das Programm schon läuft |
| Mittelklick | Startet eine neue Instanz des angeklickten Eintrags |
| `Entf`, `Rücktaste` | Entfernt den ausgewählten Eintrag aus dem Stapel |
| `Esc`, der Hotkey, Klick daneben | Schließt den Stapel |

Steht das Programm, in dem du gerade arbeitest, ganz oben, ist beim Öffnen der zweite Eintrag ausgewählt. Deshalb bringt dich der Hotkey, gefolgt von `Enter`, zum vorherigen Programm zurück.

Manche Programme erlauben nur eine Instanz. Sie entscheiden selbst, was beim zweiten Start passiert.

Ein entfernter Eintrag kommt wieder, sobald du das Programm erneut benutzt. Soll ein Programm dauerhaft draußen bleiben, trage es in den [Einstellungen](#7-einstellungen) unter `ignoreProcesses` ein.

![Heller Modus, der vierte Eintrag ist ausgewählt](docs/images/de/stack-light.png)

## 4. So füllt sich der Stapel

- Ein Programm rückt nach oben, wenn sein Fenster eine halbe Sekunde lang vorn war. Programme, an denen du beim Fensterwechsel nur vorbeikommst, zählen nicht.
- Jedes Programm steht nur einmal im Stapel, egal wie viele Fenster es offen hat.
- Der Stapel fasst sechs Programme. Kommt ein neues hinzu, fällt das unterste heraus. In den [Einstellungen](#7-einstellungen) kannst du 3 bis 10 wählen.
- Der Explorer und Teile von Windows wie die Suche und das Startmenü bleiben außen vor.
- Store-Apps werden ebenfalls erfasst.

## 5. Tray-Menü

Klicke mit der linken oder rechten Maustaste auf das Symbol von LaunchStack im Infobereich:

| Eintrag | Wirkung |
|---|---|
| **Hotkey ändern …** | Öffnet ein kleines Fenster für eine neue Tastenkombination, siehe [unten](#6-hotkey-ändern) |
| **Konfiguration neu laden** | Übernimmt Änderungen, die du in der Konfigurationsdatei gemacht hast |
| **Konfiguration öffnen** | Öffnet die Konfigurationsdatei in dem Programm, das für `.json`-Dateien eingestellt ist, sonst im Editor |
| **Beenden** | Beendet LaunchStack |

## 6. Hotkey ändern

Wähle im Tray-Menü **Hotkey ändern …** und drücke die neue Kombination. Sie ist gespeichert und aktiv, sobald du die Taste loslässt. **Esc** bricht ab.

![Das Fenster zum Ändern des Hotkeys](docs/images/de/hotkey.png)

- Möglich sind `A`–`Z`, `0`–`9`, `F1`–`F24`, Leertaste, Tab und Enter, jeweils zusammen mit mindestens einer der Tasten `Strg`, `Alt`, `Umschalt` und `Win`.
- `Umschalt` allein geht nur zusammen mit einer Funktionstaste. Jede andere Taste würde sonst beim Tippen fehlen.
- Ist die Kombination schon von Windows oder einem anderen Programm belegt, sagt LaunchStack das. Drücke sie ein zweites Mal, um sie trotzdem zu nehmen, oder drücke eine andere.

## 7. Einstellungen

Die Einstellungen stehen in `%APPDATA%\LaunchStack\launchstack.json`. Wähle im Tray-Menü **Konfiguration öffnen**, bearbeite und speichere die Datei und wähle dann **Konfiguration neu laden**.

```json
{
  "hotkey": "Win+Alt+S",
  "maxItems": 6,
  "debounceMs": 500,
  "theme": "auto",
  "language": "auto",
  "ignoreProcesses": ["launchstack.exe", "explorer.exe", "searchhost.exe"],
  "seedItems": [
    { "path": "%SystemRoot%\\System32\\notepad.exe", "name": "Editor" }
  ]
}
```

Für fehlende Einstellungen gilt der Standard.

| Einstellung | Standard | Bedeutung |
|---|---|---|
| `hotkey` | `"Win+Alt+S"` | Tastenkombination, die den Stapel öffnet und schließt |
| `maxItems` | `6` | Größe des Stapels, `3` bis `10` |
| `debounceMs` | `500` | Wie lange ein Programm vorn sein muss, bevor es zählt, in Millisekunden, höchstens `10000` |
| `theme` | `"auto"` | `"auto"` folgt Windows, `"light"` oder `"dark"` legt die Darstellung fest |
| `language` | `"auto"` | Sprache des Programms, siehe [unten](#8-sprache) |
| `ignoreProcesses` | Explorer, Suche, Startmenü und andere | Dateinamen von Programmen, die nie erscheinen. Deine Liste ersetzt die vorgegebene. Ergänze also die vorhandenen Einträge, statt sie zu löschen. |
| `seedItems` | Editor | Programme, die angezeigt werden, solange der Verlauf leer ist |

Jeder Eintrag in `seedItems` hat einen `path` und kann außerdem `name`, `args` (Kommandozeilen-Argumente) und `workdir` (Ordner, in dem das Programm startet) haben. Variablen wie `%USERPROFILE%` funktionieren in `path`, `args` und `workdir`.

Schreibe jeden Backslash doppelt, wie in `C:\\Tools\\app.exe`, und setze zwischen die Einträge ein Komma, nach dem letzten aber keines.

## 8. Sprache

LaunchStack ist nicht auf bestimmte Sprachen festgelegt. Deutsch und Englisch sind enthalten, weitere lassen sich ergänzen, ohne das Programm zu ändern.

Mit `"language": "auto"` folgt es der Anzeigesprache von Windows; gibt es dafür keine Übersetzung, erscheint alles auf Englisch. Um die Sprache selbst festzulegen, trage ihr Kürzel ein, zum Beispiel `"de"` oder `"en"`, und wähle **Konfiguration neu laden**.

Für eine weitere Sprache legst du ihre beiden Übersetzungsdateien, zum Beispiel `launchstack-fr.mo` und `core-fr.mo`, in einen Ordner `lang` neben `launchstack.exe` und startest neu. Bei `"auto"` wird die Sprache verwendet, wenn sie zu der von Windows passt, sonst trägst du `"language": "fr"` ein. Wie die Dateien entstehen, steht auf der [Projektseite](../README.md#übersetzungen).

Die Namen der Programme stammen von den Programmen selbst und werden nicht übersetzt.

## 9. Verlauf und Datenschutz

LaunchStack speichert den Stapel in `%APPDATA%\LaunchStack\history.json`, damit er nach einem Neustart noch da ist. Die Datei bleibt auf deinem Computer. Sie enthält auch die letzten Fenstertitel, in denen Namen von Dokumenten oder Webseiten stehen können.

Um den Verlauf zu löschen, beende LaunchStack, lösche `history.json` und starte es neu. Ein einzelnes Programm entfernst du, indem du es im Stapel auswählst und `Entf` drückst.

## 10. Problemlösung

| Problem | Lösung |
|---|---|
| Nach dem Start scheint nichts zu passieren | LaunchStack läuft im Hintergrund. Suche das Symbol neben der Uhr, notfalls hinter dem Pfeil `^`, und drücke den Hotkey. |
| „LaunchStack läuft bereits“ | Das Programm wurde schon gestartet. Benutze den Hotkey oder das Tray-Icon. |
| „Hotkey … ist bereits belegt“ | Ein anderes Programm verwendet dieselbe Kombination. Wähle mit **Hotkey ändern …** eine andere. |
| „Standardwerte werden verwendet“ | Die Konfigurationsdatei enthält einen Fehler, oft ein fehlendes Komma oder einen einzelnen Backslash. Die Meldung nennt die Stelle. Deine Datei bleibt unverändert: Korrigiere sie und wähle **Konfiguration neu laden**. |
| Ein Programm erscheint nicht im Stapel | Vielleicht steht es in `ignoreProcesses`, oder sein Fenster war zu kurz vorn, siehe `debounceMs`. Fenster ohne Titel werden nie erfasst. |
| Ein Programm startet ohne das gewohnte Dokument oder Profil | LaunchStack kann nicht sehen, mit welchen Argumenten ein anderes Programm gestartet wurde. Trage das Programm mit seinen `args` in `seedItems` ein und lösche dann den Verlauf. |
| Ein Programm startet noch einmal, obwohl es schon läuft | Fenster auf anderen virtuellen Desktops werden nicht gefunden. |
| Du willst die ursprünglichen Einstellungen zurück | Beende LaunchStack, benenne `launchstack.json` um oder lösche die Datei und starte das Programm neu. |
