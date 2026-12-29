# LaunchSplit

Zwei-Zonen-Launcher: Ein Hotkey öffnet ein Overlay mit zwei Spalten (links/rechts). Jede Taste wählt eine Hälfte,
bis nur noch ein Eintrag übrig ist – der startet sofort. Mit 8 Programmen sind das 3 Tastendrücke.
Läuft sonst unsichtbar im Hintergrund (Tray-Symbol, 0 % CPU).

## Bauen und testen

```
cd LaunchSplit
nim c -d:release -o:launchsplit.exe src/launchsplit.nim
nim r tests/tbisect.nim
nim r tests/tconfig.nim
```

## Bedienung

| Aktion | Standardtasten (`config.json`) |
|---|---|
| Linke Hälfte | `←` `1` `F` `J` (`keys_left`) |
| Rechte Hälfte | `→` `2` `L` `K` (`keys_right`) |
| Einen Schritt zurück | `Backspace` `↑` (`keys_back`) |
| Abbrechen | `Esc` oder Fokus verlieren |
| Filter (wenn `"filter": true`) | beliebiger nicht belegter Buchstabe/Ziffer, `Enter` startet den ersten Treffer |

Bei ungerader Anzahl liegt die größere Hälfte links; bei genau 3 Einträgen steht der erste allein links.
Die feine Linie in jeder Spalte zeigt, wo der nächste Schritt teilt.

## Konfiguration

`%APPDATA%\LaunchSplit\config.json` (wird beim ersten Start angelegt; Tray-Menü: Hotkey ändern, neu laden, öffnen).

```json
{
  "hotkey": "Alt+Space",
  "keys_left": ["Left", "1", "F", "J"],
  "keys_right": ["Right", "2", "L", "K"],
  "keys_back": ["Back", "Up"],
  "filter": false,
  "items": [
    {"label": "Editor", "target": "%SystemRoot%\\System32\\notepad.exe"},
    {"label": "Docs", "target": "https://example.com"},
    {"label": "Shell", "target": "cmd.exe", "args": "/k cd \\", "workdir": "%USERPROFILE%"}
  ]
}
```

`target` kann Exe, `.lnk`, Ordner oder URI sein; `%VAR%` wird ersetzt. Tastennamen: `A`–`Z`, `0`–`9`, `F1`–`F24`,
`Left` `Right` `Up` `Down` `Back` `Enter` `Space` `Esc`. Fehlgeschlagene Starts erscheinen als Tray-Meldung.
