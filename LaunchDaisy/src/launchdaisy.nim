## LaunchDaisy – vertikales Seiten-Rad (make.md, Meilenstein 1).
## Alt+Space blendet das Rad am Bildschirmrand ein; Mausrad dreht, Esc / Klick / Fokusverlust schließt.
## Das Tray-Icon bietet: Konfiguration neu laden / öffnen, Beenden.
import std/[math, strutils], winim/lean, winim/inc/shellapi
import ../../core/[spring, dpi_window, state_machine, icon_cache, launch_exec]
import wheel, place, render, config

const
  HotkeyId = 1
  WmTray = WM_APP + 1
  CmdReload = 1
  CmdOpen = 2
  CmdExit = 3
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
  tray: NOTIFYICONDATAW
  taskbarCreated: UINT

var mouseHook: HHOOK

proc mouseProc(code: int32, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  ## Windows 10 stellt das Mausrad dem Fenster unter dem Cursor zu, nicht dem Fokusfenster.
  ## Solange das Rad offen ist, leiten wir es deshalb selbst um (Hook nur im sichtbaren Zustand).
  if code == HC_ACTION and wp == WM_MOUSEWHEEL and ctl.state in {osOpening, osActive}:
    let ms = cast[ptr MSLLHOOKSTRUCT](lp)
    PostMessageW(hwnd, WM_MOUSEWHEEL, WPARAM(ms.mouseData.uint32 and 0xFFFF0000'u32), 0)
    return 1
  CallNextHookEx(0, code, wp, lp)

proc setOpacity(a: float) = setOverlayAlpha(hwnd, byte(clamp(a, 0.0, 1.0) * 255 + 0.5))

proc redraw() =
  rd.draw(slots, pvis, prm, pl.yFocusDip, pl.right, kTarget)

proc hide() =
  ReleaseCapture()
  if mouseHook != 0:
    UnhookWindowsHookEx(mouseHook)
    mouseHook = 0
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
      MessageBoxW(0, +$("Konnte nicht ausgeführt werden: " & s.target), +$"LaunchDaisy", MB_ICONWARNING)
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
  mouseHook = SetWindowsHookExW(WH_MOUSE_LL, mouseProc, GetModuleHandleW(nil), 0)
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
  ## Übernimmt eine Konfiguration: Parameter, Slots (.lnk aufgelöst) und Icon-Cache.
  cfg = c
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
    if s.args.len == 0: s.args = l.args
    if s.workdir.len == 0: s.workdir = l.workdir
    keys.add s.target
  rd.setIcons(keys)
  kTarget = 0
  pvis = 0

proc registerHotkey(): bool =
  let (mods, vk) = parseHotkey(cfg.hotkey)
  RegisterHotKey(hwnd, HotkeyId, UINT(mods or MOD_NOREPEAT), UINT(vk)) != 0

proc warn(text: string) =
  MessageBoxW(0, +$text, +$"LaunchDaisy", MB_ICONWARNING)

proc reload() =
  if ctl.state != osHidden:
    pending = -1
    hide()
  let (c, err) = loadConfig()
  if err.len > 0:
    warn("Konfiguration: " & err & "\nDie bisherige Konfiguration bleibt aktiv.")
    return
  UnregisterHotKey(hwnd, HotkeyId)
  applyConfig(c)
  if not registerHotkey(): warn("Hotkey " & cfg.hotkey & " ist bereits belegt.")

proc makeTrayIcon(): HICON =
  ## 32×32-Gänseblümchen (weiße Blätter, gelbe Mitte), zur Laufzeit erzeugt – keine Ressourcendatei nötig.
  var bits: array[32 * 32, uint32]
  for y in 0 ..< 32:
    for x in 0 ..< 32:
      let (dx, dy) = (x.float - 15.5, y.float - 15.5)
      let r = sqrt(dx * dx + dy * dy)
      if r < 5.5: bits[y * 32 + x] = 0xFFF2BF40'u32
      elif r < 15 and cos(8 * arctan2(dy, dx)) > -0.1 + (r - 6) * 0.04: bits[y * 32 + x] = 0xFFFFFFFF'u32
  var ii = ICONINFO(fIcon: TRUE, hbmColor: CreateBitmap(32, 32, 1, 32, bits[0].addr),
                    hbmMask: CreateBitmap(32, 32, 1, 1, nil))
  result = CreateIconIndirect(ii.addr)
  DeleteObject(ii.hbmColor)
  DeleteObject(ii.hbmMask)

proc addTray() =
  tray = NOTIFYICONDATAW(cbSize: sizeof(NOTIFYICONDATAW).DWORD, hWnd: hwnd, uID: 1,
                         uFlags: NIF_ICON or NIF_MESSAGE or NIF_TIP, uCallbackMessage: WmTray)
  if tray.hIcon == 0: tray.hIcon = makeTrayIcon()
  for i, ch in "LaunchDaisy": tray.szTip[i] = WCHAR(ch)
  Shell_NotifyIconW(NIM_ADD, tray.addr)

proc trayMenu() =
  var pt: POINT
  GetCursorPos(pt.addr)
  let menu = CreatePopupMenu()
  AppendMenuW(menu, MF_STRING, CmdReload, +$"Konfiguration neu laden")
  AppendMenuW(menu, MF_STRING, CmdOpen, +$"Konfiguration öffnen")
  AppendMenuW(menu, MF_SEPARATOR, 0, nil)
  AppendMenuW(menu, MF_STRING, CmdExit, +$"Beenden")
  SetForegroundWindow(hwnd)   # sonst schließt das Menü nicht bei Klick daneben
  let cmd = TrackPopupMenu(menu, TPM_RETURNCMD or TPM_RIGHTBUTTON, pt.x, pt.y, 0, hwnd, nil)
  PostMessageW(hwnd, WM_NULL, 0, 0)
  DestroyMenu(menu)
  case cmd
  of CmdReload: reload()
  of CmdOpen:
    if not (shellRun(0, "open", configPath(), "", "") or shellRun(0, "open", "notepad.exe", "\"" & configPath() & "\"", "")): warn("Konfiguration konnte nicht geöffnet werden: " & configPath())
  of CmdExit: DestroyWindow(hwnd)
  else: discard

proc wndProc(h: HWND, msg: UINT, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  if taskbarCreated != 0 and msg == taskbarCreated:   # Explorer neu gestartet: Tray-Icon neu anlegen
    addTray()
    return 0
  case msg
  of WmTray:
    case (lp and 0xFFFF).UINT
    of WM_LBUTTONUP: (if ctl.state == osHidden: show())
    of WM_RBUTTONUP: trayMenu()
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
    ValidateRect(h, nil)
    if ctl.state != osHidden: redraw()
    return 0
  of WM_ERASEBKGND: return 1
  of WM_DESTROY:
    Shell_NotifyIconW(NIM_DELETE, tray.addr)
    PostQuitMessage(0)
    return 0
  else: discard
  DefWindowProcW(h, msg, wp, lp)

proc main() =
  enablePerMonitorDpiV2()
  let inst = GetModuleHandleW(nil)
  let cls = +$"LaunchDaisyWnd"
  hwnd = createOverlayWindow(inst, &cls, wndProc)
  ctl = initController(hwnd)
  clock = initClock()
  let (c, err) = loadConfig()
  if err.len > 0: warn("Konfiguration: " & err & "\nStandardwerte werden verwendet.")
  rd.init()
  rd.attach(hwnd)
  applyConfig(c)
  if not registerHotkey():
    MessageBoxW(0, +$("Hotkey " & cfg.hotkey & " ist bereits belegt (läuft LaunchDaisy schon?)."), +$"LaunchDaisy", MB_ICONERROR)
    return
  taskbarCreated = RegisterWindowMessageW(+$"TaskbarCreated")
  addTray()
  trimWorkingSet()
  var m: MSG
  while GetMessageW(m.addr, 0, 0, 0) > 0:
    TranslateMessage(m.addr)
    DispatchMessageW(m.addr)

main()
