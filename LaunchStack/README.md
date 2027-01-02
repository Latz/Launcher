# LaunchStack

A native application launcher for Windows that remembers what you used last: press the hotkey and pick from a stack of
your most recent programs, newest on top. No search box, nothing to assign.

![LaunchStack](docs/images/stack.png)

Everything about using it is in the [user manual](MANUAL.md) ([German version](MANUAL.de.md)).

## Features

- The stack fills itself: any program that stays in the foreground for half a second moves to the top, never twice
- One key brings a running program to the front, or starts it if it is not running
- `Win + Alt + S`, `Enter` jumps back to the previous program
- Works with Store apps, and restores minimized windows
- Light and dark mode following the Windows setting
- Portable, runs invisibly in the background (notification area icon), 0 % CPU when idle
- User interface in English and German; further languages can be added

## Getting started

1. Download the [installer](https://github.com/Latz/Launcher/releases/download/launchstack/launchstack-setup.exe) or the [portable exe](https://github.com/Latz/Launcher/releases/download/launchstack/launchstack.exe), start LaunchStack and use your programs as usual.
2. `Win + Alt + S` opens the stack on the monitor with the mouse pointer.
3. Press the number shown on the right of a card.

| Key | Action |
|---|---|
| `1`–`9`, `0` | Open entry 1 to 10 immediately |
| `↑` `↓`, mouse wheel | Move the selection |
| `Enter`, left click | Open the entry |
| `Shift + Enter`, middle click | Start a new instance |
| `Del`, `Backspace` | Remove the entry from the stack |
| `Esc`, click outside | Close |

If the top entry is the program you are working in, the second entry is preselected.

## Configuration

`%APPDATA%\LaunchStack\launchstack.json` is created on first start. Right-click the notification area
icon to open or reload it, or to pick a new hotkey ("Change hotkey …").

```json
{
  "hotkey": "Win+Alt+S",
  "maxItems": 6,
  "debounceMs": 500,
  "theme": "auto",
  "language": "auto",
  "ignoreProcesses": ["launchstack.exe", "explorer.exe"],
  "seedItems": [
    { "path": "%SystemRoot%\\System32\\notepad.exe", "name": "Notepad" }
  ]
}
```

| Key | Meaning |
|---|---|
| `hotkey` | Modifiers `Alt`, `Ctrl`, `Shift`, `Win` plus one key |
| `maxItems` | Size of the stack, 3 to 10 |
| `debounceMs` | How long a program has to stay in the foreground before it counts |
| `theme` | `auto` (follows Windows), `light` or `dark` |
| `language` | `auto` (follows Windows, otherwise English), `en`, `de` or the code of an added language |
| `ignoreProcesses` | Programs that never appear. The list replaces the default one, which also covers the Windows search and start menu |
| `seedItems` | Entries shown while the history is empty: `path`, `name`, optionally `args` and `workdir` |

## Good to know

- The history is stored in `history.json` next to the configuration. It includes the last window titles, for example
  those of browser tabs. To clear it, exit LaunchStack and delete the file.
- LaunchStack cannot see the arguments other programs were started with. It restarts them without arguments, unless
  they come from `seedItems`.
- Windows on other virtual desktops are not found; the program is started again instead.

## Building and testing

Requirements: Nim ≥ 2.0, winim ≥ 3.9 and [gettext_i18n](https://github.com/Latz/nim_gettext_i18n) ≥ 0.6.0
(`nimble install winim https://github.com/Latz/nim_gettext_i18n`).

```
nim c -o:launchstack.exe src/launchstack.nim      # options are set in config.nims
nimble test
```

LaunchStack uses the shared core in [`../core`](../core), so it has to be built from within the whole
[repository](../README.md).

| File | Content |
|---|---|
| `src/stack.nim` | The stack: order, duplicates, limit, filter, JSON |
| `src/language.nim`, `lang/` | Language choice and translations, see the [project page](../README.md#übersetzungen) (in German) |
| `src/config.nim` | Loading settings and history |
| `../core/windows_apps.nim` | Which program a window belongs to, foreground changes |
| `src/render.nim` | Direct2D drawing |
| `src/launchstack.nim` | Window, hotkey, input, notification area |

## License

[MIT](../LICENSE)
