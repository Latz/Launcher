# LaunchGrid – Benutzerhandbuch

[English](MANUAL.md) | Deutsch

LaunchGrid ist ein kleiner Programmstarter für Windows, der im Hintergrund läuft. Hotkey drücken, Kachel wählen (meist mit **einer** Taste), fertig. Es gibt kein Suchfeld, und du musst nichts tippen.

Die Oberfläche gibt es auf Deutsch und Englisch. Dieses Handbuch verwendet die deutschen Bezeichnungen; wie du umschaltest, steht unter [Sprache](#sprache).

## Inhalt

1. [Installation](#1-installation)
2. [Erste Schritte](#2-erste-schritte)
3. [Öffnen und Schließen](#3-öffnen-und-schließen)
4. [Bedienung per Tastatur](#4-bedienung-per-tastatur)
5. [Bedienung per Maus](#5-bedienung-per-maus)
6. [Kacheln einrichten](#6-kacheln-einrichten)
7. [Seiten](#7-seiten)
8. [Einstellungen](#8-einstellungen)
9. [Tray-Menü und heller oder dunkler Modus](#9-tray-menü-und-heller-oder-dunkler-modus)
10. [Konfigurationsdatei](#10-konfigurationsdatei)
11. [Rezepte](#11-rezepte)
12. [Problemlösung](#12-problemlösung)
13. [Bekannte Grenzen](#13-bekannte-grenzen)
14. [Alle Tasten auf einen Blick](#14-alle-tasten-auf-einen-blick)

## 1. Installation

LaunchGrid braucht Windows 10 oder 11 in der 64-Bit-Version. Es gibt zwei Wege:

- **[Installer](https://github.com/Latz/Launcher/releases/download/launchgrid/launchgrid-setup.exe):** installiert für das aktuelle Benutzerkonto, ohne Administratorrechte, und legt einen Eintrag im Startmenü an.
- **[Portable Exe](https://github.com/Latz/Launcher/releases/download/launchgrid/launchgrid.exe):** eine einzelne Datei. Lege sie in einen beliebigen Ordner und starte sie.

Die Dateien sind nicht signiert, deshalb kann Windows SmartScreen beim ersten Start warnen. Wenn du die Datei über die Links oben geladen hast, wähle *Weitere Informationen* und dann *Trotzdem ausführen*.

Beide Varianten speichern ihre Einstellungen in `%APPDATA%\LaunchGrid\config.json`, auch die portable Exe. Liegt neben der Exe noch eine alte `config.json` und gibt es in `%APPDATA%` noch keine, kopiert LaunchGrid sie einmalig dorthin.

**Mit Windows starten:** Schalte in den [Einstellungen](#8-einstellungen) *Mit Windows starten* ein.

**Aktualisieren:** Beende LaunchGrid (Tray-Icon → *Beenden*) und starte dann den neuen Installer oder ersetze die Exe. Kacheln und Einstellungen bleiben erhalten.

**Deinstallieren:** Deinstalliere das Programm in den Windows-Einstellungen. Bei der portablen Exe schaltest du zuerst *Mit Windows starten* aus, beendest LaunchGrid und löschst die Datei. Die Konfiguration bleibt in `%APPDATA%\LaunchGrid`; lösche diesen Ordner, wenn du ihn nicht mehr brauchst.

## 2. Erste Schritte

Nach dem Start zeigt LaunchGrid kein Fenster, nur ein Symbol im Infobereich neben der Uhr. Ist es nicht zu sehen, sieh hinter dem kleinen Pfeil `^` nach.

1. Drücke **Alt + Leertaste**. Das Raster erscheint in der Mitte des Bildschirms, auf dem der Mauszeiger steht.
2. Sieh dir den kleinen Buchstaben oben links auf jeder Kachel an. Das ist ihre **Starttaste**.
3. Drücke eine dieser Tasten, zum Beispiel **W**. Das Programm startet, und das Raster verschwindet.
4. Drücke wieder **Alt + Leertaste** und ziehe ein Programm, eine Datei oder einen Ordner aus dem Explorer auf eine Kachel. Die Kachel wird sofort gespeichert.
5. Drücke **?** für die Tastenübersicht oder **F2** für die Einstellungen.

![Das Raster mit neun Kacheln, oben links jeweils die Starttaste](docs/images/de/overlay-dark.png)

Beim ersten Start gibt es drei Beispielseiten namens *Alltag*, *Dev* und *System* mit Windows-Programmen. Du kannst sie alle ändern oder löschen.

## 3. Öffnen und Schließen

| Aktion | Wirkung |
|---|---|
| **Alt + Leertaste** (Standard-Hotkey) | Öffnet oder schließt das Raster |
| Daumentaste der Maus (XButton1) | Öffnet oder schließt das Raster, wenn das in den Einstellungen eingeschaltet ist |
| Linksklick auf das Tray-Icon | Öffnet das Raster |
| LaunchGrid noch einmal starten | Öffnet oder schließt das Raster der laufenden Instanz; eine zweite gibt es nie |
| **Esc** | Schließt das Raster (oder die Tastenübersicht, wenn sie zu sehen ist) |
| Klick neben das Raster | Schließt das Raster |
| Eine Kachel starten | Schließt das Raster, außer du lässt es [offen](#starttasten) |

**Wenn ein anderes Programm den Hotkey verwendet:** LaunchGrid fängt die Kombination dann selbst ab. Sie funktioniert also meist trotzdem, und das andere Programm bekommt sie nicht mehr. Nur wenn auch das scheitert, erscheint beim Start eine Warnung. Um den Konflikt zu vermeiden, wähle in den [Einstellungen](#8-einstellungen) einen anderen Hotkey.

## 4. Bedienung per Tastatur

### Starttasten

| Taste | Wirkung |
|---|---|
| Starttaste | Startet die Kachel |
| **Umschalt** + Starttaste | Startet die Kachel und lässt das Raster offen, damit du mehrere Programme nacheinander starten kannst |
| **Strg** + Starttaste | Startet die Kachel als Administrator |
| **Strg + Umschalt** + Starttaste | Beides: als Administrator, und das Raster bleibt offen |

Die Tasten folgen der deutschen Tastatur (QWERTZ). Jede Kachelreihe verwendet die ersten Tasten einer Tastaturreihe:

| Raster | Reihe 1 | Reihe 2 | Reihe 3 |
|---|---|---|---|
| 3×3 | `Q W E` | `A S D` | `Y X C` |
| 4×3 | `Q W E R` | `A S D F` | `Y X C V` |
| 5×3 | `Q W E R T` | `A S D F G` | `Y X C V B` |
| 6×2 | `Q W E R T Z` | `A S D F G H` | – |

Auf anderen Tastaturen drückst du die Taste mit dem Buchstaben, der auf der Kachel steht. Auf einer US-Tastatur liegt `Y` zum Beispiel nicht in der unteren Reihe. Mit dem Ziffernblock-Modus unten umgehst du das.

![Ein Raster mit 5×3 Kacheln und den Starttasten Q bis T, A bis G und Y bis B](docs/images/de/grid-5x3.png)

Ist *Einzeltasten-Start* ausgeschaltet, **wählt** die Starttaste die Kachel nur aus, und **Enter** startet sie.

### Kacheln auswählen und Seiten wechseln

| Taste | Wirkung |
|---|---|
| Pfeiltasten | Bewegen die Auswahl; am Rand ist Schluss |
| **Enter** | Startet die ausgewählte Kachel; Umschalt und Strg wirken wie oben |
| **Tab** oder **Leertaste** | Nächste Seite |
| **Umschalt + Tab** | Vorherige Seite |
| **1** bis **4** | Direkt zu dieser Seite (nicht im Ziffernblock-Modus) |
| **Strg + Z** | Macht die letzte Änderung an einer Kachel rückgängig, siehe [Rückgängig](#rückgängig) |
| **F2** | Öffnet die Einstellungen |
| **?** oder **F1** | Blendet die Tastenübersicht ein oder aus |

![Die Tastenübersicht über den Kacheln](docs/images/de/help.png)

### Ziffernblock-Modus

Ist *Ziffernblock-Tasten (nur 3×3)* eingeschaltet, sind die Kacheln angeordnet wie der Ziffernblock:

```
7 8 9
4 5 6
1 2 3
```

- Das geht nur mit dem Raster 3×3. Bei jedem anderen Raster bleibt LaunchGrid bei Buchstaben.
- Die Ziffernreihe funktioniert genauso wie der Ziffernblock. Für den Ziffernblock muss **Num** eingeschaltet sein.
- Die Ziffern gehören jetzt den Kacheln. Seiten wechselst du deshalb mit Tab, der Leertaste oder dem Mausrad.
- Um das Raster mit **Umschalt** offen zu lassen, nimm die Ziffernreihe. Windows macht aus Umschalt + Ziffernblock eine Navigationstaste.

## 5. Bedienung per Maus

| Aktion | Wirkung |
|---|---|
| Auf eine Kachel zeigen | Wählt sie aus; nach einer halben Sekunde zeigt ein Tooltip den vollen Namen |
| Linksklick | Startet die Kachel |
| Mittelklick | Startet die Kachel und lässt das Raster offen |
| **Strg** + Klick | Startet die Kachel als Administrator |
| Rechtsklick auf eine Kachel | Öffnet das [Kachelmenü](#kachelmenü) |
| Mausrad | Vorherige oder nächste Seite |
| Klick auf einen Seitenpunkt unten | Geht zu dieser Seite |

**Kacheln verschieben:** Halte die linke Maustaste knapp eine halbe Sekunde auf einer Kachel gedrückt, bis der Zeiger zum Verschiebe-Kreuz wird, und ziehe die Kachel dann an ihren neuen Platz. Lässt du sie auf einer belegten Kachel los, tauschen die beiden die Plätze.

Um eine Kachel auf eine **andere Seite** zu legen, halte sie kurz über einen Seitenpunkt oder drehe beim Ziehen das Mausrad. Lass sie dann auf einer Kachel der neuen Seite los.

![Eine Kachel wird über eine andere gezogen](docs/images/de/move-tile.png)

## 6. Kacheln einrichten

### Drag-and-drop

Öffne das Raster und ziehe etwas aus dem Explorer auf eine Kachel: ein Programm (`.exe`), eine Verknüpfung (`.lnk`), ein Skript, ein Dokument oder einen Ordner. Beim Ziehen wird die Kachel unter dem Zeiger hervorgehoben. Die Änderung wird sofort gespeichert.

- **Programme** bekommen ihren Namen aus der Dateibeschreibung, wie im Task-Manager. Bei allem anderen wird der Dateiname verwendet.
- **Verknüpfungen** werden aufgelöst: Die Kachel übernimmt Ziel, Argumente und Arbeitsverzeichnis.
- **Belegte Kacheln** werden erst ersetzt, wenn du zustimmst.
- **Mehrere Dateien auf einmal:** Die erste landet auf der Kachel unter dem Zeiger, die übrigen auf den nächsten freien Kacheln der Seite. Reicht der Platz nicht, hörst du einen Warnton, und die restlichen Dateien werden ausgelassen.

### Kachel-Editor

Klicke mit der rechten Maustaste auf eine Kachel und wähle *Kachel bearbeiten …*, auf einer leeren *Kachel anlegen …*.

![Kachel-Editor mit Name, Ziel, Argumenten und Arbeitsverzeichnis](docs/images/de/tile-editor.png)

| Feld | Bedeutung |
|---|---|
| *Name* | Text auf der Kachel. Bleibt er leer, verwendet LaunchGrid den Dateinamen. |
| *Programm / Datei / Ordner / Adresse* | Das Ziel, zum Beispiel ein Programm oder eine Adresse wie `https://…`. Mit *Durchsuchen …* wählst du eine Datei aus. |
| *Argumente* | Kommandozeilen-Argumente, optional |
| *Arbeitsverzeichnis* | Ordner, in dem das Programm startet, optional |
| *Als Administrator starten* | Startet die Kachel immer als Administrator |

**Enter** oder *OK* speichert, **Esc** oder *Abbrechen* verwirft, **Tab** geht zum nächsten Feld. Speicherst du mit leerem Ziel, wird die Kachel geleert.

Programme, die Windows über seinen Suchpfad findet, etwa `notepad.exe`, brauchen keinen vollen Pfad. Für alles andere trägst du den vollen Pfad ein. Umgebungsvariablen wie `%USERPROFILE%` werden **nicht** aufgelöst.

### Kachelmenü

![Kachelmenü](docs/images/de/tile-menu.png)

| Eintrag | Bedeutung |
|---|---|
| *Als Administrator starten* | Startet die Kachel dieses Mal als Administrator |
| *Immer als Administrator* | Macht das bei jedem Start (Häkchen = an) |
| *Kachel schützen* | Abgelegte Dateien ersetzen die Kachel nicht mehr (Häkchen = an) |
| *Kachel bearbeiten …* / *Kachel anlegen …* | Öffnet den Kachel-Editor |
| *Kachel leeren* | Entfernt die Belegung |
| *Auf Seite verschieben* | Verschiebt die Kachel auf die erste freie Kachel einer anderen Seite (nur bei mehreren Seiten) |
| *Einstellungen …* | Öffnet die Einstellungen |

Auf einer leeren Kachel enthält das Menü nur *Kachel anlegen …* und *Einstellungen …*. Das Menü lässt sich auch mit Pfeiltasten, Enter und Esc bedienen.

**Was der Schutz bewirkt:** Dateien aus dem Explorer können eine geschützte Kachel nicht mehr ersetzen; sie zeigt dann *Geschützt*. Bearbeiten, leeren und verschieben kannst du sie weiterhin.

### Was die Symbole bedeuten

![Eine normale Kachel, eine mit Administrator-Schild, eine mit fehlendem Ziel und leere Kacheln](docs/images/de/tile-states.png)

| Symbol | Bedeutung |
|---|---|
| Schild am Icon | Startet immer als Administrator |
| Graue Kachel mit `!` | Das Ziel wurde nicht gefunden |
| Farbiges Quadrat mit Buchstabe | Das Ziel hat kein eigenes Icon, zum Beispiel `ms-settings:`. Es funktioniert normal. |
| `+` | Leere Kachel |

### Rückgängig

**Strg + Z** im Raster macht die letzte Änderung an einer Kachel rückgängig: Ablegen, Verschieben, Bearbeiten, Leeren, Schützen oder Umschalten des Administrator-Modus.

Es lässt sich nur **ein** Schritt zurücknehmen. Speicherst du die Einstellungen oder lädst du die Konfigurationsdatei neu, entfällt er.

## 7. Seiten

LaunchGrid hat eine bis vier Seiten. Die Punkte unten zeigen, welche offen ist, links daneben steht ihr Name. Seiten verwaltest du in den Einstellungen (**F2**) unter *SEITEN*:

- **Anlegen:** Klicke auf das `+` neben der Überschrift.
- **Umbenennen:** Klicke auf den Namen und tippe, höchstens 24 Zeichen. Enter bestätigt, Esc stellt den alten Namen wieder her.
- **Löschen:** Klicke auf `×`. Die letzte verbliebene Seite lässt sich nicht löschen.

Die Änderungen gelten erst, wenn du auf *Speichern* klickst.

> **Vorsicht:** Mit einer Seite löschst du auch ihre Kacheln, und Strg + Z bringt sie nicht zurück. Bis zum Speichern kannst du das Löschen mit Esc abbrechen. Danach hilft nur noch die [Sicherungskopie](#sicherung-und-fehlerhafte-dateien).

Jede Seite speichert bis zu 15 Kacheln, egal welches Raster gewählt ist. Wechselst du zu einem kleineren Raster, werden Kacheln, die nicht mehr passen, nur ausgeblendet. Sie erscheinen wieder, wenn du ein größeres wählst.

## 8. Einstellungen

Öffne die Einstellungen mit **F2** im Raster oder mit *Einstellungen …* im Tray-Menü oder im Kachelmenü. Änderungen gelten, sobald du auf ***Speichern*** klickst. **Esc** verwirft sie. Das Fenster verschiebst du an seiner Kopfzeile.

![Einstellungsfenster mit seinen vier Bereichen](docs/images/de/settings.png)

(Das Bild zeigt einen geänderten Hotkey.)

**RASTER & GEOMETRIE**

| Option | Bedeutung | Standard |
|---|---|---|
| *Matrix-Layout* | Spalten × Reihen: 3×3, 4×3, 5×3 oder 6×2 | 3×3 |
| *Kachelgröße* | Breite × Höhe, 80 bis 200 Pixel | 112 × 104 |
| *Abstand (Gap)* | Abstand zwischen den Kacheln, 0 bis 32 Pixel | 10 |

**DARSTELLUNG & FOKUS**

| Option | Bedeutung | Standard |
|---|---|---|
| *Glas-Effekt* | Raster und Menüs sind leicht durchsichtig | an |
| *Beschriftungen einblenden* | Zeigt die Namen der Kacheln | an |
| *Starttasten einblenden* | Zeigt sie auf den Kacheln; sie funktionieren auch, wenn sie ausgeblendet sind | an |
| *Fokus-Glow* | Die ausgewählte Kachel leuchtet; ausgeschaltet bekommt sie stattdessen einen dünnen Rahmen | an |
| *Akzentfarbe* | Blau, Cyan, Amber oder Slate | Blau |
| *Sprache* | Klicke, um aus den vorhandenen Sprachen zu wählen, siehe [Sprache](#sprache) | Auto |

**SEITEN:** siehe [Seiten](#7-seiten).

**BEDIENUNG & HOTKEYS**

| Option | Bedeutung | Standard |
|---|---|---|
| *Globaler Hotkey* | Tastenkombination, die das Raster öffnet und schließt | Alt + Leertaste |
| *Einzeltasten-Start* | Die Starttaste startet die Kachel sofort; ausgeschaltet wählt sie sie nur aus | an |
| *Maus-Daumentaste (XButton1)* | Die Daumentaste öffnet und schließt das Raster; in anderen Programmen wirkt sie dann nicht mehr als „Zurück“ | aus |
| *Ziffernblock-Tasten (nur 3×3)* | [Ziffernblock-Modus](#ziffernblock-modus) | aus |
| *Zuletzt gestartete Kachel vorwählen* | Enter startet sie dann noch einmal. Beendest du LaunchGrid, wird sie vergessen. | aus |
| *Mit Windows starten* | Startet LaunchGrid, wenn du dich anmeldest | aus |

**Hotkey ändern:** Klicke auf das Feld und drücke die neue Kombination. Sie braucht mindestens eine der Tasten Strg, Alt, Umschalt oder Win, dazu Leertaste, einen Buchstaben, eine Ziffer oder F1 bis F12. Esc bricht ab. Manche Kombinationen fängt Windows selbst ab, vor allem mit Win; trage diese in der [Konfigurationsdatei](#10-konfigurationsdatei) ein.

***Standard zurücksetzen*** setzt alle Optionen zurück, auch Hotkey, Sprache und Autostart. Seiten und Kacheln bleiben erhalten. Auch das gilt erst nach *Speichern*.

### Sprache

Bei *Auto* folgt LaunchGrid der Anzeigesprache von Windows; gibt es dafür keine Übersetzung, ist die Oberfläche englisch. Klicke auf die Sprache, um eine andere zu wählen; Deutsch und Englisch sind enthalten. Sie wechselt sofort beim Klick auf *Speichern*, ohne Neustart.

- Beim ersten Start bekommen die Beispielseiten und -kacheln Namen in der aktuellen Sprache. Diese Namen gehören zu deinen Daten und bleiben gleich, wenn du die Sprache später änderst.
- Die Schaltflächen in Windows-Dialogen, etwa *Ja* und *Nein*, folgen immer Windows.

Weitere Sprachen lassen sich ergänzen, ohne das Programm zu ändern: Lege eine Übersetzungsdatei wie `launchgrid-fr.mo` in einen Ordner `lang` neben `launchgrid.exe` und starte neu. Die Sprache erscheint dann in den Einstellungen. Wie die Datei entsteht, steht in der [README](README.md#translations) (auf Englisch).

## 9. Tray-Menü und heller oder dunkler Modus

Ein Rechtsklick auf das Tray-Icon öffnet das Menü, ein Linksklick das Raster.

![Tray-Menü](docs/images/de/tray-menu.png)

| Eintrag | Bedeutung |
|---|---|
| *Einstellungen …* | Öffnet die Einstellungen |
| *Konfigurationsdatei öffnen* | Öffnet sie im Editor |
| *Neu laden* | Liest die Konfigurationsdatei neu ein |
| *Dunkles Design* | Wechselt vorübergehend zwischen dunkel und hell |
| *Beenden* | Beendet LaunchGrid |

LaunchGrid folgt dem App-Modus von Windows (*Einstellungen → Personalisierung → Farben*) und wechselt auch im laufenden Betrieb mit. *Dunkles Design* ist zum Ausprobieren des anderen Modus gedacht: Es wird nicht gespeichert, und der nächste Wechsel des Windows-Modus überschreibt es.

![Das Raster im hellen Modus](docs/images/de/overlay-light.png)

## 10. Konfigurationsdatei

Alles steht in `%APPDATA%\LaunchGrid\config.json`. Selbst bearbeiten musst du die Datei selten, außer für `open_at_cursor` und ungewöhnliche Hotkeys.

1. Wähle im Tray-Menü *Konfigurationsdatei öffnen*.
2. Bearbeite und speichere die Datei.
3. Wähle im Tray-Menü *Neu laden*. Ein Neustart ist nicht nötig.

> **Lade gleich nach dem Bearbeiten neu.** Bis dahin arbeitet LaunchGrid mit der alten Fassung. Änderst du in der Zwischenzeit eine Kachel oder speicherst die Einstellungen, überschreibt es deine Änderungen.

Beispiel:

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
      "name": "Alltag",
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

In JSON wird jeder Backslash verdoppelt: `C:\\Tools\\app.exe`.

### Optionen

| Schlüssel | Werte | Standard | Bedeutung |
|---|---|---|---|
| `hotkey` | siehe unten | `"Alt+Space"` | Öffnet und schließt das Raster |
| `open_at_cursor` | `true`, `false` | `false` | Öffnet am Mauszeiger statt in der Bildschirmmitte. Nur hier einstellbar. |
| `mouse_trigger` | `true`, `false` | `false` | Die Daumentaste öffnet das Raster |
| `keys` | `"qwertz"`, `"numpad"` | `"qwertz"` | Starttasten; `numpad` geht nur mit `3x3` |
| `grid` | `"3x3"`, `"4x3"`, `"5x3"`, `"6x2"` | `"3x3"` | Größe des Rasters; jeder andere Wert bedeutet `3x3` |
| `hide_labels` | `true`, `false` | `false` | Blendet die Namen der Kacheln aus |
| `hide_keys` | `true`, `false` | `false` | Blendet die Starttasten aus |
| `translucent` | `true`, `false` | `true` | Glas-Effekt |
| `quick_launch` | `true`, `false` | `true` | Die Starttaste startet die Kachel sofort |
| `glow` | `true`, `false` | `true` | Schein um die ausgewählte Kachel |
| `autostart` | `true`, `false` | `false` | Startet mit Windows. Zum Ausschalten nimm das Einstellungsfenster: `false` in der Datei entfernt den vorhandenen Windows-Eintrag nicht. |
| `remember_last` | `true`, `false` | `false` | Wählt die zuletzt gestartete Kachel vor |
| `accent` | `"blue"`, `"cyan"`, `"amber"`, `"slate"` | `"blue"` | Akzentfarbe |
| `language` | `"auto"`, `"en"`, `"de"` oder das Kürzel einer ergänzten Sprache | `"auto"` | Sprache der Oberfläche; `auto` folgt Windows |
| `tile_w`, `tile_h` | 80 bis 200 | `112`, `104` | Breite und Höhe der Kacheln; Werte außerhalb werden angepasst |
| `gap` | 0 bis 32 | `10` | Abstand zwischen den Kacheln; wird ebenso angepasst |
| `pages` | 1 bis 4 Seiten | Beispielseiten | Jede Seite hat einen `name` und bis zu 15 `tiles` |

**Format des Hotkeys:** eine oder mehrere der Tasten `Alt`, `Ctrl`, `Shift` und `Win`, dann eine weitere Taste, verbunden mit `+`. Möglich sind `Space`, `Tab`, `Enter`, `A` bis `Z`, `0` bis `9` und `F1` bis `F12`, zum Beispiel `Ctrl+Alt+F9`. Ist die Angabe ungültig, verwendet LaunchGrid `Win+Space`.

### Felder einer Kachel

Die Kacheln stehen Reihe für Reihe in der Datei, von links nach rechts. `{}` ist eine leere Kachel.

| Feld | Bedeutung |
|---|---|
| `name` | Text auf der Kachel |
| `path` | Ziel: Programm, Verknüpfung, Datei, Ordner oder Adresse |
| `args` | Argumente, optional |
| `dir` | Arbeitsverzeichnis, optional |
| `admin` | `true`: startet immer als Administrator |
| `locked` | `true`: vor abgelegten Dateien geschützt |

### Sicherung und fehlerhafte Dateien

- **`config.json.bak`** ist die vorige Fassung. LaunchGrid ersetzt sie bei jedem Speichern; kopiere sie also bald, wenn du sie brauchst. Zum Wiederherstellen benennst du sie in `config.json` um und wählst *Neu laden*.
- **Fehlerhafte Datei:** Enthält die Datei einen Syntaxfehler, zeigt LaunchGrid die Beispielkacheln und verwendet die Standardwerte. Deine Datei bleibt unverändert, und daneben liegt eine Kopie als `config.json.broken`. Korrigiere die Datei und wähle *Neu laden*, **bevor** du in LaunchGrid etwas änderst, denn das nächste Speichern ersetzt sie.

## 11. Rezepte

Trage diese Werte in den [Kachel-Editor](#kachel-editor) ein oder als `path`, `args` und `dir` in die Konfigurationsdatei.

| Aufgabe | Ziel | Argumente |
|---|---|---|
| Website öffnen | `https://github.com` | |
| Ordner öffnen | `D:\Projekte` | |
| Dokument öffnen | `D:\Dokumente\Budget.xlsx` | |
| Terminal in einem bestimmten Ordner | `wt.exe` | `-d D:\Projekte` |
| PowerShell-Skript ausführen | `powershell.exe` | `-File "D:\Skripte\backup.ps1"` |
| Anzeigeeinstellungen von Windows | `ms-settings:display` | |
| Dienste | `services.msc` | |
| Registrierung bearbeiten | `regedit.exe` | |

Pfade mit Leerzeichen setzt du in den *Argumenten* in Anführungszeichen. Das *Ziel* selbst braucht keine.

**Mehrere Programme zusammen starten:** Lege sie auf eine Seite, halte **Umschalt** gedrückt und drücke ihre Starttasten nacheinander. Zum Schluss drückst du Esc.

**Zwei Varianten desselben Programms:** Lege zwei Kacheln mit demselben Ziel und verschiedenen Argumenten an, zum Beispiel ein Terminal für jedes Projekt.

## 12. Problemlösung

| Problem | Lösung |
|---|---|
| Das Raster erscheint nicht | Prüfe im Task-Manager, ob `launchgrid.exe` läuft. Klicke auf das Tray-Icon: Öffnet sich das Raster, liegt es am Hotkey. Wähle dann einen anderen. |
| Der Hotkey tut nichts, solange ein bestimmtes Programm vorn ist | Das Programm läuft vielleicht als Administrator, während ein anderes den Hotkey belegt. Wähle einen Hotkey, den sonst niemand verwendet. |
| Kein Tray-Icon | Sieh hinter dem Pfeil `^` nach und ziehe das Symbol in die Taskleiste. |
| Eine Starttaste ändert nur die Auswahl | *Einzeltasten-Start* ist aus. Drücke Enter oder schalte es ein. |
| Der Ziffernblock startet keine Kacheln | Num muss an sein, das Raster muss 3×3 sein, und *Ziffernblock-Tasten* muss eingeschaltet sein. |
| Eine Kachel ist grau mit `!` | Das Ziel wurde verschoben oder gelöscht. Bearbeite die Kachel und trage den vollen Pfad ein. |
| *Start fehlgeschlagen* | Windows konnte das Ziel nicht starten. Prüfe Ziel und Arbeitsverzeichnis im Kachel-Editor. |
| Starten als Administrator bewirkt nichts | Die Rückfrage von Windows wurde abgelehnt oder liegt hinter einem anderen Fenster. |
| Eine Datei lässt sich nicht auf eine Kachel ziehen | Die Kachel ist geschützt. Klicke mit der rechten Maustaste darauf und entferne das Häkchen bei *Kachel schützen*. |
| Änderungen in `config.json` haben keine Wirkung | Wähle im Tray-Menü *Neu laden*. |
| Plötzlich sind nur noch die Beispielkacheln da | Die Konfigurationsdatei enthält einen Fehler, siehe [Sicherung und fehlerhafte Dateien](#sicherung-und-fehlerhafte-dateien). |
| „Zurück“ auf der Maus geht nicht mehr | *Maus-Daumentaste (XButton1)* belegt diese Taste. Schalte die Option aus. |

## 13. Bekannte Grenzen

- Die Starttasten folgen dem QWERTZ-Layout und lassen sich nicht einzeln belegen.
- Kacheln zeigen immer das Icon ihres Ziels; eigene Icons sind nicht möglich.
- Bei Zielen auf Netzlaufwerken prüft LaunchGrid nicht, ob es sie gibt. Ein fehlendes wird nicht mit `!` markiert.
- Kachel-Editor und Einstellungsfenster passen ihre Größe nicht an, wenn du sie auf einen Monitor mit anderer Skalierung ziehst.
- Der Glas-Effekt ist durchsichtig, zeichnet den Hintergrund aber nicht weich.

## 14. Alle Tasten auf einen Blick

| Eingabe | Wirkung |
|---|---|
| **Alt + Leertaste** | Raster öffnen oder schließen |
| Starttaste | Starten |
| **Umschalt** + Starttaste, Mittelklick | Starten, Raster bleibt offen |
| **Strg** + Starttaste, **Strg** + Klick | Als Administrator starten |
| Pfeiltasten, **Enter** | Auswählen und starten |
| **Tab** / **Umschalt + Tab**, Mausrad | Nächste / vorherige Seite |
| **Leertaste** | Nächste Seite |
| **1** bis **4** | Zu dieser Seite |
| Halten und ziehen | Kachel verschieben |
| Rechtsklick | Kachelmenü |
| **Strg + Z** | Letzte Änderung an einer Kachel rückgängig machen |
| **F2** | Einstellungen |
| **?** oder **F1** | Tastenübersicht |
| **Esc** | Schließen |
