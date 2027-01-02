# LaunchPulse – User Manual

English | [Deutsch](MANUAL.de.md)

LaunchPulse is a small application launcher for Windows that shows your programs as bubbles around a centre. The more
often and the more recently you use a program, the larger its bubble is and the closer it sits to the middle. One key
opens it. There is no search box, and you do not have to assign anything.

![The bubbles of thirteen programs, Notepad selected](docs/images/pulse.png)

## Contents

1. [Installation](#1-installation)
2. [Quick start](#2-quick-start)
3. [Using the bubbles](#3-using-the-bubbles)
4. [How size and position are decided](#4-how-size-and-position-are-decided)
5. [Tray menu](#5-tray-menu)
6. [Changing the hotkey](#6-changing-the-hotkey)
7. [Settings](#7-settings)
8. [Language](#8-language)
9. [Usage data and privacy](#9-usage-data-and-privacy)
10. [Troubleshooting](#10-troubleshooting)

## 1. Installation

LaunchPulse needs 64-bit Windows 10 or 11. There are two ways to get it:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchpulse/launchpulse-setup.exe):** installs for the
  current user, without administrator rights, and adds a Start menu entry.
- **[Portable exe](https://github.com/Latz/Launcher/releases/download/launchpulse/launchpulse.exe):** a single file. Put
  it in any folder and start it.

The files are not signed, so Windows SmartScreen may show a warning the first time. If you downloaded the file from the
links above, choose *More info* and then *Run anyway*.

Both variants keep their settings and the usage data in the folder `%APPDATA%\LaunchPulse`.

**Starting with Windows:** LaunchPulse can only count programs while it is running, so it is best to start it with
Windows. Select *Start with Windows* in the installer. For the portable exe, press `Win + R`, enter `shell:startup` and
put a shortcut to the exe into the folder that opens.

**Updating:** quit LaunchPulse (tray icon → *Quit*), then run the new installer or replace the exe. Settings and usage
data are kept.

**Uninstalling:** uninstall it in the Windows settings. For the portable exe, quit LaunchPulse and delete the file and
the startup shortcut. Settings and usage data stay in `%APPDATA%\LaunchPulse`; delete that folder if you no longer need it.

## 2. Quick start

After starting, LaunchPulse shows no window, only an icon in the notification area next to the clock. If you cannot see
it, look behind the small `^` arrow.

1. Use your programs as usual. LaunchPulse counts them in the background. At first you only see three Windows programs as
   examples.
2. Press **Alt + P**. The bubbles open in the middle of the monitor with the mouse pointer.
3. Press the **letter or digit** shown at a bubble. If the program is running, its window comes to the front, otherwise it
   is started.

## 3. Using the bubbles

The bubble with the bright frame is selected. The card at the bottom shows its full name, how often and when you last used
it, and its key. When LaunchPulse opens, the program you use most is selected.

| Input | Result |
|---|---|
| Letter or digit at the bubble | Opens the program immediately |
| Mouse pointer | Selects the bubble under it |
| Arrow keys | Select the nearest bubble in that direction |
| `Tab`, `Shift + Tab` | Next or previous bubble, from the inside out |
| `Enter`, left click | Opens the program |
| `Shift + Enter`, middle click | Starts a new instance, even if the program is already running |
| Right click | Pins the program or unpins it |
| `Del` | Removes the selected program |
| `Esc`, the hotkey, click outside | Closes LaunchPulse |

**Keys:** every program gets its key automatically, if possible a letter of its name, and keeps it while it is shown.

**Pinning:** a pinned program has a small dot at the top right of its bubble. It is always shown, no matter how rarely you
use it, and never moves to the outer zone.

**Removing:** a removed program comes back the next time you use it and starts counting from 1 again. To keep a program out
for good, add it to `ignoreProcesses` in the [settings](#7-settings).

Some programs only allow one instance. They decide themselves what happens when they are started a second time.

![Light mode, with Explorer selected](docs/images/pulse-light.png)

## 4. How size and position are decided

A use counts when the window of a program has been in front for 0.8 seconds, or when you open the program with LaunchPulse.
Staying in the same program does not count again. Explorer and parts of Windows such as the search and the start menu are
not counted automatically.

Each use loses weight over time: after one week it counts half, after two weeks a quarter. Programs used within the last
24 hours get a small bonus. The result decides the size and the zone:

| Zone | Programs |
|---|---|
| **Frequent** (inside) | The four with the highest score |
| **Active** | Up to ten more that you used within the last week, and all pinned ones |
| **Rare** (outside) | All others, smaller and paler |

The direction in which a bubble sits depends on the program, not on its score. So you usually find it in the same place, even
when it grows or shrinks.

## 5. Tray menu

Click the LaunchPulse icon in the notification area with the left or right mouse button:

| Entry | Result |
|---|---|
| **Change hotkey …** | Opens a small window for a new key combination, see [below](#6-changing-the-hotkey) |
| **Reload configuration** | Applies changes you made in the configuration file |
| **Open configuration** | Opens the configuration file in the program registered for `.json` files, otherwise in Notepad |
| **Quit** | Ends LaunchPulse |

## 6. Changing the hotkey

Choose **Change hotkey …** in the tray menu and press the new combination. It is saved and active as soon as you release
the key. **Esc** cancels.

![The window for changing the hotkey](docs/images/hotkey.png)

- Possible keys are `A`–`Z`, `0`–`9`, `F1`–`F24`, `Space`, `Tab` and `Enter`, together with at least one of `Ctrl`, `Alt`,
  `Shift` and `Win`.
- `Shift` alone is only accepted together with a function key. With any other key you could no longer type it normally.
- If Windows or another program already uses the combination, LaunchPulse tells you. Press it a second time to use it
  anyway, or press a different one.

## 7. Settings

The settings are in `%APPDATA%\LaunchPulse\launchpulse.json`. Choose **Open configuration** in the tray menu, edit and
save the file, then choose **Reload configuration**.

```json
{
  "hotkey": "Alt+P",
  "maxBubbles": 24,
  "halfLifeHours": 168,
  "passiveTracking": true,
  "debounceMs": 800,
  "theme": "auto",
  "language": "auto",
  "ignoreProcesses": ["launchpulse.exe", "explorer.exe", "searchhost.exe"],
  "seedItems": [
    { "path": "%SystemRoot%\\System32\\mspaint.exe", "name": "Paint", "key": "P" }
  ]
}
```

Settings you leave out use the default.

| Setting | Default | Meaning |
|---|---|---|
| `hotkey` | `"Alt+P"` | Key combination that opens and closes LaunchPulse |
| `maxBubbles` | `24` | Highest number of bubbles, `4` to `40`. Pinned programs are always shown. |
| `halfLifeHours` | `168` | After how many hours a use counts half; `168` is one week. Smaller values favour what you used recently. |
| `passiveTracking` | `true` | `false`: only programs you open with LaunchPulse are counted |
| `debounceMs` | `800` | How long a program has to stay in front before it counts, in milliseconds, up to `10000` |
| `theme` | `"auto"` | `"auto"` follows Windows, `"light"` or `"dark"` sets the appearance |
| `language` | `"auto"` | Language of the program, see [below](#8-language) |
| `ignoreProcesses` | Explorer, search, start menu and others | File names of programs that are not counted automatically. Your list replaces the default one, so add to the existing entries instead of deleting them. |
| `seedItems` | Notepad, Paint, Command Prompt | Programs shown while there is no usage data |

Each entry in `seedItems` has a `path` and can have a `name`, a `key` (letter or digit), `args` (command line arguments) and
`workdir` (the folder the program starts in). Variables such as `%USERPROFILE%` work in `path`, `args` and `workdir`.

Write every backslash twice, as in `C:\\Tools\\app.exe`, and put a comma between entries, but none after the last one.

## 8. Language

LaunchPulse is not limited to certain languages. English and German are included, and more can be added without changing
the program.

With `"language": "auto"` it follows the display language of Windows and uses English if there is no translation. To set
the language yourself, enter its code, for example `"en"` or `"de"`, and choose **Reload configuration**.

To add a language, put its two translation files, for example `launchpulse-fr.mo` and `core-fr.mo`, into a folder `lang`
next to `launchpulse.exe` and restart. With `"auto"` the language is used if it matches that of Windows, otherwise enter
`"language": "fr"`. The [project page](../README.md#übersetzungen) explains how to create the files (in German).

The names of the programs come from the programs themselves and are not translated.

## 9. Usage data and privacy

LaunchPulse keeps its data in `%APPDATA%\LaunchPulse\usage.json`. The file stays on your computer. For up to 200 programs it
contains the path, the name, how often and when you last used it, and its key. Window titles are not stored.

To start over, quit LaunchPulse, delete `usage.json` and start it again. To remove a single program, select it and press
`Del`.

To give a program a different key, quit LaunchPulse, change its `customKey` in `usage.json` and start it again. Every key
can only be used once.

## 10. Troubleshooting

| Problem | Solution |
|---|---|
| Nothing seems to happen after starting | LaunchPulse runs in the background. Look for its icon next to the clock, if necessary behind the `^` arrow, and press the hotkey. |
| “LaunchPulse is already running” | It has been started before. Use the hotkey or the tray icon. |
| “The hotkey … is already in use” | Another program uses the same combination. Choose a different one with **Change hotkey …**. |
| “The default settings are used” | The configuration file contains a mistake, often a missing comma or a single backslash. The message says where. Your file is not changed: correct it and choose **Reload configuration**. |
| A program does not appear | It may be listed in `ignoreProcesses`, or its window was in front too briefly, see `debounceMs`. Windows without a title are never counted. If there are more programs than `maxBubbles`, those with the lowest score are left out. |
| `Alt + P` no longer works in another program | LaunchPulse uses this combination while it is running. Choose a different one with **Change hotkey …**. |
| A program starts without its usual document or profile | LaunchPulse cannot see the arguments another program was started with. Add the program to `seedItems` with its `args`, then delete the usage data, see [above](#9-usage-data-and-privacy). |
| A program starts again although it is already running | Windows on other virtual desktops are not found. |
| You want the original settings back | Quit LaunchPulse, rename or delete `launchpulse.json` and start it again. |
