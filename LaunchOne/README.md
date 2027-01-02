# LaunchOne

**One hotkey, one tile, one key – and the program is running.**

LaunchOne is a tiny native application launcher for Windows. `Alt + Space` opens a single tile, and one key
press launches the program you assigned to that key: `e` = Explorer, `t` = Terminal, `1` = Calculator.
There is no search box, no result list and nothing to type.

<p align="center">
  <img src="docs/images/tile-sunflower-dark.png" width="200" alt="Idle tile, dark">
  <img src="docs/images/tile-launch-dark.png" width="200" alt="Launch confirmation with key, icon and program name">
  <img src="docs/images/tile-overview-light.png" width="200" alt="Overview of all assigned keys, light">
  <img src="docs/images/tile-cube-light.png" width="200" alt="Tile with cube animation, light">
</p>

- ⚡ **Instant:** The program starts on the key press, a short animation confirms the launch.
- 🎯 **Focus instead of a second instance:** If the program is already running, the key brings its window to the front (optional).
- 🪶 **Light:** about 560 KB, no installation and no runtime needed. 0 % CPU and around 2 MB of memory in the background.
- 🖱️ **Easy to set up:** drag an `.exe` or a shortcut onto the tile and press the key.
- 🎨 **Light and dark:** follows the Windows app mode, switchable in the tray menu.
- ✨ **27 animations:** a different random one each time the tile opens.
- 🖥️ **Per-monitor DPI:** sharp on every screen, opens on the monitor with the mouse pointer.
- 🌍 **English and German,** [further languages](#translations) can be added: follows the display language of Windows,
  can be changed in the settings.
- 💼 **Portable:** If there is a `config.json` next to the exe, LaunchOne uses it.

## Installation

1. Download `launchone.exe` and put it into any folder.
2. Start it. An icon appears in the notification area of the taskbar.
3. Press `Alt + Space`, then `?` to see the assigned keys.

Requires Windows 10 or 11. To start it with Windows: right-click the tray icon → "Start with Windows".

## Usage

| Keys | Effect |
|---|---|
| `Alt + Space` | open / close the tile (configurable) |
| key | launch the program |
| `Shift` + key | launch, tile stays open |
| `Ctrl` + key | launch as administrator |
| `Ctrl` + `Shift` + key | new instance instead of focus |
| `?`, hold `F1`/`Tab` | overview of all keys |
| `Esc` | close |

<p align="center">
  <img src="docs/images/settings-keys-dark.png" width="600" alt="Settings window with the list of keys">
</p>

**Assigning keys:** Drag a file onto the open tile, use the settings window (double-click the tray icon) or edit
`config.json` directly:

```json
{
  "hotkey": "Alt+Space",
  "theme": "system",
  "language": "auto",
  "bindings": {
    "e": { "label": "Explorer", "target": "explorer.exe", "args": "" },
    "g": { "label": "GitHub",   "target": "https://github.com", "args": "" }
  }
}
```

A target can be a program, a shortcut, a folder, a file, a web address or `ms-settings:`, also with
`%VARIABLES%`. With `"focus_or_launch": true` the key brings an already running window to the front instead of
starting again. An entry with `"type": "macro"` launches several programs one after another, each with its own
wave on the tile.

📖 The detailed **[user manual](docs/MANUAL.md)** ([German version](docs/MANUAL.de.md)) describes all features,
the configuration and troubleshooting.

## Building from source

Requirements: [Nim](https://nim-lang.org) ≥ 2.0 with MinGW, [winim](https://github.com/khchen/winim) ≥ 3.9.4 and
[gettext_i18n](https://github.com/Latz/nim_gettext_i18n) ≥ 0.6.0.

```sh
nimble install winim https://github.com/Latz/nim_gettext_i18n
nimble build        # launchone.exe (release, optimized for size)
nimble test         # 83 tests, Windows only (real Win32/Direct2D calls)
nimble icon         # regenerate the app icon (needs Python + Pillow)
```

LaunchOne uses the shared core in [`../core`](../core), so it has to be built from within the whole
[repository](../README.md).

### Translations

The texts in the source are English. After changing them, update the German translation and commit all three
files in `lang`, because the `.mo` file is embedded in the exe:

```sh
i18n_tool makepot src lang/launchone.pot --domain=launchone
i18n_tool merge lang/launchone-de.po lang/launchone.pot      # then translate the new texts in the .po file
i18n_tool compile lang/launchone-de.po
```

To add a language, copy `lang/launchone.pot` to `lang/launchone-fr.po` (here: French), set `Language` and `Plural-Forms` in its
header (French: `nplurals=2; plural=n > 1;`), translate it and compile it as above. The next build embeds every `.mo` file
in `lang`, the source stays unchanged. Without a build, the `.mo` file also works in a folder `lang` next to the exe.

## How it works

Pure Win32 with Direct2D and DirectWrite, no UI framework. The COM bindings for Direct2D are handwritten because
winim has none. The tile is a layered window with per-pixel alpha. The settings window uses acrylic glass and
custom-drawn controls. Programs start in a short-lived background thread so that the tile never blocks.

```
src/
  launchone.nim   entry point: window, tray, hotkey, key handling, drag and drop
  stage.nim       tile: states and the 27 animations
  settings.nim    settings window
  msgbox.nim      message and confirmation windows in glass style
  config.nim      read, check and safely write config.json, hotkey parser
  shell.nim       program launch, path and .lnk resolution, icons
  d2d.nim         Direct2D/DirectWrite bindings
  theme.nim       light/dark colors
  language.nim    embedded translations
  textedit.nim    logic of the text fields
  anim.nim        animation and layout math
lang/             translations (gettext)
tests/            unit and render tests
```

## Known limitations

- The settings window does not support IME input (e.g. Japanese).
- From about 48 keys the overview becomes cramped.
- Targets on network drives show no icon. This is deliberate, so that a server that is offline does not
  freeze anything.

## License

[MIT](LICENSE)
