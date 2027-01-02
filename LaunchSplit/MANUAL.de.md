# LaunchSplit – Benutzerhandbuch

[English](MANUAL.md) | Deutsch

LaunchSplit ist ein kleiner Tastatur-Starter für Windows, der nur zwei Tasten braucht. Drücke den Hotkey, und deine Programme erscheinen in zwei Spalten. Wähle die linke oder die rechte, und ihre Programme werden wieder geteilt, bis nur eines übrig ist. Das startet. Bei acht Programmen sind das drei Tastendrücke.

![Sieben Programme in zwei Spalten](docs/images/de/split.png)

## Inhalt

1. [Installation](#1-installation)
2. [Erste Schritte](#2-erste-schritte)
3. [LaunchSplit benutzen](#3-launchsplit-benutzen)
4. [Eigene Programme eintragen](#4-eigene-programme-eintragen)
5. [Tray-Menü](#5-tray-menü)
6. [Hotkey ändern](#6-hotkey-ändern)
7. [Optionen](#7-optionen)
8. [Sprache](#8-sprache)
9. [Problemlösung](#9-problemlösung)

## 1. Installation

LaunchSplit braucht Windows 10 oder 11 in der 64-Bit-Version. Es gibt zwei Wege:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchsplit/launchsplit-setup.exe):** installiert für das aktuelle Benutzerkonto, ohne Administratorrechte, und legt einen Eintrag im Startmenü an.
- **[Portable Exe](https://github.com/Latz/Launcher/releases/download/launchsplit/launchsplit.exe):** eine einzelne Datei. Lege sie in einen beliebigen Ordner und starte sie.

Die Dateien sind nicht signiert, deshalb kann Windows SmartScreen beim ersten Start warnen. Wenn du die Datei über die Links oben geladen hast, wähle *Weitere Informationen* und dann *Trotzdem ausführen*.

Beide Varianten speichern ihre Konfiguration in `%APPDATA%\LaunchSplit\config.json`.

**Mit Windows starten:** Wähle im Installer *Mit Windows starten*. Bei der portablen Exe drückst du `Win + R`, gibst `shell:startup` ein und legst in den Ordner, der sich öffnet, eine Verknüpfung zur Exe.

**Aktualisieren:** Beende LaunchSplit (Tray-Icon → *Beenden*) und starte dann den neuen Installer oder ersetze die Exe. Deine Konfiguration bleibt erhalten.

**Deinstallieren:** Deinstalliere das Programm in den Windows-Einstellungen. Bei der portablen Exe beendest du LaunchSplit und löschst die Datei und die Verknüpfung im Autostart-Ordner. Die Konfiguration bleibt in `%APPDATA%\LaunchSplit`; lösche diesen Ordner, wenn du ihn nicht mehr brauchst.

## 2. Erste Schritte

Nach dem Start zeigt LaunchSplit kein Fenster, nur ein Symbol im Infobereich neben der Uhr. Ist es nicht zu sehen, sieh hinter dem kleinen Pfeil `^` nach.

1. Drücke **Alt + Leertaste**. Deine Programme erscheinen in zwei Spalten.
2. Sieh auf das gewünschte Programm und drücke **←**, wenn es links steht, oder **→**, wenn es rechts steht.
3. Wiederhole das, bis es startet.

Beim ersten Start enthält die Liste sieben Windows-Programme. [Abschnitt 4](#4-eigene-programme-eintragen) zeigt, wie du sie durch deine eigenen ersetzt.

## 3. LaunchSplit benutzen

| Eingabe | Wirkung |
|---|---|
| `←`, `1`, `F`, `J` | Wählt die linke Spalte |
| `→`, `2`, `L`, `K` | Wählt die rechte Spalte |
| `Rücktaste`, `↑` | Geht einen Schritt zurück |
| `Esc`, der Hotkey, Klick daneben | Schließt LaunchSplit |

Die dünne Linie in jeder Spalte zeigt, wo sie als Nächstes geteilt wird. Die Reihenfolge ändert sich nie, jedes Programm hat also immer dieselbe Tastenfolge. Nach ein paar Tagen tippst du sie, ohne hinzusehen.

![Nach der Wahl der linken Spalte](docs/images/de/split-step.png)

### Filter

Mit `"filter": true` in den [Optionen](#7-optionen) kannst du auch einen Teil des Namens tippen. Beginne mit einem Buchstaben oder einer Ziffer, die keiner Spalte zugeordnet ist; danach gehen alle Buchstaben. `Enter` startet den ersten Treffer, die `Rücktaste` löscht den letzten Buchstaben.

## 4. Eigene Programme eintragen

Die Programme stehen im Abschnitt `items` der Konfigurationsdatei. Wähle im Tray-Menü **Konfiguration öffnen**, bearbeite die Datei und speichere sie. Wähle dann **Konfiguration neu laden**.

```json
{
  "hotkey": "Alt+Space",
  "items": [
    { "label": "Edge", "target": "msedge.exe" },
    { "label": "Projekte", "target": "D:\\Projekte" },
    { "label": "Shell", "target": "powershell.exe", "args": "-NoLogo", "workdir": "%USERPROFILE%" }
  ]
}
```

| Feld | Bedeutung |
|---|---|
| `target` | Was geöffnet wird: Programm, Ordner, Dokument, Verknüpfung (`.lnk`) oder Adresse wie `ms-settings:`. Pflicht. |
| `label` | Name in der Liste. Fehlt er, wird der Dateiname verwendet. |
| `args` | Kommandozeilen-Argumente für das Programm |
| `workdir` | Ordner, in dem das Programm startet. Fehlt er, wird der Ordner des Programms verwendet. |

Das solltest du über die Datei wissen:

- Schreibe jeden Backslash doppelt: `C:\\Tools\\app.exe`.
- Setze zwischen die Einträge ein Komma, nach dem letzten aber keines.
- Die Liste braucht mindestens zwei Einträge. Einträge ohne `target` werden übersprungen.
- Bei einer ungeraden Zahl von Einträgen bekommt die linke Spalte einen mehr. Bei genau drei steht der erste allein links; setze dein wichtigstes Programm dorthin.
- Variablen wie `%USERPROFILE%` funktionieren in `target`, `args` und `workdir`.
- LaunchSplit startet immer ein Programm. Es sucht nicht nach einem bereits offenen Fenster.

## 5. Tray-Menü

Klicke mit der linken oder rechten Maustaste auf das Symbol von LaunchSplit im Infobereich:

| Eintrag | Wirkung |
|---|---|
| **Hotkey ändern …** | Öffnet ein kleines Fenster für eine neue Tastenkombination, siehe [unten](#6-hotkey-ändern) |
| **Konfiguration neu laden** | Übernimmt Änderungen, die du in der Konfigurationsdatei gemacht hast |
| **Konfiguration öffnen** | Öffnet die Konfigurationsdatei in dem Programm, das für `.json`-Dateien eingestellt ist, sonst im Editor |
| **Beenden** | Beendet LaunchSplit |

## 6. Hotkey ändern

Wähle im Tray-Menü **Hotkey ändern …** und drücke die neue Kombination. Sie ist gespeichert und aktiv, sobald du die Taste loslässt. **Esc** bricht ab.

![Das Fenster zum Ändern des Hotkeys](docs/images/de/hotkey.png)

- Möglich sind `A`–`Z`, `0`–`9`, `F1`–`F24`, Leertaste, Tab und Enter, jeweils zusammen mit mindestens einer der Tasten `Strg`, `Alt`, `Umschalt` und `Win`.
- `Umschalt` allein geht nur zusammen mit einer Funktionstaste. Jede andere Taste würde sonst beim Tippen fehlen.
- Ist die Kombination schon von Windows oder einem anderen Programm belegt, sagt LaunchSplit das. Drücke sie ein zweites Mal, um sie trotzdem zu nehmen, oder drücke eine andere.

## 7. Optionen

Diese Optionen stehen auf der obersten Ebene der Konfigurationsdatei. Für fehlende Optionen gilt der Standard.

| Option | Standard | Bedeutung |
|---|---|---|
| `hotkey` | `"Alt+Space"` | Tastenkombination, die LaunchSplit öffnet und schließt |
| `language` | `"auto"` | Sprache des Programms, siehe [unten](#8-sprache) |
| `keys_left` | `["Left", "1", "F", "J"]` | Tasten für die linke Spalte |
| `keys_right` | `["Right", "2", "L", "K"]` | Tasten für die rechte Spalte |
| `keys_back` | `["Back", "Up"]` | Tasten, um einen Schritt zurückzugehen |
| `filter` | `false` | `true`: Andere Buchstaben filtern die Liste nach dem Namen |

Mögliche Tasten sind `A` bis `Z`, `0` bis `9`, `F1` bis `F24`, `Left`, `Right`, `Up`, `Down`, `Back`, `Enter` und `Space`.

## 8. Sprache

LaunchSplit ist nicht auf bestimmte Sprachen festgelegt. Deutsch und Englisch sind enthalten, weitere lassen sich ergänzen, ohne das Programm zu ändern.

Mit `"language": "auto"` folgt es der Anzeigesprache von Windows; gibt es dafür keine Übersetzung, erscheint alles auf Englisch. Um die Sprache selbst festzulegen, trage ihr Kürzel ein, zum Beispiel `"de"` oder `"en"`, und wähle **Konfiguration neu laden**.

Für eine weitere Sprache legst du ihre beiden Übersetzungsdateien, zum Beispiel `launchsplit-fr.mo` und `core-fr.mo`, in einen Ordner `lang` neben `launchsplit.exe` und startest neu. Bei `"auto"` wird die Sprache verwendet, wenn sie zu der von Windows passt, sonst trägst du `"language": "fr"` ein. Wie die Dateien entstehen, steht auf der [Projektseite](../README.md#übersetzungen).

Die Namen in der Konfigurationsdatei sind deine eigenen Texte und werden nicht übersetzt. Nur wenn LaunchSplit die Datei zum ersten Mal anlegt, schreibt es sie in der aktuellen Sprache.

## 9. Problemlösung

| Problem | Lösung |
|---|---|
| Nach dem Start scheint nichts zu passieren | LaunchSplit läuft im Hintergrund. Suche das Symbol neben der Uhr, notfalls hinter dem Pfeil `^`, und drücke den Hotkey. |
| „LaunchSplit läuft bereits“ | Das Programm wurde schon gestartet. Benutze den Hotkey oder das Tray-Icon. |
| „Hotkey … ist bereits belegt“ | Ein anderes Programm verwendet dieselbe Kombination. Wähle mit **Hotkey ändern …** eine andere. |
| „Standardwerte werden verwendet“ | Die Konfigurationsdatei enthält einen Fehler, oft ein fehlendes Komma oder einen einzelnen Backslash. Die Meldung nennt die Stelle. Deine Datei bleibt unverändert: Korrigiere sie und wähle **Konfiguration neu laden**. |
| Eine Meldung nennt eine „unbekannte Taste“ | `keys_left`, `keys_right` oder `keys_back` enthält einen Namen, den LaunchSplit nicht kennt, siehe [oben](#7-optionen). Die übrigen Tasten funktionieren wie gewohnt. |
| „Start fehlgeschlagen“ | Das Ziel gibt es nicht, oder es lässt sich nicht öffnen. Prüfe den Eintrag in der Konfigurationsdatei. |
| `Alt + Leertaste` öffnet das Fenstermenü nicht mehr | LaunchSplit belegt diese Kombination, solange es läuft. Wähle mit **Hotkey ändern …** eine andere. |
| Du willst die ursprünglichen Programme zurück | Beende LaunchSplit, benenne `config.json` um oder lösche die Datei und starte das Programm neu. Damit werden auch alle anderen Einstellungen zurückgesetzt. |
