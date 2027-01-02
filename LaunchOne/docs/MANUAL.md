# LaunchOne – User Manual

English | [Deutsch](MANUAL.de.md)

LaunchOne starts programs with two key presses: a hotkey opens a tile, and a single key launches the
program you assigned to it. There is no search box and no list. You simply remember
"`e` = Explorer, `t` = Terminal".

The user interface is available in English and German. This manual uses the English labels; see
[Appearance and language](#7-appearance-and-language) for how to switch.

## Contents

1. [Installation](#1-installation)
2. [First steps](#2-first-steps)
3. [Launching programs](#3-launching-programs)
4. [Assigning keys](#4-assigning-keys)
5. [The settings window](#5-the-settings-window)
6. [The tray icon](#6-the-tray-icon)
7. [Appearance and language](#7-appearance-and-language)
8. [The configuration file](#8-the-configuration-file)
9. [Animations](#9-animations)
10. [Starting with Windows](#10-starting-with-windows)
11. [Troubleshooting](#11-troubleshooting)
12. [Uninstalling](#12-uninstalling)

---

## 1. Installation

LaunchOne needs no installer. It is a single file, `launchone.exe`.

1. Put `launchone.exe` into any folder, for example `C:\Tools\LaunchOne\`.
2. Start it with a double-click.

Windows 10 or 11 is required.

**Portable or installed:** If there is a `config.json` next to `launchone.exe`, LaunchOne uses it. This is
handy for a USB stick. Otherwise LaunchOne keeps its settings in `%APPDATA%\KineticLauncher\config.json`.

## 2. First steps

No window appears after the start, only an icon in the notification area of the taskbar (tray) next to the
clock. If you cannot see it, it may be hidden behind the small arrow `^`.

1. Press **`Alt + Space`**. The tile appears in the center of the screen.
2. Press **`?`**. The tile shows which keys are assigned.
3. Press **`n`**. Notepad starts and the tile fades out.

These keys are assigned on first start:

| Key | Program |
|---|---|
| `e` | Explorer |
| `t` | Windows Terminal |
| `c` | Command Prompt |
| `p` | PowerShell |
| `n` | Notepad |
| `s` | Windows Settings |
| `1` | Calculator |

You can change, delete or add any of them, see [Assigning keys](#4-assigning-keys).

<p align="center">
  <img src="images/tile-sunflower-dark.png" width="200" alt="The tile waiting for a key">
  <img src="images/tile-overview-dark.png" width="200" alt="Overview after pressing ?">
  <img src="images/tile-launch-dark.png" width="200" alt="Confirmation after the launch">
</p>

## 3. Launching programs

| Keys | Effect |
|---|---|
| `Alt + Space` | open the tile; press again to close it |
| an assigned key | launch the program, the tile fades out |
| `Shift` + key | launch the program, **the tile stays open**, e.g. to launch several programs in a row |
| `Ctrl` + key | launch the program **as administrator** (Windows asks for confirmation) |
| `Ctrl` + `Shift` + key | start a **new instance**, even if the key normally brings a running window to the front |
| `?` | show or hide the overview of all keys |
| hold `F1` or `Tab` | overview while the key is held |
| `Esc` or a click next to the tile | close the tile |

- The program starts immediately. The animation on the tile is only a confirmation and slows nothing down.
- If you press an **unassigned key**, the tile briefly shakes in red and stays open.
- The tile opens on the screen that contains the mouse pointer.
- **AltGr** does not count as `Ctrl`, so characters such as `@` or `€` can be assigned normally.

## 4. Assigning keys

There are three ways.

### a) Drag and drop (fastest)

1. Open the tile with `Alt + Space`.
2. Drag an `.exe` or a shortcut (`.lnk`) from Explorer, the desktop or the Start menu onto the tile.
3. The tile shows the icon and name of the program and asks for a key.
4. Press the desired key. Done.

If the key is already assigned, a message appears and you can choose another one. `Esc` cancels.

> **Tip:** Open the tile *before* you start dragging. It stays open while you drag a file.

### b) In the settings window

Double-click the tray icon, see [The settings window](#5-the-settings-window). Here you can edit
everything, including arguments, folders and web addresses.

### c) Directly in the file

Choose "Open configuration file" in the tray menu, edit the file and save it. LaunchOne picks up the change
the next time the tile opens; "Reload configuration" in the tray menu works too. The format is described in
[The configuration file](#8-the-configuration-file).

### What can a key launch?

| Target | Example |
|---|---|
| program in the search path | `notepad.exe`, `wt.exe`, `mspaint` |
| program with its full path | `C:\Program Files\Mozilla Firefox\firefox.exe` |
| shortcut | `C:\Users\me\Desktop\Game.lnk` |
| folder | `C:\Users\me\Downloads` |
| file (opens in its associated program) | `D:\Notes\todo.txt` |
| web address | `https://github.com` |
| Windows address | `ms-settings:`, `ms-settings:display` |
| with environment variables | `%USERPROFILE%\Documents` |

**Arguments** are passed to the program, for example `--new-window` for a browser or `-d C:\Projects` for
Windows Terminal.

**Keys** are exactly one character: letters, digits, umlauts and punctuation (`#`, `.`, `ß` …).
`?` is reserved for the overview.

## 5. The settings window

Open it with a double-click on the tray icon or with right click → "Settings …".

### "Keys" tab

- All assigned keys are listed on the left. Click one to select it.
- Edit the selected key on the right:
  - **Key:** the character that launches
  - **Label:** name on the tile and in the overview. If empty, the file name is used.
  - **Target:** program, file, folder or address. **"Browse …"** lets you pick a file.
  - **Arguments:** optional
  - **Bring running window to front instead of starting again:** If the program is already running, the key
    brings its window to the front instead of opening a second instance (`focus_or_launch`, see
    [chapter 8](#8-the-configuration-file)). Macros do not have this switch; there it is set per step in the file.
- **"+ New key"** adds an empty entry.
- **"Delete key"** removes the selected key after asking for confirmation.

<p align="center"><img src="images/settings-keys-dark.png" width="600" alt="Keys tab of the settings window"></p>

### "General" tab

- **Hotkey to open:** Click it and press the new combination. It needs at least one of `Ctrl`, `Alt`, `Shift`
  or `Win` plus `A`–`Z`, `0`–`9`, `F1`–`F24`, Space, Tab or Enter. `Esc` cancels.
- **Case-sensitive keys:** When enabled, `t` and `T` can launch different programs. `Shift + t` then launches
  the program of `T`, and the tile does *not* stay open.
- **Open at the mouse pointer:** The tile appears under the mouse pointer instead of in the screen center.
- **Fade-out after launch:** How long the launch animation remains visible, from 60 to 1000 ms (up to 2000 in
  the file).
- **Language:** Click it to choose from the available languages, see [Appearance and language](#7-appearance-and-language).

<p align="center"><img src="images/settings-general-light.png" width="600" alt="General tab of the settings window, light mode"></p>

**Save** applies everything immediately. **Cancel**, `Esc` or closing the window discards the changes;
LaunchOne asks first if there are unsaved ones. If an entry is invalid, such as a key assigned twice or a
missing target, the window shows a message and stays open.

## 6. The tray icon

| Action | Effect |
|---|---|
| left click | open the tile, even if the hotkey is not available |
| double-click | open the settings |
| right click | menu |

The menu contains:

- **Settings …**
- **Open configuration file:** opens `config.json` in the editor
- **Reload configuration:** applies changes you made to the file by hand
- **Light mode:** switches between light and dark
- **Start with Windows:** turns autostart on and off
- **Exit**

Messages appear as a balloon at the tray icon, for example when the hotkey is already in use, a launch
failed or `config.json` is invalid.

## 7. Appearance and language

- **Light or dark:** At first LaunchOne follows the app mode of Windows (Settings → Personalization → Colors)
  and switches along immediately when you change it. "Light mode" in the tray menu fixes the appearance;
  from then on LaunchOne no longer follows Windows. To return to automatic mode, set `"theme": "system"` in
  the configuration file.
- **Language:** With "Auto", LaunchOne follows the display language of Windows and uses English if there is no
  translation. Choose a language permanently in the settings window ("General" tab); it takes effect when you
  save. English and German are included. The labels of your keys stay as they are.

Further languages can be added without changing the program: put a translation file such as `launchone-fr.mo` into a
folder `lang` next to `launchone.exe` and restart. The language then appears in the settings. The [README](../README.md#translations)
explains how to create the file.

<p align="center">
  <img src="images/tile-cube-dark.png" width="200" alt="Dark mode">
  <img src="images/tile-cube-light.png" width="200" alt="Light mode">
</p>

## 8. The configuration file

Location: `config.json` next to the exe (portable), otherwise `%APPDATA%\KineticLauncher\config.json`.

```json
{
  "hotkey": "Alt+Space",
  "theme": "system",
  "language": "auto",
  "case_sensitive": false,
  "open_at_cursor": false,
  "outro_duration_ms": 180,
  "bindings": {
    "e": { "label": "Explorer", "target": "explorer.exe", "args": "" },
    "d": { "label": "Downloads", "target": "%USERPROFILE%\\Downloads", "args": "" },
    "g": { "label": "GitHub", "target": "https://github.com", "args": "" }
  }
}
```

| Field | Meaning | Default |
|---|---|---|
| `hotkey` | modifiers (`Alt`, `Ctrl`/`Strg`, `Shift`, `Win`) + key (`A`–`Z`, `0`–`9`, `F1`–`F24`, `Space`, `Tab`, `Enter`), joined with `+`, e.g. `Ctrl+Alt+Space` | `Alt+Space` |
| `theme` | `system`, `dark` or `light` | `system` |
| `language` | `auto` (display language of Windows), `en`, `de` or the code of an added language | `auto` |
| `case_sensitive` | `t` and `T` can be assigned separately | `false` |
| `open_at_cursor` | tile at the mouse pointer instead of in the center | `false` |
| `outro_duration_ms` | duration of the launch animation in ms (60–2000) | `180` |
| `bindings` | key → entry with `target` (required), `label` and `args` (optional) | – |

Every entry (and every macro step) also supports:

| Field | Meaning | Default |
|---|---|---|
| `workdir` | working directory; empty = folder of the program | – |
| `focus_or_launch` | if the program is already running, bring its window to the front (also from the minimized state) instead of starting a new instance | `false` |
| `match_process` | exe name of the running process, e.g. `vivaldi.exe`; empty = derived from `target`, also through shortcuts | – |
| `match_title` | part of the window title (case-insensitive), to choose between several windows of the same program | – |
| `type` | `single` or `macro` | `single` |

For single keys, `focus_or_launch` can also be switched in the settings window. When a key brings a window to
the front instead of launching, a frame contracts on the tile and ◎ appears before the name. As administrator
(`Ctrl`) and with `Ctrl + Shift`, the program is always started anew; `Ctrl + Shift` starts it without
administrator rights and closes the tile. For keys without `focus_or_launch`, `Ctrl + Shift` still means
"as administrator, tile stays open". LaunchOne finds main windows as shown by Alt+Tab. If the program hangs,
LaunchOne does not bring it to the front, to avoid freezing along with it.

**Macros** launch several programs with one key. Each step has the same fields as a normal key:

```json
"w": {
  "type": "macro",
  "label": "Workspace",
  "steps": [
    { "label": "Browser", "target": "C:\\Program Files\\Vivaldi\\Application\\vivaldi.exe", "focus_or_launch": true },
    { "label": "Editor", "target": "code.exe", "args": "D:\\Projects", "focus_or_launch": true, "match_title": "Projects" },
    { "label": "Terminal", "target": "wt.exe" }
  ]
}
```

The steps start one after another, `stagger_ms` apart (default 130 ms, 0–2000). Each step fires its own wave
on the tile and briefly shows icon and name, e.g. "2/3 Editor"; a window brought to the front is marked
with ◎. If a step fails, a short red ring flashes and a balloon names the step; the remaining steps continue.
After the last step the tile fades for `close_after_ms` (default: `outro_duration_ms`) and disappears; with
`Shift` it stays open. If you close the tile earlier (`Esc`, hotkey, reload), the remaining steps start
immediately. A macro has at most 255 steps.

<p align="center">
  <img src="images/macro-step1.png" width="190" alt="Step 1 of 3: running Paint brought to the front (◎)">
  <img src="images/macro-step2.png" width="190" alt="Step 2 of 3: Command Prompt starts">
  <img src="images/macro-step3.png" width="190" alt="Step 3 of 3: PowerShell starts">
  <img src="images/macro-failed.png" width="190" alt="Failed step: red ring">
</p>

*A macro with three steps: Paint was already running and is only brought to the front (◎), then Command Prompt
and PowerShell start. Right: step 2 of another macro cannot find its target.*

An old `color` field does no harm, it is ignored. Macros are edited in the file; the settings window shows
them but only changes their key and label and leaves the steps untouched. If a key gets a new target in the
settings window, `match_process`, `match_title` and `workdir` are dropped because they belonged to the old
program. An empty label becomes the file name (for macros, the key).

**Notes:**

- A backslash is doubled in JSON: `"C:\\Tools\\app.exe"`.
- Unknown fields are kept when saving from the settings window.
- If the file is invalid, LaunchOne reports it at the tray icon and continues with the previous
  configuration. On the very first start it uses the default keys.
- LaunchOne saves the file in such a way that a crash or power failure while saving does not damage it.

## 9. Animations

Each time it opens, the tile picks one of 27 animations at random, never the same one twice in a row. Each
has a calm form while the tile is waiting and its own effect when a program is launched.

Ripple · Lissajous · Particles · Orbit · Vortex · Equalizer · Polygons · Waves · Grid ·
Sunflower · Radar · ECG · Helix · Rays · Rose · Arcs · Tunnel · Stars · Clock · Pendulum ·
Snow · Spirograph · Honeycomb · Balls · Infinity · Cube · Blob

The animations need hardly any power. While the tile is closed, LaunchOne uses 0 % CPU.

## 10. Starting with Windows

Right-click the tray icon → "Start with Windows". A check mark shows that autostart is active; a second click
turns it off. LaunchOne enters the path of the exe under
`HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run`. If you have moved the exe, the check mark
is gone: one click enters the new path.

LaunchOne only runs once. A second start exits immediately.

## 11. Troubleshooting

**The hotkey does not respond.**
Another program is already using it. LaunchOne reports this at the tray icon on start. Choose another hotkey in
the settings window, for example `Ctrl+Alt+Space`. Until then, a left click on the tray icon opens the tile.

**"Launch failed"**
The target no longer exists or the path is wrong. Check the target in the settings window. Programs without a
full path must be in the Windows search path.

**"config.json is invalid"**
The balloon names the cause, such as a duplicate key, a missing `target` or a JSON syntax error. Correct the
file; it is reloaded the next time the tile opens. Saving in the settings window overwrites an invalid
file with a valid one.

**`focus_or_launch` always starts a new instance.**
The running process has a different name than the target. Examples are starter programs, redirected programs
(such as `notepad.exe` → `Notepad2.exe`) and Store apps (their windows belong to `ApplicationFrameHost.exe`).
Enter the correct name as `match_process`; Task Manager shows it under "Details". Programs that only run in
the notification area and have no visible window are not found.

**A program has no icon on the tile.**
Targets on network drives (`\\server\…` or mapped drives) deliberately get no icon. Otherwise an
unreachable server would freeze LaunchOne. Launching still works. Web addresses and `ms-settings:` have no
icon either.

**Drag and drop does not work.**
Open the tile *before* dragging. Only `.exe` and `.lnk` files can be dragged. Enter other targets such as
folders or addresses in the settings window.

**The overview (`?`) is very cramped.**
From about 48 keys the rows become small.

## 12. Uninstalling

1. Right-click the tray icon → turn off "Start with Windows" if active, then "Exit".
2. Delete `launchone.exe`.
3. Optionally delete the settings: the folder `%APPDATA%\KineticLauncher` or the `config.json` next to the
   exe.

LaunchOne writes only the autostart entry to the registry, and only if you turn it on.
