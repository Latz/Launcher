# Projekt-Spezifikation: Vertikaler Seiten-Rad-Launcher (Natives Win32 / Direct2D)

Du entwickelst einen extrem schnellen, nativen Windows-Programmstarter ohne Suchfeld und ohne Texteingabe als **vertikales Seiten-Rad**. Beim Öffnen per Hotkey (z. B. `Alt + Space`) oder Trigger blendet sich am linken oder rechten Bildschirmrand (bzw. leicht versetzt neben dem Cursor) ein vertikaler Slot-Strom mit leichter Bogenkrümmung ein. Durch Drehen am Mausrad (`WM_MOUSEWHEEL`) laufen die Icons geschmeidig nach oben oder unten durch das aktive Fokus-Fenster; per Links-, Mittel- oder Rechtsklick wird das jeweilige Ziel gestartet, als Administrator ausgeführt oder im Explorer markiert.

---

## 1. Technische Rahmenbedingungen & Architektur
- **Sprache & Grafik-Stack:** Nim (`winim` + Direct2D / DirectWrite) oder reines C/C++20 mit nativen Win32-APIs. Keine WebViews, kein Electron, kein WinUI 3, keine externen Heavy-Frameworks.
- **Ressourcen- & Performance-Ziele:**
  - Kompilierte `.exe` deutlich unter **1 MB** (Release-Build mit Größen-/Geschwindigkeitsoptimierung, z. B. bei Nim `-d:release --opt:size --mm:orc`).
  - RAM-Verbrauch im Hintergrund unter **5 MB**, im geschlossenen Zustand (`Hidden`) exakt **0 % CPU** (keine laufenden Render-Timer, solange nicht sichtbar oder animiert).
  - Einblend-Latenz nach Trigger unter **20 ms**.
- **Per-Monitor-DPI & Multi-Monitor:**
  - `DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2` aktivieren.
  - Aktuellen Cursor über `GetCursorPos` ermitteln, Zielmonitor über `MonitorFromPoint(pt, MONITOR_DEFAULTTONEAREST)` und `GetMonitorInfoW` bestimmen, DPI über `GetDpiForMonitor` / `GetDpiForWindow` lesen.
  - Alle Maße in DIPs (96-DPI-Basis) definieren und mit der Monitor-DPI skalieren (`x_dip = x_px * 96 / dpi`); Fenstergrenzen auf `mi.rcWork` begrenzen (`clamp`), damit nichts abgeschnitten wird.

---

## 2. Fenster-Flags, Platzierung & Zustandsmaschine

### 2.1 Fenster & Rand-Positionierung
- **Fensterstil:** `WS_POPUP`, `WS_EX_TOPMOST`, `WS_EX_TOOLWINDOW`, `WS_EX_LAYERED` (kein Eintrag in Taskleiste oder `Alt+Tab`).
- **Seiten-Platzierung (`side`: `"left"`, `"right"` oder `"auto"`):**
  - Bei `"left"` am linken Rand von `rcWork` ausrichten (Bogen wölbt sich nach rechts, `+x`).
  - Bei `"right"` am rechten Rand von `rcWork` ausrichten (Bogen wölbt sich nach links, `-x`).
  - Bei `"auto"` anhand der aktuellen Cursor-X-Position relativ zur Monitor-Mitte wählen (oder an den nächstgelegenen Rand anlegen) und das Overlay auf `mi.rcWork` clampen.
  - Für zuverlässigen Vordergrund-Fokus beim Einblenden `AttachThreadInput` mit dem aktuellen Vordergrund-Thread und `SetForegroundWindow(hwnd)` nutzen.

### 2.2 Zustandsmaschine (`Hidden`, `Opening`, `Active`, `Spinning`, `Closing`)
Strikte Zustandsmaschine mit `QueryPerformanceCounter` für Delta-Zeit `dt` (geclamped auf max. `0.05 s`):
- **`Hidden`:** Fenster versteckt (`SW_HIDE`), Render-Timer gestoppt (`KillTimer`), `0 %` CPU.
- **`Opening`:** Blendet Deckkraft (`SetLayeredWindowAttributes`) über ca. `90–120 ms` von `0` auf `255` ein; wechselt zu `Active` (oder bei `WM_MOUSEWHEEL` sofort zu `Spinning`).
- **`Active`:** Slots ruhen auf `k_target`. Wartet auf `WM_MOUSEWHEEL`, Klicks, `Esc` oder Fokusverlust (`WM_ACTIVATE` mit `WA_INACTIVE` / `WM_KILLFOCUS`).
- **`Spinning`:** Gedämpfte Feder führt `p_vis` nach `p_goal` (kürzester Ring-Abstand). Kehrt nach Einrasten (`|p_goal - p_vis| < 0.0005` und `|v| < 0.005`) zu `Active` zurück und pausiert den Render-Timer, falls kein Fade läuft.
- **`Closing`:** Blendet Deckkraft über ca. `100–150 ms` von `255` auf `0` aus, ignoriert weitere Klicks/Wheel-Events (Schutz vor Doppelstarts) und wechselt danach zu `Hidden` (`SW_HIDE` + `KillTimer` + Reset von `wheelAccum` und `v`).

---

## 3. Vertikale Spur, Bogenkrümmung & Gedämpfte Feder

Für $N$ Slots ($i \in \{0, \dots, N-1\}$), Slot-Abstand $\Delta y$ in DIPs, Fokus-Y-Koordinate $y_{\text{focus}}$, Basis-X-Anker $x_{\text{anchor}}$, Bogenwölbung $B$ in DIPs und halbem Sichtbarkeitsbereich $K$ in Slots:

1. **Mausrad-Akkumulation (`WM_MOUSEWHEEL`):**
   - `wheelAccum += GET_WHEEL_DELTA_WPARAM(wParam)`.
   - Solange `|wheelAccum| >= WHEEL_DELTA` (`120`): `steps = wheelAccum / 120`, `k_target = ((k_target - steps) % N + N) % N`, `wheelAccum -= steps * 120`.
   - Zustand auf `Spinning` setzen und Render-Timer aktivieren.
2. **Kürzester Ring-Abstand & Gedämpfte Feder:**
   - $\operatorname{wrap}_N(x) = ((x + \frac{N}{2}) \bmod N + N) \bmod N - \frac{N}{2}$.
   - $\Delta p = \operatorname{wrap}_N(k_{\text{target}} - p_{\text{vis}})$, $p_{\text{goal}} = p_{\text{vis}} + \Delta p$, $d_i = \operatorname{wrap}_N(i - p_{\text{vis}})$.
   - Analytische kritisch gedämpfte Feder ($\zeta = 1$, Eigenkreisfrequenz $\omega_0$ z. B. `20.0`, $h = \min(dt, 0.05)$, $e = \exp(-\omega_0 h)$) auf Auslenkung $x = p_{\text{goal}} - p_{\text{vis}}$ und Geschwindigkeit $v$ anwenden.
3. **Koordinaten, Skalierung & Transparenz:**
   - Vertikale Position: $y_i = y_{\text{focus}} + d_i \cdot \Delta y$.
   - Horizontale Bogenkrümmung: $u_i = \min(|d_i| / K, 1)$, $c_i = \cos(u_i \cdot \frac{\pi}{2})$, $x_i = x_{\text{anchor}} \pm B \cdot c_i$ (`+` am linken Rand nach rechts gewölbt, `-` am rechten Rand nach links gewölbt).
   - Fokus-Gewicht $w_i = \frac{1}{2}(1 + \cos(\pi \cdot d_i))$ für $|d_i| < 1$, sonst `0`.
   - Skalierung: $\text{scale}_i = s_{\text{base}} + \Delta s \cdot w_i$ (z. B. `0.86 + 0.34 * w_i`).
   - Rand-Ausblendung & Deckkraft: $\text{fade}_i = \frac{1}{2}(1 + \cos(\pi \cdot \min(|d_i|/K, 1)))$, $\text{alpha}_i = \text{fade}_i \cdot (\alpha_{\text{min}} + (1 - \alpha_{\text{min}}) \cdot w_i)$. Slots mit $|d_i| \ge K$ oder $\text{alpha}_i \le 0.01$ auslassen.

---

## 4. Direct2D-Rendering, Hit-Testing & Klick-Aktionen

### 4.1 Direct2D-Zeichenreihenfolge (`ID2D1HwndRenderTarget`)
- `D2DERR_RECREATE_TARGET` sauber behandeln und geräteabhängige Ressourcen bei Bedarf neu erstellen.
- Innerhalb `BeginDraw()` / `EndDraw()`:
  1. Hintergrund leeren und dezente Fokus-Markierung / Rast-Linie auf Höhe $y_{\text{focus}}$ zeichnen.
  2. Sichtbare Slots nach steigendem Fokus-Gewicht / Zeichenreihenfolge zeichnen (stärkster Fokus zuletzt), jeweils mit `ID2D1Bitmap` aus dem In-Memory-Cache, Skalierung $\text{scale}_i$ und Deckkraft $\text{alpha}_i$.
  3. Label des aktuell fokussierten Slots per DirectWrite neben der Fokus-Position anzeigen.

### 4.2 Hit-Testing & Klick-Aktionen
- Client-Koordinaten `(x_px, y_px)` aus `lParam` in DIPs umrechnen (`x_dip = x_px * 96.0 / dpi`, `y_dip = y_px * 96.0 / dpi`).
- Sichtbare Slots ($\text{alpha}_i \ge 0.15$) in **umgekehrter Zeichenreihenfolge** (höchstes Fokus-Gewicht zuerst) auf Treffer prüfen (`(x_dip - x_i)^2 + (y_dip - y_i)^2 <= (r_base * scale_i * 1.1)^2` bzw. transformierter Kachel-Bereich).
- **Treffer auf Slot `idx`:**
  - **Linksklick (`WM_LBUTTONDOWN`):** Ziel normal starten (`ShellExecuteW(..., "open", ...)`), Zustand -> `Closing`.
  - **Mittelklick (`WM_MBUTTONDOWN`):** Ziel als Administrator starten (`ShellExecuteW(..., "runas", ...)`), Zustand -> `Closing`.
  - **Rechtsklick (`WM_RBUTTONDOWN`):** Zielordner im Explorer öffnen und Datei markieren (`explorer.exe /select,"<pfad>"`), Zustand -> `Closing`.
- **Klick ins Leere (`idx < 0`):** Linksklick oder Rechtsklick außerhalb der Slots schließt das Overlay ohne Start (Zustand -> `Closing`).

---

## 5. Konfiguration (`config.json`) & Icon-Cache
- Speichert `side` (`"left"` / `"right"` / `"auto"`), `hotkey`, `curve_dip`, `slot_spacing_dip`, `visible_half_slots`, `spring_omega`, `slots` (`label`, `target`, `args`, `workdir`, `color`) in `config.json` (neben der `.exe` oder unter `%APPDATA%\SideWheel\config.json`); erstellt beim ersten Start eine sinnvolle Standardkonfiguration.
- Löst `.lnk`-Verknüpfungen per COM (`IShellLinkW` / `IPersistFile`) auf und lädt Icons beim Start in einen In-Memory-`ID2D1Bitmap`-Cache.

---

## 6. Arbeitsweise in Meilensteinen
Arbeite schrittweise in kompilierbaren Meilensteinen:
1. **Meilenstein 1:** Rahmenloses `WS_EX_LAYERED`-Popup am Seitenrand mit Per-Monitor-DPI & `rcWork`-Clamping, `RegisterHotKey`, Zustandsmaschine (`Hidden`–`Closing`), Mausrad-Akkumulation, gedämpfter Feder, vertikaler Spur + Bogenkrümmung und Direct2D-Renderpass.
2. **Meilenstein 2:** DIP-Hit-Testing in umgekehrter Zeichenreihenfolge, Links-/Mittel-/Rechtsklick-Aktionen (`open`, `runas`, `explorer /select,...`), `config.json`-Laden/Schreiben und `.lnk`-Auflösung.
3. **Meilenstein 3:** In-Memory-`ID2D1Bitmap`-Icon-Cache, Tray-Icon mit Menü (*Konfiguration neu laden*, *Konfiguration öffnen*, *Beenden*) und feinjustierte Rand-/Fokus-Optik.

Beginne mit einer kurzen Übersicht der Dateistruktur und setze danach direkt **Meilenstein 1** vollständig um.
