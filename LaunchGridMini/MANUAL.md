# LaunchGridMini – User Manual

English | [Deutsch](MANUAL.de.md)

LaunchGridMini is a small application launcher for Windows that mirrors the numeric keypad. Press the hotkey and nine tiles
appear, each in the place of its key. One more key press opens the program. There is nothing to search and nothing to
scroll, and after a few days your hand knows where everything is.

![The grid with nine tiles](docs/images/grid.png)

## Contents

1. [Installation](#1-installation)
2. [Quick start](#2-quick-start)
3. [Using the grid](#3-using-the-grid)
4. [Setting up your programs](#4-setting-up-your-programs)
5. [Tray menu](#5-tray-menu)
6. [Changing the hotkey](#6-changing-the-hotkey)
7. [Options](#7-options)
8. [Language](#8-language)
9. [Troubleshooting](#9-troubleshooting)

## 1. Installation

LaunchGridMini needs 64-bit Windows 10 or 11. There are two ways to get it:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchgridmini/launchgridmini-setup.exe):** installs for the
  current user, without administrator rights, and adds a Start menu entry.
- **[Portable exe](https://github.com/Latz/Launcher/releases/download/launchgridmini/launchgridmini.exe):** a single file. Put
  it in any folder and start it.

The files are not signed, so Windows SmartScreen may show a warning the first time. If you downloaded the file from the
links above, choose *More info* and then *Run anyway*.

Both variants keep their configuration in `%APPDATA%\LaunchGridMini\launchgridmini.json`.

**Starting with Windows:** select *Start with Windows* in the installer. For the portable exe, press `Win + R`, enter
`shell:startup` and put a shortcut to the exe into the folder that opens.

**Updating:** quit LaunchGridMini (tray icon → *Quit*), then run the new installer or replace the exe. Your configuration is
kept.

**Uninstalling:** uninstall it in the Windows settings. For the portable exe, quit LaunchGridMini and delete the file and
the startup shortcut. The configuration stays in `%APPDATA%\LaunchGridMini`; delete that folder if you no longer need it.

## 2. Quick start

After starting, LaunchGridMini shows no window, only an icon in the notification area next to the clock. If you cannot see
it, look behind the small `^` arrow.

1. Press **Alt + N**. The grid opens in the middle of the monitor with the mouse pointer.
2. Press the **digit** of a tile, on the numeric keypad or in the digit row. If the program is running, its window comes to
   the front, otherwise it is started.

On first launch the tiles contain nine Windows programs. [Section 4](#4-setting-up-your-programs) explains how to replace
them with your own.

## 3. Using the grid

The tiles are arranged like the keys of the numeric keypad: `7`, `8`, `9` at the top, `4`, `5`, `6` in the middle and `1`, `2`,
`3` at the bottom.

A dot at the top left of a tile means that the program is running. The tile with the coloured frame is selected; when the
grid opens, that is the `5` in the middle.

| Input | Result |
|---|---|
| `1`–`9`, left click | Opens the program on that tile |
| `Shift` + digit, middle click | Starts a new instance, even if the program is already running |
| `0`, click on the bottom bar | Opens the configuration file |
| Arrow keys, mouse pointer | Select a tile |
| `Enter` | Opens the selected tile |
| `Shift + Enter` | Starts a new instance of the selected tile |
| `Esc`, the hotkey, click outside | Closes the grid |

The numeric keypad works with and without Num Lock. Some programs only allow one instance. They decide themselves what
happens when they are started a second time.

![Light mode, with Explorer selected](docs/images/grid-light.png)

## 4. Setting up your programs

The tiles are listed in the configuration file. Press `0` in the grid or choose **Open configuration** in the tray menu,
edit the `slots` section and save the file. Then choose **Reload configuration** in the tray menu.

```json
{
  "hotkey": "Alt+N",
  "slots": {
    "7": { "name": "Edge", "subtitle": "Browser", "path": "msedge.exe" },
    "5": { "name": "Projects", "path": "D:\\Projects" },
    "3": { "name": "Shell", "path": "powershell.exe", "args": "-NoLogo", "workdir": "%USERPROFILE%" }
  }
}
```

Each entry belongs to the key in front of it, `"1"` to `"9"`. A key you leave out is an empty tile.

| Field | Meaning |
|---|---|
| `path` | What to open: a program, folder, document, shortcut (`.lnk`) or Windows address such as `ms-settings:`. Required. |
| `name` | Name on the tile. Without it, the file name is used. |
| `subtitle` | Small second line below the name |
| `args` | Command line arguments for the program |
| `workdir` | Folder the program starts in. Without it, the folder of the program is used. |
| `icon` | File to take the icon from, if you want a different one |

Things to know about the file:

- Write every backslash twice: `C:\\Tools\\app.exe`.
- Put a comma between entries, but none after the last one.
- Variables such as `%USERPROFILE%` work in `path`, `args`, `workdir` and `icon`.
- Programs are recognised by their path, not by their arguments. If two tiles contain the same program with different
  arguments, both bring the same window to the front. Use `Shift` + digit to start another one.
- Store apps are only recognised as running if `path` has the form `shell:AppsFolder\\<app id>`. The command
  `Get-StartApps` in PowerShell lists the ids.

## 5. Tray menu

Click the LaunchGridMini icon in the notification area with the left or right mouse button:

| Entry | Result |
|---|---|
| **Change hotkey …** | Opens a small window for a new key combination, see [below](#6-changing-the-hotkey) |
| **Reload configuration** | Applies changes you made in the configuration file |
| **Open configuration** | Opens the configuration file in the program registered for `.json` files, otherwise in Notepad |
| **Quit** | Ends LaunchGridMini |

## 6. Changing the hotkey

Choose **Change hotkey …** in the tray menu and press the new combination. It is saved and active as soon as you release
the key. **Esc** cancels.

![The window for changing the hotkey](docs/images/hotkey.png)

- Possible keys are `A`–`Z`, `0`–`9`, `F1`–`F24`, `Space`, `Tab` and `Enter`, together with at least one of `Ctrl`, `Alt`,
  `Shift` and `Win`.
- `Shift` alone is only accepted together with a function key. With any other key you could no longer type it normally.
- If Windows or another program already uses the combination, LaunchGridMini tells you. Press it a second time to use it
  anyway, or press a different one.

## 7. Options

These options are at the top level of the configuration file, next to `slots`. Options you leave out use the default.

| Option | Default | Meaning |
|---|---|---|
| `hotkey` | `"Alt+N"` | Key combination that opens and closes the grid |
| `theme` | `"auto"` | `"auto"` follows Windows, `"light"` or `"dark"` sets the appearance |
| `language` | `"auto"` | Language of the program, see [below](#8-language) |
| `showSubtitles` | `true` | `false`: the tiles do not show their second line |
| `closeOnLaunch` | `true` | `false`: the grid stays open after you open a program |

## 8. Language

LaunchGridMini is not limited to certain languages. English and German are included, and more can be added without changing
the program.

With `"language": "auto"` it follows the display language of Windows and uses English if there is no translation. To set
the language yourself, enter its code, for example `"en"` or `"de"`, and choose **Reload configuration**.

To add a language, put its two translation files, for example `launchgridmini-fr.mo` and `core-fr.mo`, into a folder `lang`
next to `launchgridmini.exe` and restart. With `"auto"` the language is used if it matches that of Windows, otherwise enter
`"language": "fr"`. The [project page](../README.md#übersetzungen) explains how to create the files (in German).

The names on the tiles are your own texts from the configuration file, so they are not translated. Only when LaunchGridMini
creates the file for the first time does it write them in the current language.

## 9. Troubleshooting

| Problem | Solution |
|---|---|
| Nothing seems to happen after starting | LaunchGridMini runs in the background. Look for its icon next to the clock, if necessary behind the `^` arrow, and press the hotkey. |
| “LaunchGridMini is already running” | It has been started before. Use the hotkey or the tray icon. |
| “The hotkey … is already in use” | Another program uses the same combination. Choose a different one with **Change hotkey …**. |
| “The default settings are used” | The configuration file contains a mistake, often a missing comma or a single backslash. The message says where. Your file is not changed: correct it and choose **Reload configuration**. |
| A program starts again although it is already running | Windows on other virtual desktops are not found. |
| A message names a slot, such as `slots "2"` | This entry of the configuration file contains a mistake, for example no `path`. The other tiles work as usual. |
| “Launch failed” | The target does not exist or cannot be opened. Check `path` in the configuration file. |
| A running program has no dot and is started again | Its path differs from the one in the configuration. This is common with Store apps, see [above](#4-setting-up-your-programs). |
| `Alt + N` no longer works in another program | LaunchGridMini uses this combination while it is running. Choose a different one with **Change hotkey …**. |
| You want the original tiles back | Quit LaunchGridMini, rename or delete `launchgridmini.json` and start it again. This also resets all other options. |
