## Zustandsmaschine des Overlays, Frame-Uhr und Timer-Hilfen. Timer laufen nur, solange etwas animiert.
import winim/lean

type
  OverlayState* = enum osHidden, osOpening, osActive, osClosing

  FrameClock* = object
    freq, last: int64

  OverlayController* = object
    state*: OverlayState
    hwnd*: HWND
    timerId*: UINT_PTR
    timerMs*: UINT
    timerOn*: bool

proc initClock*(): FrameClock =
  var f, t: LARGE_INTEGER
  QueryPerformanceFrequency(f.addr)
  QueryPerformanceCounter(t.addr)
  FrameClock(freq: f.QuadPart, last: t.QuadPart)

proc tick*(c: var FrameClock): float32 =
  ## Sekunden seit dem letzten Aufruf, auf 0.05 s geklemmt (Fenster-Drag, Haenger).
  var t: LARGE_INTEGER
  QueryPerformanceCounter(t.addr)
  result = clamp(float32(t.QuadPart - c.last) / float32(c.freq), 0'f32, 0.05'f32)
  c.last = t.QuadPart

proc initController*(hwnd: HWND; timerId: UINT_PTR = 1; timerMs: UINT = 8): OverlayController =
  OverlayController(state: osHidden, hwnd: hwnd, timerId: timerId, timerMs: timerMs)

proc startTimer*(o: var OverlayController) =
  if not o.timerOn:
    SetTimer(o.hwnd, o.timerId, o.timerMs, nil)
    o.timerOn = true

proc stopTimer*(o: var OverlayController) =
  if o.timerOn:
    KillTimer(o.hwnd, o.timerId)
    o.timerOn = false

proc beginOpen*(o: var OverlayController): bool =
  ## false = ignoriert (schon sichtbar oder gerade beim Schließen: Doppelstart-Schutz).
  if o.state != osHidden: return false
  o.state = osOpening
  o.startTimer()
  true

proc settleOpen*(o: var OverlayController) =
  ## Einblend-Animation fertig: Timer aus, solange keine weitere Animation läuft.
  if o.state == osOpening:
    o.state = osActive
    o.stopTimer()

proc beginClose*(o: var OverlayController): bool =
  if o.state notin {osOpening, osActive}: return false
  o.state = osClosing
  o.startTimer()
  true

proc finishClose*(o: var OverlayController) =
  if o.state == osClosing:
    o.state = osHidden
    o.stopTimer()

proc trimWorkingSet*() =
  ## Arbeitsset im Ruhezustand zurückgeben (Shell-/Icon-DLLs blähen es sonst dauerhaft auf).
  SetProcessWorkingSetSize(GetCurrentProcess(), cast[SIZE_T](-1), cast[SIZE_T](-1))
