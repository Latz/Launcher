# LaunchOne

Ein schneller, nativer Programmstarter für Windows ohne Suchfeld und ohne Kachel-Gitter.
Ein Hotkey öffnet **eine einzige Kachel**, **ein Tastendruck** startet das zugehörige Programm,
und eine kurze Animation auf der Kachel bestätigt den Start.

- Nim + Win32 + Direct2D/DirectWrite, keine Frameworks, ca. 440 KB Exe
- Im Hintergrund 0 % CPU und ca. 2–4 MB Arbeitsspeicher (nur das Tray-Icon ist aktiv)
- Per-Monitor-DPI: Kachel, Schrift und Animationen sind auf jedem Bildschirm scharf
- Hell oder dunkel: folgt dem App-Modus von Windows, umschaltbar im Tray-Menü („Heller Modus“)
- Sprache: Englisch (Standard) oder Deutsch, je nach Windows-Anzeigesprache. Texte stehen in
  `src/i18n.nim`, eine neue Sprache ist dort eine zusätzliche Spalte.

## Bedienung

| Aktion | Wirkung |
|---|---|
| `Alt + Leertaste` (einstellbar) | Kachel öffnen bzw. schließen |
| Taste (z. B. `e`) | Programm sofort starten, Kachel blendet aus |
| `Umschalt` + Taste | Starten, Kachel bleibt offen (mehrere Starts hintereinander) |
| `Strg` + Taste | Als Administrator starten |
| `?` oder `F1`/`Tab` gedrückt halten | Übersicht aller belegten Tasten |
| `Esc` oder Klick daneben | Kachel schließen |

Eine unbelegte Taste lässt die Kachel kurz rot wackeln, die Kachel bleibt dabei offen.
Das Programm startet sofort, die Animation läuft parallel.

**Tray-Icon:** Linksklick öffnet die Kachel, Doppelklick öffnet die Einstellungen.
Rechtsklick zeigt ein Menü mit Einstellungen, Konfigurationsdatei öffnen und neu laden, Heller Modus und Beenden.

### Tasten belegen

1. **Einstellungsfenster** (Doppelklick aufs Tray-Icon): Tasten anlegen, ändern und löschen,
   Ziel per „Durchsuchen …“ wählen. Im Tab „Allgemein“ stellst du Hotkey und weitere Optionen ein.
2. **Drag-and-Drop:** Kachel per Hotkey öffnen, eine `.exe` oder `.lnk` aus dem Explorer auf die
   Kachel ziehen und die gewünschte Taste drücken. Ist sie schon belegt, erscheint ein Hinweis.
3. **Von Hand** in der `config.json` (siehe unten), danach im Tray-Menü „Konfiguration neu laden“.

### Animationen

Bei jedem Öffnen wählt die Kachel zufällig eine von sieben Animationen (nie zweimal dieselbe hintereinander):

- **Ripple:** Ein atmender Ring, beim Start Schockwellen bis zum Kachelrand
- **Lissajous:** Eine Oszilloskop-Figur, die beim Start wie eine Saite angezupft wird
- **Partikel:** Schwebende Lichtpunkte, beim Start ein radialer Funkenimpuls
- **Orbit:** Drei gekippte Umlaufbahnen wie ein Atommodell, beim Start weiten sie sich und drehen auf
- **Wirbel:** Drei Spiralarme aus Punkten, die sich beim Start nach außen abwickeln
- **Equalizer:** Neun pulsierende Balken, die beim Start voll ausschlagen
- **Polygone:** Dreieck, Quadrat und Sechseck drehen gegenläufig und fliegen beim Start auseinander

## Konfiguration

Ablageort: `config.json` neben der `launchone.exe` (portabel), sonst
`%APPDATA%\KineticLauncher\config.json`. Fehlt die Datei, wird sie beim ersten Start mit
Standardprogrammen angelegt.

```json
{
  "hotkey": "Alt+Space",
  "theme": "system",
  "case_sensitive": false,
  "open_at_cursor": false,
  "outro_duration_ms": 180,
  "bindings": {
    "e": { "label": "Explorer", "target": "explorer.exe", "args": "" },
    "t": { "label": "Terminal", "target": "wt.exe", "args": "" },
    "1": { "label": "Rechner", "target": "calc.exe", "args": "" }
  }
}
```

| Feld | Bedeutung |
|---|---|
| `hotkey` | Modifier (`Alt`, `Ctrl`/`Strg`, `Shift`, `Win`) plus eine Taste: `A`–`Z`, `0`–`9`, `F1`–`F24`, `Space`, `Tab`, `Enter`. Beispiel: `Ctrl+Alt+Space` |
| `theme` | `system` (folgt Windows), `dark` oder `light`; das Tray-Menü setzt `dark`/`light` |
| `case_sensitive` | `true`: `t` und `T` können verschiedene Programme starten |
| `open_at_cursor` | `true`: Kachel am Mauszeiger statt in der Bildschirmmitte |
| `outro_duration_ms` | Dauer der Ausklang-Animation (60–2000 ms) |
| `bindings` | Taste (genau ein Zeichen, auch `ä`, `#` …; `?` ist reserviert) → Eintrag |
| `target` | Programmname, voller Pfad, `.lnk`, Ordner oder URI (`ms-settings:`); `%VAR%` wird ersetzt |
| `label`, `args` | Optional: Name und Startargumente |

Fehler in der Datei meldet das Tray-Icon. In diesem Fall bleibt die bisherige Konfiguration aktiv.

## Bauen und testen

Voraussetzungen: [Nim](https://nim-lang.org) ≥ 2.0 mit MinGW, Paket `winim` (`nimble install winim`).

```sh
nimble build        # launchone.exe (Release, für Größe optimiert)
nimble test         # 69 Tests: Konfiguration, Textfelder, Animation, Shell, Direct2D-Rendering
nimble icon         # App-Icon neu erzeugen (braucht Python + Pillow und windres)
```

Die Render- und Shell-Tests nutzen echte Windows-APIs und laufen nur unter Windows.

## Projektstruktur

```
src/
  launchone.nim   Einstieg: Fenster, Tray, Hotkey, Tastenauswertung, Drag-and-Drop
  stage.nim       Kachel: Animations-Zustände, Zeichnen der sieben Animationen
  settings.nim    Einstellungsfenster (Acrylic, selbst gezeichnete Steuerelemente)
  config.nim      config.json lesen, prüfen und schreiben, Hotkey-Parser, Tastensuche
  shell.nim       Programmstart im Hintergrund-Thread, Pfad- und .lnk-Auflösung, Icons
  d2d.nim         Minimale Direct2D-/DirectWrite-Anbindung (winim enthält keine)
  textedit.nim    Logik der Textfelder
  anim.nim        Animations- und Layout-Mathematik
  i18n.nim        Übersetzungen (Englisch, Deutsch) und Spracherkennung
tests/            Unit- und Rendertests
res/, tools/      App-Icon und Generator-Skript
```

## Bekannte Einschränkungen

- **Hotkey bereits belegt:** Ist der Hotkey schon von einem anderen Programm belegt, meldet das
  Tray-Icon das. Dann in den Einstellungen einen anderen wählen.
- **Drag-and-Drop:** Funktioniert nur, wenn die Kachel *während* des Ziehens per Hotkey geöffnet
  wird. Ein Klick in den Explorer schließt sie.
- **Einstellungsfenster:** keine IME-Eingabe (z. B. Japanisch). Schließen ohne Speichern verwirft
  Änderungen ohne Nachfrage.
- **Icons:** Sie werden in der Größe für die System-DPI geladen. Auf Monitoren mit anderer
  Skalierung werden sie skaliert.
- **Übersicht (`?`/`F1`):** Ab etwa 48 Belegungen wird sie eng.
