# LaunchLeader (Prototyp)

Leader-Key-Launcher: `Alt + Leertaste`, dann eine Buchstabenfolge, zum Beispiel `d` `c` für VS Code. Wer zügig tippt,
sieht kein Fenster. Erst wenn man länger als `delay_ms` (Standard 400 ms) zögert, erscheint die aktuelle Ebene als
Overlay. Das Programm läuft sonst unsichtbar im Hintergrund (Tray-Symbol, 0 % CPU).

## Bauen und testen

```
cd LaunchLeader
nim c -o:launchleader.exe src/launchleader.nim
nimble test
```

## Bedienung

| Taste | Wirkung |
|---|---|
| Buchstabe/Ziffer | Gruppe öffnen oder Programm starten |
| `Leertaste` (oberste Ebene) | Zuletzt gestartete Programme, `1`–`9` |
| `Backspace` | Eine Ebene zurück, auf der obersten Ebene schließen |
| `Esc`, Klick daneben | Abbrechen |

## Konfiguration

`%APPDATA%\LaunchLeader\launchleader.json` wird beim ersten Start angelegt. Über das Tray-Menü lässt sie sich öffnen und neu laden,
den Hotkey ändert man dort über „Hotkey ändern …“.

```json
{
  "settings": { "hotkey": "Alt+Space", "delay_ms": 400, "columns": 4 },
  "tree": {
    "d": { "label": "Entwicklung", "children": {
      "c": { "label": "VS Code", "exec": "code" },
      "t": { "label": "Terminal", "exec": "wt.exe" }
    }},
    "f": { "label": "Explorer", "exec": "explorer.exe" }
  }
}
```

Tasten sind `a`–`z` und `0`–`9`. `exec` kann eine Exe, eine `.lnk`-Datei, ein Ordner oder eine URI sein. Optional gibt es
`args` und `workdir`, und `%VAR%` wird ersetzt. Ist der Hotkey belegt (etwa durch PowerToys Run), meldet sich
das Programm und beendet sich.

## Module

| Datei | Inhalt |
|---|---|
| `src/config.nim` | JSON → Baum, Prüfung der Tasten |
| `src/leader.nim` | Zustandsmaschine (Idle / Armed / Visible), Verlauf |
| `src/render.nim` | Direct2D-Overlay |
| `src/launchleader.nim` | Fenster, Hotkey, Timer, Tray |
