# LaunchDaisy – User Manual

English | [Deutsch](MANUAL.de.md)

LaunchDaisy is a small application launcher for Windows that stays in the background. Press the hotkey and a ring of
programs opens around the mouse pointer. Turn the ring with the mouse wheel and click, or click a program directly.

![The ring with eight programs, Notepad in focus at the top](docs/images/ring.png)

## Contents

1. [Installation](#1-installation)
2. [Quick start](#2-quick-start)
3. [Using the ring](#3-using-the-ring)
4. [Tray menu](#4-tray-menu)
5. [Changing the hotkey](#5-changing-the-hotkey)
6. [Setting up your programs](#6-setting-up-your-programs)
7. [Options](#7-options)
8. [Language](#8-language)
9. [Troubleshooting](#9-troubleshooting)
10. [Mouse and key reference](#10-mouse-and-key-reference)

## 1. Installation

LaunchDaisy needs 64-bit Windows 10 or 11. There are two ways to get it:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchdaisy/launchdaisy-setup.exe):** installs for the
  current user, without administrator rights, and adds a Start menu entry.
- **[Portable exe](https://github.com/Latz/Launcher/releases/download/launchdaisy/launchdaisy.exe):** a single file. Put
  it in any folder and start it.

The files are not signed, so Windows SmartScreen may show a warning the first time. If you downloaded the file from the
links above, choose *More info* and then *Run anyway*.

Both variants keep their configuration in `%APPDATA%\LaunchDaisy\config.json`.

**Starting with Windows:** select *Start with Windows* in the installer. For the portable exe, press `Win + R`, enter
`shell:startup` and put a shortcut to the exe into the folder that opens.

**Updating:** quit LaunchDaisy (tray icon → *Quit*), then run the new installer or replace the exe. Your configuration is
kept.

**Uninstalling:** uninstall it in the Windows settings. For the portable exe, quit LaunchDaisy and delete the file and
the startup shortcut. The configuration stays in `%APPDATA%\LaunchDaisy`; delete that folder if you no longer need it.

## 2. Quick start

After starting, LaunchDaisy shows no window, only an icon in the notification area next to the clock. If you cannot see
it, look behind the small `^` arrow.

1. Press **Alt + Space**. The ring opens around the mouse pointer.
2. Turn the **mouse wheel** until the program you want is at the top. Its name appears in the middle of the ring.
3. **Click** in the middle. The program starts and the ring disappears.

You do not have to turn the ring: clicking any program in it starts that program.

On first launch the ring contains eight Windows programs. [Section 6](#6-setting-up-your-programs) explains how to
replace them with your own.

## 3. Using the ring

### Choosing a program

The circle at the top marks the program in focus. Turning the wheel down by one notch brings the next program clockwise
into focus, turning it up goes back. The ring has no end, so you can keep turning in either direction.

![The ring after two notches down: Calculator is now in focus](docs/images/ring-turned.png)

A click on a program always means that program. A click anywhere else inside the disc means the program in focus.

| Mouse button | Result |
|---|---|
| **Left** | Starts the program |
| **Middle** (press the wheel) | Starts it as administrator; Windows asks for confirmation |
| **Right** | Shows the file in Explorer. Entries that are not a file or folder with a full path, such as web addresses, are opened instead. |

The ring remembers the program in focus. The next time you open it, the same one is at the top, until you quit
LaunchDaisy.

### Closing without starting anything

Press **Esc** or the hotkey again, or click outside the disc. That click also reaches the window under the pointer. The
ring closes as well when another window becomes active.

## 4. Tray menu

Click the LaunchDaisy icon in the notification area with the left or right mouse button:

| Entry | Result |
|---|---|
| **Change hotkey …** | Opens a small window for a new key combination, see [below](#5-changing-the-hotkey) |
| **Reload configuration** | Applies changes you made in the configuration file |
| **Open configuration** | Opens the configuration file in the program registered for `.json` files, otherwise in Notepad |
| **Quit** | Ends LaunchDaisy |

## 5. Changing the hotkey

Choose **Change hotkey …** in the tray menu and press the new combination. It is saved and active as soon as you release
the key. **Esc** cancels.

![The window for changing the hotkey](docs/images/hotkey.png)

- Possible keys are `A`–`Z`, `0`–`9`, `F1`–`F24`, `Space`, `Tab` and `Enter`, together with at least one of `Ctrl`, `Alt`,
  `Shift` and `Win`.
- `Shift` alone is only accepted together with a function key. With any other key you could no longer type it normally.
- If Windows or another program already uses the combination, LaunchDaisy tells you. Press it a second time to use it
  anyway, or press a different one.

If you use several launchers from this collection, give each one its own hotkey. They all start with `Alt + Space`.

## 6. Setting up your programs

The programs are listed in the configuration file. Choose **Open configuration** in the tray menu, edit the `slots`
section, save the file, then choose **Reload configuration**.

```json
{
  "hotkey": "Alt+Space",
  "slots": [
    {"label": "Notepad", "target": "%SystemRoot%\\System32\\notepad.exe", "color": "#4C8BF5"},
    {"label": "Projects", "target": "D:\\Projects", "color": "#F2B134"},
    {"label": "Wikipedia", "target": "https://www.wikipedia.org", "color": "#6C6C80"}
  ]
}
```

The first entry is at the top when LaunchDaisy starts, the others follow clockwise. Add or remove as many as you like,
but keep at least one. With more than about twelve entries the circles begin to overlap.

| Field | Meaning |
|---|---|
| `target` | What to start: a program, document, folder, shortcut (`.lnk`), web address or Windows address such as `ms-settings:`. Required; entries without it are skipped. |
| `label` | Name shown in the middle of the ring. Without it, the file name is used. |
| `args` | Command line arguments for the program |
| `workdir` | Folder the program starts in. Without it, the folder of the program file is used. |
| `color` | Colour of the circle as `#RRGGBB`. Without it, or if it is invalid, the circle is blue. |

Things to know about the file:

- Write every backslash twice: `C:\\Tools\\app.exe`.
- Put a comma between entries, but none after the last one.
- Variables such as `%USERPROFILE%` work in `target`, `args` and `workdir`.
- For a shortcut, LaunchDaisy uses its target, arguments and folder. `args` and `workdir` in the configuration take
  precedence.
- LaunchDaisy takes the icon from the target. If there is none, the circle shows the first letter of the label.

Example with arguments and a working folder:

```json
{"label": "Server log", "target": "powershell.exe", "args": "-NoExit -Command Get-Content server.log -Wait", "workdir": "D:\\Server", "color": "#3A5BC7"}
```

## 7. Options

These options are at the top level of the configuration file, next to `slots`. Options you leave out use the default.

| Option | Default | Meaning |
|---|---|---|
| `hotkey` | `"Alt+Space"` | Key combination that opens and closes the ring, for example `"Ctrl+Shift+F9"` |
| `open_at_cursor` | `true` | `true`: the ring opens around the mouse pointer. `false`: it opens in the middle of the screen that contains the pointer. |
| `animation_speed` | `1.0` | How fast the ring turns, from `0.25` (slow) to `4.0` (fast) |
| `mouse_trigger` | `""` | `"XButton1"` or `"XButton2"`: this thumb button of the mouse opens and closes the ring as well. It then no longer works in other programs, for example as *Back* in the browser. Empty: off. |
| `language` | `"auto"` | Language of the menus and messages, see [below](#8-language) |

## 8. Language

LaunchDaisy is available in English and German. With `"language": "auto"` it follows the display language of Windows and
uses English if there is no translation. To set the language yourself, enter `"en"` or `"de"` and choose
**Reload configuration**.

The names in the ring are your own labels from the configuration file, so they are not translated. Only when LaunchDaisy
creates the file for the first time does it write them in the current language.

Further languages can be added without changing the program: put the translation files, for example `launchdaisy-fr.mo` and
`core-fr.mo`, into a folder `lang` next to `launchdaisy.exe`, then set `"language": "fr"`. The
[project page](../README.md#übersetzungen) explains how to create them (in German).

## 9. Troubleshooting

| Problem | Solution |
|---|---|
| Nothing seems to happen after starting | LaunchDaisy runs in the background. Look for its icon next to the clock, if necessary behind the `^` arrow, and press the hotkey. |
| “LaunchDaisy is already running” | It has been started before. Use the hotkey or the tray icon. |
| The hotkey opens a different program, or nothing | Another program uses the same combination. Choose a different one with **Change hotkey …**. |
| “The default settings are used” | The configuration file contains a mistake, often a missing comma or a single backslash. The message says where. Your file is not changed: correct it and choose **Reload configuration**. |
| Changes in the configuration file have no effect | Save the file and choose **Reload configuration**. |
| “Launch failed” | The target does not exist or cannot be opened. Check `target` in the configuration file. |
| A circle shows a letter instead of an icon | Windows provides no icon for the target. Check the path; for web addresses this can be normal. |
| The *Back* button of the mouse no longer works | It is set as `mouse_trigger`. Set the option to `""` and reload. |
| You want the original programs back | Quit LaunchDaisy, rename or delete `%APPDATA%\LaunchDaisy\config.json` and start it again. This also resets all other options. |

## 10. Mouse and key reference

| Input | Result |
|---|---|
| `Alt + Space` (default) | Open or close the ring |
| Thumb button, if set as `mouse_trigger` | Open or close the ring |
| Mouse wheel | Turn the ring |
| Left click | Start |
| Middle click | Start as administrator |
| Right click | Show in Explorer |
| `Esc`, click outside the disc | Close |
