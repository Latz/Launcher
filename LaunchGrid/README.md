# LaunchGrid

Ein nativer Programmstarter für Windows: Hotkey drücken, Kachel mit **einer** Taste wählen, fertig. Ohne Tippen, ohne Suchfeld.

![LaunchGrid](../docs/screenshots/launchgrid.png)

## Funktionen

- Raster mit 3×3, 4×3, 5×3 oder 6×2 Kacheln auf bis zu 4 Seiten
- Start per Taste (QWERTZ oder Ziffernblock) oder Maus, auch als Administrator
- Kacheln per Drag & Drop belegen und tauschen, Änderungen mit Strg+Z zurücknehmen
- Skins `Klassisch`, `2044`, `LCARS` und `Blade Runner`, dazu eigene als JSON-Datei
- Heller und dunkler Modus nach der Windows-Einstellung
- Portabel, läuft unsichtbar im Hintergrund (Symbol im Infobereich)

## Download

Windows 10/11, 64 Bit.

- [Installer](https://github.com/Latz/Launcher/releases/download/launchgrid/launchgrid-setup.exe) (ohne Administratorrechte)
- [Portable Exe](https://github.com/Latz/Launcher/releases/download/launchgrid/launchgrid.exe)

Die Dateien sind nicht signiert, SmartScreen kann beim ersten Start warnen.

## Erste Schritte

1. LaunchGrid starten.
2. `Alt + Leertaste` öffnet das Overlay.
3. Eine Datei oder einen Ordner aus dem Explorer auf eine Kachel ziehen.
4. Die Taste oben links auf der Kachel startet sie. `?` zeigt alle Tasten, `F2` die Einstellungen.

Die Konfiguration liegt in `%APPDATA%\LaunchGrid\config.json`. Alles Weitere steht im [Benutzerhandbuch](MANUAL.md).

## Bauen und testen

Voraussetzungen: Nim ≥ 2.0 und winim ≥ 3.9 (`nimble install winim`).

```
nim c src/launchgrid.nim      # Einstellungen stehen in config.nims
nim r tests/tlayout.nim       # ebenso tconfig, tpopup, tshadow, tshell, tskin
```

LaunchGrid nutzt den gemeinsamen Kern in [`../core`](../core) und muss deshalb aus dem ganzen
[Repository](../README.md) heraus gebaut werden.

## Lizenz

[MIT](../LICENSE)
