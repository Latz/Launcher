# LaunchRibbon – User Manual

English | [Deutsch](MANUAL.de.md)

LaunchRibbon is a small application launcher for Windows that lays your programs out on a curved ribbon. Press the hotkey
and the ribbon opens at the mouse pointer. It rises like a wave below the pointer, and one click or key opens the program.

![The ribbon with ten programs](docs/images/ribbon.png)

## Contents

1. [Installation](#1-installation)
2. [Quick start](#2-quick-start)
3. [Using the ribbon](#3-using-the-ribbon)
4. [Setting up your programs](#4-setting-up-your-programs)
5. [Tray menu](#5-tray-menu)
6. [Changing the hotkey](#6-changing-the-hotkey)
7. [Options](#7-options)
8. [Language](#8-language)
9. [Troubleshooting](#9-troubleshooting)

## 1. Installation

LaunchRibbon needs 64-bit Windows 10 or 11. There are two ways to get it:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchribbon/launchribbon-setup.exe):** installs for the
  current user, without administrator rights, and adds a Start menu entry.
- **[Portable exe](https://github.com/Latz/Launcher/releases/download/launchribbon/launchribbon.exe):** a single file. Put
  it in any folder and start it.

The files are not signed, so Windows SmartScreen may show a warning the first time. If you downloaded the file from the
links above, choose *More info* and then *Run anyway*.

Both variants keep their configuration in `%APPDATA%\LaunchRibbon\launchribbon.json`.

**Starting with Windows:** select *Start with Windows* in the installer. For the portable exe, press `Win + R`, enter
`shell:startup` and put a shortcut to the exe into the folder that opens.

**Updating:** quit LaunchRibbon (tray icon → *Quit*), then run the new installer or replace the exe. Your configuration is
kept.

**Uninstalling:** uninstall it in the Windows settings. For the portable exe, quit LaunchRibbon and delete the file and
the startup shortcut. The configuration stays in `%APPDATA%\LaunchRibbon`; delete that folder if you no longer need it.

## 2. Quick start

After starting, LaunchRibbon shows no window, only an icon in the notification area next to the clock. If you cannot see
it, look behind the small `^` arrow.

1. Press **Alt + R**. The ribbon opens at the mouse pointer.
2. Click a card, or press the **digit or letter** in its corner. If the program is running, its window comes to the front,
   otherwise it is started.

On first launch the ribbon contains ten Windows programs. [Section 4](#4-setting-up-your-programs) explains how to replace
them with your own.

## 3. Using the ribbon

The card below the mouse pointer is selected: it is larger and has a coloured frame. The label above it shows the path
of the program, or the title of its window if it is running. A green dot on a card also means that the program is
running.

| Input | Result |
|---|---|
| Digit or letter on the card | Opens the program immediately |
| Left click | Opens the program you click |
| `Shift` + key, `Shift` + click, middle click | Starts a new instance, even if the program is already running |
| `←` `→`, mouse wheel | Moves the selection |
| `Enter` | Opens the selected program |
| `Shift + Enter` | Starts a new instance of the selected program |
| `Esc`, the hotkey, click outside | Closes the ribbon |

If there are more programs than fit on the ribbon, a small arrow at its end shows that there are more on this side. Move
the selection past the last visible card and the ribbon rolls on.

`Shift` + digit only works with the digit row, not with the numeric keypad. Some programs only allow one instance. They
decide themselves what happens when they are started a second time.

![Light mode, with Task Manager selected](docs/images/ribbon-light.png)

## 4. Setting up your programs

The cards are listed in the `apps` section of the configuration file, in the order in which they appear on the ribbon.
Choose **Open configuration** in the tray menu, edit the file and save it. Then choose **Reload configuration**.

```json
{
  "hotkey": "Alt+R",
  "apps": [
    { "name": "Edge", "path": "msedge.exe" },
    { "name": "Projects", "path": "D:\\Projects", "shortcut": "P" },
    { "name": "Shell", "path": "powershell.exe", "args": "-NoLogo", "workdir": "%USERPROFILE%" }
  ]
}
```

| Field | Meaning |
|---|---|
| `path` | What to open: a program, folder, document, shortcut (`.lnk`) or Windows address such as `ms-settings:`. Required. |
| `name` | Name on the card. Without it, the file name is used. |
| `shortcut` | Key that opens the card, `0` to `9` or `A` to `Z`. Without it, the card gets the next free key: `1` to `9`, `0`, then `A` to `Z`. |
| `args` | Command line arguments for the program |
| `workdir` | Folder the program starts in. Without it, the folder of the program is used. |

Things to know about the file:

- Write every backslash twice: `C:\\Tools\\app.exe`.
- Put a comma between entries, but none after the last one.
- Variables such as `%USERPROFILE%` work in `path`, `args` and `workdir`.
- Programs are recognised by their path, not by their arguments. If two cards contain the same program with different
  arguments, both bring the same window to the front. Use `Shift` to start another one.
- Store apps are only recognised as running if `path` has the form `shell:AppsFolder\\<app id>`. The command
  `Get-StartApps` in PowerShell lists the ids.

## 5. Tray menu

Click the LaunchRibbon icon in the notification area with the left or right mouse button:

| Entry | Result |
|---|---|
| **Change hotkey …** | Opens a small window for a new key combination, see [below](#6-changing-the-hotkey) |
| **Reload configuration** | Applies changes you made in the configuration file |
| **Open configuration** | Opens the configuration file in the program registered for `.json` files, otherwise in Notepad |
| **Quit** | Ends LaunchRibbon |

## 6. Changing the hotkey

Choose **Change hotkey …** in the tray menu and press the new combination. It is saved and active as soon as you release
the key. **Esc** cancels.

![The window for changing the hotkey](docs/images/hotkey.png)

- Possible keys are `A`–`Z`, `0`–`9`, `F1`–`F24`, `Space`, `Tab` and `Enter`, together with at least one of `Ctrl`, `Alt`,
  `Shift` and `Win`.
- `Shift` alone is only accepted together with a function key. With any other key you could no longer type it normally.
- If Windows or another program already uses the combination, LaunchRibbon tells you. Press it a second time to use it
  anyway, or press a different one.

## 7. Options

These options are at the top level of the configuration file. Options you leave out use the default.

| Option | Default | Meaning |
|---|---|---|
| `hotkey` | `"Alt+R"` | Key combination that opens and closes the ribbon |
| `theme` | `"auto"` | `"auto"` follows Windows, `"light"` or `"dark"` sets the appearance |
| `language` | `"auto"` | Language of the program, see [below](#8-language) |
| `maxVisibleItems` | `10` | Number of cards visible at the same time, `3` to `20`; fewer on narrow monitors |
| `liftAmount` | `25` | Height of the wave, `0` to `60`. With `0` the ribbon stays flat. |
| `waveRadius` | `120` | Width of the wave, `40` to `400` |
| `closeOnLaunch` | `true` | `false`: the ribbon stays open after you open a program |

## 8. Language

LaunchRibbon is not limited to certain languages. English and German are included, and more can be added without changing
the program.

With `"language": "auto"` it follows the display language of Windows and uses English if there is no translation. To set
the language yourself, enter its code, for example `"en"` or `"de"`, and choose **Reload configuration**.

To add a language, put its two translation files, for example `launchribbon-fr.mo` and `core-fr.mo`, into a folder `lang`
next to `launchribbon.exe` and restart. With `"auto"` the language is used if it matches that of Windows, otherwise enter
`"language": "fr"`. The [project page](../README.md#übersetzungen) explains how to create the files (in German).

The names in the configuration file are your own texts, so they are not translated. Only when LaunchRibbon creates the
file for the first time does it write them in the current language.

## 9. Troubleshooting

| Problem | Solution |
|---|---|
| Nothing seems to happen after starting | LaunchRibbon runs in the background. Look for its icon next to the clock, if necessary behind the `^` arrow, and press the hotkey. |
| “LaunchRibbon is already running” | It has been started before. Use the hotkey or the tray icon. |
| “The hotkey … is already in use” | Another program uses the same combination. Choose a different one with **Change hotkey …**. |
| “The default settings are used” | The configuration file contains a mistake, often a missing comma or a single backslash. The message says where. Your file is not changed: correct it and choose **Reload configuration**. |
| A program starts again although it is already running | Windows on other virtual desktops are not found. |
| A message names an entry, such as `apps, entry 2` | This entry of the configuration file contains a mistake, for example no `path`. The others work as usual. |
| “Launch failed” | The target does not exist or cannot be opened. Check its entry in the configuration file. |
| A running program has no dot and is started again | Its path differs from the one in the configuration. This is common with Store apps, see [above](#4-setting-up-your-programs). |
| `Alt + R` no longer works in another program | LaunchRibbon uses this combination while it is running. Choose a different one with **Change hotkey …**. |
| You want the original cards back | Quit LaunchRibbon, rename or delete `launchribbon.json` and start it again. This also resets all other settings. |
