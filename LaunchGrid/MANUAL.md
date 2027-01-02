# LaunchGrid – User Manual

English | [Deutsch](MANUAL.de.md)

LaunchGrid is a small application launcher for Windows that stays in the background. Press the hotkey, choose a tile
(usually with **one** key), done. There is no search box and nothing to type.

The user interface is available in English and German. This manual uses the English labels; see [Language](#language)
for how to switch.

## Contents

1. [Installation](#1-installation)
2. [Quick start](#2-quick-start)
3. [Opening and closing](#3-opening-and-closing)
4. [Using the keyboard](#4-using-the-keyboard)
5. [Using the mouse](#5-using-the-mouse)
6. [Setting up tiles](#6-setting-up-tiles)
7. [Pages](#7-pages)
8. [Settings](#8-settings)
9. [Tray menu and light/dark mode](#9-tray-menu-and-lightdark-mode)
10. [Configuration file](#10-configuration-file)
11. [Recipes](#11-recipes)
12. [Troubleshooting](#12-troubleshooting)
13. [Known limitations](#13-known-limitations)
14. [Shortcut reference](#14-shortcut-reference)

## 1. Installation

LaunchGrid needs 64-bit Windows 10 or 11. There are two ways to get it:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchgrid/launchgrid-setup.exe):** installs for the
  current user, without administrator rights, and adds a Start menu entry.
- **[Portable exe](https://github.com/Latz/Launcher/releases/download/launchgrid/launchgrid.exe):** a single file. Put it
  in any folder and start it.

The files are not signed, so Windows SmartScreen may show a warning the first time. If you downloaded the file from the
links above, choose *More info* and then *Run anyway*.

Both variants keep their settings in `%APPDATA%\LaunchGrid\config.json`. The portable exe does not store them next to
itself. If an old `config.json` lies next to the exe and there is none in `%APPDATA%` yet, LaunchGrid copies it there
once.

**Starting with Windows:** switch on *Start with Windows* in the [settings](#8-settings).

**Updating:** quit LaunchGrid (tray icon → *Quit*), then run the new installer or replace the exe. Your tiles and
settings are kept.

**Uninstalling:** uninstall it in the Windows settings. For the portable exe, switch off *Start with Windows* first,
then quit LaunchGrid and delete the file. Your configuration stays in `%APPDATA%\LaunchGrid`; delete that folder if you
no longer need it.

## 2. Quick start

After starting, LaunchGrid shows no window, only an icon in the notification area next to the clock. If you cannot see
it, look behind the small `^` arrow.

1. Press **Alt + Space**. The overlay appears in the middle of the screen that contains the mouse pointer.
2. Look at the small letter in the top left corner of each tile. That is its **launch key**.
3. Press one of these keys, for example **W**. The program starts and the overlay disappears.
4. Press **Alt + Space** again and drag a program, file or folder from Explorer onto a tile. The tile is saved
   immediately.
5. Press **?** to see all shortcuts, or **F2** to open the settings.

![LaunchGrid overlay with nine tiles, each with its launch key in the top left corner](docs/images/overlay-dark.png)

On first launch there are three sample pages called *Everyday*, *Dev* and *System*, filled with Windows
programs. You can change or delete all of them.

## 3. Opening and closing

| Action | Result |
|---|---|
| **Alt + Space** (default hotkey) | Opens or closes the overlay |
| Thumb button of the mouse (XButton1) | Opens or closes the overlay, if enabled in the settings |
| Left click on the tray icon | Opens the overlay |
| Starting LaunchGrid again | Opens or closes the overlay of the running instance; there is never a second one |
| **Esc** | Closes the overlay (or the shortcut list, if it is showing) |
| Click outside the overlay | Closes the overlay |
| Launching a tile | Closes the overlay, unless you [keep it open](#launch-keys) |

**If another program uses the hotkey:** LaunchGrid then intercepts the key combination itself, so it usually works
anyway and the other program no longer receives it. A warning appears at startup only if this fails too. To avoid the
conflict, choose a different hotkey in the [settings](#8-settings).

## 4. Using the keyboard

### Launch keys

| Key | Result |
|---|---|
| Launch key | Launches the tile |
| **Shift** + launch key | Launches the tile and keeps the overlay open, so you can start several programs in a row |
| **Ctrl** + launch key | Launches the tile as administrator |
| **Ctrl + Shift** + launch key | Both: as administrator, overlay stays open |

The keys follow the German QWERTZ layout. Each row of tiles uses the first keys of a keyboard row:

| Grid | Row 1 | Row 2 | Row 3 |
|---|---|---|---|
| 3×3 | `Q W E` | `A S D` | `Y X C` |
| 4×3 | `Q W E R` | `A S D F` | `Y X C V` |
| 5×3 | `Q W E R T` | `A S D F G` | `Y X C V B` |
| 6×2 | `Q W E R T Z` | `A S D F G H` | – |

On other keyboard layouts, press the key that carries the letter shown on the tile. On a US keyboard, for example, `Y`
is not in the bottom row. The numeric keypad mode below avoids this.

![A 5×3 grid with the launch keys Q to T, A to G and Y to B](docs/images/grid-5x3.png)

If *Single-key launch* is switched off, the launch key only **selects** the tile, and **Enter**
launches it.

### Selecting tiles and changing pages

| Key | Result |
|---|---|
| Arrow keys | Move the selection; it stops at the edge |
| **Enter** | Launches the selected tile; Shift and Ctrl work as above |
| **Tab** or **Space** | Next page |
| **Shift + Tab** | Previous page |
| **1** to **4** | Go straight to that page (not in numeric keypad mode) |
| **Ctrl + Z** | Undoes the last tile change, see [Undo](#undo) |
| **F2** | Opens the settings |
| **?** or **F1** | Shows or hides the shortcut list |

![The shortcut list shown over the tiles](docs/images/help.png)

### Numeric keypad mode

With *Numpad keys (3×3 only)* switched on, the tiles are arranged like the keypad:

```
7 8 9
4 5 6
1 2 3
```

- It works with the 3×3 grid only. With any other grid, LaunchGrid keeps using letters.
- The number row works as well as the keypad. **Num Lock** must be on for the keypad.
- The digits now belong to the tiles, so change pages with Tab, Space or the mouse wheel.
- To keep the overlay open with **Shift**, use the number row. Windows turns Shift + keypad digit into a navigation key.

## 5. Using the mouse

| Action | Result |
|---|---|
| Point at a tile | Selects it; after half a second a tooltip shows its full name |
| Left click | Launches the tile |
| Middle click | Launches the tile and keeps the overlay open |
| **Ctrl** + click | Launches the tile as administrator |
| Right click on a tile | Opens the [tile menu](#tile-menu) |
| Mouse wheel | Previous or next page |
| Click on a page dot at the bottom | Goes to that page |

**Moving tiles:** hold the left button on a tile for just under half a second until the pointer turns into a move
cursor, then drag the tile to its new place. If you drop it on an assigned tile, the two swap places.

To move a tile to **another page**, hold it over a page dot for a moment, or turn the mouse wheel while dragging. Then
drop it on a tile of the new page.

![Moving the Explorer tile over the Settings tile](docs/images/move-tile.png)

## 6. Setting up tiles

### Drag and drop

Open the overlay and drag something from Explorer onto a tile: a program (`.exe`), shortcut (`.lnk`), script, document
or folder. While you drag, the tile under the pointer is highlighted. The change is saved immediately.

- **Programs** get their name from the file description, as shown in Task Manager. Everything else uses the file name.
- **Shortcuts** are resolved: the tile takes over target, arguments and working directory.
- **Assigned tiles** are replaced only after you confirm.
- **Several files at once:** the first goes to the tile under the pointer, the others to the next free tiles of the page.
  If there is not enough room, you hear a warning sound and the remaining files are skipped.

### Tile editor

Right-click a tile and choose *Edit tile …*, or *Create tile …* on an empty one.

![Tile editor with name, target, arguments and working directory](docs/images/tile-editor.png)

| Field | Meaning |
|---|---|
| *Name* | Text on the tile. If empty, LaunchGrid uses the file name. |
| *Program / file / folder / address* | The target, for example a program or an address such as `https://…`. *Browse …* selects a file. |
| *Arguments* | Command line arguments, optional |
| *Working directory* | Folder in which the program starts, optional |
| *Run as administrator* | Always launch as administrator |

**Enter** or *OK* saves, **Esc** or *Cancel* discards, **Tab** moves to the next field. Saving with an empty
target clears the tile.

Programs that Windows finds on its search path, such as `notepad.exe`, need no full path. Use the full path for
everything else. Environment variables such as `%USERPROFILE%` are **not** expanded.

### Tile menu

![Tile menu](docs/images/tile-menu.png)

| Entry | Meaning |
|---|---|
| *Run as administrator* | Launch as administrator this time |
| *Always run as administrator* | Do so on every launch (check mark = on) |
| *Protect tile* | Dropped files no longer replace the tile (check mark = on) |
| *Edit tile …* / *Create tile …* | Open the tile editor |
| *Clear tile* | Remove the assignment |
| *Move to page* | Move to the first free tile of another page (only if there are several pages) |
| *Settings …* | Open the settings |

On an empty tile the menu contains only *Create tile …* and *Settings …*. The menu can also be used with the
arrow keys, Enter and Esc.

**What protection does:** files dropped from Explorer can no longer replace a protected tile; it shows *Protected*
instead. You can still edit, clear and move it.

### What the symbols mean

![A normal tile, a tile with the administrator shield, a tile with a missing target and empty tiles](docs/images/tile-states.png)

| Symbol | Meaning |
|---|---|
| Shield on the icon | Always launches as administrator |
| Grey tile with `!` | The target was not found |
| Coloured square with a letter | The target has no icon of its own, for example `ms-settings:`. It works normally. |
| `+` | Empty tile |

### Undo

**Ctrl + Z** in the overlay undoes the last tile change: dropping, moving, editing, clearing, protecting or switching
administrator mode.

Only **one** step can be undone. Saving the settings or reloading the configuration file discards it.

## 7. Pages

LaunchGrid has one to four pages. The dots at the bottom show which page is open, with its name on the left. Manage pages
in the settings (**F2**) under *PAGES*:

- **Add:** click `+` next to the heading.
- **Rename:** click the name and type, up to 24 characters. Enter confirms, Esc restores the old name.
- **Delete:** click `×`. The last remaining page cannot be deleted.

Changes take effect only when you click *Save*.

> **Careful:** deleting a page also deletes its tiles, and Ctrl + Z does not bring them back. Until you save, Esc cancels
> the deletion. After that, the only way back is the [backup copy](#backup-and-broken-files).

Each page stores up to 15 tiles, no matter which grid is selected. If you switch to a smaller grid, the tiles that no
longer fit are only hidden. They reappear when you choose a larger grid.

## 8. Settings

Open the settings with **F2** in the overlay, or with *Settings …* in the tray menu or the
tile menu. Changes take effect when you click ***Save***. **Esc** discards them. Drag the window by its
header to move it.

![Settings window with its four sections](docs/images/settings.png)

(The screenshot shows a custom hotkey and page names.)

**GRID & GEOMETRY**

| Option | Meaning | Default |
|---|---|---|
| *Grid layout* | Columns × rows: 3×3, 4×3, 5×3 or 6×2 | 3×3 |
| *Tile size* | Width × height, 80 to 200 pixels | 112 × 104 |
| *Gap* | Space between tiles, 0 to 32 pixels | 10 |

**APPEARANCE & FOCUS**

| Option | Meaning | Default |
|---|---|---|
| *Glass effect* | Overlay and menus are slightly transparent | on |
| *Show labels* | Show the tile names | on |
| *Show launch keys* | Show them on the tiles; they work even when hidden | on |
| *Focus glow* | Selected tile glows; if off, it gets a thin border instead | on |
| *Accent colour* | Blue, Cyan, Amber or Slate | Blue |
| *Language* | Click to choose from the available languages, see [Language](#language) | Auto |

**PAGES:** see [Pages](#7-pages).

**CONTROLS & HOTKEYS**

| Option | Meaning | Default |
|---|---|---|
| *Global hotkey* | Key combination that opens and closes the overlay | Alt + Space |
| *Single-key launch* | Launch key starts the tile at once; if off, it only selects it | on |
| *Mouse thumb button (XButton1)* | Thumb button opens and closes the overlay; it then no longer works as "Back" in other programs | off |
| *Numpad keys (3×3 only)* | [Numeric keypad mode](#numeric-keypad-mode) | off |
| *Preselect the last launched tile* | Enter then launches it again. The tile is forgotten when LaunchGrid quits. | off |
| *Start with Windows* | Start LaunchGrid when you sign in | off |

**Changing the hotkey:** click the field and press the new combination. It needs at least one of Ctrl, Alt, Shift or Win,
plus Space, a letter, a digit or F1 to F12. Esc cancels. Windows intercepts some combinations, especially with Win; enter
those in the [configuration file](#10-configuration-file).

***Reset to defaults*** resets all options, including hotkey, language and autostart. Pages and tiles are kept. This, too,
takes effect only after *Save*.

### Language

With *Auto*, LaunchGrid follows the display language of Windows and uses English if there is no translation. Click the
language to choose a different one; English and German are included. It changes as soon as you click *Save*, without a restart.

- On first launch, the sample pages and tiles get names in the current language. These names are your data, so they stay
  the same when you change the language later.

Further languages can be added without changing the program: put a translation file such as `launchgrid-fr.mo` into a
folder `lang` next to `launchgrid.exe` and restart. The language then appears in the settings. The [README](README.md#translations)
explains how to create the file.
- The buttons of Windows dialogs, such as *Yes* and *No*, always follow Windows.

## 9. Tray menu and light/dark mode

Right-click the tray icon to open the menu. A left click opens the overlay.

![Tray menu](docs/images/tray-menu.png)

| Entry | Meaning |
|---|---|
| *Settings …* | Open the settings |
| *Open configuration file* | Open it in Notepad |
| *Reload* | Read the configuration file again |
| *Dark mode* | Switch between dark and light for now |
| *Quit* | Quit LaunchGrid |

LaunchGrid follows the Windows app mode (*Settings → Personalization → Colors*) and switches along with it while running.
*Dark mode* is meant for trying out the other mode: it is not saved, and the next change of the Windows mode
overrides it.

![The overlay in light mode](docs/images/overlay-light.png)

## 10. Configuration file

Everything is stored in `%APPDATA%\LaunchGrid\config.json`. You rarely need to edit it yourself, except for
`open_at_cursor` and unusual hotkeys.

1. Choose *Open configuration file* in the tray menu.
2. Edit and save the file.
3. Choose *Reload* in the tray menu. No restart is needed.

> **Reload right after editing.** Until then LaunchGrid works with the old version. If you change a tile or save the
> settings in the meantime, it overwrites your edits.

Example:

```json
{
  "hotkey": "Alt+Space",
  "open_at_cursor": false,
  "mouse_trigger": false,
  "keys": "qwertz",
  "grid": "3x3",
  "hide_labels": false,
  "hide_keys": false,
  "translucent": true,
  "quick_launch": true,
  "glow": true,
  "autostart": false,
  "remember_last": false,
  "accent": "blue",
  "language": "auto",
  "tile_w": 112,
  "tile_h": 104,
  "gap": 10,
  "pages": [
    {
      "name": "Daily",
      "tiles": [
        { "name": "Notepad", "path": "notepad.exe" },
        { "name": "Terminal", "path": "wt.exe", "args": "-d C:\\", "dir": "C:\\" },
        {},
        { "name": "Registry", "path": "regedit.exe", "admin": true, "locked": true }
      ]
    }
  ]
}
```

In JSON, every backslash must be doubled: `C:\\Tools\\app.exe`.

### Options

| Key | Values | Default | Meaning |
|---|---|---|---|
| `hotkey` | see below | `"Alt+Space"` | Opens and closes the overlay |
| `open_at_cursor` | `true`, `false` | `false` | Open at the mouse pointer instead of the centre of the screen. Only available here. |
| `mouse_trigger` | `true`, `false` | `false` | Thumb button opens the overlay |
| `keys` | `"qwertz"`, `"numpad"` | `"qwertz"` | Launch keys; `numpad` works with `3x3` only |
| `grid` | `"3x3"`, `"4x3"`, `"5x3"`, `"6x2"` | `"3x3"` | Grid size; any other value means `3x3` |
| `hide_labels` | `true`, `false` | `false` | Hide tile names |
| `hide_keys` | `true`, `false` | `false` | Hide launch keys |
| `translucent` | `true`, `false` | `true` | Glass effect |
| `quick_launch` | `true`, `false` | `true` | Launch key starts the tile at once |
| `glow` | `true`, `false` | `true` | Glow around the selected tile |
| `autostart` | `true`, `false` | `false` | Start with Windows. Use the settings window to switch it off: changing the file to `false` does not remove the existing Windows entry. |
| `remember_last` | `true`, `false` | `false` | Preselect the tile launched last |
| `accent` | `"blue"`, `"cyan"`, `"amber"`, `"slate"` | `"blue"` | Accent colour |
| `language` | `"auto"`, `"en"`, `"de"` or the code of an added language | `"auto"` | Language of the user interface; `auto` follows Windows |
| `tile_w`, `tile_h` | 80 to 200 | `112`, `104` | Tile width and height; values outside the range are adjusted |
| `gap` | 0 to 32 | `10` | Space between tiles; adjusted likewise |
| `pages` | 1 to 4 pages | sample pages | Each page has a `name` and up to 15 `tiles` |

**Hotkey format:** one or more of `Alt`, `Ctrl`, `Shift` and `Win`, then one key, joined by `+`. Possible keys are
`Space`, `Tab`, `Enter`, `A` to `Z`, `0` to `9` and `F1` to `F12`, for example `Ctrl+Alt+F9`. If the value is invalid,
LaunchGrid uses `Win+Space`.

### Tile fields

Tiles are listed row by row, from left to right. `{}` is an empty tile.

| Field | Meaning |
|---|---|
| `name` | Text on the tile |
| `path` | Target: program, shortcut, file, folder or address |
| `args` | Arguments, optional |
| `dir` | Working directory, optional |
| `admin` | `true`: always launch as administrator |
| `locked` | `true`: protected against dropped files |

### Backup and broken files

- **`config.json.bak`** is the previous version. LaunchGrid replaces it each time it saves, so copy it soon if you need it.
  To restore it, rename it to `config.json` and choose *Reload*.
- **Broken file:** if the file contains a syntax error, LaunchGrid shows the sample tiles and uses the default settings. It
  leaves your file alone and puts a copy next to it as `config.json.broken`. Correct the file and choose *Reload*
  **before** changing anything in LaunchGrid, because the next save replaces it.

## 11. Recipes

Enter these values in the [tile editor](#tile-editor), or as `path`, `args` and `dir` in the configuration file.

| Goal | Target | Arguments |
|---|---|---|
| Open a website | `https://github.com` | |
| Open a folder | `D:\Projects` | |
| Open a document | `D:\Documents\Budget.xlsx` | |
| Terminal in a certain folder | `wt.exe` | `-d D:\Projects` |
| Run a PowerShell script | `powershell.exe` | `-File "D:\Scripts\backup.ps1"` |
| Windows display settings | `ms-settings:display` | |
| Services | `services.msc` | |
| Edit the registry | `regedit.exe` | |

Put paths with spaces inside *Arguments* in quotation marks. The *target* itself needs none.

**Starting a set of programs:** put them on one page, hold **Shift** and press their launch keys one after another.
Press Esc when you are done.

**Two versions of the same program:** create two tiles with the same target and different arguments, for example one
terminal for each project.

## 12. Troubleshooting

| Problem | What to do |
|---|---|
| The overlay does not appear | Check in Task Manager whether `launchgrid.exe` is running. Click the tray icon: if the overlay opens, the hotkey is the problem, so choose another one. |
| The hotkey does nothing while a certain program is in front | That program may be running as administrator while another program owns the hotkey. Choose a hotkey nobody else uses. |
| No tray icon | Look behind the `^` arrow and drag the icon to the taskbar. |
| A launch key changes nothing but the selection | *Single-key launch* is off. Press Enter or switch it on. |
| The keypad does not launch tiles | Num Lock must be on, the grid must be 3×3 and *Numpad keys* must be on. |
| A tile is grey with `!` | The target was moved or deleted. Edit the tile and use the full path. |
| *Launch failed* | Windows could not start the target. Check target and working directory in the tile editor. |
| Launching as administrator does nothing | The Windows confirmation prompt was declined or is behind another window. |
| A file cannot be dropped on a tile | The tile is protected. Right-click it and uncheck *Protect tile*. |
| Changes to `config.json` have no effect | Choose *Reload* in the tray menu. |
| Suddenly only the sample tiles are there | The configuration file contains an error, see [Backup and broken files](#backup-and-broken-files). |
| "Back" on the mouse no longer works | *Mouse thumb button (XButton1)* reserves this button. Switch it off. |

## 13. Known limitations

- Launch keys follow the QWERTZ layout and cannot be assigned individually.
- Tiles always show the icon of their target; custom icons are not supported.
- For targets on network drives, LaunchGrid does not check whether they exist. A missing one is not marked with `!`.
- The tile editor and the settings window do not adjust their size when you drag them to a monitor with a different scaling.
- The glass effect is transparent but does not blur the background.

## 14. Shortcut reference

| Shortcut | Result |
|---|---|
| **Alt + Space** | Open or close the overlay |
| Launch key | Launch |
| **Shift** + launch key, middle click | Launch, keep the overlay open |
| **Ctrl** + launch key, **Ctrl** + click | Launch as administrator |
| Arrow keys, **Enter** | Select and launch |
| **Tab** / **Shift + Tab**, mouse wheel | Next / previous page |
| **Space** | Next page |
| **1** to **4** | Go to page |
| Hold and drag | Move a tile |
| Right click | Tile menu |
| **Ctrl + Z** | Undo the last tile change |
| **F2** | Settings |
| **?** or **F1** | Shortcut list |
| **Esc** | Close |
