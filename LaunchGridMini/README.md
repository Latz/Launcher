# LaunchGridMini

A native application launcher for Windows that mirrors the numpad: nine tiles, each in the place of its key. Nothing to
search, nothing to scroll; after a few days the hand knows where everything is.

![LaunchGridMini](docs/images/grid.png)

Everything about using it is in the [user manual](MANUAL.md) ([German version](MANUAL.de.md)).

```
Alt + N    7  8  9
           4  5  6
           1  2  3
           [  0  ]   opens the configuration
```

## Features

- One key press opens a program: numpad (with or without NumLock) or digit row, no `Enter`
- Brings a running program to the front, or starts it if it is not running; a dot marks the running ones
- Light and dark mode following the Windows setting
- Portable, runs invisibly in the background (notification area icon), 0 % CPU when idle
- User interface in English and German; further languages can be added

## Usage

Download the [installer](https://github.com/Latz/Launcher/releases/download/launchgridmini/launchgridmini-setup.exe) or the
[portable exe](https://github.com/Latz/Launcher/releases/download/launchgridmini/launchgridmini.exe). `Alt + N` opens the grid on the monitor with the
mouse pointer.

| Key | Action |
|---|---|
| `1`–`9` (numpad or digit row), left click | Open the program on that tile |
| `Shift` + digit, `Shift + Enter`, middle click | Start a new instance |
| `0`, click on the bottom bar | Open the configuration file |
| Arrow keys, `Enter` | Move the selection, open the selected tile |
| `Esc`, `Alt + N`, click outside | Close |

## Configuration

`%APPDATA%\LaunchGridMini\launchgridmini.json` is created on first start. After a change, right-click the notification
area icon and choose "Reload configuration". The same menu sets a new hotkey ("Change hotkey …").

```json
{
  "hotkey": "Alt+N",
  "theme": "auto",
  "language": "auto",
  "showSubtitles": true,
  "closeOnLaunch": true,
  "slots": {
    "7": { "name": "Edge", "subtitle": "Browser", "path": "msedge.exe" },
    "5": { "name": "Projects", "path": "D:\\Projects" },
    "3": { "name": "Shell", "subtitle": "pwsh", "path": "pwsh.exe", "args": "-NoLogo", "workdir": "%USERPROFILE%" }
  }
}
```

| Key | Default | Meaning |
|---|---|---|
| `hotkey` | `"Alt+N"` | Modifiers `Alt`, `Ctrl`, `Shift`, `Win` plus one key |
| `theme` | `"auto"` | `auto` (follows Windows), `light` or `dark` |
| `language` | `"auto"` | `auto` (follows Windows, otherwise English), `en`, `de` or the code of an added language |
| `showSubtitles` | `true` | Show the second line of the tiles |
| `closeOnLaunch` | `true` | `false`: the grid stays open after opening a program |
| `slots` | nine Windows programs | Keys `"1"` to `"9"`; a missing key is an empty tile |

A slot needs a `path`: a program, folder, document, shortcut (`.lnk`) or URI such as `ms-settings:`. Optional are `name`,
`subtitle`, `args`, `workdir` and `icon` (a file to take the icon from). Variables such as `%USERPROFILE%` work.

## Good to know

- `Alt + N` is no longer available to other programs while LaunchGridMini runs. Pick another hotkey if that hurts.
- Programs are recognised by their path, not by their arguments. Two slots with the same program and different arguments
  bring the same window to the front; use `Shift` + digit to start another one.
- Store apps are recognised as running only if the path is `shell:AppsFolder\<app id>`; `Get-StartApps` in PowerShell
  lists the ids. This includes Notepad on Windows 11.
- Windows on other virtual desktops are not found; the program is started again instead.

## Building and testing

Requirements: Nim ≥ 2.0, winim ≥ 3.9, [gettext_i18n](https://github.com/Latz/nim_gettext_i18n) ≥ 0.6.0
(`nimble install winim https://github.com/Latz/nim_gettext_i18n`) and `windres` (part of MinGW).

```
nim c -o:launchgridmini.exe src/launchgridmini.nim      # options are set in config.nims
nimble test
```

LaunchGridMini uses the shared core in [`../core`](../core), so it has to be built from within the whole
[repository](../README.md).

| File | Content |
|---|---|
| `src/numpad.nim` | Keys, slots, grid, tile geometry and hit test |
| `src/language.nim`, `lang/` | Language choice and translations, see the [project page](../README.md#übersetzungen) (in German) |
| `src/config.nim` | Loading the settings |
| `src/render.nim` | Direct2D drawing |
| `src/launchgridmini.nim` | Window, hotkey, input, launching, notification area |

## License

[MIT](../LICENSE)
