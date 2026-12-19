# LaunchOne – Benutzerhandbuch

LaunchOne startet Programme mit zwei Tastendrücken: Ein Hotkey öffnet eine Kachel, eine einzelne
Taste startet das Programm, das du dieser Taste zugewiesen hast. Es gibt kein Suchfeld und keine
Liste. Du merkst dir einfach „`e` = Explorer, `t` = Terminal“.

## Inhalt

1. [Installation](#1-installation)
2. [Erste Schritte](#2-erste-schritte)
3. [Programme starten](#3-programme-starten)
4. [Tasten belegen](#4-tasten-belegen)
5. [Das Einstellungsfenster](#5-das-einstellungsfenster)
6. [Das Tray-Icon](#6-das-tray-icon)
7. [Aussehen und Sprache](#7-aussehen-und-sprache)
8. [Die Konfigurationsdatei](#8-die-konfigurationsdatei)
9. [Animationen](#9-animationen)
10. [Mit Windows starten](#10-mit-windows-starten)
11. [Problemlösung](#11-problemlösung)
12. [Deinstallieren](#12-deinstallieren)

---

## 1. Installation

LaunchOne braucht kein Installationsprogramm. Es ist eine einzige Datei, `launchone.exe`.

1. Lege `launchone.exe` in einen beliebigen Ordner, zum Beispiel `C:\Tools\LaunchOne\`.
2. Starte sie per Doppelklick.

Voraussetzung ist Windows 10 oder 11.

**Portabel oder installiert:** Liegt neben der `launchone.exe` eine Datei `config.json`, verwendet
LaunchOne diese. Das eignet sich für einen USB-Stick. Andernfalls legt LaunchOne seine Einstellungen
unter `%APPDATA%\KineticLauncher\config.json` ab.

## 2. Erste Schritte

Nach dem Start erscheint kein Fenster, nur ein Symbol im Infobereich der Taskleiste (Tray) neben der
Uhr. Ist es nicht zu sehen, liegt es eventuell hinter dem kleinen Pfeil `^`.

1. Drücke **`Alt + Leertaste`**. In der Bildschirmmitte erscheint die Kachel.
2. Drücke **`?`**. Die Kachel zeigt, welche Tasten belegt sind.
   Links und rechts daneben stehen die ersten neun Belegungen als Karten; weitere zeigt nur die Übersicht.
3. Drücke **`n`**. Der Editor (Notepad) startet, und die Kachel blendet sich aus.

Beim ersten Start sind diese Tasten vorbelegt:

| Taste | Programm |
|---|---|
| `e` | Explorer |
| `t` | Windows Terminal |
| `c` | Eingabeaufforderung |
| `p` | PowerShell |
| `n` | Editor (Notepad) |
| `s` | Windows-Einstellungen |
| `1` | Rechner |

Alle Belegungen kannst du ändern, löschen oder ergänzen, siehe [Tasten belegen](#4-tasten-belegen).

<p align="center">
  <img src="images/tile-sunflower-dark.png" width="400" alt="Die Kachel wartet auf eine Taste">
  <img src="images/tile-overview-dark.png" width="400" alt="Übersicht nach Druck auf ?">
  <img src="images/tile-launch-dark.png" width="400" alt="Bestätigung nach dem Start">
</p>

## 3. Programme starten

| Tasten | Wirkung |
|---|---|
| `Alt + Leertaste` | Kachel öffnen; nochmal drücken schließt sie |
| eine belegte Taste | Programm starten, Kachel blendet aus |
| `Umschalt` + Taste | Programm starten, **Kachel bleibt offen**, z. B. für mehrere Programme hintereinander |
| `Strg` + Taste | Programm **als Administrator** starten (mit Windows-Rückfrage) |
| `Strg` + `Umschalt` + Taste | **neue Instanz** starten, auch wenn die Taste sonst ein laufendes Fenster nach vorn holt |
| `?` | Übersicht aller Belegungen ein- und ausblenden |
| `F1` oder `Tab` gedrückt halten | Übersicht, solange die Taste gedrückt ist |
| `Esc` oder Klick neben die Kachel | Kachel schließen |

- Das Programm startet sofort. Die Animation auf der Kachel ist nur die Bestätigung und bremst nichts aus.
- Drückst du eine **unbelegte Taste**, wackelt die Kachel kurz rot und bleibt offen.
- Die Kachel öffnet sich auf dem Bildschirm, auf dem gerade der Mauszeiger ist.
- **AltGr** zählt nicht als `Strg`. Zeichen wie `@` oder `€` lassen sich also normal belegen.

## 4. Tasten belegen

Es gibt drei Wege.

### a) Per Drag-and-Drop (am schnellsten)

1. Öffne mit `Alt + Leertaste` die Kachel.
2. Ziehe eine `.exe` oder eine Verknüpfung (`.lnk`) aus dem Explorer, vom Desktop oder aus dem
   Startmenü auf die Kachel.
3. Die Kachel zeigt Icon und Namen des Programms und fragt nach der Taste.
4. Drücke die gewünschte Taste. Fertig.

Ist die Taste schon belegt, erscheint ein Hinweis, und du kannst eine andere Taste wählen.
`Esc` bricht ab.

> **Tipp:** Öffne die Kachel, *bevor* du mit dem Ziehen beginnst. Während du eine Datei
> ziehst, bleibt die Kachel offen.

### b) Im Einstellungsfenster

Doppelklicke auf das Tray-Icon, siehe [Das Einstellungsfenster](#5-das-einstellungsfenster).
Hier kannst du alles bearbeiten, auch Argumente, Ordner und Web-Adressen.

### c) Direkt in der Datei

Wähle im Tray-Menü „Konfiguration öffnen“, bearbeite die Datei und speichere sie. Beim nächsten
Öffnen der Kachel lädt LaunchOne die Änderung von selbst; „Konfiguration neu laden“ im Tray-Menü
geht auch. Das Format ist unter
[Die Konfigurationsdatei](#8-die-konfigurationsdatei) beschrieben.

### Was kann eine Taste starten?

| Ziel | Beispiel |
|---|---|
| Programm im Suchpfad | `notepad.exe`, `wt.exe`, `mspaint` |
| Programm mit vollem Pfad | `C:\Program Files\Mozilla Firefox\firefox.exe` |
| Verknüpfung | `C:\Users\me\Desktop\Spiel.lnk` |
| Ordner | `C:\Users\me\Downloads` |
| Datei (öffnet im zugehörigen Programm) | `D:\Notizen\todo.txt` |
| Web-Adresse | `https://github.com` |
| Windows-Adresse | `ms-settings:`, `ms-settings:display` |
| mit Umgebungsvariablen | `%USERPROFILE%\Documents` |

**Argumente** werden an das Programm übergeben, zum Beispiel `--new-window` für einen Browser oder
`-d C:\Projekte` für das Windows Terminal.

**Tasten** sind genau ein Zeichen: Buchstaben, Ziffern, Umlaute und Satzzeichen (`#`, `.`, `ß` …).
`?` ist für die Übersicht reserviert.

## 5. Das Einstellungsfenster

Du öffnest es mit einem Doppelklick auf das Tray-Icon oder über Rechtsklick → „Einstellungen …“.

### Tab „Tasten“

- Links stehen alle belegten Tasten. Ein Klick wählt eine aus.
- Rechts bearbeitest du die ausgewählte Taste:
  - **Taste:** das Zeichen, das startet
  - **Bezeichnung:** Name für Kachel und Übersicht. Bleibt sie leer, wird der Dateiname verwendet.
  - **Ziel:** Programm, Datei, Ordner oder Adresse. Mit **„Durchsuchen …“** wählst du eine Datei aus.
  - **Argumente:** optional
  - **Laufendes Fenster nach vorn holen statt neu starten:** Läuft das Programm schon, holt die Taste
    sein Fenster nach vorn, statt eine zweite Instanz zu öffnen (`focus_or_launch`, siehe
    [Kapitel 8](#8-die-konfigurationsdatei)). Bei Makros fehlt der Schalter, dort gilt er je Schritt in der Datei.
- **„+ Neue Taste“** legt einen leeren Eintrag an.
- **„Taste löschen“** entfernt die ausgewählte Taste nach einer Rückfrage.

<p align="center"><img src="images/settings-keys-dark.png" width="600" alt="Tab Tasten im Einstellungsfenster"></p>

### Tab „Allgemein“

- **Hotkey zum Öffnen:** Klicke darauf und drücke die neue Kombination. Erlaubt sind mindestens eine
  der Tasten `Strg`, `Alt`, `Umschalt` oder `Win` plus `A`–`Z`, `0`–`9`, `F1`–`F24`, Leertaste, Tab
  oder Enter. `Esc` bricht ab.
- **Groß-/Kleinschreibung unterscheiden:** Ist das eingeschaltet, können `t` und `T` verschiedene
  Programme starten. Dann startet `Umschalt + t` das Programm von `T`, und die Kachel bleibt dabei
  *nicht* offen.
- **Am Mauszeiger öffnen:** Die Kachel erscheint unter dem Mauszeiger statt in der Bildschirmmitte.
- **Ausklingdauer nach dem Start:** Wie lange die Start-Animation noch zu sehen ist, von 60 bis 2000 ms.

<p align="center"><img src="images/settings-general-light.png" width="600" alt="Tab Allgemein im Einstellungsfenster, heller Modus"></p>

**Speichern** übernimmt alles sofort. **Abbrechen**, `Esc` oder das Schließen des Fensters verwirft die
Änderungen; gibt es ungespeicherte, fragt LaunchOne vorher nach. Ist eine Eingabe ungültig, etwa eine doppelt belegte Taste oder ein
fehlendes Ziel, zeigt das Fenster eine Meldung und bleibt offen.

## 6. Das Tray-Icon

| Aktion | Wirkung |
|---|---|
| Linksklick | Kachel öffnen, auch wenn der Hotkey nicht verfügbar ist |
| Doppelklick | Einstellungen öffnen |
| Rechtsklick | Menü |

Das Menü enthält:

- **Einstellungen …**
- **Konfiguration öffnen:** öffnet die `config.json` im Editor
- **Konfiguration neu laden:** übernimmt Änderungen, die du von Hand an der Datei gemacht hast
- **Heller Modus:** wechselt zwischen hell und dunkel
- **Beenden**

Meldungen erscheinen als Sprechblase am Tray-Icon, zum Beispiel „Hotkey belegt“, „Start
fehlgeschlagen“ oder „config.json fehlerhaft“.

## 7. Aussehen und Sprache

- **Hell oder dunkel:** Anfangs folgt LaunchOne dem App-Modus von Windows (Einstellungen →
  Personalisierung → Farben) und wechselt sofort mit, wenn du ihn änderst. Über „Heller Modus“ im
  Tray-Menü legst du die Darstellung fest. Danach folgt LaunchOne Windows nicht mehr. Zurück zum
  Automatikbetrieb geht es mit `"theme": "system"` in der Konfigurationsdatei.
- **Sprache:** Deutsch, wenn die Windows-Anzeigesprache Deutsch ist, sonst Englisch.

<p align="center">
  <img src="images/tile-cube-dark.png" width="400" alt="Dunkler Modus">
  <img src="images/tile-cube-light.png" width="400" alt="Heller Modus">
</p>

### Skins

Ein Skin bestimmt Farben, Schrift, Form und Anordnung. Du wechselst ihn im Tray-Menü unter **Skin**.
Eingebaut sind `2044` (Standard), `Klassisch` mit einer schlichten Kachel ohne Karten, `LCARS` im Stil der
Star-Trek-Konsolen und `Blade Runner` mit bernsteinfarbener Bildröhre in einer Metallkonsole. `LCARS` und
`Blade Runner` sehen im hellen und dunklen Modus gleich aus.

<p align="center"><img src="images/skin-klassisch-dark.png" width="228" alt="Skin Klassisch"></p>

**Eigenen Skin anlegen:**

1. Wähle im Tray-Menü **Skin → Skin-Ordner öffnen**. Ist der Ordner leer, legt LaunchOne dort
   `Mein Skin.json` als Vorlage ab. Der Ordner `skins` liegt neben der `config.json`.
2. Bearbeite die Datei oder kopiere sie unter anderem Namen. Der Dateiname ist der Name des Skins.
3. Wähle den Skin im Tray-Menü aus. Spätere Änderungen gelten beim nächsten Öffnen der Kachel.

Du musst nur angeben, was anders sein soll. Alles andere kommt aus `2044`:

```json
{
  "dark": { "accent": "#FF4D6D", "edge1": "#FF4D6D" },
  "tile": { "radius": 30 },
  "effects": { "arcs": false }
}
```

| Feld | Bedeutung |
|---|---|
| `font`, `condensed` | Schriftart; `true` wählt ihren schmalen Schnitt, falls vorhanden |
| `dark`, `light` | Farben je Modus als `#RRGGBB`: `bg` (Fläche), `fg` (Text), `sub` (Nebentext), `accent`, `on_accent` (Text auf Akzent), `edge1`–`edge3` (Verlauf des Rahmens), `glass1`, `glass2` (Verlauf der Kachel) |
| `tile.scale` | Größe der Kachel, 0.6–2 (1 = 240 Pixel bei 100 %) |
| `tile.radius` | abgerundetes Quadrat mit diesem Eckenradius, 0–118 |
| `tile.outline` | eigener Umriss: 3–64 Punkte `[x, y]` auf einem Raster von 0 bis 240; hat Vorrang vor `radius` |
| `tile.rail` | Seitenleiste mit Kopf- und Fußbalken (Farben: `edge1`–`edge3`) |
| `tile.console` | Metallplatten (`glass1`/`glass2`) mit Bildröhre; `tile.subtitle` ist die zweite Kopfzeile |
| `tile.icon_tint` | Icons einfarbig in diesem Ton (`#RRGGBB`) |
| `cards.colors`, `cards.text` | Karten reihum in diesen Farben statt Glas, mit dieser Textfarbe |
| `cards.show` | Karten neben der Kachel |
| `cards.width`, `cards.height` | Kartengröße, 120–320 und 50–100 |
| `cards.distance` | Abstand der Karten und Bögen von der Mitte, 150–500 |
| `effects` | `true`/`false` für `arcs` (Lichtbögen), `sparks` (Funken), `core` (Lichtkern), `glow` (Leuchten des Rahmens), `chip` (Hotkey oben rechts), `title` (Schriftzug), `footer` (Fußzeile) |

Farben gelten auch für das Einstellungsfenster. Ist ein Skin fehlerhaft oder fehlt er, meldet LaunchOne
das am Tray-Icon und zeigt `2044`. Deine Datei bleibt dabei unverändert.

## 8. Die Konfigurationsdatei

Ablageort: `config.json` neben der Exe (portabel), sonst `%APPDATA%\KineticLauncher\config.json`.

```json
{
  "hotkey": "Alt+Space",
  "theme": "system",
  "skin": "2044",
  "case_sensitive": false,
  "open_at_cursor": false,
  "outro_duration_ms": 180,
  "bindings": {
    "e": { "label": "Explorer", "target": "explorer.exe", "args": "" },
    "d": { "label": "Downloads", "target": "%USERPROFILE%\\Downloads", "args": "" },
    "g": { "label": "GitHub", "target": "https://github.com", "args": "" }
  }
}
```

| Feld | Bedeutung | Standard |
|---|---|---|
| `hotkey` | Modifier (`Alt`, `Ctrl`/`Strg`, `Shift`, `Win`) + Taste (`A`–`Z`, `0`–`9`, `F1`–`F24`, `Space`, `Tab`, `Enter`), mit `+` verbunden, z. B. `Ctrl+Alt+Space` | `Alt+Space` |
| `theme` | `system`, `dark` oder `light` | `system` |
| `skin` | Name des Skins, siehe [Skins](#skins) | `2044` |
| `case_sensitive` | `t` und `T` getrennt belegbar | `false` |
| `open_at_cursor` | Kachel am Mauszeiger statt in der Mitte | `false` |
| `outro_duration_ms` | Dauer der Start-Animation in ms (60–2000) | `180` |
| `bindings` | Taste → Eintrag mit `target` (Pflicht), `label` und `args` (optional) | – |

Jeder Eintrag (und jeder Makro-Schritt) kennt außerdem:

| Feld | Bedeutung | Standard |
|---|---|---|
| `workdir` | Arbeitsverzeichnis; leer = Ordner des Programms | – |
| `focus_or_launch` | Läuft das Programm schon, wird sein Fenster nach vorn geholt (auch aus der Minimierung) statt eine neue Instanz zu starten | `false` |
| `match_process` | Exe-Name des laufenden Prozesses, z. B. `vivaldi.exe`; leer = aus `target` ermittelt, auch durch Verknüpfungen hindurch | – |
| `match_title` | Teil des Fenstertitels (ohne Groß/klein), um zwischen mehreren Fenstern desselben Programms zu wählen | – |
| `type` | `single` oder `macro` | `single` |

Für einzelne Tasten lässt sich `focus_or_launch` auch im Einstellungsfenster per Schalter setzen.
Holt eine Taste ein Fenster nach vorn, statt zu starten, zieht sich auf der Kachel ein Rahmen nach
innen zusammen und vor dem Namen steht ◎. Als Administrator (`Strg`) und mit `Strg + Umschalt` wird
immer neu gestartet; `Strg + Umschalt` startet dabei ohne Administratorrechte und schließt die Kachel.
Bei Tasten ohne `focus_or_launch` bleibt `Strg + Umschalt` „als Administrator, Kachel offen“.
Gefunden werden Hauptfenster, wie Alt+Tab sie zeigt. Hängt das Programm, holt LaunchOne es nicht
nach vorn, statt selbst mit einzufrieren.

**Makros** starten mit einer Taste mehrere Programme. Jeder Schritt hat dieselben Felder wie eine
normale Taste:

```json
"w": {
  "type": "macro",
  "label": "Arbeitsplatz",
  "steps": [
    { "label": "Browser", "target": "C:\\Program Files\\Vivaldi\\Application\\vivaldi.exe", "focus_or_launch": true },
    { "label": "Editor", "target": "code.exe", "args": "D:\\Projekte", "focus_or_launch": true, "match_title": "Projekte" },
    { "label": "Terminal", "target": "wt.exe" }
  ]
}
```

Die Schritte starten nacheinander im Abstand von `stagger_ms` (Standard 130 ms, 0–2000). Jeder
Schritt zündet auf der Kachel eine eigene Welle und zeigt kurz Icon und Name, z. B. „2/3 Editor“; ein
nach vorn geholtes Fenster ist mit ◎ markiert. Schlägt ein Schritt fehl, blitzt ein kurzer roter Ring
auf und eine Sprechblase nennt ihn; die übrigen Schritte laufen weiter. Nach dem letzten Schritt
klingt die Kachel `close_after_ms` lang aus (Standard: `outro_duration_ms`) und blendet sich aus, mit
`Umschalt` bleibt sie offen. Schließt du die Kachel vorher (`Esc`, Hotkey, Neu laden), starten die
restlichen Schritte sofort. Ein Makro hat höchstens 255 Schritte.

<p align="center">
  <img src="images/macro-step1.png" width="400" alt="Schritt 1 von 3: laufendes Paint nach vorn geholt (◎)">
  <img src="images/macro-step2.png" width="400" alt="Schritt 2 von 3: Eingabeaufforderung startet">
  <img src="images/macro-step3.png" width="400" alt="Schritt 3 von 3: PowerShell startet">
  <img src="images/macro-failed.png" width="400" alt="Fehlgeschlagener Schritt: roter Ring">
</p>

*Ein Makro mit drei Schritten: Paint lief schon und wird nur nach vorn geholt (◎), dann starten
Eingabeaufforderung und PowerShell. Rechts: Schritt 2 eines anderen Makros findet sein Ziel nicht.*
Ein altes `color` stört nicht, es wird ignoriert. Makros bearbeitest du in der Datei; das
Einstellungsfenster zeigt sie, ändert aber nur Taste und Bezeichnung und lässt die Schritte unberührt.
Bekommt eine Taste im Einstellungsfenster ein neues Ziel, entfallen `match_process`, `match_title`
und `workdir`, weil sie zum alten Programm gehörten. Eine leere Bezeichnung wird zum Dateinamen (bei
Makros zur Taste).

**Hinweise:**

- In JSON wird ein Backslash verdoppelt: `"C:\\Tools\\app.exe"`.
- Unbekannte Felder bleiben beim Speichern aus dem Einstellungsfenster erhalten.
- Ist die Datei fehlerhaft, meldet LaunchOne das am Tray-Icon und arbeitet mit der bisherigen
  Konfiguration weiter. Beim allerersten Start nimmt es die Standardbelegung.
- LaunchOne speichert die Datei so, dass ein Absturz oder Stromausfall mitten im Speichern sie nicht
  beschädigt.

## 9. Animationen

Bei jedem Öffnen wählt die Kachel zufällig eine von 27 Animationen, nie zweimal dieselbe
hintereinander. Jede hat eine ruhige Form, solange die Kachel wartet, und einen eigenen Effekt beim
Start eines Programms.

Ripple · Lissajous · Partikel · Orbit · Wirbel · Equalizer · Polygone · Wellen · Raster ·
Sonnenblume · Radar · EKG · Helix · Strahlen · Rose · Bögen · Tunnel · Sterne · Uhr · Pendel ·
Schnee · Spirograph · Waben · Bälle · Unendlich · Würfel · Blob

Die Animationen kosten kaum Leistung. Solange die Kachel geschlossen ist, braucht LaunchOne
0 % CPU.

## 10. Mit Windows starten

Rechtsklick auf das Tray-Icon → „Mit Windows starten“. Ein Häkchen zeigt, dass der Autostart aktiv
ist; ein zweiter Klick schaltet ihn ab. LaunchOne trägt dazu den Pfad der Exe unter
`HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run` ein. Hast du die Exe
verschoben, ist das Häkchen weg: einmal klicken trägt den neuen Pfad ein.

LaunchOne läuft immer nur einmal. Ein zweiter Start beendet sich sofort.

## 11. Problemlösung

**Der Hotkey reagiert nicht.**
Ein anderes Programm verwendet ihn bereits. LaunchOne meldet das beim Start am Tray-Icon. Wähle im
Einstellungsfenster einen anderen Hotkey, zum Beispiel `Ctrl+Alt+Space`. Bis dahin öffnet ein
Linksklick auf das Tray-Icon die Kachel.

**„Start fehlgeschlagen“**
Das Ziel existiert nicht mehr, oder der Pfad ist falsch. Prüfe das Ziel im Einstellungsfenster.
Programme ohne vollen Pfad müssen im Windows-Suchpfad liegen.

**„config.json fehlerhaft“**
Die Sprechblase nennt die Ursache, etwa eine doppelte Taste, ein fehlendes `target` oder einen
JSON-Syntaxfehler. Korrigiere die Datei; beim nächsten Öffnen der Kachel wird sie neu geladen. Speichern im
Einstellungsfenster überschreibt eine fehlerhafte Datei mit einer gültigen.

**`focus_or_launch` startet trotzdem immer neu.**
Der laufende Prozess heißt anders als das Ziel. Beispiele sind Starter-Programme, umgeleitete
Programme (etwa `notepad.exe` → `Notepad2.exe`) und Store-Apps (Fenster gehören
`ApplicationFrameHost.exe`). Trage den richtigen Namen als `match_process` ein; der Task-Manager zeigt
ihn unter „Details“. Programme, die nur im Infobereich der Taskleiste laufen und kein sichtbares
Fenster haben, werden nicht gefunden.

**Ein Programm hat kein Icon auf der Kachel.**
Ziele auf Netzlaufwerken (`\\server\…` oder verbundene Laufwerke) bekommen absichtlich kein Icon.
Sonst würde ein nicht erreichbarer Server LaunchOne einfrieren. Starten funktioniert trotzdem.
Web-Adressen und `ms-settings:` haben ebenfalls kein Icon.

**Drag-and-Drop funktioniert nicht.**
Öffne die Kachel *vor* dem Ziehen. Nur `.exe`- und `.lnk`-Dateien lassen sich ziehen. Andere Ziele
wie Ordner oder Adressen trägst du im Einstellungsfenster ein.

**Die Übersicht (`?`) ist sehr eng.**
Ab etwa 48 Belegungen werden die Zeilen klein.

## 12. Deinstallieren

1. Rechtsklick auf das Tray-Icon → „Mit Windows starten“ abschalten, falls aktiv, dann „Beenden“.
2. `launchone.exe` löschen.
3. Optional die Einstellungen löschen: den Ordner `%APPDATA%\KineticLauncher` bzw. die
   `config.json` neben der Exe.

In die Registry schreibt LaunchOne nur den Autostart-Eintrag, und nur wenn du ihn einschaltest.
