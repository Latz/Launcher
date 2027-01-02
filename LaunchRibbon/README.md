# LaunchRibbon

A native application launcher for Windows that lays your programs out on a curved ribbon at the mouse pointer. The ribbon
rises like a wave below the pointer; one click or key opens the program.

![LaunchRibbon](docs/images/ribbon.png)

Everything about using it is in the [user manual](MANUAL.md) ([German version](MANUAL.de.md)).

## Features

- Every card has a digit or letter that opens it at once
- Brings a running program to the front, or starts it if it is not running
- Shows the window title or the path of the selected program
- Mouse wheel and arrow keys roll through more programs than fit on the ribbon
- Light and dark mode following the Windows setting
- User interface in English and German; further languages can be added
- Portable, runs invisibly in the background (notification area icon), 0 % CPU when idle

## Usage

Download the [installer](https://github.com/Latz/Launcher/releases/download/launchribbon/launchribbon-setup.exe) or the
[portable exe](https://github.com/Latz/Launcher/releases/download/launchribbon/launchribbon.exe). `Alt + R` opens the ribbon.

## Building and testing

Requirements: Nim ≥ 2.0, winim ≥ 3.9, [gettext_i18n](https://github.com/Latz/nim_gettext_i18n) ≥ 0.6.0
(`nimble install winim https://github.com/Latz/nim_gettext_i18n`) and `windres` (part of MinGW).

```
nim c -o:launchribbon.exe src/launchribbon.nim      # options are set in config.nims
nimble test
```

LaunchRibbon uses the shared core in [`../core`](../core), so it has to be built from within the whole
[repository](../README.md).

| File | Content |
|---|---|
| `src/ribbon.nim` | Shape of the ribbon, the wave, scrolling and hit test |
| `src/config.nim` | Loading settings and programs |
| `src/render.nim` | Direct2D drawing |
| `src/launchribbon.nim` | Window, hotkey, input, notification area |
| `src/language.nim`, `lang/` | Language choice and translations, see the [project page](../README.md#übersetzungen) (in German) |

## License

[MIT](../LICENSE)
