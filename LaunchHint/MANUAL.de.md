# LaunchHint – Benutzerhandbuch

[English](MANUAL.md) | Deutsch

LaunchHint ist ein kleiner Tastatur-Starter für Windows. Drücke den Hotkey und tippe zwei Buchstaben, und das Programm startet: `FF` für Firefox, `EI` für den Editor. Jedes Programm zeigt seine Buchstaben, du musst also vorher nichts auswendig lernen.

![Die Übersicht mit elf Programmen](docs/images/de/hints.png)

## Inhalt

1. [Installation](#1-installation)
2. [Erste Schritte](#2-erste-schritte)
3. [LaunchHint benutzen](#3-launchhint-benutzen)
4. [Eigene Programme eintragen](#4-eigene-programme-eintragen)
5. [Tray-Menü](#5-tray-menü)
6. [Hotkey ändern](#6-hotkey-ändern)
7. [Optionen](#7-optionen)
8. [Sprache](#8-sprache)
9. [Problemlösung](#9-problemlösung)

## 1. Installation

LaunchHint braucht Windows 10 oder 11 in der 64-Bit-Version. Es gibt zwei Wege:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchhint/launchhint-setup.exe):** installiert für das aktuelle Benutzerkonto, ohne Administratorrechte, und legt einen Eintrag im Startmenü an.
- **[Portable Exe](https://github.com/Latz/Launcher/releases/download/launchhint/launchhint.exe):** eine einzelne Datei. Lege sie in einen beliebigen Ordner und starte sie.

Die Dateien sind nicht signiert, deshalb kann Windows SmartScreen beim ersten Start warnen. Wenn du die Datei über die Links oben geladen hast, wähle *Weitere Informationen* und dann *Trotzdem ausführen*.

Beide Varianten speichern ihre Konfiguration in `%APPDATA%\LaunchHint\launchhint.json`.

**Mit Windows starten:** Wähle im Installer *Mit Windows starten*. Bei der portablen Exe drückst du `Win + R`, gibst `shell:startup` ein und legst in den Ordner, der sich öffnet, eine Verknüpfung zur Exe.

**Aktualisieren:** Beende LaunchHint (Tray-Icon → *Beenden*) und starte dann den neuen Installer oder ersetze die Exe. Deine Konfiguration bleibt erhalten.

**Deinstallieren:** Deinstalliere das Programm in den Windows-Einstellungen. Bei der portablen Exe beendest du LaunchHint und löschst die Datei und die Verknüpfung im Autostart-Ordner. Die Konfiguration bleibt in `%APPDATA%\LaunchHint`; lösche diesen Ordner, wenn du ihn nicht mehr brauchst.

## 2. Erste Schritte

Nach dem Start zeigt LaunchHint kein Fenster, nur ein Symbol im Infobereich neben der Uhr. Ist es nicht zu sehen, sieh hinter dem kleinen Pfeil `^` nach.

1. Drücke **Alt + Leertaste**. Die Übersicht öffnet sich auf dem Monitor, auf dem der Mauszeiger steht.
2. Tippe die **zwei Buchstaben** vor einem Programm. Es startet sofort.

Beim ersten Start enthält die Übersicht gängige Programme als Beispiele. Einige davon, etwa Firefox oder VS Code, sind auf deinem Computer vielleicht nicht installiert. [Abschnitt 4](#4-eigene-programme-eintragen) zeigt, wie du sie durch deine eigenen ersetzt.

## 3. LaunchHint benutzen

Nach dem ersten Buchstaben bleiben nur die Programme hell, die damit beginnen.

| Eingabe | Wirkung |
|---|---|
| Zwei Buchstaben | Starten das Programm |
| `Rücktaste` | Löscht den ersten Buchstaben; wurde noch keiner getippt, schließt sie die Übersicht |
| `Esc`, der Hotkey, Klick daneben | Schließt die Übersicht |

Buchstaben, die zu keinem Programm führen, werden ignoriert. Ein Tippfehler schadet also nicht.

![Nach dem Tippen von T bleiben zwei Programme übrig](docs/images/de/hints-typed.png)

## 4. Eigene Programme eintragen

Die Programme stehen im Abschnitt `items` der Konfigurationsdatei, in der Reihenfolge, in der sie angezeigt werden. Wähle im Tray-Menü **Konfiguration öffnen**, bearbeite die Datei und speichere sie. Wähle dann **Konfiguration neu laden**.

```json
{
  "settings": { "hotkey": "Alt+Space", "columns": 3 },
  "items": [
    { "label": "Firefox", "exec": "firefox.exe", "hint": "ff" },
    { "label": "Projekte", "exec": "D:\\Projekte" },
    { "label": "Shell", "exec": "powershell.exe", "args": "-NoLogo", "workdir": "%USERPROFILE%" }
  ]
}
```

| Feld | Bedeutung |
|---|---|
| `exec` | Was geöffnet wird: Programm, Ordner, Dokument, Verknüpfung (`.lnk`) oder Adresse wie `ms-settings:`. Pflicht. |
| `label` | Name in der Übersicht. Fehlt er, wird der Dateiname verwendet. |
| `hint` | Die zwei Buchstaben, `a` bis `z`. Fehlen sie, wählt LaunchHint sie aus. |
| `args` | Kommandozeilen-Argumente für das Programm |
| `workdir` | Ordner, in dem das Programm startet. Fehlt er, wird der Ordner des Programms verwendet. |

LaunchHint leitet die Buchstaben aus dem Namen ab: die Anfangsbuchstaben der ersten beiden Wörter, etwa `TM` für Task-Manager, sonst den ersten Buchstaben und einen der folgenden. Keine zwei Programme bekommen dieselben Buchstaben. Sie können sich ändern, wenn du Programme hinzufügst oder umbenennst. Willst du dich darauf verlassen, setze `hint`.

Das solltest du über die Datei wissen:

- Schreibe jeden Backslash doppelt: `C:\\Tools\\app.exe`.
- Setze zwischen die Einträge ein Komma, nach dem letzten aber keines.
- Variablen wie `%USERPROFILE%` funktionieren in `exec`, `args` und `workdir`.
- LaunchHint startet immer ein Programm. Es sucht nicht nach einem bereits offenen Fenster.

## 5. Tray-Menü

Klicke mit der linken oder rechten Maustaste auf das Symbol von LaunchHint im Infobereich:

| Eintrag | Wirkung |
|---|---|
| **Hotkey ändern …** | Öffnet ein kleines Fenster für eine neue Tastenkombination, siehe [unten](#6-hotkey-ändern) |
| **Konfiguration neu laden** | Übernimmt Änderungen, die du in der Konfigurationsdatei gemacht hast |
| **Konfiguration öffnen** | Öffnet die Konfigurationsdatei in dem Programm, das für `.json`-Dateien eingestellt ist, sonst im Editor |
| **Beenden** | Beendet LaunchHint |

## 6. Hotkey ändern

Wähle im Tray-Menü **Hotkey ändern …** und drücke die neue Kombination. Sie ist gespeichert und aktiv, sobald du die Taste loslässt. **Esc** bricht ab.

![Das Fenster zum Ändern des Hotkeys](docs/images/de/hotkey.png)

- Möglich sind `A`–`Z`, `0`–`9`, `F1`–`F24`, Leertaste, Tab und Enter, jeweils zusammen mit mindestens einer der Tasten `Strg`, `Alt`, `Umschalt` und `Win`.
- `Umschalt` allein geht nur zusammen mit einer Funktionstaste. Jede andere Taste würde sonst beim Tippen fehlen.
- Ist die Kombination schon von Windows oder einem anderen Programm belegt, sagt LaunchHint das. Drücke sie ein zweites Mal, um sie trotzdem zu nehmen, oder drücke eine andere.

## 7. Optionen

Diese Optionen stehen im Abschnitt `settings` der Konfigurationsdatei. Für fehlende Optionen gilt der Standard.

| Option | Standard | Bedeutung |
|---|---|---|
| `hotkey` | `"Alt+Space"` | Tastenkombination, die die Übersicht öffnet und schließt |
| `language` | `"auto"` | Sprache des Programms, siehe [unten](#8-sprache) |
| `columns` | `3` | Zahl der Spalten, `1` bis `6` |

## 8. Sprache

LaunchHint ist nicht auf bestimmte Sprachen festgelegt. Deutsch und Englisch sind enthalten, weitere lassen sich ergänzen, ohne das Programm zu ändern.

Mit `"language": "auto"` im Abschnitt `settings` folgt es der Anzeigesprache von Windows; gibt es dafür keine Übersetzung, erscheint alles auf Englisch. Um die Sprache selbst festzulegen, trage ihr Kürzel ein, zum Beispiel `"de"` oder `"en"`, und wähle **Konfiguration neu laden**.

Für eine weitere Sprache legst du ihre beiden Übersetzungsdateien, zum Beispiel `launchhint-fr.mo` und `core-fr.mo`, in einen Ordner `lang` neben `launchhint.exe` und startest neu. Bei `"auto"` wird die Sprache verwendet, wenn sie zu der von Windows passt, sonst trägst du `"language": "fr"` ein. Wie die Dateien entstehen, steht auf der [Projektseite](../README.md#übersetzungen).

Die Namen in der Konfigurationsdatei sind deine eigenen Texte und werden nicht übersetzt. Nur wenn LaunchHint die Datei zum ersten Mal anlegt, schreibt es sie in der aktuellen Sprache.

## 9. Problemlösung

| Problem | Lösung |
|---|---|
| Nach dem Start scheint nichts zu passieren | LaunchHint läuft im Hintergrund. Suche das Symbol neben der Uhr, notfalls hinter dem Pfeil `^`, und drücke den Hotkey. |
| „LaunchHint läuft bereits“ | Das Programm wurde schon gestartet. Benutze den Hotkey oder das Tray-Icon. |
| „Hotkey … ist bereits belegt“ | Ein anderes Programm verwendet dieselbe Kombination. Wähle mit **Hotkey ändern …** eine andere. |
| „Standardwerte werden verwendet“ | Die Konfigurationsdatei enthält einen Fehler, oft ein fehlendes Komma oder einen einzelnen Backslash. Die Meldung nennt die Stelle. Deine Datei bleibt unverändert: Korrigiere sie und wähle **Konfiguration neu laden**. |
| Eine Meldung nennt einen Eintrag, etwa `Eintrag 2` | Dieser Eintrag der Konfigurationsdatei enthält einen Fehler, zum Beispiel fehlt `exec`. Die übrigen funktionieren wie gewohnt. |
| „Start fehlgeschlagen“ | Das Ziel gibt es nicht, oder es lässt sich nicht öffnen. Prüfe den Eintrag in der Konfigurationsdatei. |
| `Alt + Leertaste` öffnet das Fenstermenü nicht mehr | LaunchHint belegt diese Kombination, solange es läuft. Wähle mit **Hotkey ändern …** eine andere. |
| Du willst die ursprünglichen Programme zurück | Beende LaunchHint, benenne `launchhint.json` um oder lösche die Datei und starte das Programm neu. Damit werden auch alle anderen Einstellungen zurückgesetzt. |
