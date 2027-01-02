# LaunchHint – User Manual

English | [Deutsch](MANUAL.de.md)

LaunchHint is a small keyboard launcher for Windows. Press the hotkey, type two letters and the program starts: `FF` for
Firefox, `NO` for Notepad. Every program shows its letters, so there is nothing to memorise before you start.

![The overview with eleven programs](docs/images/hints.png)

## Contents

1. [Installation](#1-installation)
2. [Quick start](#2-quick-start)
3. [Using LaunchHint](#3-using-launchhint)
4. [Setting up your programs](#4-setting-up-your-programs)
5. [Tray menu](#5-tray-menu)
6. [Changing the hotkey](#6-changing-the-hotkey)
7. [Options](#7-options)
8. [Language](#8-language)
9. [Troubleshooting](#9-troubleshooting)

## 1. Installation

LaunchHint needs 64-bit Windows 10 or 11. There are two ways to get it:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchhint/launchhint-setup.exe):** installs for the
  current user, without administrator rights, and adds a Start menu entry.
- **[Portable exe](https://github.com/Latz/Launcher/releases/download/launchhint/launchhint.exe):** a single file. Put
  it in any folder and start it.

The files are not signed, so Windows SmartScreen may show a warning the first time. If you downloaded the file from the
links above, choose *More info* and then *Run anyway*.

Both variants keep their configuration in `%APPDATA%\LaunchHint\launchhint.json`.

**Starting with Windows:** select *Start with Windows* in the installer. For the portable exe, press `Win + R`, enter
`shell:startup` and put a shortcut to the exe into the folder that opens.

**Updating:** quit LaunchHint (tray icon → *Quit*), then run the new installer or replace the exe. Your configuration is
kept.

**Uninstalling:** uninstall it in the Windows settings. For the portable exe, quit LaunchHint and delete the file and
the startup shortcut. The configuration stays in `%APPDATA%\LaunchHint`; delete that folder if you no longer need it.

## 2. Quick start

After starting, LaunchHint shows no window, only an icon in the notification area next to the clock. If you cannot see
it, look behind the small `^` arrow.

1. Press **Alt + Space**. The overview opens on the monitor with the mouse pointer.
2. Type the **two letters** in front of a program. It starts at once.

On first launch the overview contains common programs as examples. Some of them, such as Firefox or VS Code, may not be
installed on your computer. [Section 4](#4-setting-up-your-programs) explains how to replace them with your own.

## 3. Using LaunchHint

After the first letter, only the programs that start with it stay bright.

| Input | Result |
|---|---|
| Two letters | Start the program |
| `Backspace` | Deletes the first letter; if none was typed, closes the overview |
| `Esc`, the hotkey, click outside | Closes the overview |

Letters that do not lead to a program are ignored, so a typing mistake does no harm.

![After typing T, two programs are left](docs/images/hints-typed.png)

## 4. Setting up your programs

The programs are listed in the `items` section of the configuration file, in the order in which they are shown.
Choose **Open configuration** in the tray menu, edit the file and save it. Then choose **Reload configuration**.

```json
{
  "settings": { "hotkey": "Alt+Space", "columns": 3 },
  "items": [
    { "label": "Firefox", "exec": "firefox.exe", "hint": "ff" },
    { "label": "Projects", "exec": "D:\\Projects" },
    { "label": "Shell", "exec": "powershell.exe", "args": "-NoLogo", "workdir": "%USERPROFILE%" }
  ]
}
```

| Field | Meaning |
|---|---|
| `exec` | What to open: a program, folder, document, shortcut (`.lnk`) or address such as `ms-settings:`. Required. |
| `label` | Name in the overview. Without it, the file name is used. |
| `hint` | The two letters, `a` to `z`. Without it, LaunchHint chooses them. |
| `args` | Command line arguments for the program |
| `workdir` | Folder the program starts in. Without it, the folder of the program is used. |

LaunchHint derives the letters from the name: the initials of the first two words, as in `CP` for Command Prompt,
otherwise the first letter and one of the following. No two programs get the same letters. The letters can change when
you add or rename programs. If you want to rely on them, set `hint`.

Things to know about the file:

- Write every backslash twice: `C:\\Tools\\app.exe`.
- Put a comma between entries, but none after the last one.
- Variables such as `%USERPROFILE%` work in `exec`, `args` and `workdir`.
- LaunchHint always starts a program. It does not look for a window that is already open.

## 5. Tray menu

Click the LaunchHint icon in the notification area with the left or right mouse button:

| Entry | Result |
|---|---|
| **Change hotkey …** | Opens a small window for a new key combination, see [below](#6-changing-the-hotkey) |
| **Reload configuration** | Applies changes you made in the configuration file |
| **Open configuration** | Opens the configuration file in the program registered for `.json` files, otherwise in Notepad |
| **Quit** | Ends LaunchHint |

## 6. Changing the hotkey

Choose **Change hotkey …** in the tray menu and press the new combination. It is saved and active as soon as you release
the key. **Esc** cancels.

![The window for changing the hotkey](docs/images/hotkey.png)

- Possible keys are `A`–`Z`, `0`–`9`, `F1`–`F24`, `Space`, `Tab` and `Enter`, together with at least one of `Ctrl`, `Alt`,
  `Shift` and `Win`.
- `Shift` alone is only accepted together with a function key. With any other key you could no longer type it normally.
- If Windows or another program already uses the combination, LaunchHint tells you. Press it a second time to use it
  anyway, or press a different one.

## 7. Options

These options are in the `settings` section of the configuration file. Options you leave out use the default.

| Option | Default | Meaning |
|---|---|---|
| `hotkey` | `"Alt+Space"` | Key combination that opens and closes the overview |
| `language` | `"auto"` | Language of the program, see [below](#8-language) |
| `columns` | `3` | Number of columns, `1` to `6` |

## 8. Language

LaunchHint is not limited to certain languages. English and German are included, and more can be added without changing
the program.

With `"language": "auto"` in the `settings` section it follows the display language of Windows and uses English if there
is no translation. To set the language yourself, enter its code, for example `"en"` or `"de"`, and choose **Reload
configuration**.

To add a language, put its two translation files, for example `launchhint-fr.mo` and `core-fr.mo`, into a folder `lang`
next to `launchhint.exe` and restart. With `"auto"` the language is used if it matches that of Windows, otherwise enter
`"language": "fr"`. The [project page](../README.md#übersetzungen) explains how to create the files (in German).

The names in the configuration file are your own texts, so they are not translated. Only when LaunchHint creates the
file for the first time does it write them in the current language.

## 9. Troubleshooting

| Problem | Solution |
|---|---|
| Nothing seems to happen after starting | LaunchHint runs in the background. Look for its icon next to the clock, if necessary behind the `^` arrow, and press the hotkey. |
| “LaunchHint is already running” | It has been started before. Use the hotkey or the tray icon. |
| “The hotkey … is already in use” | Another program uses the same combination. Choose a different one with **Change hotkey …**. |
| “The default settings are used” | The configuration file contains a mistake, often a missing comma or a single backslash. The message says where. Your file is not changed: correct it and choose **Reload configuration**. |
| A message names an entry, such as `entry 2` | This entry of the configuration file contains a mistake, for example no `exec`. The others work as usual. |
| “Launch failed” | The target does not exist or cannot be opened. Check its entry in the configuration file. |
| `Alt + Space` no longer opens the window menu | LaunchHint uses this combination while it is running. Choose a different one with **Change hotkey …**. |
| You want the original programs back | Quit LaunchHint, rename or delete `launchhint.json` and start it again. This also resets all other settings. |
