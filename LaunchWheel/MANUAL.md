# LaunchWheel – User Manual

English | [Deutsch](MANUAL.de.md)

LaunchWheel is a small application launcher for Windows that stays in the background. Press the hotkey and a vertical
wheel of programs appears at the edge of the screen. Turn it with the mouse wheel and click the program you want.

![The wheel at the right edge of the screen, Explorer in focus](docs/images/wheel.png)

## Contents

1. [Installation](#1-installation)
2. [Quick start](#2-quick-start)
3. [Using the wheel](#3-using-the-wheel)
4. [Tray menu](#4-tray-menu)
5. [Changing the hotkey](#5-changing-the-hotkey)
6. [Setting up your programs](#6-setting-up-your-programs)
7. [Options](#7-options)
8. [Language](#8-language)
9. [Troubleshooting](#9-troubleshooting)
10. [Mouse and key reference](#10-mouse-and-key-reference)

## 1. Installation

LaunchWheel needs 64-bit Windows 10 or 11. There are two ways to get it:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchwheel/launchwheel-setup.exe):** installs for the
  current user, without administrator rights, and adds a Start menu entry.
- **[Portable exe](https://github.com/Latz/Launcher/releases/download/launchwheel/launchwheel.exe):** a single file. Put
  it in any folder and start it.

The files are not signed, so Windows SmartScreen may show a warning the first time. If you downloaded the file from the
links above, choose *More info* and then *Run anyway*.

The configuration is in `%APPDATA%\SideWheel\config.json`. If there is a `config.json` next to the exe, LaunchWheel uses
that one instead, so you can carry the program and its configuration together in one folder.

**Starting with Windows:** select *Start with Windows* in the installer. For the portable exe, press `Win + R`, enter
`shell:startup` and put a shortcut to the exe into the folder that opens.

**Updating:** quit LaunchWheel (tray icon → *Quit*), then run the new installer or replace the exe. Your configuration is
kept.

**Uninstalling:** uninstall it in the Windows settings. For the portable exe, quit LaunchWheel and delete the file and
the startup shortcut. The configuration stays in `%APPDATA%\SideWheel`; delete that folder if you no longer need it.

## 2. Quick start

After starting, LaunchWheel shows no window, only an icon in the notification area next to the clock. If you cannot see
it, look behind the small `^` arrow.

1. Press **Alt + Space**. The wheel appears at the left or right edge of the screen, whichever is closer to the mouse
   pointer.
2. Turn the **mouse wheel** until the program you want has the white ring around it. Its name appears below the wheel.
3. **Click** the program. It starts and the wheel disappears.

You do not have to bring a program into focus first: clicking one of its two neighbours above or below works as well.

On first launch the wheel contains eight Windows programs. [Section 6](#6-setting-up-your-programs) explains how to
replace them with your own.

## 3. Using the wheel

### Choosing a program

The large circle with the white ring is the program in focus. It is at the height of the mouse pointer, unless the pointer
is close to the top or bottom of the screen. Turning the mouse wheel down by one notch brings the next program into focus,
turning it up goes back. The wheel has no end, so you can keep turning in either direction.

![The wheel after two notches down: Notepad is now in focus](docs/images/wheel-turned.png)

Turning works wherever the mouse pointer is. To start a program, click its circle. This works for the program in focus and the
two circles above and below it. The faded circles further out are only a preview: turn the wheel to reach them, a click on
them closes the wheel.

| Mouse button | Result |
|---|---|
| **Left** | Starts the program |
| **Middle** (press the wheel) | Starts it as administrator; Windows asks for confirmation |
| **Right** | Shows the file in Explorer. Entries that are not a file or folder, such as web addresses, are opened instead. |

The wheel remembers the program in focus. The next time you open it, the same one is in focus, until you quit LaunchWheel
or reload the configuration.

### Closing without starting anything

Press **Esc** or the hotkey again, or click next to the circles. The wheel closes as well when another
window becomes active.

## 4. Tray menu

A left click on the LaunchWheel icon in the notification area opens the wheel. A right click opens the menu:

| Entry | Result |
|---|---|
| **Change hotkey …** | Opens a small window for a new key combination, see [below](#5-changing-the-hotkey) |
| **Reload configuration** | Applies changes you made in the configuration file |
| **Open configuration** | Opens the configuration file in the program registered for `.json` files, otherwise in Notepad |
| **Quit** | Ends LaunchWheel |

## 5. Changing the hotkey

Choose **Change hotkey …** in the tray menu and press the new combination. It is saved and active as soon as you release
the key. **Esc** cancels.

![The window for changing the hotkey](docs/images/hotkey.png)

- Possible keys are `A`–`Z`, `0`–`9`, `F1`–`F24`, `Space`, `Tab` and `Enter`, together with at least one of `Ctrl`, `Alt`,
  `Shift` and `Win`.
- `Shift` alone is only accepted together with a function key. With any other key you could no longer type it normally.
- If Windows or another program already uses the combination, LaunchWheel tells you. Press it a second time to use it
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

The first entry is in focus when LaunchWheel starts, the others follow below it. Add or remove as many as you like, but keep
at least one. Only the circles near the focus are visible; turn the wheel to reach the others.

| Field | Meaning |
|---|---|
| `target` | What to start: a program, document, folder, shortcut (`.lnk`), web address or Windows address such as `ms-settings:`. Required; entries without it are skipped. |
| `label` | Name shown below the wheel. Without it, the target is used. |
| `args` | Command line arguments for the program |
| `workdir` | Folder the program starts in. Without it, the program starts in the folder LaunchWheel itself was started in. |
| `color` | Colour of the circle as `#RRGGBB`. Without it, or if it is invalid, LaunchWheel chooses one. |

Things to know about the file:

- Write every backslash twice: `C:\\Tools\\app.exe`.
- Put a comma between entries, but none after the last one.
- Variables such as `%USERPROFILE%` work in `target`, `args` and `workdir`.
- For a shortcut, LaunchWheel uses its target, arguments and folder. `args` and `workdir` in the configuration take
  precedence.
- LaunchWheel takes the icon from the target. If there is none, the circle shows the first letter of the label.

Example with arguments and a working folder:

```json
{"label": "Server log", "target": "powershell.exe", "args": "-NoExit -Command Get-Content server.log -Wait", "workdir": "D:\\Server", "color": "#3A5BC7"}
```

## 7. Options

These options are at the top level of the configuration file, next to `slots`. Options you leave out use the default.

| Option | Default | Meaning |
|---|---|---|
| `hotkey` | `"Alt+Space"` | Key combination that opens and closes the wheel, for example `"Ctrl+Shift+F9"` |
| `side` | `"auto"` | `"left"` or `"right"`: always at this edge. `"auto"`: at the edge of the screen half that contains the mouse pointer. |
| `curve_dip` | `30` | How far the wheel bulges into the screen. `0` arranges the circles in a straight line. |
| `slot_spacing_dip` | `64` | Distance between the circles, at least `16` |
| `visible_half_slots` | `4.5` | How far the wheel reaches above and below the focus, measured in circles, at least `1`. Higher values make the wheel taller and let more circles respond to clicks. |
| `spring_omega` | `20` | How fast the wheel turns; higher values are faster |
| `language` | `"auto"` | Language of the menus and messages, see [below](#8-language) |

## 8. Language

LaunchWheel is available in English and German. With `"language": "auto"` it follows the display language of Windows and
uses English if there is no translation. To set the language yourself, enter `"en"` or `"de"` and choose
**Reload configuration**.

The names in the wheel are your own labels from the configuration file, so they are not translated. Only when LaunchWheel
creates the file for the first time does it write them in the current language.

Further languages can be added without changing the program: put the translation files, for example `launchwheel-fr.mo` and
`core-fr.mo`, into a folder `lang` next to `launchwheel.exe`, then set `"language": "fr"`. The
[project page](../README.md#übersetzungen) explains how to create them (in German).

## 9. Troubleshooting

| Problem | Solution |
|---|---|
| Nothing seems to happen after starting | LaunchWheel runs in the background. Look for its icon next to the clock, if necessary behind the `^` arrow, and press the hotkey. |
| “The hotkey … is already in use” and LaunchWheel does not start | Another program uses the combination. Quit that program, or enter a different `hotkey` in the configuration file, then start LaunchWheel again. |
| The hotkey opens a different program, or nothing | Another program uses the same combination. Choose a different one with **Change hotkey …**. |
| “The default settings are used” | The configuration file contains a mistake, often a missing comma or a single backslash. The message says where. Your file is not changed: correct it and choose **Reload configuration**. |
| Changes in the configuration file have no effect | Save the file and choose **Reload configuration**. |
| “Could not be started” | The target does not exist or cannot be opened. Check `target` in the configuration file. |
| A circle shows a letter instead of an icon | Windows provides no icon for the target. Check the path; for web addresses this can be normal. |
| You want the original programs back | Quit LaunchWheel, rename or delete `%APPDATA%\SideWheel\config.json` and start it again. This also resets all other options. |

## 10. Mouse and key reference

| Input | Result |
|---|---|
| `Alt + Space` (default) | Open or close the wheel |
| Mouse wheel | Turn the wheel |
| Left click | Start |
| Middle click | Start as administrator |
| Right click | Show in Explorer |
| `Esc`, click next to the circles | Close |
