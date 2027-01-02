# LaunchLeader – User Manual

English | [Deutsch](MANUAL.de.md)

LaunchLeader is a small keyboard launcher for Windows. Press the hotkey and then a short sequence of keys, for example
`s` `n` for *System* and *Notepad*. If you know the sequence, you see no window at all. Only when you hesitate does an
overview of the possible keys appear.

![The overview of the top level](docs/images/keys.png)

## Contents

1. [Installation](#1-installation)
2. [Quick start](#2-quick-start)
3. [Using LaunchLeader](#3-using-launchleader)
4. [Setting up your programs](#4-setting-up-your-programs)
5. [Tray menu](#5-tray-menu)
6. [Changing the hotkey](#6-changing-the-hotkey)
7. [Options](#7-options)
8. [Language](#8-language)
9. [Troubleshooting](#9-troubleshooting)

## 1. Installation

LaunchLeader needs 64-bit Windows 10 or 11. There are two ways to get it:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchleader/launchleader-setup.exe):** installs for the
  current user, without administrator rights, and adds a Start menu entry.
- **[Portable exe](https://github.com/Latz/Launcher/releases/download/launchleader/launchleader.exe):** a single file. Put
  it in any folder and start it.

The files are not signed, so Windows SmartScreen may show a warning the first time. If you downloaded the file from the
links above, choose *More info* and then *Run anyway*.

Both variants keep their configuration in `%APPDATA%\LaunchLeader\launchleader.json`.

**Starting with Windows:** select *Start with Windows* in the installer. For the portable exe, press `Win + R`, enter
`shell:startup` and put a shortcut to the exe into the folder that opens.

**Updating:** quit LaunchLeader (tray icon → *Quit*), then run the new installer or replace the exe. Your configuration is
kept.

**Uninstalling:** uninstall it in the Windows settings. For the portable exe, quit LaunchLeader and delete the file and
the startup shortcut. The configuration stays in `%APPDATA%\LaunchLeader`; delete that folder if you no longer need it.

## 2. Quick start

After starting, LaunchLeader shows no window, only an icon in the notification area next to the clock. If you cannot see
it, look behind the small `^` arrow.

1. Press **Alt + Space** and release it.
2. Wait a moment. The overview shows the keys you can press now. Names with a `+` are groups.
3. Press **s** for the group *System* and then **n** for Notepad.

Next time, type `Alt + Space`, `s`, `n` without waiting. Notepad starts and no window appears.

On first launch the overview contains common programs as examples. Some of them may not be installed on your computer.
[Section 4](#4-setting-up-your-programs) explains how to replace them with your own.

## 3. Using LaunchLeader

| Input | Result |
|---|---|
| Letter or digit | Opens the group or starts the program |
| `Space` on the top level | Shows the programs started last, `1` to `9`, the newest first |
| `Backspace` | Goes back one level; on the top level, closes LaunchLeader |
| `Esc`, the hotkey, click outside | Closes LaunchLeader |

The overview appears after 0.4 seconds without a key. Once it is visible, it stays until you start a program or close
it. Keys without a meaning are ignored.

The list of programs started last only contains what you started with LaunchLeader, and it is empty after a restart.

![The group System](docs/images/keys-group.png)

## 4. Setting up your programs

The keys are in the `tree` section of the configuration file. Choose **Open configuration** in the tray menu, edit the
file and save it. Then choose **Reload configuration**.

```json
{
  "settings": { "hotkey": "Alt+Space", "delay_ms": 400, "columns": 4 },
  "tree": {
    "w": {
      "label": "Work",
      "children": {
        "m": { "label": "Mail", "exec": "outlook.exe" },
        "p": { "label": "Projects", "exec": "D:\\Projects" }
      }
    },
    "f": { "label": "Explorer", "exec": "explorer.exe" }
  }
}
```

Every entry belongs to the key in front of it, `a` to `z` or `0` to `9`. An entry is either a group with `children` or a
program with `exec`. Groups can contain further groups.

| Field | Meaning |
|---|---|
| `label` | Name in the overview. Without it, `exec` is shown. |
| `children` | The entries of a group |
| `exec` | What to open: a program, folder, document, shortcut (`.lnk`) or address such as `ms-settings:` |
| `args` | Command line arguments for the program |
| `workdir` | Folder the program starts in. Without it, the folder of the program is used. |

Things to know about the file:

- Write every backslash twice: `C:\\Tools\\app.exe`.
- Put a comma between entries, but none after the last one.
- Each key can only be used once within a group.
- Variables such as `%USERPROFILE%` work in `exec`, `args` and `workdir`.
- LaunchLeader always starts a program. It does not look for a window that is already open.

## 5. Tray menu

Click the LaunchLeader icon in the notification area with the left or right mouse button:

| Entry | Result |
|---|---|
| **Change hotkey …** | Opens a small window for a new key combination, see [below](#6-changing-the-hotkey) |
| **Reload configuration** | Applies changes you made in the configuration file |
| **Open configuration** | Opens the configuration file in the program registered for `.json` files, otherwise in Notepad |
| **Quit** | Ends LaunchLeader |

## 6. Changing the hotkey

Choose **Change hotkey …** in the tray menu and press the new combination. It is saved and active as soon as you release
the key. **Esc** cancels.

![The window for changing the hotkey](docs/images/hotkey.png)

- Possible keys are `A`–`Z`, `0`–`9`, `F1`–`F24`, `Space`, `Tab` and `Enter`, together with at least one of `Ctrl`, `Alt`,
  `Shift` and `Win`.
- `Shift` alone is only accepted together with a function key. With any other key you could no longer type it normally.
- If Windows or another program already uses the combination, LaunchLeader tells you. Press it a second time to use it
  anyway, or press a different one.

## 7. Options

These options are in the `settings` section of the configuration file. Options you leave out use the default.

| Option | Default | Meaning |
|---|---|---|
| `hotkey` | `"Alt+Space"` | Key combination that starts a sequence |
| `language` | `"auto"` | Language of the program, see [below](#8-language) |
| `delay_ms` | `400` | How long to wait before the overview appears, in milliseconds. With `0` it appears immediately. |
| `columns` | `4` | Number of columns, `1` to `6` |

## 8. Language

LaunchLeader is not limited to certain languages. English and German are included, and more can be added without changing
the program.

With `"language": "auto"` in the `settings` section it follows the display language of Windows and uses English if there
is no translation. To set the language yourself, enter its code, for example `"en"` or `"de"`, and choose **Reload
configuration**.

To add a language, put its two translation files, for example `launchleader-fr.mo` and `core-fr.mo`, into a folder `lang`
next to `launchleader.exe` and restart. With `"auto"` the language is used if it matches that of Windows, otherwise enter
`"language": "fr"`. The [project page](../README.md#übersetzungen) explains how to create the files (in German).

The names in the configuration file are your own texts, so they are not translated. Only when LaunchLeader creates the
file for the first time does it write them in the current language.

## 9. Troubleshooting

| Problem | Solution |
|---|---|
| Nothing seems to happen after starting | LaunchLeader runs in the background. Look for its icon next to the clock, if necessary behind the `^` arrow, and press the hotkey. |
| “LaunchLeader is already running” | It has been started before. Use the hotkey or the tray icon. |
| “The hotkey … is already in use” | Another program uses the same combination. Choose a different one with **Change hotkey …**. |
| “The default settings are used” | The configuration file contains a mistake, often a missing comma or a single backslash. The message says where. Your file is not changed: correct it and choose **Reload configuration**. |
| A message names a key, such as `s > n` | This entry of the configuration file contains a mistake, for example neither `exec` nor `children`. The others work as usual. |
| “Launch failed” | The target does not exist or cannot be opened. Check its entry in the configuration file. |
| `Alt + Space` no longer opens the window menu | LaunchLeader uses this combination while it is running. Choose a different one with **Change hotkey …**. |
| You want the original keys back | Quit LaunchLeader, rename or delete `launchleader.json` and start it again. This also resets all other settings. |
