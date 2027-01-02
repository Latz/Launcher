# LaunchStack – User Manual

English | [Deutsch](MANUAL.de.md)

LaunchStack is a small application launcher for Windows that remembers what you used last. Press the hotkey and your most
recent programs appear as a stack of cards, the newest on top. One key brings a program back. There is no search box, and
you do not have to assign anything.

![The stack with five programs](docs/images/stack.png)

## Contents

1. [Installation](#1-installation)
2. [Quick start](#2-quick-start)
3. [Using the stack](#3-using-the-stack)
4. [How the stack fills itself](#4-how-the-stack-fills-itself)
5. [Tray menu](#5-tray-menu)
6. [Changing the hotkey](#6-changing-the-hotkey)
7. [Settings](#7-settings)
8. [Language](#8-language)
9. [History and privacy](#9-history-and-privacy)
10. [Troubleshooting](#10-troubleshooting)

## 1. Installation

LaunchStack needs 64-bit Windows 10 or 11. There are two ways to get it:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchstack/launchstack-setup.exe):** installs for the
  current user, without administrator rights, and adds a Start menu entry.
- **[Portable exe](https://github.com/Latz/Launcher/releases/download/launchstack/launchstack.exe):** a single file. Put
  it in any folder and start it.

The files are not signed, so Windows SmartScreen may show a warning the first time. If you downloaded the file from the
links above, choose *More info* and then *Run anyway*.

Both variants keep their settings and the history in the folder `%APPDATA%\LaunchStack`.

**Starting with Windows:** LaunchStack can only remember programs while it is running, so it is best to start it with
Windows. Select *Start with Windows* in the installer. For the portable exe, press `Win + R`, enter `shell:startup` and
put a shortcut to the exe into the folder that opens.

**Updating:** quit LaunchStack (tray icon → *Quit*), then run the new installer or replace the exe. Settings and history
are kept.

**Uninstalling:** uninstall it in the Windows settings. For the portable exe, quit LaunchStack and delete the file and
the startup shortcut. Settings and history stay in `%APPDATA%\LaunchStack`; delete that folder if you no longer need it.

## 2. Quick start

After starting, LaunchStack shows no window, only an icon in the notification area next to the clock. If you cannot see
it, look behind the small `^` arrow.

1. Use your programs as usual. Each one you work with moves to the top of the stack. At first the stack only contains
   Notepad as an example.
2. Press **Win + Alt + S**. The stack opens in the middle of the monitor with the mouse pointer.
3. Press the **number** shown on the right of a card. If the program is running, its window comes to the front, otherwise
   it is started.

To jump back to the program you used before, press **Win + Alt + S** and then **Enter**.

## 3. Using the stack

Each card shows the icon and name of a program, the title of the window you last used, and how long ago that was. The
card with the coloured frame is selected.

| Input | Result |
|---|---|
| `1`–`9`, `0` | Opens entry 1 to 10 immediately, also on the numeric keypad |
| `↑` `↓`, mouse wheel | Moves the selection |
| `Enter` | Opens the selected entry |
| Left click | Opens the entry you click |
| `Shift + Enter` | Starts a new instance of the selected entry, even if the program is already running |
| Middle click | Starts a new instance of the entry you click |
| `Del`, `Backspace` | Removes the selected entry from the stack |
| `Esc`, the hotkey, click outside | Closes the stack |

If the program you are working in is at the top, the second entry is selected when the stack opens. That is why the hotkey
followed by `Enter` takes you back to the previous program.

Some programs only allow one instance. They decide themselves what happens when they are started a second time.

A removed entry comes back as soon as you use the program again. To keep a program out for good, add it to
`ignoreProcesses` in the [settings](#7-settings).

![Light mode, with the fourth entry selected](docs/images/stack-light.png)

## 4. How the stack fills itself

- A program moves to the top when its window has been in front for half a second. Programs you only pass while switching
  windows do not count.
- Every program appears once, no matter how many windows it has open.
- The stack holds six programs. When a new one is added, the one at the bottom drops out. You can choose 3 to 10 in the
  [settings](#7-settings).
- Explorer and parts of Windows such as the search and the start menu are left out.
- Store apps are included as well.

## 5. Tray menu

Click the LaunchStack icon in the notification area with the left or right mouse button:

| Entry | Result |
|---|---|
| **Change hotkey …** | Opens a small window for a new key combination, see [below](#6-changing-the-hotkey) |
| **Reload configuration** | Applies changes you made in the configuration file |
| **Open configuration** | Opens the configuration file in the program registered for `.json` files, otherwise in Notepad |
| **Quit** | Ends LaunchStack |

## 6. Changing the hotkey

Choose **Change hotkey …** in the tray menu and press the new combination. It is saved and active as soon as you release
the key. **Esc** cancels.

![The window for changing the hotkey](docs/images/hotkey.png)

- Possible keys are `A`–`Z`, `0`–`9`, `F1`–`F24`, `Space`, `Tab` and `Enter`, together with at least one of `Ctrl`, `Alt`,
  `Shift` and `Win`.
- `Shift` alone is only accepted together with a function key. With any other key you could no longer type it normally.
- If Windows or another program already uses the combination, LaunchStack tells you. Press it a second time to use it
  anyway, or press a different one.

## 7. Settings

The settings are in `%APPDATA%\LaunchStack\launchstack.json`. Choose **Open configuration** in the tray menu, edit and
save the file, then choose **Reload configuration**.

```json
{
  "hotkey": "Win+Alt+S",
  "maxItems": 6,
  "debounceMs": 500,
  "theme": "auto",
  "language": "auto",
  "ignoreProcesses": ["launchstack.exe", "explorer.exe", "searchhost.exe"],
  "seedItems": [
    { "path": "%SystemRoot%\\System32\\notepad.exe", "name": "Notepad" }
  ]
}
```

Settings you leave out use the default.

| Setting | Default | Meaning |
|---|---|---|
| `hotkey` | `"Win+Alt+S"` | Key combination that opens and closes the stack |
| `maxItems` | `6` | Size of the stack, `3` to `10` |
| `debounceMs` | `500` | How long a program has to stay in front before it counts, in milliseconds, up to `10000` |
| `theme` | `"auto"` | `"auto"` follows Windows, `"light"` or `"dark"` sets the appearance |
| `language` | `"auto"` | Language of the program, see [below](#8-language) |
| `ignoreProcesses` | Explorer, search, start menu and others | File names of programs that never appear. Your list replaces the default one, so add to the existing entries instead of deleting them. |
| `seedItems` | Notepad | Programs shown while the history is empty |

Each entry in `seedItems` has a `path` and can have a `name`, `args` (command line arguments) and `workdir` (the folder the
program starts in). Variables such as `%USERPROFILE%` work in `path`, `args` and `workdir`.

Write every backslash twice, as in `C:\\Tools\\app.exe`, and put a comma between entries, but none after the last one.

## 8. Language

LaunchStack is not limited to certain languages. English and German are included, and more can be added without changing
the program.

With `"language": "auto"` it follows the display language of Windows and uses English if there is no translation. To set
the language yourself, enter its code, for example `"en"` or `"de"`, and choose **Reload configuration**.

To add a language, put its two translation files, for example `launchstack-fr.mo` and `core-fr.mo`, into a folder `lang`
next to `launchstack.exe` and restart. With `"auto"` the language is used if it matches that of Windows, otherwise enter
`"language": "fr"`. The [project page](../README.md#übersetzungen) explains how to create the files (in German).

The names of the programs come from the programs themselves and are not translated.

## 9. History and privacy

LaunchStack keeps the stack in `%APPDATA%\LaunchStack\history.json`, so it is still there after a restart. The file stays on
your computer. It also contains the last window titles, which can include the names of documents or web pages.

To clear the history, quit LaunchStack, delete `history.json` and start it again. To remove a single program, select it in
the stack and press `Del`.

## 10. Troubleshooting

| Problem | Solution |
|---|---|
| Nothing seems to happen after starting | LaunchStack runs in the background. Look for its icon next to the clock, if necessary behind the `^` arrow, and press the hotkey. |
| “LaunchStack is already running” | It has been started before. Use the hotkey or the tray icon. |
| “The hotkey … is already in use” | Another program uses the same combination. Choose a different one with **Change hotkey …**. |
| “The default settings are used” | The configuration file contains a mistake, often a missing comma or a single backslash. The message says where. Your file is not changed: correct it and choose **Reload configuration**. |
| A program does not appear in the stack | It may be listed in `ignoreProcesses`, or its window was in front too briefly, see `debounceMs`. Windows without a title are never recorded. |
| A program starts without its usual document or profile | LaunchStack cannot see the arguments another program was started with. Add the program to `seedItems` with its `args`, then clear the history. |
| A program starts again although it is already running | Windows on other virtual desktops are not found. |
| You want the original settings back | Quit LaunchStack, rename or delete `launchstack.json` and start it again. |
