# Launcher-Monorepo

Native Windows-Launcher (Nim + winim, Direct2D) mit gemeinsamem Kern.

| Ordner | Inhalt |
|---|---|
| `core/` | Gemeinsamer Kern. Rahmen eines Programms: `app_shell` (Fenster, Tray-Menü, Hotkey, Meldungen, „Fokus oder Start“), `overlay_renderer` (Direct2D-Grundgerüst, Glas, Zeichenhilfen), `state_machine` (Zustände, Ein- und Ausblenden), `dpi_window` (Platzierung, Nachrichtenschleife), `config_util` (Konfiguration laden, Theme). Bausteine: `spring`, `d2d_gfx`, `icon_cache`, `launch_exec`, `focus`, `windows_apps`, `glass`, `theme`, `tray`, `hooks`, `hotkey`, `hotkey_dialog`, `autostart`, `usage`, `arrow_nav` |
| `src/core_smoke.nim` | Smoke-Test für `core/` (Logik, Zeichnen, Icon-Cache, Async-Start) |
| `modes/` | Platzhalter für varianten-spezifisches Layout/Input |
| `LaunchDaisy`, `LaunchWheel`, `LaunchGrid`, `LaunchOne`, `LaunchStack`, `LaunchPulse`, `LaunchGridMini`, `LaunchRibbon`, `LaunchFlora`, `LaunchHint`, `LaunchLeader`, `LaunchSplit` | Nim-Launcher; importieren `core/` über `../../core` |
| `LaunchGate` | C++-Launcher, unabhängig vom Kern |

## Programme

Dreizehn native Windows-Programmstarter, jeder mit einem eigenen Bedienkonzept. Ein Hotkey öffnet sie, sie laufen
sonst unsichtbar im Hintergrund (Symbol im Infobereich) und sind portabel.

| Programm | Bedienung |
|---|---|
| LaunchOne | Eine einzelne Kachel: ein Tastendruck startet das Programm, das du dieser Taste zugewiesen hast. [Handbuch](LaunchOne/docs/MANUAL.de.md) |
| LaunchGrid | Raster aus Kacheln auf mehreren Seiten: per Taste oder Klick starten, Kacheln per Drag & Drop belegen. [Handbuch](LaunchGrid/MANUAL.de.md) |
| LaunchDaisy | Ring aus Programmen: das Mausrad dreht ihn, ein Klick startet das Programm im Fokus. Oberfläche auf Englisch und Deutsch, weitere Sprachen lassen sich ergänzen. [Handbuch (Englisch)](LaunchDaisy/MANUAL.md) |
| LaunchWheel | Senkrechtes Rad am Bildschirmrand: das Mausrad dreht es, ein Klick startet. Oberfläche auf Englisch und Deutsch, weitere Sprachen lassen sich ergänzen. [Handbuch (Englisch)](LaunchWheel/MANUAL.md) |
| LaunchGate | Kreuz aus vier Bereichen: ein Bereich öffnet seine Kacheln, ein Klick startet. |
| LaunchStack | Kartenstapel der zuletzt genutzten Programme: eine Ziffer holt das Programm nach vorn oder startet es. Oberfläche auf Englisch und Deutsch, weitere Sprachen lassen sich ergänzen. [Handbuch (Englisch)](LaunchStack/MANUAL.md) |
| LaunchPulse | Blasen um ein Zentrum: je öfter und je kürzlicher genutzt, desto größer und weiter innen; ein Buchstabe öffnet das Programm. Oberfläche auf Englisch und Deutsch, weitere Sprachen lassen sich ergänzen. [Handbuch (Englisch)](LaunchPulse/MANUAL.md) |
| LaunchGridMini | Neun Kacheln, angeordnet wie der Ziffernblock: eine Ziffer öffnet das Programm. Oberfläche auf Englisch und Deutsch, weitere Sprachen lassen sich ergänzen. [Handbuch (Englisch)](LaunchGridMini/MANUAL.md) |
| LaunchRibbon | Geschwungenes Band am Mauszeiger, das sich unter dem Zeiger wie eine Welle hebt: ein Klick oder eine Taste öffnet das Programm. Oberfläche auf Englisch und Deutsch, weitere Sprachen lassen sich ergänzen. [Handbuch (Englisch)](LaunchRibbon/MANUAL.md) |
| LaunchFlora | Programme als Blätter an einem Baum: je öfter und je kürzlicher genutzt, desto größer und weiter oben. Oberfläche auf Englisch und Deutsch, weitere Sprachen lassen sich ergänzen. [Handbuch (Englisch)](LaunchFlora/MANUAL.md) |
| LaunchHint | Zwei Buchstaben starten ein Programm, zum Beispiel `FF` für Firefox. Oberfläche auf Englisch und Deutsch, weitere Sprachen lassen sich ergänzen. [Handbuch (Englisch)](LaunchHint/MANUAL.md) |
| LaunchLeader | Tastenfolgen wie `s` `n`: wer zügig tippt, sieht kein Fenster, wer zögert, bekommt eine Übersicht. Oberfläche auf Englisch und Deutsch, weitere Sprachen lassen sich ergänzen. [Handbuch (Englisch)](LaunchLeader/MANUAL.md) |
| LaunchSplit | Zwei Spalten, zwei Tasten: jeder Druck halbiert die Liste, bis ein Programm übrig ist und startet. Oberfläche auf Englisch und Deutsch, weitere Sprachen lassen sich ergänzen. [Handbuch (Englisch)](LaunchSplit/MANUAL.md) |

LaunchStack öffnet sich mit `Win + Alt + S`, LaunchPulse mit `Alt + P`, LaunchGridMini mit `Alt + N`,
LaunchRibbon mit `Alt + R`, LaunchFlora mit `Alt + G`, alle anderen standardmäßig mit `Alt + Leertaste`. Wer mehrere gleichzeitig nutzt, stellt für jeden einen
eigenen Hotkey ein: in LaunchOne und LaunchGrid in den Einstellungen, bei allen anderen per Rechtsklick auf das
Tray-Symbol über „Hotkey ändern …“.

Alle Programme mit englischem Handbuch richten sich nach der Anzeigesprache von Windows; gibt es dafür keine Übersetzung,
sind sie englisch. Fest einstellen lässt sich die Sprache mit ihrem Kürzel, z. B. `"language": "en"` oder `"de"`, in der
Konfigurationsdatei (Tray-Menü „Konfiguration öffnen“; bei LaunchHint und LaunchLeader im Abschnitt `settings`), danach im
Tray-Menü „Konfiguration neu laden“ wählen. Die Namen der Programme stehen in derselben Datei und werden nicht übersetzt.

## LaunchStack

`Win + Alt + S` öffnet die zuletzt genutzten Programme als
Kartenstapel, das neueste liegt oben. Läuft das gewählte Programm schon, kommt sein Fenster nach vorn, sonst wird es
gestartet. Der Stapel füllt sich von selbst: Jedes Programm, das lange genug im Vordergrund bleibt, wandert nach oben.
Mehr dazu im [Handbuch](LaunchStack/MANUAL.md) und in der [README von LaunchStack](LaunchStack/README.md) (beide Englisch).

| Taste | Wirkung |
|---|---|
| `1`–`9`, `0` | Eintrag 1 bis 10 sofort öffnen |
| `↑` `↓`, Mausrad | Auswahl bewegen |
| `Enter`, Linksklick | Eintrag öffnen; `Win + Alt + S`, `Enter` springt zum vorherigen Programm |
| `Umschalt + Enter`, Mittelklick | Neue Instanz starten |
| `Entf`, `Backspace` | Eintrag aus dem Stapel entfernen |
| `Esc`, Klick daneben | Schließen |

Die Einstellungen stehen in `%APPDATA%\LaunchStack\launchstack.json`. Das Tray-Menü öffnet die Datei und lädt sie neu,
den Hotkey ändert man dort direkt über „Hotkey ändern …“.

| Schlüssel | Standard | Bedeutung |
|---|---|---|
| `hotkey` | `"Win+Alt+S"` | Tastenkombination zum Öffnen und Schließen |
| `maxItems` | `6` | Größe des Stapels, 3 bis 10 |
| `debounceMs` | `500` | So lange muss ein Programm im Vordergrund bleiben, bis es zählt |
| `theme` | `"auto"` | `"auto"` (wie Windows), `"light"` oder `"dark"` |
| `language` | `"auto"` | `"auto"` (wie Windows), `"en"`, `"de"` oder das Kürzel einer ergänzten Sprache |
| `ignoreProcesses` | Explorer, Suche, Startmenü … | Programme, die nie im Stapel erscheinen |
| `seedItems` | Editor | Startliste, solange der Verlauf leer ist: `path`, `name`, optional `args` und `workdir` |

Der Verlauf liegt daneben in `history.json` und enthält auch die letzten Fenstertitel. Startargumente fremder Programme
kennt LaunchStack nicht; Neustarts laufen ohne Argumente, außer sie stehen in `seedItems`.

## LaunchPulse

`Alt + P` zeigt deine Programme als Bubbles um ein Zentrum: je
öfter und je kürzlicher genutzt, desto größer und weiter innen. Läuft das gewählte Programm schon, kommt sein Fenster
nach vorn, sonst wird es gestartet. Mehr dazu im [Handbuch](LaunchPulse/MANUAL.md) und in der
[README von LaunchPulse](LaunchPulse/README.md) (beide Englisch).

| Zone | Inhalt |
|---|---|
| Häufig (innen) | Die vier Programme mit dem höchsten Score |
| Aktiv (Mitte) | Bis zu zehn weitere, zuletzt innerhalb einer Halbwertszeit genutzt; dazu alle angehefteten |
| Selten (außen) | Der Rest, kleiner und blasser |

Der Score ist `Nutzungen × 0,5 × Zerfall` plus ein kleiner Bonus am ersten Tag. Der Zerfall halbiert sich alle
`halfLifeHours`. Den Winkel bestimmt der Programmpfad, deshalb bleibt ein Programm möglichst an seinem Platz.

| Taste | Wirkung |
|---|---|
| Buchstabe oder Ziffer am Bubble | Programm sofort öffnen |
| Pfeiltasten, `Tab` | Auswahl bewegen |
| `Enter`, Linksklick | Programm öffnen |
| `Umschalt + Enter`, Mittelklick | Neue Instanz starten |
| Rechtsklick | Anheften oder lösen |
| `Entf` | Programm entfernen; bei der nächsten Nutzung beginnt es wieder bei 1 |
| `Esc`, Klick daneben | Schließen |

Die Einstellungen stehen in `%APPDATA%\LaunchPulse\launchpulse.json`, die Nutzungsdaten daneben in `usage.json`. Das
Tray-Menü öffnet die Einstellungen und lädt sie neu, den Hotkey ändert man dort über „Hotkey ändern …“.

| Schlüssel | Standard | Bedeutung |
|---|---|---|
| `hotkey` | `"Alt+P"` | Tastenkombination zum Öffnen und Schließen |
| `maxBubbles` | `24` | Höchstzahl der Bubbles, 4 bis 40 (Angeheftete erscheinen immer) |
| `halfLifeHours` | `168` | Halbwertszeit des Scores in Stunden |
| `passiveTracking` | `true` | Auch Programme zählen, die nicht über LaunchPulse geöffnet wurden |
| `debounceMs` | `800` | So lange muss ein Programm im Vordergrund bleiben, bis es zählt |
| `theme` | `"auto"` | `"auto"` (wie Windows), `"light"` oder `"dark"` |
| `language` | `"auto"` | `"auto"` (wie Windows), `"en"`, `"de"` oder das Kürzel einer ergänzten Sprache |
| `ignoreProcesses` | Explorer, Suche, Startmenü … | Programme, die nicht automatisch gezählt werden |
| `seedItems` | Editor, Paint, Eingabeaufforderung | Startliste, solange es keine Nutzungsdaten gibt: `path`, `name`, `key`, optional `args` und `workdir` |

## LaunchGridMini

`Alt + N` zeigt neun fest belegte Kacheln, angeordnet wie der
Ziffernblock: Jede Kachel liegt dort, wo ihre Taste liegt. Läuft das gewählte Programm schon, kommt sein Fenster nach
vorn, sonst wird es gestartet. Ein Punkt markiert laufende Programme. Mehr dazu im
[Handbuch](LaunchGridMini/MANUAL.md) und in der [README von LaunchGridMini](LaunchGridMini/README.md) (beide Englisch).

```
7  8  9
4  5  6
1  2  3
[  0  ]   Konfiguration öffnen
```

| Taste | Wirkung |
|---|---|
| `1`–`9` (Ziffernblock oder Zahlenreihe), Linksklick | Programm sofort öffnen |
| `Umschalt` + Ziffer, `Umschalt + Enter`, Mittelklick | Neue Instanz starten |
| `0`, Klick auf die Fußzeile | Konfigurationsdatei öffnen |
| Pfeiltasten, `Enter` | Auswahl bewegen und öffnen |
| `Esc`, Klick daneben | Schließen |

Die Einstellungen stehen in `%APPDATA%\LaunchGridMini\launchgridmini.json`. Nach einer Änderung lädt man sie über das
Tray-Menü neu, den Hotkey ändert man dort über „Hotkey ändern …“.

| Schlüssel | Standard | Bedeutung |
|---|---|---|
| `hotkey` | `"Alt+N"` | Tastenkombination zum Öffnen und Schließen |
| `theme` | `"auto"` | `"auto"` (wie Windows), `"light"` oder `"dark"` |
| `language` | `"auto"` | `"auto"` (wie Windows), `"en"`, `"de"` oder das Kürzel einer ergänzten Sprache |
| `showSubtitles` | `true` | Zweite Zeile der Kacheln anzeigen |
| `closeOnLaunch` | `true` | `false`: Das Raster bleibt nach dem Öffnen eines Programms stehen |
| `slots` | neun Windows-Programme | Belegung der Tasten `"1"` bis `"9"`: `path`, optional `name`, `subtitle`, `args`, `workdir` und `icon`; fehlende Tasten bleiben leer |

```json
"7": { "name": "Shell", "subtitle": "pwsh", "path": "pwsh.exe", "args": "-NoLogo", "workdir": "D:\\Projects" }
```

Programme werden am Pfad erkannt, nicht an den Argumenten: Zwei Kacheln mit demselben Programm holen dasselbe Fenster
nach vorn, `Umschalt` + Ziffer startet ein weiteres.

## LaunchRibbon

`Alt + R` spannt am Mauszeiger ein geschwungenes Band mit deinen
Programmen auf. Es hebt sich unter dem Zeiger wie eine Welle, die Karte dort wird größer und zeigt Fenstertitel oder Pfad.
Läuft das gewählte Programm schon (grüner Punkt), kommt sein Fenster nach vorn, sonst wird es gestartet.
Mehr dazu im [Handbuch](LaunchRibbon/MANUAL.md) und in der [README von LaunchRibbon](LaunchRibbon/README.md) (beide Englisch).

| Taste | Wirkung |
|---|---|
| Ziffer oder Buchstabe auf der Karte, Linksklick | Programm sofort öffnen |
| `Umschalt` + Taste oder Klick, `Umschalt + Enter`, Mittelklick | Neue Instanz starten |
| `←` `→`, Mausrad | Auswahl bewegen; am Rand rollt das Band weiter |
| `Enter` | Ausgewähltes Programm öffnen |
| `Esc`, Klick daneben | Schließen |

Die Einstellungen stehen in `%APPDATA%\LaunchRibbon\launchribbon.json`. Nach einer Änderung lädt man sie über das
Tray-Menü neu, den Hotkey ändert man dort über „Hotkey ändern …“.

| Schlüssel | Standard | Bedeutung |
|---|---|---|
| `hotkey` | `"Alt+R"` | Tastenkombination zum Öffnen und Schließen |
| `theme` | `"auto"` | `"auto"` (wie Windows), `"light"` oder `"dark"` |
| `language` | `"auto"` | `"auto"` (wie Windows), `"en"`, `"de"` oder das Kürzel einer ergänzten Sprache |
| `maxVisibleItems` | `10` | So viele Karten sind gleichzeitig zu sehen, 3 bis 20 (auf schmalen Monitoren weniger) |
| `liftAmount` | `25` | Höhe der Welle in Pixeln (bei 100 % Skalierung), 0 bis 60 |
| `waveRadius` | `120` | Breite der Welle in Pixeln (bei 100 % Skalierung), 40 bis 400 |
| `closeOnLaunch` | `true` | `false`: Das Band bleibt nach dem Öffnen eines Programms stehen |
| `apps` | zehn Windows-Programme | Liste: `path`, optional `name`, `args`, `workdir` und `shortcut` (`0`–`9`, `A`–`Z`) |

```json
{ "name": "VS Code", "path": "%LOCALAPPDATA%\\Programs\\Microsoft VS Code\\Code.exe", "args": "D:\\Projects", "shortcut": "V" }
```

Ohne `shortcut` bekommt jede Karte die nächste freie Taste: `1` bis `9`, `0`, dann `A` bis `Z`. `Umschalt` + Ziffer geht
nur mit der Zahlenreihe, nicht mit dem Ziffernblock. Programme werden am Pfad erkannt, nicht an den Argumenten.

## LaunchFlora

`Alt + G` zeigt deine Programme als Blätter an einem Baum: je öfter
und je kürzlicher genutzt, desto größer, leuchtender und weiter oben. Was du lange nicht benutzt, schrumpft unten zur
Knospe. Läuft das gewählte Programm schon, kommt sein Fenster nach vorn, sonst wird es gestartet. Mehr dazu im
[Handbuch](LaunchFlora/MANUAL.md) und in der [README von LaunchFlora](LaunchFlora/README.md) (beide Englisch).

| Taste | Wirkung |
|---|---|
| Buchstabe oder Ziffer am Blatt | Programm sofort öffnen |
| Pfeiltasten, `Tab` | Auswahl bewegen |
| `Enter`, Linksklick | Programm öffnen |
| `Umschalt + Enter`, `Umschalt` + Klick, Mittelklick | Neue Instanz starten |
| `Entf` | Trieb beschneiden (Programm entfernen); bei der nächsten Nutzung beginnt es wieder bei 1 |
| `Esc`, Klick daneben | Schließen |

Die Einstellungen stehen in `%APPDATA%\LaunchFlora\launchflora.json`, die Nutzungsdaten daneben in `usage.json`. Das
Tray-Menü öffnet die Einstellungen und lädt sie neu, den Hotkey ändert man dort über „Hotkey ändern …“.

| Schlüssel | Standard | Bedeutung |
|---|---|---|
| `hotkey` | `"Alt+G"` | Tastenkombination zum Öffnen und Schließen |
| `maxSprouts` | `18` | Höchstzahl der Blätter, 4 bis 40 |
| `halfLifeHours` | `168` | Halbwertszeit der Vitalität in Stunden |
| `passiveTracking` | `true` | Auch Programme zählen, die nicht über LaunchFlora geöffnet wurden |
| `debounceMs` | `800` | So lange muss ein Programm im Vordergrund bleiben, bis es zählt |
| `theme` | `"auto"` | `"auto"` (wie Windows), `"light"` oder `"dark"` |
| `language` | `"auto"` | `"auto"` (wie Windows), `"en"`, `"de"` oder das Kürzel einer ergänzten Sprache |
| `ignoreProcesses` | Explorer, Suche, Startmenü … | Programme, die nicht automatisch gezählt werden |
| `seedItems` | elf Windows-Programme | Startliste, solange es keine Nutzungsdaten gibt: `path`, `name`, `key`, `category`, optional `args` und `workdir` |

## Screenshots

| LaunchOne | LaunchGrid |
|---|---|
| ![LaunchOne](docs/screenshots/launchone.png) | ![LaunchGrid](docs/screenshots/launchgrid.png) |

| LaunchDaisy | LaunchGate |
|---|---|
| ![LaunchDaisy](docs/screenshots/launchdaisy.png) | ![LaunchGate](docs/screenshots/launchgate.png) |

| LaunchWheel | LaunchWheel, gedreht |
|---|---|
| ![LaunchWheel](docs/screenshots/launchwheel.png) | ![LaunchWheel gedreht](docs/screenshots/launchwheel-drehen.png) |

## Download

Windows 10/11, 64 Bit. Der Installer braucht keine Administratorrechte, installiert nach
`%LOCALAPPDATA%\Programs` und bietet „Mit Windows starten“ an. Die portable Exe läuft ohne Installation.
Die Links zeigen immer auf die neueste Version.

| Programm | Installer | Portabel |
|---|---|---|
| LaunchOne | [launchone-setup.exe](https://github.com/Latz/Launcher/releases/download/launchone/launchone-setup.exe) | [launchone.exe](https://github.com/Latz/Launcher/releases/download/launchone/launchone.exe) |
| LaunchGrid | [launchgrid-setup.exe](https://github.com/Latz/Launcher/releases/download/launchgrid/launchgrid-setup.exe) | [launchgrid.exe](https://github.com/Latz/Launcher/releases/download/launchgrid/launchgrid.exe) |
| LaunchDaisy | [launchdaisy-setup.exe](https://github.com/Latz/Launcher/releases/download/launchdaisy/launchdaisy-setup.exe) | [launchdaisy.exe](https://github.com/Latz/Launcher/releases/download/launchdaisy/launchdaisy.exe) |
| LaunchWheel | [launchwheel-setup.exe](https://github.com/Latz/Launcher/releases/download/launchwheel/launchwheel-setup.exe) | [launchwheel.exe](https://github.com/Latz/Launcher/releases/download/launchwheel/launchwheel.exe) |
| LaunchGate | [launchgate-setup.exe](https://github.com/Latz/Launcher/releases/download/launchgate/launchgate-setup.exe) | [launchgate.exe](https://github.com/Latz/Launcher/releases/download/launchgate/launchgate.exe) |
| LaunchStack | [launchstack-setup.exe](https://github.com/Latz/Launcher/releases/download/launchstack/launchstack-setup.exe) | [launchstack.exe](https://github.com/Latz/Launcher/releases/download/launchstack/launchstack.exe) |
| LaunchPulse | [launchpulse-setup.exe](https://github.com/Latz/Launcher/releases/download/launchpulse/launchpulse-setup.exe) | [launchpulse.exe](https://github.com/Latz/Launcher/releases/download/launchpulse/launchpulse.exe) |
| LaunchGridMini | [launchgridmini-setup.exe](https://github.com/Latz/Launcher/releases/download/launchgridmini/launchgridmini-setup.exe) | [launchgridmini.exe](https://github.com/Latz/Launcher/releases/download/launchgridmini/launchgridmini.exe) |
| LaunchRibbon | [launchribbon-setup.exe](https://github.com/Latz/Launcher/releases/download/launchribbon/launchribbon-setup.exe) | [launchribbon.exe](https://github.com/Latz/Launcher/releases/download/launchribbon/launchribbon.exe) |
| LaunchFlora | [launchflora-setup.exe](https://github.com/Latz/Launcher/releases/download/launchflora/launchflora-setup.exe) | [launchflora.exe](https://github.com/Latz/Launcher/releases/download/launchflora/launchflora.exe) |
| LaunchHint | [launchhint-setup.exe](https://github.com/Latz/Launcher/releases/download/launchhint/launchhint-setup.exe) | [launchhint.exe](https://github.com/Latz/Launcher/releases/download/launchhint/launchhint.exe) |
| LaunchLeader | [launchleader-setup.exe](https://github.com/Latz/Launcher/releases/download/launchleader/launchleader-setup.exe) | [launchleader.exe](https://github.com/Latz/Launcher/releases/download/launchleader/launchleader.exe) |
| LaunchSplit | [launchsplit-setup.exe](https://github.com/Latz/Launcher/releases/download/launchsplit/launchsplit-setup.exe) | [launchsplit.exe](https://github.com/Latz/Launcher/releases/download/launchsplit/launchsplit.exe) |

Die Dateien sind nicht signiert, SmartScreen kann beim ersten Start warnen.

## Bauen und testen

Abhängigkeiten: `nimble install winim https://github.com/Latz/nim_gettext_i18n`.

```
nim c -r -d:release --opt:size --mm:orc -o:build/core_smoke.exe src/core_smoke.nim   # Kern
cd LaunchDaisy && nim c src/launchdaisy.nim        # Release-Profil steht in config.nims
cd LaunchWheel && nim c src/launchwheel.nim
cd LaunchGrid  && nim c src/launchgrid.nim
cd LaunchOne   && nim c src/launchone.nim
cd LaunchStack && nim c -o:launchstack.exe src/launchstack.nim
cd LaunchPulse && nim c -o:launchpulse.exe src/launchpulse.nim
cd LaunchGridMini && nim c -o:launchgridmini.exe src/launchgridmini.nim
cd LaunchRibbon && nim c -o:launchribbon.exe src/launchribbon.nim
cd LaunchFlora && nim c -o:launchflora.exe src/launchflora.nim
cd LaunchHint && nim c -o:launchhint.exe src/launchhint.nim
cd LaunchLeader && nim c -o:launchleader.exe src/launchleader.nim
cd LaunchSplit && nim c -o:launchsplit.exe src/launchsplit.nim
```

Tests je Launcher: `nim r tests/<datei>.nim` (Listen stehen in den `.nimble`-Dateien bzw. unter `tests/`).

### Übersetzungen

Die Texte in `core/` und in allen Nim-Launchern stehen auf Englisch im Quellcode. Nach Änderungen die Kataloge auffrischen und alle
drei Dateien in `lang` committen, denn die `.mo` wird in die Exe eingebettet (LaunchDaisy als Beispiel, für den Kern
`core`, `core/lang/core…` und `--domain=core`):

```
i18n_tool makepot LaunchDaisy/src LaunchDaisy/lang/launchdaisy.pot --domain=launchdaisy
i18n_tool merge LaunchDaisy/lang/launchdaisy-de.po LaunchDaisy/lang/launchdaisy.pot   # dann die neuen Texte in der .po übersetzen
i18n_tool compile LaunchDaisy/lang/launchdaisy-de.po
```

Neue Sprache für LaunchDaisy (die anderen entsprechend), hier Französisch: beide `.pot`-Dateien als `LaunchDaisy/lang/launchdaisy-fr.po` und
`core/lang/core-fr.po` kopieren, im Kopf `Language` und `Plural-Forms` für die Sprache eintragen (Französisch:
`nplurals=2; plural=n > 1;`), übersetzen, mit `i18n_tool compile` in `.mo`-Dateien umwandeln und neu bauen. Der Quellcode bleibt
unverändert. Ohne neuen Build geht es auch: beide `.mo`-Dateien in einen Ordner `lang` neben der Exe legen.
Bei LaunchGrid und LaunchOne genügt je eine Datei, siehe deren README.

## Release machen

1. Version in der `.nimble`-Datei erhöhen (LaunchGate: `LaunchGate/VERSION`).
2. Committen und `main` pushen.
3. `.\release.ps1 LaunchOne` testet, baut Exe und Installer und ersetzt beide im Release des Programms.
   Mit `-BuildOnly` wird nur getestet und gebaut (nach `build\release`), ohne Veröffentlichung.

Voraussetzung für den Installer: [Inno Setup 6](https://jrsoftware.org/isinfo.php)
(`winget install JRSoftware.InnoSetup`). Die Vorlage für alle Programme ist `installer.iss`.

## Lizenz

[MIT](LICENSE)
