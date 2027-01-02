# LaunchLeader

A native keyboard launcher for Windows with key sequences: press the hotkey and then, for example, `s` `n` for Notepad. If
you type quickly, you see no window. Only when you hesitate does an overview of the possible keys appear.

![LaunchLeader](docs/images/keys.png)

Everything about using it is in the [user manual](MANUAL.md) ([German version](MANUAL.de.md)).

## Features

- Programs in groups of any depth, each with a key of your choice
- The overview appears after an adjustable delay, 0.4 seconds by default
- `Space` shows the programs started last
- User interface in English and German; further languages can be added
- Portable, runs invisibly in the background (notification area icon), 0 % CPU when idle

## Usage

Download the [installer](https://github.com/Latz/Launcher/releases/download/launchleader/launchleader-setup.exe) or the
[portable exe](https://github.com/Latz/Launcher/releases/download/launchleader/launchleader.exe). `Alt + Space` starts a sequence.

## Building and testing

Requirements: Nim ≥ 2.0, winim ≥ 3.9, [gettext_i18n](https://github.com/Latz/nim_gettext_i18n) ≥ 0.6.0
(`nimble install winim https://github.com/Latz/nim_gettext_i18n`) and `windres` (part of MinGW).

```
nim c -o:launchleader.exe src/launchleader.nim      # options are set in config.nims
nimble test
```

LaunchLeader uses the shared core in [`../core`](../core), so it has to be built from within the whole
[repository](../README.md).

| File | Content |
|---|---|
| `src/leader.nim` | State machine (idle, armed, visible), programs started last |
| `src/config.nim` | Loading settings and the key tree |
| `src/render.nim` | Direct2D drawing |
| `src/launchleader.nim` | Window, hotkey, timer, notification area |
| `src/language.nim`, `lang/` | Language choice and translations, see the [project page](../README.md#übersetzungen) (in German) |

## License

[MIT](../LICENSE)
