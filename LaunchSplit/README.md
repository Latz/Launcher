# LaunchSplit

A native keyboard launcher for Windows that needs only two keys: your programs appear in two columns, and each key press keeps
one half, until only one program is left and starts. With eight programs this takes three key presses.

![LaunchSplit](docs/images/split.png)

Everything about using it is in the [user manual](MANUAL.md) ([German version](MANUAL.de.md)).

## Features

- Every program always has the same sequence of left and right
- The keys can be changed
- Optional filter: type part of a name
- User interface in English and German; further languages can be added
- Portable, runs invisibly in the background (notification area icon), 0 % CPU when idle

## Usage

Download the [installer](https://github.com/Latz/Launcher/releases/download/launchsplit/launchsplit-setup.exe) or the
[portable exe](https://github.com/Latz/Launcher/releases/download/launchsplit/launchsplit.exe). `Alt + Space` opens the columns.

## Building and testing

Requirements: Nim ≥ 2.0, winim ≥ 3.9, [gettext_i18n](https://github.com/Latz/nim_gettext_i18n) ≥ 0.6.0
(`nimble install winim https://github.com/Latz/nim_gettext_i18n`) and `windres` (part of MinGW).

```
nim c -o:launchsplit.exe src/launchsplit.nim      # options are set in config.nims
nimble test
```

LaunchSplit uses the shared core in [`../core`](../core), so it has to be built from within the whole
[repository](../README.md).

| File | Content |
|---|---|
| `src/bisect_core.nim` | Splitting the list, going back, filter |
| `src/config.nim` | Loading settings, keys and programs |
| `src/launchsplit.nim` | Window, hotkey, input, drawing, notification area |
| `src/language.nim`, `lang/` | Language choice and translations, see the [project page](../README.md#übersetzungen) (in German) |

## License

[MIT](../LICENSE)
