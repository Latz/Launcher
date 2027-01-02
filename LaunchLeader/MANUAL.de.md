# LaunchLeader – Benutzerhandbuch

[English](MANUAL.md) | Deutsch

LaunchLeader ist ein kleiner Tastatur-Starter für Windows. Drücke den Hotkey und dann eine kurze Tastenfolge, zum Beispiel `s` `n` für *System* und *Editor*. Kennst du die Folge, siehst du gar kein Fenster. Nur wenn du zögerst, erscheint eine Übersicht der möglichen Tasten.

![Die Übersicht der obersten Ebene](docs/images/de/keys.png)

## Inhalt

1. [Installation](#1-installation)
2. [Erste Schritte](#2-erste-schritte)
3. [LaunchLeader benutzen](#3-launchleader-benutzen)
4. [Eigene Programme eintragen](#4-eigene-programme-eintragen)
5. [Tray-Menü](#5-tray-menü)
6. [Hotkey ändern](#6-hotkey-ändern)
7. [Optionen](#7-optionen)
8. [Sprache](#8-sprache)
9. [Problemlösung](#9-problemlösung)

## 1. Installation

LaunchLeader braucht Windows 10 oder 11 in der 64-Bit-Version. Es gibt zwei Wege:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchleader/launchleader-setup.exe):** installiert für das aktuelle Benutzerkonto, ohne Administratorrechte, und legt einen Eintrag im Startmenü an.
- **[Portable Exe](https://github.com/Latz/Launcher/releases/download/launchleader/launchleader.exe):** eine einzelne Datei. Lege sie in einen beliebigen Ordner und starte sie.

Die Dateien sind nicht signiert, deshalb kann Windows SmartScreen beim ersten Start warnen. Wenn du die Datei über die Links oben geladen hast, wähle *Weitere Informationen* und dann *Trotzdem ausführen*.

Beide Varianten speichern ihre Konfiguration in `%APPDATA%\LaunchLeader\launchleader.json`.

**Mit Windows starten:** Wähle im Installer *Mit Windows starten*. Bei der portablen Exe drückst du `Win + R`, gibst `shell:startup` ein und legst in den Ordner, der sich öffnet, eine Verknüpfung zur Exe.

**Aktualisieren:** Beende LaunchLeader (Tray-Icon → *Beenden*) und starte dann den neuen Installer oder ersetze die Exe. Deine Konfiguration bleibt erhalten.

**Deinstallieren:** Deinstalliere das Programm in den Windows-Einstellungen. Bei der portablen Exe beendest du LaunchLeader und löschst die Datei und die Verknüpfung im Autostart-Ordner. Die Konfiguration bleibt in `%APPDATA%\LaunchLeader`; lösche diesen Ordner, wenn du ihn nicht mehr brauchst.

## 2. Erste Schritte

Nach dem Start zeigt LaunchLeader kein Fenster, nur ein Symbol im Infobereich neben der Uhr. Ist es nicht zu sehen, sieh hinter dem kleinen Pfeil `^` nach.

1. Drücke **Alt + Leertaste** und lass los.
2. Warte einen Moment. Die Übersicht zeigt die Tasten, die du jetzt drücken kannst. Namen mit einem `+` sind Gruppen.
3. Drücke **s** für die Gruppe *System* und dann **n** für den Editor.

Beim nächsten Mal tippst du `Alt + Leertaste`, `s`, `n`, ohne zu warten. Der Editor startet, und es erscheint kein Fenster.

Beim ersten Start enthält die Übersicht gängige Programme als Beispiele. Einige davon sind auf deinem Computer vielleicht nicht installiert. [Abschnitt 4](#4-eigene-programme-eintragen) zeigt, wie du sie durch deine eigenen ersetzt.

## 3. LaunchLeader benutzen

| Eingabe | Wirkung |
|---|---|
| Buchstabe oder Ziffer | Öffnet die Gruppe oder startet das Programm |
| `Leertaste` auf der obersten Ebene | Zeigt die zuletzt gestarteten Programme, `1` bis `9`, das neueste zuerst |
| `Rücktaste` | Geht eine Ebene zurück; auf der obersten Ebene schließt sie LaunchLeader |
| `Esc`, der Hotkey, Klick daneben | Schließt LaunchLeader |

Die Übersicht erscheint nach 0,4 Sekunden ohne Tastendruck. Ist sie einmal zu sehen, bleibt sie, bis du ein Programm startest oder sie schließt. Tasten ohne Bedeutung werden ignoriert.

Die Liste der zuletzt gestarteten Programme enthält nur, was du mit LaunchLeader gestartet hast, und ist nach einem Neustart leer.

![Die Gruppe System](docs/images/de/keys-group.png)

## 4. Eigene Programme eintragen

Die Tasten stehen im Abschnitt `tree` der Konfigurationsdatei. Wähle im Tray-Menü **Konfiguration öffnen**, bearbeite die Datei und speichere sie. Wähle dann **Konfiguration neu laden**.

```json
{
  "settings": { "hotkey": "Alt+Space", "delay_ms": 400, "columns": 4 },
  "tree": {
    "a": {
      "label": "Arbeit",
      "children": {
        "m": { "label": "Mail", "exec": "outlook.exe" },
        "p": { "label": "Projekte", "exec": "D:\\Projekte" }
      }
    },
    "f": { "label": "Explorer", "exec": "explorer.exe" }
  }
}
```

Jeder Eintrag gehört zu der Taste, die davor steht, `a` bis `z` oder `0` bis `9`. Ein Eintrag ist entweder eine Gruppe mit `children` oder ein Programm mit `exec`. Gruppen können weitere Gruppen enthalten.

| Feld | Bedeutung |
|---|---|
| `label` | Name in der Übersicht. Fehlt er, wird `exec` angezeigt. |
| `children` | Die Einträge einer Gruppe |
| `exec` | Was geöffnet wird: Programm, Ordner, Dokument, Verknüpfung (`.lnk`) oder Adresse wie `ms-settings:` |
| `args` | Kommandozeilen-Argumente für das Programm |
| `workdir` | Ordner, in dem das Programm startet. Fehlt er, wird der Ordner des Programms verwendet. |

Das solltest du über die Datei wissen:

- Schreibe jeden Backslash doppelt: `C:\\Tools\\app.exe`.
- Setze zwischen die Einträge ein Komma, nach dem letzten aber keines.
- Jede Taste kann innerhalb einer Gruppe nur einmal vorkommen.
- Variablen wie `%USERPROFILE%` funktionieren in `exec`, `args` und `workdir`.
- LaunchLeader startet immer ein Programm. Es sucht nicht nach einem bereits offenen Fenster.

## 5. Tray-Menü

Klicke mit der linken oder rechten Maustaste auf das Symbol von LaunchLeader im Infobereich:

| Eintrag | Wirkung |
|---|---|
| **Hotkey ändern …** | Öffnet ein kleines Fenster für eine neue Tastenkombination, siehe [unten](#6-hotkey-ändern) |
| **Konfiguration neu laden** | Übernimmt Änderungen, die du in der Konfigurationsdatei gemacht hast |
| **Konfiguration öffnen** | Öffnet die Konfigurationsdatei in dem Programm, das für `.json`-Dateien eingestellt ist, sonst im Editor |
| **Beenden** | Beendet LaunchLeader |

## 6. Hotkey ändern

Wähle im Tray-Menü **Hotkey ändern …** und drücke die neue Kombination. Sie ist gespeichert und aktiv, sobald du die Taste loslässt. **Esc** bricht ab.

![Das Fenster zum Ändern des Hotkeys](docs/images/de/hotkey.png)

- Möglich sind `A`–`Z`, `0`–`9`, `F1`–`F24`, Leertaste, Tab und Enter, jeweils zusammen mit mindestens einer der Tasten `Strg`, `Alt`, `Umschalt` und `Win`.
- `Umschalt` allein geht nur zusammen mit einer Funktionstaste. Jede andere Taste würde sonst beim Tippen fehlen.
- Ist die Kombination schon von Windows oder einem anderen Programm belegt, sagt LaunchLeader das. Drücke sie ein zweites Mal, um sie trotzdem zu nehmen, oder drücke eine andere.

## 7. Optionen

Diese Optionen stehen im Abschnitt `settings` der Konfigurationsdatei. Für fehlende Optionen gilt der Standard.

| Option | Standard | Bedeutung |
|---|---|---|
| `hotkey` | `"Alt+Space"` | Tastenkombination, die eine Tastenfolge beginnt |
| `language` | `"auto"` | Sprache des Programms, siehe [unten](#8-sprache) |
| `delay_ms` | `400` | Wie lange es dauert, bis die Übersicht erscheint, in Millisekunden. Bei `0` erscheint sie sofort. |
| `columns` | `4` | Zahl der Spalten, `1` bis `6` |

## 8. Sprache

LaunchLeader ist nicht auf bestimmte Sprachen festgelegt. Deutsch und Englisch sind enthalten, weitere lassen sich ergänzen, ohne das Programm zu ändern.

Mit `"language": "auto"` im Abschnitt `settings` folgt es der Anzeigesprache von Windows; gibt es dafür keine Übersetzung, erscheint alles auf Englisch. Um die Sprache selbst festzulegen, trage ihr Kürzel ein, zum Beispiel `"de"` oder `"en"`, und wähle **Konfiguration neu laden**.

Für eine weitere Sprache legst du ihre beiden Übersetzungsdateien, zum Beispiel `launchleader-fr.mo` und `core-fr.mo`, in einen Ordner `lang` neben `launchleader.exe` und startest neu. Bei `"auto"` wird die Sprache verwendet, wenn sie zu der von Windows passt, sonst trägst du `"language": "fr"` ein. Wie die Dateien entstehen, steht auf der [Projektseite](../README.md#übersetzungen).

Die Namen in der Konfigurationsdatei sind deine eigenen Texte und werden nicht übersetzt. Nur wenn LaunchLeader die Datei zum ersten Mal anlegt, schreibt es sie in der aktuellen Sprache.

## 9. Problemlösung

| Problem | Lösung |
|---|---|
| Nach dem Start scheint nichts zu passieren | LaunchLeader läuft im Hintergrund. Suche das Symbol neben der Uhr, notfalls hinter dem Pfeil `^`, und drücke den Hotkey. |
| „LaunchLeader läuft bereits“ | Das Programm wurde schon gestartet. Benutze den Hotkey oder das Tray-Icon. |
| „Hotkey … ist bereits belegt“ | Ein anderes Programm verwendet dieselbe Kombination. Wähle mit **Hotkey ändern …** eine andere. |
| „Standardwerte werden verwendet“ | Die Konfigurationsdatei enthält einen Fehler, oft ein fehlendes Komma oder einen einzelnen Backslash. Die Meldung nennt die Stelle. Deine Datei bleibt unverändert: Korrigiere sie und wähle **Konfiguration neu laden**. |
| Eine Meldung nennt eine Taste, etwa `s > n` | Dieser Eintrag der Konfigurationsdatei enthält einen Fehler, zum Beispiel weder `exec` noch `children`. Die übrigen funktionieren wie gewohnt. |
| „Start fehlgeschlagen“ | Das Ziel gibt es nicht, oder es lässt sich nicht öffnen. Prüfe den Eintrag in der Konfigurationsdatei. |
| `Alt + Leertaste` öffnet das Fenstermenü nicht mehr | LaunchLeader belegt diese Kombination, solange es läuft. Wähle mit **Hotkey ändern …** eine andere. |
| Du willst die ursprünglichen Tasten zurück | Beende LaunchLeader, benenne `launchleader.json` um oder lösche die Datei und starte das Programm neu. Damit werden auch alle anderen Einstellungen zurückgesetzt. |
