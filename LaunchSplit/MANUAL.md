# LaunchSplit – User Manual

English | [Deutsch](MANUAL.de.md)

LaunchSplit is a small keyboard launcher for Windows that needs only two keys. Press the hotkey and your programs appear
in two columns. Choose the left or the right one, and its programs are split again, until only one is left. That one
starts. With eight programs this takes three key presses.

![Seven programs in two columns](docs/images/split.png)

## Contents

1. [Installation](#1-installation)
2. [Quick start](#2-quick-start)
3. [Using LaunchSplit](#3-using-launchsplit)
4. [Setting up your programs](#4-setting-up-your-programs)
5. [Tray menu](#5-tray-menu)
6. [Changing the hotkey](#6-changing-the-hotkey)
7. [Options](#7-options)
8. [Language](#8-language)
9. [Troubleshooting](#9-troubleshooting)

## 1. Installation

LaunchSplit needs 64-bit Windows 10 or 11. There are two ways to get it:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchsplit/launchsplit-setup.exe):** installs for the
  current user, without administrator rights, and adds a Start menu entry.
- **[Portable exe](https://github.com/Latz/Launcher/releases/download/launchsplit/launchsplit.exe):** a single file. Put
  it in any folder and start it.

The files are not signed, so Windows SmartScreen may show a warning the first time. If you downloaded the file from the
links above, choose *More info* and then *Run anyway*.

Both variants keep their configuration in `%APPDATA%\LaunchSplit\config.json`.

**Starting with Windows:** select *Start with Windows* in the installer. For the portable exe, press `Win + R`, enter
`shell:startup` and put a shortcut to the exe into the folder that opens.

**Updating:** quit LaunchSplit (tray icon → *Quit*), then run the new installer or replace the exe. Your configuration is
kept.

**Uninstalling:** uninstall it in the Windows settings. For the portable exe, quit LaunchSplit and delete the file and
the startup shortcut. The configuration stays in `%APPDATA%\LaunchSplit`; delete that folder if you no longer need it.

## 2. Quick start

After starting, LaunchSplit shows no window, only an icon in the notification area next to the clock. If you cannot see
it, look behind the small `^` arrow.

1. Press **Alt + Space**. Your programs appear in two columns.
2. Look at the program you want and press **←** if it is on the left or **→** if it is on the right.
3. Repeat this until it starts.

On first launch the list contains seven Windows programs. [Section 4](#4-setting-up-your-programs) explains how to
replace them with your own.

## 3. Using LaunchSplit

| Input | Result |
|---|---|
| `←`, `1`, `F`, `J` | Chooses the left column |
| `→`, `2`, `L`, `K` | Chooses the right column |
| `Backspace`, `↑` | Goes back one step |
| `Esc`, the hotkey, click outside | Closes LaunchSplit |

The thin line in each column shows where it will be split next. The order never changes, so every program always has the
same sequence of keys. After a few days you type it without looking.

![After choosing the left column](docs/images/split-step.png)

### Filter

With `"filter": true` in the [options](#7-options) you can also type part of a name. Start with any letter or digit that
is not assigned to a column; after that, all letters work. `Enter` starts the first match, and `Backspace` deletes the
last letter.

## 4. Setting up your programs

The programs are listed in the `items` section of the configuration file. Choose **Open configuration** in the tray
menu, edit the file and save it. Then choose **Reload configuration**.

```json
{
  "hotkey": "Alt+Space",
  "items": [
    { "label": "Edge", "target": "msedge.exe" },
    { "label": "Projects", "target": "D:\\Projects" },
    { "label": "Shell", "target": "powershell.exe", "args": "-NoLogo", "workdir": "%USERPROFILE%" }
  ]
}
```

| Field | Meaning |
|---|---|
| `target` | What to open: a program, folder, document, shortcut (`.lnk`) or address such as `ms-settings:`. Required. |
| `label` | Name in the list. Without it, the file name is used. |
| `args` | Command line arguments for the program |
| `workdir` | Folder the program starts in. Without it, the folder of the program is used. |

Things to know about the file:

- Write every backslash twice: `C:\\Tools\\app.exe`.
- Put a comma between entries, but none after the last one.
- The list needs at least two entries. Entries without a `target` are skipped.
- With an odd number of entries the left column gets one more. With exactly three, the first one stands alone on the left, so
  put your most important program there.
- Variables such as `%USERPROFILE%` work in `target`, `args` and `workdir`.
- LaunchSplit always starts a program. It does not look for a window that is already open.

## 5. Tray menu

Click the LaunchSplit icon in the notification area with the left or right mouse button:

| Entry | Result |
|---|---|
| **Change hotkey …** | Opens a small window for a new key combination, see [below](#6-changing-the-hotkey) |
| **Reload configuration** | Applies changes you made in the configuration file |
| **Open configuration** | Opens the configuration file in the program registered for `.json` files, otherwise in Notepad |
| **Quit** | Ends LaunchSplit |

## 6. Changing the hotkey

Choose **Change hotkey …** in the tray menu and press the new combination. It is saved and active as soon as you release
the key. **Esc** cancels.

![The window for changing the hotkey](docs/images/hotkey.png)

- Possible keys are `A`–`Z`, `0`–`9`, `F1`–`F24`, `Space`, `Tab` and `Enter`, together with at least one of `Ctrl`, `Alt`,
  `Shift` and `Win`.
- `Shift` alone is only accepted together with a function key. With any other key you could no longer type it normally.
- If Windows or another program already uses the combination, LaunchSplit tells you. Press it a second time to use it
  anyway, or press a different one.

## 7. Options

These options are at the top level of the configuration file. Options you leave out use the default.

| Option | Default | Meaning |
|---|---|---|
| `hotkey` | `"Alt+Space"` | Key combination that opens and closes LaunchSplit |
| `language` | `"auto"` | Language of the program, see [below](#8-language) |
| `keys_left` | `["Left", "1", "F", "J"]` | Keys for the left column |
| `keys_right` | `["Right", "2", "L", "K"]` | Keys for the right column |
| `keys_back` | `["Back", "Up"]` | Keys for going back one step |
| `filter` | `false` | `true`: typing other letters filters the list by name |

Possible keys are `A` to `Z`, `0` to `9`, `F1` to `F24`, `Left`, `Right`, `Up`, `Down`, `Back`, `Enter` and `Space`.

## 8. Language

LaunchSplit is not limited to certain languages. English and German are included, and more can be added without changing
the program.

With `"language": "auto"` it follows the display language of Windows and uses English if there is no translation. To set
the language yourself, enter its code, for example `"en"` or `"de"`, and choose **Reload configuration**.

To add a language, put its two translation files, for example `launchsplit-fr.mo` and `core-fr.mo`, into a folder `lang`
next to `launchsplit.exe` and restart. With `"auto"` the language is used if it matches that of Windows, otherwise enter
`"language": "fr"`. The [project page](../README.md#übersetzungen) explains how to create the files (in German).

The names in the configuration file are your own texts, so they are not translated. Only when LaunchSplit creates the
file for the first time does it write them in the current language.

## 9. Troubleshooting

| Problem | Solution |
|---|---|
| Nothing seems to happen after starting | LaunchSplit runs in the background. Look for its icon next to the clock, if necessary behind the `^` arrow, and press the hotkey. |
| “LaunchSplit is already running” | It has been started before. Use the hotkey or the tray icon. |
| “The hotkey … is already in use” | Another program uses the same combination. Choose a different one with **Change hotkey …**. |
| “The default settings are used” | The configuration file contains a mistake, often a missing comma or a single backslash. The message says where. Your file is not changed: correct it and choose **Reload configuration**. |
| A message says “unknown key” | `keys_left`, `keys_right` or `keys_back` contains a name that LaunchSplit does not know, see [above](#7-options). The other keys work as usual. |
| “Launch failed” | The target does not exist or cannot be opened. Check its entry in the configuration file. |
| `Alt + Space` no longer opens the window menu | LaunchSplit uses this combination while it is running. Choose a different one with **Change hotkey …**. |
| You want the original programs back | Quit LaunchSplit, rename or delete `config.json` and start it again. This also resets all other settings. |
