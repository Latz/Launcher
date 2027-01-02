# LaunchHint

A native keyboard launcher for Windows: press the hotkey, type two letters and the program starts, for example `FF` for
Firefox.

![LaunchHint](docs/images/hints.png)

Everything about using it is in the [user manual](MANUAL.md) ([German version](MANUAL.de.md)).

## Features

- Every program shows its two letters; they are derived from the name or set by you
- After the first letter only the matching programs stay bright
- Opens programs, folders, documents and Windows settings
- User interface in English and German; further languages can be added
- Portable, runs invisibly in the background (notification area icon), 0 % CPU when idle

## Usage

Download the [installer](https://github.com/Latz/Launcher/releases/download/launchhint/launchhint-setup.exe) or the
[portable exe](https://github.com/Latz/Launcher/releases/download/launchhint/launchhint.exe). `Alt + Space` opens the overview.

## Building and testing

Requirements: Nim ≥ 2.0, winim ≥ 3.9, [gettext_i18n](https://github.com/Latz/nim_gettext_i18n) ≥ 0.6.0
(`nimble install winim https://github.com/Latz/nim_gettext_i18n`) and `windres` (part of MinGW).

```
nim c -o:launchhint.exe src/launchhint.nim      # options are set in config.nims
nimble test
```

LaunchHint uses the shared core in [`../core`](../core), so it has to be built from within the whole
[repository](../README.md).

| File | Content |
|---|---|
| `src/hints.nim` | Choosing the letters and matching the input |
| `src/config.nim` | Loading settings and programs |
| `src/render.nim` | Direct2D drawing |
| `src/launchhint.nim` | Window, hotkey, input, notification area |
| `src/language.nim`, `lang/` | Language choice and translations, see the [project page](../README.md#übersetzungen) (in German) |

## License

[MIT](../LICENSE)
