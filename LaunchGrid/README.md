# LaunchGrid

A native application launcher for Windows: press the hotkey, pick a tile with **one** key, done. No typing, no search box.

![LaunchGrid](../docs/screenshots/launchgrid.png)

## Features

- Grid of 3×3, 4×3, 5×3 or 6×2 tiles on up to 4 pages
- Launch by key (QWERTZ or numeric keypad) or mouse, also as administrator
- Assign and swap tiles by drag and drop, undo changes with Ctrl+Z
- Light and dark mode following the Windows setting
- Portable, runs invisibly in the background (notification area icon)

The user interface is available in English and German, [further languages](#translations) can be added. By default it follows the display language of Windows.

## Download

Windows 10/11, 64-bit.

- [Installer](https://github.com/Latz/Launcher/releases/download/launchgrid/launchgrid-setup.exe) (no administrator rights needed)
- [Portable exe](https://github.com/Latz/Launcher/releases/download/launchgrid/launchgrid.exe)

The files are not signed, so SmartScreen may warn on first launch.

## Getting started

1. Start LaunchGrid.
2. `Alt + Space` opens the overlay.
3. Drag a file or folder from Explorer onto a tile.
4. The key shown in the top left corner of the tile launches it. `?` lists all keys, `F2` opens the settings.

The configuration is stored in `%APPDATA%\LaunchGrid\config.json`. See the [user manual](MANUAL.md) ([German version](MANUAL.de.md)) for everything else.

## Building and testing

Requirements: Nim ≥ 2.0, winim ≥ 3.9 and [gettext_i18n](https://github.com/Latz/nim_gettext_i18n) ≥ 0.6.0
(`nimble install winim https://github.com/Latz/nim_gettext_i18n`).

```
nim c src/launchgrid.nim      # options are set in config.nims
nim r tests/tlayout.nim       # likewise tconfig, tlanguage, tpopup, tshadow, tshell
```

LaunchGrid uses the shared core in [`../core`](../core), so it has to be built from within the whole
[repository](../README.md).

### Translations

The texts in the source are English. After changing them, update the German translation and commit all three files in `lang`,
because the `.mo` file is embedded in the exe:

```
i18n_tool makepot src lang/launchgrid.pot --domain=launchgrid
i18n_tool merge lang/launchgrid-de.po lang/launchgrid.pot      # then translate the new texts in the .po file
i18n_tool compile lang/launchgrid-de.po
```

To add a language, copy `lang/launchgrid.pot` to `lang/launchgrid-fr.po` (here: French), set `Language` and `Plural-Forms` in its
header (French: `nplurals=2; plural=n > 1;`), translate it and compile it as above. The next build embeds every `.mo` file
in `lang`, the source stays unchanged. Without a build, the `.mo` file also works in a folder `lang` next to the exe.

## License

[MIT](../LICENSE)
