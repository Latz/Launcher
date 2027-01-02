## LaunchWheel – vertikales Seiten-Rad (make.md, Meilenstein 1).
## Alt+Space blendet das Rad am Bildschirmrand ein; Mausrad dreht, Esc / Klick / Fokusverlust schließt.
## Das Tray-Icon bietet: Konfiguration neu laden / öffnen, Beenden.
import std/[math, os], winim/lean
import gettext_i18n
import ../../core/[app_shell, spring, dpi_window, state_machine, icon_cache, launch_exec, hooks]
import wheel, place, render, config, language

useDomain "launchwheel"

const
  OpenDur = 0.11
  CloseDur = 0.12

var
  hwnd: HWND
  ctl: OverlayController
  spinning = false
  clock: FrameClock
  rd: Renderer
  cfg: Config
  slots: seq[Slot]
  prm = defaultParams()
  pending: int = -1        # Slot, der nach dem Ausblenden gestartet wird
  pendingMode = 0          # 0 open, 1 runas, 2 im Explorer markieren
  pl: Placement
  kTarget = 0
  pvis = 0.0
  vel = 0.0
  wheelAccum = 0
  fadeT = 0.0              # Sekunden seit dem Einblenden
  closeT = 0.0

proc setOpacity(a: float) = setOverlayAlpha(hwnd, byte(clamp(a, 0.0, 1.0) * 255 + 0.5))

proc redraw() =
  rd.draw(slots, pvis, prm, pl.yFocusDip, pl.right, kTarget)

proc hide() =
  ReleaseCapture()
  clearMouseHook()
  ShowWindow(hwnd, SW_HIDE)
  spinning = false
  ctl.finishClose()
  wheelAccum = 0
  vel = 0
  pvis = kTarget.float
  trimWorkingSet()
  if pending >= 0:   # erst nach dem Ausblenden starten: UAC/Fokus stören das Rad nicht
    let s = slots[pending]
    let rt = ResolvedTarget(path: s.target, args: s.args, workdir: s.workdir)
    let ok = executeTarget(0, rt, case pendingMode
      of 0: lvOpenNormal
      of 1: lvRunAsAdmin
      else: lvRevealInExplorer)
    if not ok and pendingMode != 1:   # Abbruch der UAC-Abfrage ist kein Fehler
      MessageBoxW(0, +$tr("Could not be started: $1", [s.target]), +$"LaunchWheel", MB_ICONWARNING)
    pending = -1

proc beginClose() =
  if ctl.beginClose():
    closeT = 0
    discard clock.tick()

proc show() =
  pl = place(cfg.side, winWidthDip(prm), winHeightDip(prm))
  setOverlayAlpha(hwnd, 0)
  SetWindowPos(hwnd, HWND_TOPMOST, pl.x, pl.y, pl.w, pl.h, SWP_NOACTIVATE or SWP_SHOWWINDOW)
  rd.resize(pl.w, pl.h, pl.dpi)
  pvis = kTarget.float
  vel = 0
  fadeT = 0
  discard ctl.beginOpen()
  spinning = false
  redraw()
  showAndFocus(hwnd)
  # Windows 10 stellt das Mausrad dem Fenster unter dem Cursor zu: solange das Rad offen ist, leiten wir es um
  setMouseHook(MouseHookCfg(target: hwnd, wheelRedirect: true))
  SetCapture(hwnd)   # Mausrad/Klicks erreichen uns auch, wenn der Cursor außerhalb des schmalen Streifens steht
  discard clock.tick()

proc tick() =
  let dt = clock.tick().float
  case ctl.state
  of osClosing:
    closeT += dt
    setOpacity(1 - closeT / CloseDur)
    if closeT >= CloseDur: hide(); return
  of osOpening, osActive:
    if fadeT < OpenDur:
      fadeT += dt
      setOpacity(1 - (1 - fadeT / OpenDur) ^ 3)
    if ctl.state == osOpening and fadeT >= OpenDur: ctl.state = osActive
    if spinning:
      var sp = Spring1D(pos: pvis.float32, vel: vel.float32, target: kTarget.float32, omega: cfg.omega.float32)
      let arrived = stepRingSpring(sp, slots.len, dt.float32)
      pvis = sp.pos.float
      vel = sp.vel.float
      if arrived: spinning = false
    if ctl.state == osActive and not spinning and fadeT >= OpenDur:
      ctl.stopTimer()   # Ruhe: keine Render-Timer
  of osHidden: ctl.stopTimer()
  redraw()

proc onWheel(delta: int) =
  if ctl.state notin {osOpening, osActive}: return
  let steps = wheelSteps(wheelAccum, delta)
  if steps == 0: return
  kTarget = ringIndex(kTarget, steps, slots.len)
  spinning = true   # der Einblend-Fade läuft in tick() über fadeT weiter
  discard clock.tick()
  ctl.startTimer()

proc applyConfig(c: Config) =
  ## Übernimmt eine Konfiguration: Sprache, Parameter, Slots (.lnk aufgelöst) und Icon-Cache.
  cfg = c
  applyLanguage(cfg.language)
  prm = defaultParams()
  prm.curve = cfg.curve
  prm.spacing = cfg.spacing
  prm.half = cfg.half
  slots = cfg.slots
  rd.icons.clear()
  var keys: seq[string]
  for s in slots.mitems:
    let l = rd.icons.resolve(s.target)
    s.target = l.path
    let fullPath = resolvePath(s.target)   # "notepad.exe", "%USERPROFILE%": icon, start and "show in Explorer" need the whole path
    if fileExists(fullPath) or dirExists(fullPath): s.target = fullPath
    if s.args.len == 0: s.args = l.args
    if s.workdir.len == 0: s.workdir = l.workdir
    keys.add s.target
  rd.setIcons(keys)
  kTarget = 0
  pvis = 0

proc reload() =
  if ctl.state != osHidden:
    pending = -1
    hide()
  let (c, err) = loadConfig()
  if err.len > 0:
    warn(tr("Configuration: $1\nThe previous configuration stays active.", [err]))
    return
  applyConfig(c)
  discard applyHotkey(cfg.hotkey, configPath())

proc wndProc(h: HWND, msg: UINT, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_APP_TRAY:
    case (lp and 0xFFFF).UINT
    of WM_LBUTTONUP: (if ctl.state == osHidden: show())
    of WM_RBUTTONUP: showProgramMenu(configPath(), cfg.hotkey, reload)
    else: discard
    return 0
  of WM_HOTKEY:
    if ctl.state == osHidden: show() else: beginClose()
    return 0
  of WM_TIMER:
    if wp == ctl.timerId: tick()
    return 0
  of WM_MOUSEWHEEL:
    onWheel(cast[int16](HIWORD(wp)).int)
    return 0
  of WM_LBUTTONDOWN, WM_MBUTTONDOWN, WM_RBUTTONDOWN:
    if ctl.state in {osOpening, osActive}:   # Closing ignoriert Klicks (Schutz vor Doppelstarts)
      let dpi = GetDpiForWindow(h).float
      let wDip = pl.w.float * 96.0 / dpi
      var x = cast[int16](LOWORD(lp)).float * 96.0 / dpi
      let y = cast[int16](HIWORD(lp)).float * 96.0 / dpi
      if pl.right: x = wDip - x
      let idx = hitTest(x, y, pvis, slots.len, prm, pl.yFocusDip)
      if idx >= 0:
        pending = idx
        pendingMode = if msg == WM_LBUTTONDOWN: 0 elif msg == WM_MBUTTONDOWN: 1 else: 2
      beginClose()   # Klick ins Leere schließt ohne Start
    return 0
  of WM_KEYDOWN:
    if wp == VK_ESCAPE: beginClose()
    return 0
  of WM_ACTIVATE:
    if LOWORD(wp) == WA_INACTIVE: beginClose()
    return 0
  of WM_SIZE:
    rd.resize(LOWORD(lp).int32, HIWORD(lp).int32, GetDpiForWindow(h).int32)
    return 0
  of WM_PAINT:
    finishPaint(h)
    if ctl.state != osHidden: redraw()
    return 0
  of WM_DESTROY:
    closeShell()
    return 0
  else: discard
  defaultMessage(h, msg, wp, lp)

proc main() =
  applyLanguage("auto")   # until the config is loaded; also decides the labels of a new config file
  enablePerMonitorDpiV2()
  if not acquireSingleInstance("LaunchWheel.SingleInstance"): return   # auch der Installer erkennt daran, dass es läuft
  hwnd = startShell("LaunchWheel", wndProc, perPixelAlpha = false)
  ctl = initController(hwnd)
  clock = initClock()
  let (c, err) = loadConfig()
  rd.init()
  rd.attach(hwnd)
  applyConfig(c)
  if err.len > 0: warn(tr("Configuration: $1\nThe default settings are used.", [err]))
  if not applyHotkey(cfg.hotkey, configPath()):     # ohne Hotkey nicht bedienbar
    DestroyWindow(hwnd)
    return
  trimWorkingSet()
  runMessageLoop()

main()
