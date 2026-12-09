# Spatial Launcher – Benutzerhandbuch

Ein kleiner, resident laufender Programmstarter für Windows. Hotkey drücken, Kachel wählen (meist mit **einer** Taste), fertig – ohne Tippen und ohne Suchfeld.

## 1. Start und Installation

- `launcher.exe` starten. Es gibt nur eine Instanz; ein zweiter Start tut nichts.
- Beim ersten Start entsteht `config.json` **neben der exe** mit Beispielkacheln.
- Der Launcher läuft unsichtbar im Hintergrund (ca. 2 MB RAM). Das **Tray-Icon** liegt ggf. unter dem `^` im Infobereich.
- Autostart: Verknüpfung auf `launcher.exe` in `shell:startup` legen.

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
| Kachel auf andere Kachel ziehen | Kacheln tauschen (auf eine leere Kachel = verschieben) |
| Rechtsklick auf Kachel | Menü: *Als Administrator starten*, *Dateipfad im Explorer öffnen*, *Kachel bearbeiten …*, *Kachel leeren* |
| Rechtsklick auf leere Kachel | *Kachel anlegen …* |

## 5. Kacheln belegen (Drag & Drop)

Dateien oder Ordner aus dem Explorer auf eine Kachel ziehen (`.exe`, `.lnk`, `.bat`, `.url`, Dokumente, Ordner …). Die Kachel wird sofort gespeichert. Bei `.lnk` werden Ziel, Argumente und Arbeitsverzeichnis übernommen. Das Icon wird automatisch in hoher Auflösung geladen.

**Kachel bearbeiten:** Rechtsklick → *Kachel bearbeiten …* (oder *Kachel anlegen …* auf einer leeren Kachel) öffnet ein Fenster mit Name, Ziel (Datei, Ordner oder Adresse wie `https://…`; **Durchsuchen …** wählt eine Datei aus), Argumente, Arbeitsverzeichnis und „Als Administrator“. Enter = OK, Esc = Abbrechen; ein leeres Ziel leert die Kachel.

Hinweis: Läuft der Explorer als Administrator, funktioniert das Ziehen ebenfalls.

## 6. Seiten

Bis zu **4 Seiten** mit je bis zu **15 Kacheln**. Die Punkte unten im Popup zeigen die aktuelle Seite, links daneben steht ihr Name. Namen und Inhalte der Seiten pflegst du in `config.json` (siehe 8).

## 7. Einstellungen

Öffnen: Tray-Icon → Rechtsklick → *Einstellungen …* oder **F2** im Overlay. Änderungen gelten erst nach **Speichern**; **ESC** verwirft sie.

| Bereich | Option |
|---|---|
| Raster & Geometrie | Matrix-Layout (3×3, 4×3, 5×3, 6×2), Kachelgröße (80–200 px), Abstand (0–32 px) |
| Darstellung & Fokus | Glas-Effekt (Blur), Beschriftungen einblenden, Starttasten einblenden, Fokus-Glow, Akzentfarbe (Blau, Cyan, Amber, Slate) |
| Bedienung & Hotkeys | Globaler Hotkey (Feld anklicken, Kombination drücken; mind. ein Modifier), Einzeltasten-Start, Maus-Daumentaste, Ziffernblock-Tasten, Mit Windows starten (Autostart) |

**Standard zurücksetzen** setzt nur die Einstellungen zurück; deine Kacheln bleiben erhalten.

Auf kleinen Bildschirmen oder bei hoher Skalierung wird der Dialog automatisch verkleinert.

Der Hotkey-Aufnehmer erkennt Leertaste, Buchstaben, Ziffern und F1–F12. Kombinationen, die Windows selbst abfängt (z. B. viele mit Win), kommen nicht an – diese trägst du direkt in `config.json` ein.

## 8. Konfigurationsdatei `config.json`

Liegt neben der exe. Tray → *Konfigurationsdatei öffnen* öffnet sie, *Neu laden* liest sie ein, ohne Neustart.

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
- **translucent:** Glas-Effekt (Blur) hinter dem Popup. **glow:** Schein um die fokussierte Kachel. **autostart:** Start mit Windows (Eintrag unter `HKCU\…\Run`; ausgeschaltet wird er nur über den Einstellungsdialog entfernt).
- **keys:** `qwertz` oder `numpad`.
- **grid:** `3x3`, `4x3`, `5x3`, `6x2`.
- **tile_w / tile_h:** Kachelgröße, begrenzt auf 80–200; **gap:** Abstand, begrenzt auf 0–32 (Werte außerhalb werden still korrigiert).
- **Kachel:** `name` (Anzeigename), `path` (exe, `.lnk`, `.msc`, Programmname im PATH oder URI wie `ms-settings:`), optional `args`, `dir`, `admin`. Eine leere Kachel ist `{}`.
- Ist die Datei fehlerhaft, startet der Launcher mit Standardwerten und überschreibt die kaputte Datei **nicht**, damit du sie reparieren kannst.

## 9. Tray-Menü

Rechtsklick auf das Icon: *Einstellungen …*, *Konfigurationsdatei öffnen*, *Neu laden*, *Beenden*.

## 10. Fehlersuche

| Problem | Lösung |
|---|---|
| Overlay erscheint nicht | Läuft `launcher.exe` (Task-Manager)? Hotkey von anderer App belegt? Anderen Hotkey wählen. |
| Kein Tray-Icon | Unter dem `^` im Infobereich suchen und in die Taskleiste ziehen. |
| Kachel startet nicht | Pfad in `config.json` prüfen (voller Pfad oder im PATH). Rechtsklick → *Dateipfad im Explorer öffnen* zeigt, ob er existiert. |
| Admin-Start ohne Wirkung | UAC-Abfrage abgelehnt oder hinter einem anderen Fenster. |
| Änderungen in `config.json` fehlen | Tray → *Neu laden*. |

## 11. Bekannte Grenzen

- Der Blur nutzt eine undokumentierte Windows-Schnittstelle; sollte er nach einem Windows-Update ausfallen, den Glas-Effekt ausschalten.
- Kachel-Editor und Dialog sind nicht DPI-nachgeführt, wenn du sie auf einen Monitor mit anderer Skalierung ziehst.
