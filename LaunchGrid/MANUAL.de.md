# LaunchGrid – Benutzerhandbuch

[English](MANUAL.md) | Deutsch

Ein kleiner, resident laufender Programmstarter für Windows. Hotkey drücken, Kachel wählen (meist mit **einer** Taste), fertig – ohne Tippen und ohne Suchfeld.

![Overlay mit neun Kacheln](docs/images/de/overlay-dark.png)

## 1. Start und Installation

- `launchgrid.exe` starten. Es gibt nur eine Instanz; ein zweiter Start blendet das Overlay der laufenden Instanz ein oder aus.
- Beim ersten Start entsteht `config.json` in `%APPDATA%\LaunchGrid\` mit Beispielkacheln. Eine ältere `config.json` neben der exe wird dabei einmalig dorthin kopiert.
- LaunchGrid läuft unsichtbar im Hintergrund (ca. 2 MB RAM). Das **Tray-Icon** liegt ggf. unter dem `^` im Infobereich.
- Autostart: in den Einstellungen „Mit Windows starten“ einschalten.

## 2. Öffnen und Schließen

| Aktion | Wirkung |
|---|---|
| **Alt+Space** (Standard) | Overlay öffnen/schließen |
| Maus-Daumentaste (XButton1) | Overlay öffnen/schließen (nur wenn in den Einstellungen aktiviert) |
| **Esc** | Schließen |
| Klick außerhalb des Popups | Schließen |
| Klick auf eine Kachel | Startet die Anwendung, Overlay schließt sich |

Ist der Hotkey von einem anderen Programm belegt (z. B. PowerToys Run auf Alt+Space), fängt LaunchGrid die Kombination selbst ab; das andere Programm erhält sie dann nicht mehr. Nur wenn auch das scheitert, erscheint beim Start eine Warnung. Um den Konflikt zu vermeiden, in den Einstellungen oder in `config.json` einen anderen Hotkey wählen.

## 3. Bedienung per Tastatur

Jede Kachel zeigt oben links ihre **Starttaste**.

| Taste | Wirkung |
|---|---|
| Buchstabentaste der Kachel (z. B. `Q`, `W`, `E` …) | Kachel starten |
| **Umschalt** + Taste | Starten, Overlay bleibt offen (mehrere Programme nacheinander) |
| **Strg** + Taste | Als Administrator starten |
| Pfeiltasten | Fokus bewegen (stoppt am Rand) |
| **Enter** | Fokussierte Kachel starten (Umschalt/Strg wie oben) |
| **Tab** / **Umschalt+Tab** / **Leertaste** | Nächste / vorherige Seite |
| **1** – **4** | Direkt zu Seite 1–4 (nicht im Ziffernblock-Modus, dort sind Ziffern Kacheltasten) |
| **F2** | Einstellungen öffnen |
| **?** oder **F1** | Tastenübersicht ein-/ausblenden (Esc oder Klick schließt sie) |
| **Esc** | Schließen |

![Tastenübersicht](docs/images/de/help.png)

Tastenbelegung je nach Raster (die ersten Spalten der Zeilen):

```
QWERTZ
ASDFGH
YXCVBN
```

![Raster 5×3 mit Starttasten](docs/images/de/grid-5x3.png)

- 3×3: `Q W E / A S D / Y X C`, 4×3: `Q W E R / A S D F / Y X C V` usw.
- **Ziffernblock-Modus** (nur 3×3): `7 8 9 / 4 5 6 / 1 2 3`. Dann gehören die Ziffern den Kacheln; Seiten wechselst du mit Tab/Leertaste.
- Ist „Einzeltasten-Start“ ausgeschaltet, **fokussiert** die Taste nur; gestartet wird mit Enter.

## 4. Bedienung per Maus

| Aktion | Wirkung |
|---|---|
| Darüberfahren | Kachel fokussieren |
| Linksklick | Starten |
| Mittelklick | Starten, Overlay bleibt offen |
| Strg + Klick | Als Administrator starten |
| Mausrad | Seite wechseln |
| Klick auf einen Seitenpunkt (unten) | Direkt zu dieser Seite |
| Lang auf Kachel klicken (Cursor wird zum Verschiebe-Kreuz), dann auf andere Kachel ziehen | Kacheln tauschen (auf eine leere Kachel = verschieben). Beim Ziehen kurz über einem Seitenpunkt verweilen (oder Mausrad) wechselt die Seite, so lässt sich die Kachel auf eine andere Seite legen. |
| Rechtsklick auf Kachel | Menü: *Als Administrator starten*, *Immer als Administrator* (Häkchen: Kachel startet künftig immer mit Admin-Rechten, Schild am Icon), *Kachel schützen* (Häkchen: eine auf die Kachel gezogene Datei ersetzt sie nicht mehr), *Kachel bearbeiten …*, *Kachel leeren*, *Auf Seite verschieben* (erste freie Kachel der Seite), *Einstellungen …* |
| Rechtsklick auf leere Kachel | *Kachel anlegen …*, *Einstellungen …* |

![Kachel beim Verschieben](docs/images/de/move-tile.png)

![Menü einer Kachel](docs/images/de/tile-menu.png)

## 5. Kacheln belegen (Drag & Drop)

Dateien oder Ordner aus dem Explorer auf eine Kachel ziehen (`.exe`, `.lnk`, `.bat`, `.url`, Dokumente, Ordner …). Die Kachel wird sofort gespeichert. Bei einer `.exe` wird der Programmname aus der Datei gelesen (Dateibeschreibung, wie im Task-Manager), sonst der Dateiname verwendet. Bei `.lnk` werden Ziel, Argumente und Arbeitsverzeichnis übernommen. Das Icon wird automatisch in hoher Auflösung geladen.

Während des Ziehens wird die Kachel unter dem Zeiger in der Akzentfarbe hervorgehoben; eine geschützte Kachel zeigt „Geschützt“ und wird nicht ersetzt.

Mehrere Dateien auf einmal: Die erste landet auf der Kachel unter dem Zeiger, die übrigen auf den nächsten freien Kacheln der Seite. Reicht der Platz nicht, ertönt ein Warnton.

**Rückgängig:** **Strg + Z** im Overlay macht die letzte Kachel-Änderung (Ablegen, Tauschen, Bearbeiten, Leeren) rückgängig.

Kacheln, deren Ziel nicht mehr existiert, erscheinen grau mit „!“. Kacheln mit „Als Administrator“ tragen ein kleines Schild am Icon.

![Kachel mit Admin-Schild und Kachel mit fehlendem Ziel](docs/images/de/tile-states.png)

**Kachel bearbeiten:** Rechtsklick → *Kachel bearbeiten …* (oder *Kachel anlegen …* auf einer leeren Kachel) öffnet ein Fenster mit Name, Ziel (Datei, Ordner oder Adresse wie `https://…`; **Durchsuchen …** wählt eine Datei aus), Argumente, Arbeitsverzeichnis und „Als Administrator“. Enter = OK, Esc = Abbrechen; ein leeres Ziel leert die Kachel.

![Kachel-Editor](docs/images/de/tile-editor.png)

Ist die Kachel schon belegt, fragt LaunchGrid vor dem Ersetzen nach.

Hinweis: Läuft der Explorer als Administrator, funktioniert das Ziehen ebenfalls.

## 6. Seiten

Bis zu **4 Seiten** mit je bis zu **15 Kacheln**. Die Punkte unten im Popup zeigen die aktuelle Seite, links daneben steht ihr Name. Seiten anlegen, löschen und umbenennen (auf den Namen klicken und tippen) geht im Einstellungsdialog (siehe 7).

## 7. Einstellungen

Öffnen: Tray-Icon → Rechtsklick → *Einstellungen …*, Rechtsklick auf eine Kachel → *Einstellungen …* oder **F2** im Overlay. Änderungen gelten erst nach **Speichern**; **ESC** verwirft sie.

![Einstellungsdialog](docs/images/de/settings.png)

| Bereich | Option |
|---|---|
| Raster & Geometrie | Matrix-Layout (3×3, 4×3, 5×3, 6×2), Kachelgröße (80–200 px), Abstand (0–32 px) |
| Darstellung & Fokus | Glas-Effekt (halbtransparente Fläche), Beschriftungen einblenden, Starttasten einblenden, Fokus-Glow (zeigt die fokussierte Kachel; ausgeschaltet stattdessen ein Akzentrahmen), Akzentfarbe (Blau, Cyan, Amber, Slate), Sprache (Klick öffnet die Auswahl) |
| Seiten | Seiten anlegen (`+`), löschen (`×`, samt Kacheln) und umbenennen |
| Bedienung & Hotkeys | Globaler Hotkey (Feld anklicken, Kombination drücken; mind. ein Modifier), Einzeltasten-Start, Maus-Daumentaste, Ziffernblock-Tasten, Zuletzt gestartete Kachel vorwählen, Mit Windows starten (Autostart) |

**Sprache:** *Auto* folgt der Anzeigesprache von Windows; gibt es dafür keine Übersetzung, ist die Oberfläche englisch. Mitgeliefert sind Englisch und Deutsch. Die Umstellung gilt sofort nach **Speichern**. Namen von Seiten und Kacheln bleiben dabei unverändert.

Weitere Sprachen lassen sich ergänzen, ohne das Programm zu ändern: eine Übersetzungsdatei wie `launchgrid-fr.mo` in einen Ordner `lang` neben `launchgrid.exe` legen und neu starten. Die Sprache erscheint dann in den Einstellungen. Wie die Datei entsteht, steht in der [README](README.md#translations) (Englisch).

**Standard zurücksetzen** setzt nur die Einstellungen zurück; deine Kacheln bleiben erhalten.

Auf kleinen Bildschirmen oder bei hoher Skalierung wird der Dialog automatisch verkleinert.

Der Hotkey-Aufnehmer erkennt Leertaste, Buchstaben, Ziffern und F1–F12. Kombinationen, die Windows selbst abfängt (z. B. viele mit Win), kommen nicht an – diese trägst du direkt in `config.json` ein.

## 8. Konfigurationsdatei `config.json`

Ort: `%APPDATA%\LaunchGrid\config.json` (Tray → *Konfigurationsdatei öffnen*).

Tray → *Neu laden* liest die geänderte Datei ein, ohne Neustart.

```json
{
  "hotkey": "Alt+Space",
  "open_at_cursor": false,
  "mouse_trigger": false,
  "keys": "qwertz",
  "grid": "3x3",
  "hide_labels": false,
  "hide_keys": false,
  "translucent": true,
  "glow": true,
  "autostart": false,
  "quick_launch": true,
  "remember_last": false,
  "accent": "blue",
  "language": "auto",
  "tile_w": 112, "tile_h": 104, "gap": 10,
  "pages": [
    { "name": "Alltag", "tiles": [
      { "name": "Notepad", "path": "notepad.exe" },
      { "name": "Terminal", "path": "wt.exe", "args": "-d C:\\", "dir": "C:\\", "admin": false },
      {}
    ] }
  ]
}
```

- **hotkey:** Modifier `Alt`, `Ctrl`/`Strg`, `Shift`/`Umschalt`, `Win` plus `Space`, `Tab`, `Enter`, `A`–`Z`, `0`–`9` oder `F1`–`F12`, z. B. `Ctrl+Alt+F9`. Ist die Angabe ungültig, gilt `Win+Space`.
- **mouse_trigger:** `true` aktiviert die Maus-Daumentaste (XButton1) zum Öffnen/Schließen.
- **open_at_cursor:** Overlay erscheint am Mauszeiger statt in der Bildschirmmitte.
- **translucent:** Glas-Effekt: Overlay und Menüs halbtransparent. **glow:** Schein um die fokussierte Kachel. **autostart:** Start mit Windows (Eintrag unter `HKCU\…\Run`; ausgeschaltet wird er nur über den Einstellungsdialog entfernt).
- **remember_last:** `true` wählt beim Öffnen die zuletzt gestartete Kachel vor.
- **language:** `auto` (wie Windows), `en`, `de` oder das Kürzel einer ergänzten Sprache.
- **keys:** `qwertz` oder `numpad`.
- **grid:** `3x3`, `4x3`, `5x3`, `6x2`.
- **tile_w / tile_h:** Kachelgröße, begrenzt auf 80–200; **gap:** Abstand, begrenzt auf 0–32 (Werte außerhalb werden still korrigiert).
- **Kachel:** `name` (Anzeigename), `path` (exe, `.lnk`, `.msc`, Programmname im PATH oder URI wie `ms-settings:`), optional `args`, `dir`, `admin`, `locked` (geschützt). Eine leere Kachel ist `{}`.
- Ist die Datei fehlerhaft, startet LaunchGrid mit Standardwerten und lässt die kaputte Datei zunächst unverändert (Kopie: `config.json.broken`). Repariere sie und lade sie neu, **bevor** du in LaunchGrid etwas änderst: Das nächste Speichern ersetzt sie (vorige Fassung: `config.json.bak`).

## 9. Tray-Menü

Rechtsklick auf das Icon: *Einstellungen …*, *Konfigurationsdatei öffnen*, *Neu laden*, *Dunkles Design*, *Beenden*. Linksklick öffnet das Overlay.

![Tray-Menü](docs/images/de/tray-menu.png)

Die Oberfläche folgt dem Windows-Farbmodus für Apps (*Einstellungen → Personalisierung → Farben*): hell oder dunkel, auch beim Umschalten im laufenden Betrieb. *Dunkles Design* schaltet zum Testen manuell um; das wird nicht gespeichert und beim nächsten Wechsel des Windows-Modus überschrieben.

![Overlay im hellen Modus](docs/images/de/overlay-light.png)

## 10. Fehlersuche

| Problem | Lösung |
|---|---|
| Overlay erscheint nicht | Läuft `launchgrid.exe` (Task-Manager)? Hotkey von anderer App belegt? Anderen Hotkey wählen. |
| Kein Tray-Icon | Unter dem `^` im Infobereich suchen und in die Taskleiste ziehen. |
| Kachel startet nicht | Pfad in `config.json` prüfen (voller Pfad oder im PATH). Eine graue Kachel mit „!“ zeigt, dass das Ziel fehlt. |
| Admin-Start ohne Wirkung | UAC-Abfrage abgelehnt oder hinter einem anderen Fenster. |
| Änderungen in `config.json` fehlen | Tray → *Neu laden*. |

## 11. Bekannte Grenzen

- Kachel-Editor und Dialog sind nicht DPI-nachgeführt, wenn du sie auf einen Monitor mit anderer Skalierung ziehst.
- Der Glas-Effekt verwischt den Hintergrund nicht (kein Blur): Der Windows-10-Blur ignoriert die abgerundete Fensterform und würde die Ecken eckig füllen.
