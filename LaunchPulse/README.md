# LaunchPulse

A native application launcher for Windows that shows your programs as bubbles around a centre: the more often and the
more recently you use one, the larger it is and the closer it sits. No search box, nothing to assign.

![LaunchPulse](docs/images/pulse.png)

Everything about using it is in the [user manual](MANUAL.md) ([German version](MANUAL.de.md)).

## Features

- Three zones: the top four in the middle, regularly used programs around them, fading ones at the edge
- Every bubble has a letter or digit that opens it at once, and keeps it
- The angle of a bubble comes from the path of the program, so it stays where you expect it
- Brings a running program to the front, or starts it if it is not running
- Light and dark mode following the Windows setting
- Portable, runs invisibly in the background (notification area icon), 0 % CPU when idle
- User interface in English and German; further languages can be added

## Usage

Download the [installer](https://github.com/Latz/Launcher/releases/download/launchpulse/launchpulse-setup.exe) or the
[portable exe](https://github.com/Latz/Launcher/releases/download/launchpulse/launchpulse.exe). `Alt + P` opens the cluster on the monitor with the
mouse pointer.

| Key | Action |
|---|---|
| Letter or digit on the bubble | Open the program immediately |
| Arrow keys | Select the nearest bubble in that direction |
| `Tab`, `Shift + Tab` | Next or previous bubble, from the inside out |
| `Enter`, left click | Open the selected program |
| `Shift + Enter`, middle click | Start a new instance |
| Right click | Pin or unpin: pinned programs are always shown and never in the outer zone |
| `Del` | Remove the program; it starts again at 1 the next time you use it |
| `Esc`, click outside | Close |

## Score

```
decay = exp(-ln 2 * ageHours / halfLifeHours)
score = launchCount * 0.5 * decay + boost        boost: 2 points right after use, down to 0 within 24 hours
```

The area of a bubble stands for its score relative to the best one, with a minimum size and an upper limit per zone. The
four highest scores form the inner zone. Up to ten more belong to the middle zone if used within one half-life. The rest
is at the edge.

## Configuration

`%APPDATA%\LaunchPulse\launchpulse.json` is created on first start. Right-click the notification area icon to open or
reload it, or to pick a new hotkey ("Change hotkey …").

| Key | Default | Meaning |
|---|---|---|
| `hotkey` | `"Alt+P"` | Modifiers `Alt`, `Ctrl`, `Shift`, `Win` plus one key |
| `maxBubbles` | `24` | 4 to 40; pinned programs are shown in any case |
| `halfLifeHours` | `168` | Half-life of the score |
| `passiveTracking` | `true` | Also count programs that were not opened through LaunchPulse |
| `debounceMs` | `800` | How long a program has to stay in the foreground before it counts |
| `theme` | `"auto"` | `auto` (follows Windows), `light` or `dark` |
| `language` | `"auto"` | `auto` (follows Windows, otherwise English), `en`, `de` or the code of an added language |
| `ignoreProcesses` | Explorer, search, start menu … | Programs that are not counted automatically. The list replaces the default one |
| `seedItems` | three Windows programs | Shown while there is no usage data: `path`, `name`, `key`, optionally `args` and `workdir` |

## Good to know

- `Alt + P` is no longer available to other programs while LaunchPulse runs. Pick another hotkey if that hurts.
- Usage data is stored in `usage.json` next to the configuration: path, name, count and time of last use of up to 200
  programs, no window titles. To clear it or to change a `customKey`, exit LaunchPulse first.
- LaunchPulse cannot see the arguments other programs were started with. It restarts them without arguments, unless they
  come from `seedItems`.
- Windows on other virtual desktops are not found; the program is started again instead.

## Building and testing

Requirements: Nim ≥ 2.0, winim ≥ 3.9, [gettext_i18n](https://github.com/Latz/nim_gettext_i18n) ≥ 0.6.0
(`nimble install winim https://github.com/Latz/nim_gettext_i18n`) and `windres` (part of MinGW).

```
nim c -o:launchpulse.exe src/launchpulse.nim      # options are set in config.nims
nimble test
```

LaunchPulse uses the shared core in [`../core`](../core), so it has to be built from within the whole
[repository](../README.md).

| File | Content |
|---|---|
| `src/pulse.nim` | Zones and bubble layout; score, keys and usage data are in `../core/usage.nim` |
| `src/language.nim`, `lang/` | Language choice and translations, see the [project page](../README.md#übersetzungen) (in German) |
| `src/config.nim` | Loading settings and usage data |
| `src/render.nim` | Direct2D drawing |
| `src/launchpulse.nim` | Window, hotkey, input, tracking, notification area |

## License

[MIT](../LICENSE)
