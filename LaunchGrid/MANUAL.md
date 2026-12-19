# LaunchGrid – Benutzerhandbuch

Ein kleiner, resident laufender Programmstarter für Windows. Hotkey drücken, Kachel wählen (meist mit **einer** Taste), fertig – ohne Tippen und ohne Suchfeld.

## 1. Start und Installation

- `launchgrid.exe` starten. Es gibt nur eine Instanz; ein zweiter Start tut nichts.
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

Ist der Hotkey von einem anderen Programm belegt (z. B. PowerToys Run auf Alt+Space), erscheint beim Start eine Warnung. Dann in den Einstellungen oder in `config.json` einen anderen Hotkey wählen.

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

Tastenbelegung je nach Raster (die ersten Spalten der Zeilen):

```
QWERTZ
ASDFGH
YXCVBN
```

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
| Rechtsklick auf Kachel | Menü: *Als Administrator starten*, *Immer als Administrator* (Häkchen: Kachel startet künftig immer mit Admin-Rechten, Schild am Icon), *Kachel schützen* (Häkchen: eine auf die Kachel gezogene Datei ersetzt sie nicht mehr), *Kachel bearbeiten …*, *Kachel leeren*, *Auf Seite verschieben* (erste freie Kachel der Seite), *Konfiguration …* (Einstellungen) |
| Rechtsklick auf leere Kachel | *Kachel anlegen …*, *Konfiguration …* |

## 5. Kacheln belegen (Drag & Drop)

Dateien oder Ordner aus dem Explorer auf eine Kachel ziehen (`.exe`, `.lnk`, `.bat`, `.url`, Dokumente, Ordner …). Die Kachel wird sofort gespeichert. Bei einer `.exe` wird der Programmname aus der Datei gelesen (Dateibeschreibung, wie im Task-Manager), sonst der Dateiname verwendet. Bei `.lnk` werden Ziel, Argumente und Arbeitsverzeichnis übernommen. Das Icon wird automatisch in hoher Auflösung geladen.

Während des Ziehens wird die Kachel unter dem Zeiger in der Akzentfarbe hervorgehoben; eine geschützte Kachel zeigt „Geschützt“ und wird nicht ersetzt.

Mehrere Dateien auf einmal: Die erste landet auf der Kachel unter dem Zeiger, die übrigen auf den nächsten freien Kacheln der Seite. Reicht der Platz nicht, ertönt ein Warnton.

**Rückgängig:** **Strg + Z** im Overlay macht die letzte Kachel-Änderung (Ablegen, Tauschen, Bearbeiten, Leeren) rückgängig.

Kacheln, deren Ziel nicht mehr existiert, erscheinen grau mit „!“. Kacheln mit „Als Administrator“ tragen ein kleines Schild am Icon.

**Kachel bearbeiten:** Rechtsklick → *Kachel bearbeiten …* (oder *Kachel anlegen …* auf einer leeren Kachel) öffnet ein Fenster mit Name, Ziel (Datei, Ordner oder Adresse wie `https://…`; **Durchsuchen …** wählt eine Datei aus), Argumente, Arbeitsverzeichnis und „Als Administrator“. Enter = OK, Esc = Abbrechen; ein leeres Ziel leert die Kachel.

Ist die Kachel schon belegt, fragt LaunchGrid vor dem Ersetzen nach.

Hinweis: Läuft der Explorer als Administrator, funktioniert das Ziehen ebenfalls.

## 6. Seiten

Bis zu **4 Seiten** mit je bis zu **15 Kacheln**. Die Punkte unten im Popup zeigen die aktuelle Seite, links daneben steht ihr Name. Seiten anlegen, löschen und umbenennen (auf den Namen klicken und tippen) geht im Einstellungsdialog (siehe 7).

## 7. Einstellungen

Öffnen: Tray-Icon → Rechtsklick → *Einstellungen …*, Rechtsklick auf eine Kachel → *Konfiguration …* oder **F2** im Overlay. Änderungen gelten erst nach **Speichern**; **ESC** verwirft sie.

| Bereich | Option |
|---|---|
| Raster & Geometrie | Matrix-Layout (3×3, 4×3, 5×3, 6×2), Kachelgröße (80–200 px), Abstand (0–32 px) |
| Darstellung & Fokus | Glas-Effekt (halbtransparente Fläche), Beschriftungen einblenden, Starttasten einblenden, Fokus-Glow (zeigt die fokussierte Kachel; ausgeschaltet stattdessen ein Akzentrahmen), Akzentfarbe (Blau, Cyan, Amber, Slate) |
| Bedienung & Hotkeys | Globaler Hotkey (Feld anklicken, Kombination drücken; mind. ein Modifier), Einzeltasten-Start, Maus-Daumentaste, Ziffernblock-Tasten, Mit Windows starten (Autostart) |

**Standard zurücksetzen** setzt nur die Einstellungen zurück; deine Kacheln bleiben erhalten.

Auf kleinen Bildschirmen oder bei hoher Skalierung wird der Dialog automatisch verkleinert.

Der Hotkey-Aufnehmer erkennt Leertaste, Buchstaben, Ziffern und F1–F12. Kombinationen, die Windows selbst abfängt (z. B. viele mit Win), kommen nicht an – diese trägst du direkt in `config.json` ein.

## 8. Konfigurationsdatei `config.json`

Ort: `%APPDATA%\LaunchGrid\config.json` (Tray → *Konfigurationsdatei öffnen*).

*Neu laden* im Tray-Menü liest sie ein, ohne Neustart.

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
  "skin": "Klassisch",
  "accent": "blue",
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

- **hotkey:** Modifier `Alt`, `Ctrl`/`Strg`, `Shift`/`Umschalt`, `Win` plus `Space`, `A`–`Z`, `0`–`9` oder `F1`–`F12`, z. B. `Ctrl+Alt+F9`.
- **mouse_trigger:** `true` aktiviert die Maus-Daumentaste (XButton1) zum Öffnen/Schließen.
- **open_at_cursor:** Overlay erscheint am Mauszeiger statt in der Bildschirmmitte.
- **translucent:** Glas-Effekt: Overlay und Menüs halbtransparent. **glow:** Schein um die fokussierte Kachel. **autostart:** Start mit Windows (Eintrag unter `HKCU\…\Run`; ausgeschaltet wird er nur über den Einstellungsdialog entfernt).
- **skin:** Name des Skins, siehe Abschnitt 9.
- **keys:** `qwertz` oder `numpad`.
- **grid:** `3x3`, `4x3`, `5x3`, `6x2`.
- **tile_w / tile_h:** Kachelgröße, begrenzt auf 80–200; **gap:** Abstand, begrenzt auf 0–32 (Werte außerhalb werden still korrigiert).
- **Kachel:** `name` (Anzeigename), `path` (exe, `.lnk`, `.msc`, Programmname im PATH oder URI wie `ms-settings:`), optional `args`, `dir`, `admin`, `locked` (geschützt). Eine leere Kachel ist `{}`.
- Ist die Datei fehlerhaft, startet LaunchGrid mit Standardwerten und überschreibt die kaputte Datei **nicht**, damit du sie reparieren kannst.

## 9. Skins

Ein Skin bestimmt Farben, Schrift, Rahmen und Effekte. Du wechselst ihn im Tray-Menü unter *Skin*. Eingebaut sind `Klassisch` (Standard), `2044` mit Neonrahmen und Funken beim Start, `LCARS` im Stil der Star-Trek-Konsolen und `Blade Runner` mit bernsteinfarbenen Bildröhren in einer Metallkonsole:

![Skin 2044](../docs/screenshots/launchgrid-2044.png)

![Skin LCARS](../docs/screenshots/launchgrid-lcars.png)

![Skin Blade Runner](../docs/screenshots/launchgrid-blade-runner.png)

Bei `LCARS` stehen die Seiten links in der Leiste; ein Klick darauf wechselt die Seite. `LCARS` und `Blade Runner` sehen im hellen und dunklen Modus gleich aus.

Raster, Kachelgröße, Abstand, Glas-Effekt, Fokus-Glow und Beschriftungen stellst du weiterhin in den Einstellungen ein. Auch die Akzentfarbe bleibt wählbar, der Skin legt nur die Farbtöne dazu fest.

**Eigenen Skin anlegen:**

1. Tray → *Skin* → *Skin-Ordner öffnen* (`%APPDATA%\LaunchGrid\skins`). Ist der Ordner leer, legt LaunchGrid `Mein Skin.json` als Vorlage hinein.
2. Datei bearbeiten oder unter anderem Namen kopieren. Der Dateiname ist der Name des Skins.
3. Den Skin im Tray-Menü wählen. Spätere Änderungen gelten beim nächsten Öffnen.

Du gibst nur an, was anders sein soll. Alles andere kommt aus `Klassisch`:

```json
{
  "dark": { "blue": "#FF4D6D", "edge1": "#FF4D6D" },
  "frame": { "margin": 12, "corner": 20, "cut": true, "shadow": false },
  "effects": { "neon": true }
}
```

| Feld | Bedeutung |
|---|---|
| `font`, `condensed` | Schriftart; `true` wählt ihren schmalen Schnitt, falls vorhanden |
| `dark`, `light` | Farben je Modus als `#RRGGBB` (nächste Tabelle) |
| `frame.margin` | Platz für das Leuchten außerhalb des Rahmens, 0–24 |
| `frame.corner` | Eckenradius bzw. Länge der Abschrägung, 0–40 |
| `frame.cut`, `frame.notch` | abgeschrägte statt runder Ecken; Einrückung der Seitenmitten dabei, 0–10 |
| `frame.shadow` | weicher Schatten hinter dem Overlay |
| `frame.rail` | Seitenleiste mit den Seiten, dazu Kopf- und Fußbalken in `edge1` bis `edge3` |
| `frame.console`, `frame.subtitle` | Metallplatten mit Kopf- und Fußzeile, Kacheln als Bildröhren (hervorgehoben in `hover`); Text der Kopfzeile vor dem Hotkey |
| `tiles.radius`, `tiles.opacity`, `tiles.border` | Eckenradius 0–40, Deckkraft 0–1 und feiner Rand der Kacheln |
| `tiles.colors`, `tiles.text` | Liste von Farben, die reihum für die Kacheln gelten (statt `tile`); Textfarbe darauf (mit `frame.console`: auf der hervorgehobenen Kachel) |
| `tiles.icon_tint` | zeichnet alle Icons einfarbig in diesem Ton |
| `effects` | `true`/`false` für `neon` (leuchtender Rahmen), `lines` (Hintergrundraster), `core` (Lichtkern), `title` (Schriftzug), `brackets` (Starttaste als `[Q]`), `sparks` (Funken beim Start) |

| Farbe | Verwendung |
|---|---|
| `bg`, `glass1`, `glass2` | Fläche des Overlays; mit `glass1`/`glass2` als Verlauf (`frame.console`: Metall) |
| `tile`, `hover` | Kachel, hervorgehobene Kachel |
| `text`, `muted` | Text, Nebentext |
| `edge1`, `edge2`, `edge3` | Verlauf des Neonrahmens; mit `frame.rail` Balken und Farbfelder |
| `blue`, `cyan`, `amber`, `slate` | Farbtöne der Einstellung „Akzentfarbe“ |
| `menu`, `dialog`, `row` | Fläche von Menüs und Dialogen, Zeilen und Textfelder |
| `raised`, `high` | Knöpfe in Dialogen, normal und unter der Maus |
| `control`, `control_hover`, `on_control` | Schalter und Hauptknopf, unter der Maus, Text darauf |

Ist ein Skin fehlerhaft oder fehlt er, meldet LaunchGrid das am Tray-Icon und zeigt `Klassisch`. Deine Datei bleibt unverändert.

## 10. Tray-Menü

Rechtsklick auf das Icon: *Einstellungen …*, *Konfigurationsdatei öffnen*, *Neu laden*, *Dunkles Design*, *Skin*, *Beenden*.

Die Oberfläche folgt dem Windows-Farbmodus für Apps (*Einstellungen → Personalisierung → Farben*): hell oder dunkel, auch beim Umschalten im laufenden Betrieb. *Dunkles Design* schaltet zum Testen manuell um; das wird nicht gespeichert und beim nächsten Wechsel des Windows-Modus überschrieben.

## 11. Fehlersuche

| Problem | Lösung |
|---|---|
| Overlay erscheint nicht | Läuft `launchgrid.exe` (Task-Manager)? Hotkey von anderer App belegt? Anderen Hotkey wählen. |
| Kein Tray-Icon | Unter dem `^` im Infobereich suchen und in die Taskleiste ziehen. |
| Kachel startet nicht | Pfad in `config.json` prüfen (voller Pfad oder im PATH). Eine graue Kachel mit „!“ zeigt, dass das Ziel fehlt. |
| Admin-Start ohne Wirkung | UAC-Abfrage abgelehnt oder hinter einem anderen Fenster. |
| Änderungen in `config.json` fehlen | Tray → *Neu laden*. |

## 12. Bekannte Grenzen

- Kachel-Editor und Dialog sind nicht DPI-nachgeführt, wenn du sie auf einen Monitor mit anderer Skalierung ziehst.
- Der Glas-Effekt verwischt den Hintergrund nicht (kein Blur): Der Windows-10-Blur ignoriert die abgerundete Fensterform und würde die Ecken eckig füllen.
