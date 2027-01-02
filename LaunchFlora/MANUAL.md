# LaunchFlora – User Manual

English | [Deutsch](MANUAL.de.md)

LaunchFlora is an application launcher for Windows that shows your programs as leaves of a tree. The more often and the
more recently you use a program, the larger and brighter its leaf and the higher it grows. Programs you no longer use
shrink to small buds near the ground. There is no search box, and you do not have to assign anything.

![The tree with eleven programs](docs/images/tree.png)

## Contents

1. [Installation](#1-installation)
2. [Quick start](#2-quick-start)
3. [Using the tree](#3-using-the-tree)
4. [How the tree grows](#4-how-the-tree-grows)
5. [Tray menu](#5-tray-menu)
6. [Changing the hotkey](#6-changing-the-hotkey)
7. [Settings](#7-settings)
8. [Language](#8-language)
9. [Usage data and privacy](#9-usage-data-and-privacy)
10. [Troubleshooting](#10-troubleshooting)

## 1. Installation

LaunchFlora needs 64-bit Windows 10 or 11. There are two ways to get it:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchflora/launchflora-setup.exe):** installs for the
  current user, without administrator rights, and adds a Start menu entry.
- **[Portable exe](https://github.com/Latz/Launcher/releases/download/launchflora/launchflora.exe):** a single file. Put
  it in any folder and start it.

The files are not signed, so Windows SmartScreen may show a warning the first time. If you downloaded the file from the
links above, choose *More info* and then *Run anyway*.

Both variants keep their settings and the usage data in the folder `%APPDATA%\LaunchFlora`.

**Starting with Windows:** LaunchFlora can only count what you use while it is running, so it is best to start it with
Windows. Select *Start with Windows* in the installer. For the portable exe, press `Win + R`, enter `shell:startup` and
put a shortcut to the exe into the folder that opens.

**Updating:** quit LaunchFlora (tray icon → *Quit*), then run the new installer or replace the exe. Settings and usage
data are kept.

**Uninstalling:** uninstall it in the Windows settings. For the portable exe, quit LaunchFlora and delete the file and
the startup shortcut. Settings and usage data stay in `%APPDATA%\LaunchFlora`; delete that folder if you no longer need
it.

## 2. Quick start

After starting, LaunchFlora shows no window, only an icon in the notification area next to the clock. If you cannot see
it, look behind the small `^` arrow.

1. Use your programs as usual. LaunchFlora counts them and the tree grows by itself. At first it shows some Windows programs
   as examples.
2. Press **Alt + G**. The tree fills the monitor with the mouse pointer.
3. Press the **letter or digit** on a leaf. If the program is running, its window comes to the front, otherwise it is
   started.

## 3. Using the tree

When the tree opens, the program with the highest vitality is selected. A small box next to it shows its details.

| Input | Result |
|---|---|
| Letter or digit on the leaf | Opens the program immediately |
| Left click | Opens the program you click |
| Arrow keys | Select the nearest leaf in that direction |
| `Tab`, `Shift + Tab` | Select the next or previous leaf, from the crown down |
| `Enter` | Opens the selected program |
| `Shift + Enter`, `Shift` + click, middle click | Starts a new instance, even if the program is already running |
| `Del` | Prunes the selected leaf: the program is removed |
| `Esc`, the hotkey, click next to the leaves | Closes the tree |

A removed program comes back with a count of one as soon as you use it again. To keep a program out, add it to
`ignoreProcesses` in the [settings](#7-settings).

Some programs only allow one instance. They decide themselves what happens when they are started a second time.

![Light mode](docs/images/tree-light.png)

## 4. How the tree grows

Every use makes a program bloom once. Its vitality follows from the number of blooms and the time since the last one:
without new uses it halves every week. You can change this with `halfLifeHours` in the [settings](#7-settings).

| Leaf | Vitality | Place |
|---|---|---|
| Prime branch | from 50 % | Crown |
| Side sprout | from 20 % | Middle |
| Dormant | below 20 % | Near the ground |

- Amber leaves were used within the last two hours.
- A program counts when its window has been in front for 0.8 seconds. Programs you only pass while switching windows do not
  count.
- Every leaf keeps its key, and it stays in its part of the tree, so you find it where you expect it.
- Explorer and parts of Windows such as the search and the start menu are left out.

## 5. Tray menu

Click the LaunchFlora icon in the notification area with the left or right mouse button:

| Entry | Result |
|---|---|
| **Change hotkey …** | Opens a small window for a new key combination, see [below](#6-changing-the-hotkey) |
| **Reload configuration** | Applies changes you made in the configuration file |
| **Open configuration** | Opens the configuration file in the program registered for `.json` files, otherwise in Notepad |
| **Quit** | Ends LaunchFlora |

## 6. Changing the hotkey

Choose **Change hotkey …** in the tray menu and press the new combination. It is saved and active as soon as you release
the key. **Esc** cancels.

![The window for changing the hotkey](docs/images/hotkey.png)

- Possible keys are `A`–`Z`, `0`–`9`, `F1`–`F24`, `Space`, `Tab` and `Enter`, together with at least one of `Ctrl`, `Alt`,
  `Shift` and `Win`.
- `Shift` alone is only accepted together with a function key. With any other key you could no longer type it normally.
- If Windows or another program already uses the combination, LaunchFlora tells you. Press it a second time to use it
  anyway, or press a different one.

## 7. Settings

The settings are in `%APPDATA%\LaunchFlora\launchflora.json`. Choose **Open configuration** in the tray menu, edit the
file and save it. Then choose **Reload configuration**.

```json
{
  "hotkey": "Alt+G",
  "maxSprouts": 18,
  "halfLifeHours": 168,
  "passiveTracking": true,
  "debounceMs": 800,
  "theme": "auto",
  "language": "auto",
  "ignoreProcesses": ["launchflora.exe", "explorer.exe", "searchhost.exe"],
  "seedItems": [
    { "path": "%SystemRoot%\\System32\\mspaint.exe", "name": "Paint", "key": "M", "category": "media" }
  ]
}
```

Settings you leave out use the default.

| Setting | Default | Meaning |
|---|---|---|
| `hotkey` | `"Alt+G"` | Key combination that opens and closes the tree |
| `maxSprouts` | `18` | Highest number of leaves, `4` to `40` |
| `halfLifeHours` | `168` | After how many hours the vitality halves; `168` is one week. Smaller values favour what you used recently. |
| `passiveTracking` | `true` | `false`: only programs you open with LaunchFlora are counted |
| `debounceMs` | `800` | How long a program has to stay in front before it counts, in milliseconds, up to `10000` |
| `theme` | `"auto"` | `"auto"` follows Windows, `"light"` or `"dark"` sets the appearance |
| `language` | `"auto"` | Language of the program, see [below](#8-language) |
| `ignoreProcesses` | Explorer, search, start menu and others | File names of programs that are not counted automatically. Your list replaces the default one, so add to the existing entries instead of deleting them. |
| `seedItems` | eleven Windows programs | Programs shown while there is no usage data |

Each entry in `seedItems` has a `path` and can have a `name`, a `key` (letter or digit), a `category`, `args` (command
line arguments) and `workdir` (the folder the program starts in). Variables such as `%USERPROFILE%` work in `path`,
`args` and `workdir`. Programs that do not exist on your computer are skipped.

The category decides on which side of the tree a program grows, from left to right: `system`, `dev`, `media`, `browser`,
`docs`. Without a category the path decides.

Write every backslash twice, as in `C:\\Tools\\app.exe`, and put a comma between entries, but none after the last one.

## 8. Language

LaunchFlora is not limited to certain languages. English and German are included, and more can be added without changing
the program.

With `"language": "auto"` it follows the display language of Windows and uses English if there is no translation. To set
the language yourself, enter its code, for example `"en"` or `"de"`, and choose **Reload configuration**.

To add a language, put its two translation files, for example `launchflora-fr.mo` and `core-fr.mo`, into a folder `lang`
next to `launchflora.exe` and restart. With `"auto"` the language is used if it matches that of Windows, otherwise enter
`"language": "fr"`. The [project page](../README.md#übersetzungen) explains how to create the files (in German).

The names of your programs come from the programs themselves and are not translated. Only the examples of the first start
are written in the current language.

## 9. Usage data and privacy

LaunchFlora keeps its data in `%APPDATA%\LaunchFlora\usage.json`. The file stays on your computer. For up to 200
programs it contains the path, the name, how often and when you last used it, its key and its category. Window titles
are not stored.

To start over, quit LaunchFlora, delete `usage.json` and start it again. To remove a single program, select it and press
`Del`.

To give a program a different key or category, quit LaunchFlora, change its `customKey` or `category` in `usage.json` and
start it again. Every key can only be used once.

## 10. Troubleshooting

| Problem | Solution |
|---|---|
| Nothing seems to happen after starting | LaunchFlora runs in the background. Look for its icon next to the clock, if necessary behind the `^` arrow, and press the hotkey. |
| “LaunchFlora is already running” | It has been started before. Use the hotkey or the tray icon. |
| “The hotkey … is already in use” | Another program uses the same combination. Choose a different one with **Change hotkey …**. |
| “The default settings are used” | The configuration file contains a mistake, often a missing comma or a single backslash. The message says where. Your file is not changed: correct it and choose **Reload configuration**. |
| A program starts again although it is already running | Windows on other virtual desktops are not found. |
| “Launch failed” | The target does not exist or cannot be opened. Check its entry in the configuration file. |
| A program does not appear on the tree | It may be listed in `ignoreProcesses`, its window was in front too briefly, see `debounceMs`, or there are more programs than `maxSprouts` allows. |
| A program starts without its usual document or profile | LaunchFlora cannot see the arguments another program was started with. Add the program to `seedItems` with its `args`, then delete the [usage data](#9-usage-data-and-privacy). |
| `Alt + G` no longer works in another program | LaunchFlora uses this combination while it is running. Choose a different one with **Change hotkey …**. |
| You want the original settings back | Quit LaunchFlora, rename or delete `launchflora.json` and start it again. This also resets all other settings. |
