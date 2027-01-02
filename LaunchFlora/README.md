# LaunchFlora

A native application launcher for Windows that shows your programs as leaves of a tree: the more often and the more
recently you use one, the larger and brighter its leaf and the higher it grows. Programs you no longer use shrink to
small buds in the shade. No search box, nothing to assign.

## Features

- Every leaf has a letter or digit that opens it at once, and keeps it
- The place of a leaf comes from the path and category of the program, so it stays where you expect it
- Programs of the same category grow on the same bough
- The name stands beside each leaf; details of the selected one appear next to it
- Amber leaves were used within the last two hours
- Brings a running program to the front, or starts it if it is not running
- Light and dark mode following the Windows setting
- Portable, runs invisibly in the background (notification area icon), 0 % CPU when idle

The user interface is in German.

## Usage

There is no download yet, so [build it](#building-and-testing) first. `Alt + G` opens the tree on the monitor with the
mouse pointer.

| Key | Action |
|---|---|
| Letter or digit on the leaf | Open the program immediately |
| Arrow keys | Select the nearest leaf in that direction |
| `Tab`, `Shift + Tab` | Next or previous leaf, from the crown down |
| `Enter`, left click | Open the selected program |
| `Shift + Enter`, `Shift` + click, middle click | Start a new instance |
| `Del` | Prune: remove the program; it starts again at 1 the next time you use it |
| `Esc`, click outside | Close |

## Vitality

```
vitality = clamp(log2(1 + launchCount) * 0.25 * exp(-ln 2 * ageHours / halfLifeHours), 0.12, 1)
```

| Level | Vitality | Place |
|---|---|---|
| Prime Branch | from 50 % | Crown |
| Side Sprout | from 20 % | Middle |
| Dormant | below 20 % | Near the ground |

Programs from `seedItems` that were never used count as 25 %, the same as one use just now.

## Configuration

`%APPDATA%\LaunchFlora\launchflora.json` is created on first start. Right-click the notification area icon to open or
reload it, or to pick a new hotkey ("Hotkey ändern …").

| Key | Default | Meaning |
|---|---|---|
| `hotkey` | `"Alt+G"` | Modifiers `Alt`, `Ctrl`, `Shift`, `Win` plus one key |
| `maxSprouts` | `18` | 4 to 40; entries with `"pinned": true` in `usage.json` are shown in any case |
| `halfLifeHours` | `168` | Half-life of the vitality |
| `passiveTracking` | `true` | Also count programs that were not opened through LaunchFlora |
| `debounceMs` | `800` | How long a program has to stay in the foreground before it counts |
| `theme` | `"auto"` | `auto` (follows Windows), `light` or `dark` |
| `ignoreProcesses` | Explorer, search, start menu … | Programs that are not counted automatically. The list replaces the default one |
| `seedItems` | eleven Windows programs | Shown while there is no usage data: `path`, `name`, `key`, `category`, optionally `args` and `workdir`. Missing files are skipped |

Categories from left to right: `system`, `dev`, `media`, `browser`, `docs`. Any other name is put on one of these boughs
by its hash; without a category the path decides. To give a program a category later, exit LaunchFlora and edit `usage.json`.

## Good to know

- `Alt + G` is no longer available to other programs while LaunchFlora runs. Pick another hotkey if that hurts.
- Usage data is stored in `usage.json` next to the configuration: path, name, count and time of last use of up to 200
  programs, no window titles. To clear it or to change a `customKey` or `category`, exit LaunchFlora first.
- LaunchFlora cannot see the arguments other programs were started with. It restarts them without arguments, unless they
  come from `seedItems`.
- Windows on other virtual desktops are not found; the program is started again instead.

## Building and testing

Requirements: Nim ≥ 2.0, winim ≥ 3.9, [gettext_i18n](https://github.com/Latz/nim_gettext_i18n) ≥ 0.6.0
(`nimble install winim https://github.com/Latz/nim_gettext_i18n`) and `windres` (part of MinGW).

```
nim c -o:launchflora.exe src/launchflora.nim      # options are set in config.nims
nimble test
```

LaunchFlora uses the shared core in [`../core`](../core), so it has to be built from within the whole
[repository](../README.md).

| File | Content |
|---|---|
| `src/flora.nim` | Vitality, tree layout, leaf shape and hit test |
| `src/config.nim` | Loading settings and usage data |
| `src/ornaments.nim` | Tendrils, ferns and small leaves in the gaps |
| `src/render.nim` | Direct2D drawing |
| `src/launchflora.nim` | Window, hotkey, input, tracking, notification area |

## License

[MIT](../LICENSE)
