# LaunchOne

**Ein Hotkey, eine Kachel, eine Taste – und das Programm läuft.**

LaunchOne ist ein winziger, nativer Programmstarter für Windows. `Alt + Leertaste` öffnet eine
einzelne Kachel, ein Tastendruck startet das Programm, das du dieser Taste zugewiesen hast:
`e` = Explorer, `t` = Terminal, `1` = Rechner. Es gibt kein Suchfeld, keine Trefferliste und
nichts zu tippen.

<p align="center">
  <img src="docs/images/tile-sunflower-dark.png" width="400" alt="Kachel im Ruhezustand, dunkel">
  <img src="docs/images/tile-launch-dark.png" width="400" alt="Start-Bestätigung mit Taste, Icon und Programmname">
  <img src="docs/images/tile-overview-light.png" width="400" alt="Übersicht aller belegten Tasten, hell">
  <img src="docs/images/tile-cube-light.png" width="400" alt="Kachel mit Würfel-Animation, hell">
</p>

- ⚡ **Sofort:** Das Programm startet beim Tastendruck, eine kurze Animation bestätigt den Start.
- 🎯 **Fokus statt Doppelstart:** Läuft das Programm schon, holt die Taste sein Fenster nach vorn (optional).
- 🪶 **Leicht:** etwa 550 KB, ohne Installation und ohne Laufzeitumgebung. Im Hintergrund 0 % CPU
  und rund 2 MB Arbeitsspeicher.
- 🖱️ **Einfach belegen:** eine `.exe` oder Verknüpfung auf die Kachel ziehen und die Taste drücken.
- 🛸 **HUD-Look:** Glaskachel mit Neonrahmen, daneben die ersten neun Belegungen als Karten.
- 🧩 **Skins:** Aussehen und Layout als JSON-Datei, im Tray-Menü umschaltbar ([Anleitung](docs/MANUAL.md#skins)).
- 🎨 **Hell und dunkel:** folgt dem Windows-App-Modus, umschaltbar im Tray-Menü.
- ✨ **27 Animationen:** bei jedem Öffnen zufällig eine andere.
- 🖥️ **Per-Monitor-DPI:** scharf auf jedem Bildschirm, öffnet auf dem Monitor mit dem Mauszeiger.
- 🌍 **Deutsch und Englisch:** je nach Windows-Anzeigesprache.
- 💼 **Portabel:** Liegt eine `config.json` neben der Exe, verwendet LaunchOne diese.

## Installation

1. `launchone.exe` herunterladen und in einen beliebigen Ordner legen.
2. Starten. Ein Symbol erscheint im Infobereich der Taskleiste.
3. `Alt + Leertaste` drücken, dann `?` für die Belegung.

Voraussetzung: Windows 10 oder 11. Für den Start mit Windows: Rechtsklick aufs Tray-Icon →
„Mit Windows starten“.

## Bedienung

| Tasten | Wirkung |
|---|---|
| `Alt + Leertaste` | Kachel öffnen / schließen (einstellbar) |
| Taste | Programm starten |
| `Umschalt` + Taste | starten, Kachel bleibt offen |
| `Strg` + Taste | als Administrator starten |
| `Strg` + `Umschalt` + Taste | neue Instanz statt Fokus |
| `?`, `F1`/`Tab` halten | Übersicht aller Belegungen |
| `Esc` | schließen |

<p align="center">
  <img src="docs/images/settings-keys-dark.png" width="600" alt="Einstellungsfenster mit der Tastenliste">
</p>

**Tasten belegen:** Ziehe eine Datei auf die offene Kachel, nutze das Einstellungsfenster
(Doppelklick aufs Tray-Icon) oder bearbeite die `config.json` direkt:

```json
{
  "hotkey": "Alt+Space",
  "theme": "system",
  "bindings": {
    "e": { "label": "Explorer", "target": "explorer.exe", "args": "" },
    "g": { "label": "GitHub",   "target": "https://github.com", "args": "" }
  }
}
```

Ziel kann ein Programm, eine Verknüpfung, ein Ordner, eine Datei, eine Web-Adresse oder
`ms-settings:` sein, auch mit `%VARIABLEN%`. Mit `"focus_or_launch": true` holt die Taste ein schon
laufendes Fenster nach vorn, statt neu zu starten. Ein Eintrag mit `"type": "macro"` startet mehrere
Programme nacheinander, jedes mit eigener Welle auf der Kachel.

📖 Das ausführliche **[Benutzerhandbuch](docs/MANUAL.md)** beschreibt alle Funktionen, die
Konfiguration und die Problemlösung.

## Aus dem Quellcode bauen

Voraussetzungen: [Nim](https://nim-lang.org) ≥ 2.0 mit MinGW und das Paket
[winim](https://github.com/khchen/winim).

```sh
nimble install winim
nimble build        # launchone.exe (Release, für Größe optimiert)
nimble test         # 93 Tests, laufen nur unter Windows (echte Win32-/Direct2D-Aufrufe)
nimble icon         # App-Icon neu erzeugen (braucht Python + Pillow)
```

## Technik

Reines Win32 mit Direct2D und DirectWrite, ohne UI-Framework. Die COM-Anbindung an Direct2D ist
handgeschrieben, weil winim keine enthält. Die Kachel ist ein Layered Window mit Per-Pixel-Alpha.
Das Einstellungsfenster nutzt Acrylic-Glas und selbst gezeichnete Steuerelemente. Programme starten
in einem kurzlebigen Hintergrund-Thread, damit die Kachel nie blockiert.

```
src/
  launchone.nim   Einstieg: Fenster, Tray, Hotkey, Tastenauswertung, Drag-and-Drop
  stage.nim       Kachel: Zustände und die 27 Animationen
  settings.nim    Einstellungsfenster
  msgbox.nim      Hinweis- und Rückfragefenster im Glas-Stil
  focus.nim       Laufendes Fenster finden und nach vorn holen (Focus-or-Launch)
  config.nim      config.json lesen, prüfen und sicher schreiben, Hotkey-Parser
  shell.nim       Programmstart, Pfad- und .lnk-Auflösung, Icons
  d2d.nim         Direct2D-/DirectWrite-Anbindung
  skin.nim        Skins laden und prüfen (eingebaute liegen in res/skins/)
  theme.nim       Aktiver Skin, Hell/Dunkel-Farben
  i18n.nim        Übersetzungen (eine neue Sprache = eine zusätzliche Spalte)
  textedit.nim    Logik der Textfelder
  anim.nim        Animations- und Layout-Mathematik
tests/            Unit- und Rendertests
```

## Bekannte Einschränkungen

- Das Einstellungsfenster kennt keine IME-Eingabe (z. B. Japanisch).
- Ab etwa 48 Belegungen wird die Übersicht eng.
- Ziele auf Netzlaufwerken zeigen kein Icon. Das ist Absicht, damit ein Server, der offline ist,
  nichts einfriert.

## Lizenz

[MIT](LICENSE)
