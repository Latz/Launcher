## LaunchDaisy: Overlay, Hotkey, Zustandsmaschine, Feder, Direct2D-Ring, Klick-Aktionen,
## config.json, Icon-Cache, Tray-Menü, optionaler Maus-Trigger.
import std/[math, algorithm, os, strutils, unicode]
import winim/lean
import gettext_i18n
import ringmath, config, language
import ../../core/[app_shell, dpi_window, hooks, launch_exec, overlay_renderer, spring, state_machine]

useDomain "launchdaisy"

const
  WM_APP_TRIGGER = WM_APP + 3
  WM_APP_CLOSE = WM_APP + 4
  WM_DPICHANGED = 0x02E0
  FadeIn = 0.11                  # s
  FadeOut = 0.13                 # s
  Omega = 20.0                   # spring eigenfrequency
  # geometry in DIPs (96-DPI base)
  RingR = 120.0
  SlotR = 26.0
  Half = RingR + SlotR * 1.3 + 14  # window half size: ring + largest (focused + hovered) slot + glow margin
  # glass look as in LaunchOne (theme.nim, dark): blurred backdrop, 80 % tint, thin panel.
  # Not real acrylic: on Win10 it ignores the window region and fills the square corners.
  BgColor = 0x16181D
  TintColor = 0x181A1F           # LaunchOne acrylic tint 0xCC1F1A18 (ABGR)
  TrackColor = 0x3B4252
  RimColor = 0xECEFF4
  AccentColor = 0x88C0D0
  GlowTime = 0.12                # s for the hover glow to fade fully in or out

var
  cfg: Config
  winPos: POINT                     # window origin; capture pending while backPending
  backPending = false
  hwnd: HWND
  ctl: OverlayController
  spinning = false                   # Rad dreht (zusätzlich zu osOpening/osActive)
  clock: FrameClock
  alpha = 0.0
  pVis, vel = 0.0
  kTarget, wheelAccum = 0
  glow: seq[float]                   # hover glow per slot, 0..1 (eased)
  hoverIdx = -1                      # slot under the mouse, -1 = none
  mouse: POINT                       # last cursor position, client pixels
  mouseIn = false
  monitor: MonitorMetrics
  sizePx: int32
  fmtLabel, fmtLetter: ptr IDWriteTextFormat
  labels, letters: seq[string]       # slot label / its first character (shown when there is no icon)
  iconKeys: seq[string]              # resolved target per slot
  hookButton: int                    # XBUTTON1/2 swallowed by the hook, 0 = off


# ---------------------------------------------------------------- rendering

type Slot = tuple[x, y, r, w: float]

proc N(): int = cfg.slots.len

proc layout(): (seq[Slot], seq[int]) =
  ## Slot geometry in DIPs plus draw order (ascending focus weight).
  var s = newSeq[Slot](N())
  var order = newSeq[int](N())
  for i in 0 ..< N():
    let w = focusWeight(wrapHalf(i.float - pVis, N().float))
    let th = -PI / 2 + (i.float - pVis) * 2 * PI / N().float
    let hover = if i < glow.len: 0.1 * glow[i] else: 0.0   # hovered slot grows slightly
    s[i] = (Half + RingR * cos(th), Half + RingR * sin(th), SlotR * (0.85 + 0.35 * w + hover), w)
    order[i] = i
  order.sort(proc (a, b: int): int = cmp(s[a].w, s[b].w))
  (s, order)

proc slotAt(xPx, yPx: int): int =
  ## Slot under a client point (highest focus first, as drawn on top), else -1.
  let x = monitor.scaleToDip(xPx.float32).float
  let y = monitor.scaleToDip(yPx.float32).float
  let (s, order) = layout()
  for j in countdown(N() - 1, 0):
    let i = order[j]
    if hypot(x - s[i].x, y - s[i].y) <= s[i].r * 1.1: return i
  -1

proc render() =
  beginFrame(hwnd, monitor.dpi)                    # fully transparent outside the disc
  var e = circle(Half, Half, Half - 2)
  if prepareGlass(2 * Half, 2 * Half):
    renderTarget.fillEllipse(e, backdropBrush)
    paint(TintColor, 0.80); renderTarget.fillEllipse(e, brush)
    paint(BgColor, 0.25); renderTarget.fillEllipse(e, brush)
  else:
    paint(BgColor, 0.88); renderTarget.fillEllipse(e, brush)
  paint(RimColor, 0.10); renderTarget.drawEllipse(e, brush, 1)   # light glass edge
  e = circle(Half, Half, RingR)
  paint(TrackColor); renderTarget.drawEllipse(e, brush, 2)
  # fixed focus marker at 12 o'clock
  e = circle(Half, Half - RingR, SlotR * 1.2 + 5)
  paint(AccentColor, 0.9); renderTarget.drawEllipse(e, brush, 2.5)

  let (s, order) = layout()
  for i in order:
    let (x, y, r, w) = s[i]
    let icon = icons.bitmap(renderTarget, iconKeys[i])
    let g = glow[i]
    if g > 0.01:                                   # hover glow: soft accent halo fading outwards
      for k in 1 .. 8:
        let f = 1 - k / 9
        e = circle(x, y, r + 1.6 * k.float)
        paint(AccentColor, g * 0.7 * f * f); renderTarget.drawEllipse(e, brush, 2.4)
    e = circle(x, y, r)
    paint(cfg.slots[i].color, min(1.0, (if icon != nil: 0.35 else: 0.55) + 0.45 * w + 0.3 * g))
    renderTarget.fillEllipse(e, brush)
    if max(w, g) > 0.01:
      paint(AccentColor, max(w, g)); renderTarget.drawEllipse(e, brush, 2)
    if icon != nil:
      let a = r * 0.68                         # half side of the icon square, stays inside the circle
      renderTarget.drawBitmap(icon, rect(x - a, y - a, x + a, y + a), float32(0.6 + 0.4 * w))
    else:
      paint(0xFFFFFF, 0.6 + 0.4 * w)
      renderTarget.drawText(letters[i], fmtLetter, rect(x - r, y - r, x + r, y + r), brush)

  let f = order[^1]
  paint(0xFFFFFF, 0.95)
  renderTarget.drawText(labels[f], fmtLabel, rect(Half - RingR + SlotR, Half - 20, Half + RingR - SlotR, Half + 20), brush)

  endFrame()

# ---------------------------------------------------------------- state machine

proc startTimer() =
  if not ctl.timerOn: discard clock.tick()
  ctl.startTimer()

proc stopTimer() = ctl.stopTimer()

proc setAlpha() = setOverlayAlpha(hwnd, BYTE(alpha * 255))

proc updateHook() =
  ## The hook exists only while needed: thumb-button trigger configured, or wheel visible
  ## (then a click beside the disc closes it; the click itself still reaches the window under the cursor).
  let shown = ctl.state != osHidden
  let r = sizePx div 2
  setMouseHook(MouseHookCfg(target: hwnd, xButton: hookButton, triggerMsg: WM_APP_TRIGGER,
                            outsideClose: shown, outsideX: winPos.x + r, outsideY: winPos.y + r, outsideR: r,
                            closeMsg: WM_APP_CLOSE))

proc hide() =
  ShowWindow(hwnd, SW_HIDE)
  spinning = false
  ctl.state = osHidden
  stopTimer()
  wheelAccum = 0
  vel = 0
  pVis = kTarget.float
  mouseIn = false
  hoverIdx = -1
  for g in glow.mitems: g = 0
  updateHook()
  trimWorkingSet()   # trim RAM while idle

proc close() =
  if ctl.state in {osHidden, osClosing}: return
  if not ctl.timerOn: discard clock.tick()
  discard ctl.beginClose()

proc open() =
  monitor = queryMonitorForCursor()
  sizePx = monitor.dipToPx(2 * Half)
  # centred on the cursor (cursor untouched) or on the work area, clamped to the work area
  let wa = monitor.workPx
  let c = if cfg.openAtCursor: monitor.cursor
          else: POINT(x: (wa.left + wa.right) div 2, y: (wa.top + wa.bottom) div 2)
  let (x, y) = (let p = clampRectToWork(c.x - sizePx div 2, c.y - sizePx div 2, sizePx, sizePx, wa); (p.x, p.y))
  alpha = 0
  setAlpha()
  # capture later (first tick): the screen readback costs ~20 ms and would delay the opening
  winPos = POINT(x: x, y: y)
  backPending = true
  releaseGlass()
  # round region slightly larger than the disc: outside stays click-through, anti-aliased edge intact
  SetWindowRgn(hwnd, CreateEllipticRgn(0, 0, sizePx + 1, sizePx + 1), FALSE)
  SetWindowPos(hwnd, HWND_TOPMOST, x, y, sizePx, sizePx, SWP_SHOWWINDOW)
  render()
  showAndFocus(hwnd)
  spinning = false
  if not ctl.timerOn: discard clock.tick()
  discard ctl.beginOpen()
  updateHook()

proc hitSlot(xPx, yPx: int): int =
  ## Slot under the click; else the dialled slot if inside the disc; else -1.
  result = slotAt(xPx, yPx)
  if result < 0 and hypot(monitor.scaleToDip(xPx.float32).float - Half, monitor.scaleToDip(yPx.float32).float - Half) <= Half:
    result = kTarget

proc updateHover(): bool =
  ## Recomputes the hovered slot; true if it changed.
  let old = hoverIdx
  hoverIdx = if mouseIn and ctl.state notin {osHidden, osClosing}: slotAt(mouse.x, mouse.y) else: -1
  hoverIdx != old

proc stepGlow(dt: float): bool =
  ## Eases every slot's glow towards its target; true while any is still moving.
  for i in 0 ..< glow.len:
    let t = if i == hoverIdx: 1.0 else: 0.0
    glow[i] = if t > glow[i]: min(t, glow[i] + dt / GlowTime) else: max(t, glow[i] - dt / GlowTime)
    if glow[i] != t: result = true

proc runSlot(i: int, verb: LaunchVerb) =
  let s = cfg.slots[i]
  let dir = if s.workdir.len > 0: s.workdir
            elif fileExists(s.target): s.target.parentDir
            else: ""
  if not executeTarget(hwnd, ResolvedTarget(path: s.target, args: s.args, workdir: dir), verb) and
     GetLastError() != ERROR_CANCELLED:   # UAC prompt declined: no message
    warn(tr("Launch failed:\n$1", [s.target]))

proc onClick(msg: UINT, lp: LPARAM) =
  if ctl.state in {osHidden, osClosing}: return            # no double launch while fading out
  let i = hitSlot(GET_X_LPARAM(lp), GET_Y_LPARAM(lp))
  close()
  if i < 0: return
  case msg
  of WM_LBUTTONDOWN: runSlot(i, lvOpenNormal)
  of WM_MBUTTONDOWN: runSlot(i, lvRunAsAdmin)
  else: runSlot(i, lvRevealInExplorer)

# ---------------------------------------------------------------- config, tray, mouse hook

proc applyConfig() =
  ## Startup and "Reload configuration": language, slots, icons, hotkey, mouse hook.
  let (loaded, error) = loadConfig()
  applyLanguage(loaded.language)
  reportConfigProblems(configPath(), error, [])
  cfg = loaded
  discardTarget()
  icons.clear()
  labels.setLen(0)
  letters.setLen(0)
  iconKeys.setLen(0)
  for s in cfg.slots.mitems:
    if s.target.toLowerAscii.endsWith(".lnk"):
      let r = resolveShortcutOrPath(s.target)
      if r.path != s.target and r.path.len > 0:     # config values win over the link's own
        s.target = r.path
        if s.args.len == 0: s.args = r.args
        if s.workdir.len == 0: s.workdir = r.workdir
    labels.add s.label
    letters.add(if s.label.len > 0: $s.label.runeAt(0) else: "?")
    iconKeys.add s.target
  glow = newSeq[float](N())
  kTarget = min(kTarget, N() - 1)
  pVis = kTarget.float

  discard applyHotkey(cfg.hotkey, configPath())
  hookButton = cfg.mouseTrigger
  updateHook()

proc reload() =
  if ctl.state != osHidden: hide()
  applyConfig()

proc trigger() =
  case ctl.state
  of osHidden: open()
  of osClosing: discard
  else: close()

proc tick() =
  let dt = clock.tick().float
  if backPending:
    backPending = false
    captureGlass(winPos.x, winPos.y, sizePx, sizePx)
  if ctl.state == osClosing:
    alpha = max(0.0, alpha - dt / FadeOut)
    if alpha <= 0: hide(); return
  else:
    alpha = min(1.0, alpha + dt / FadeIn)
    if ctl.state == osOpening and alpha >= 1: ctl.state = osActive
  if spinning and ctl.state != osClosing:
    var sp = Spring1D(pos: pVis.float32, vel: vel.float32, target: kTarget.float32,
                      omega: float32(Omega * cfg.animationSpeed))
    let arrived = stepRingSpring(sp, N(), dt.float32)
    pVis = sp.pos.float
    vel = sp.vel.float
    if arrived: spinning = false
    discard updateHover()                          # slots move under a resting cursor
  let glowing = stepGlow(dt)
  setAlpha()
  render()
  if ctl.state == osActive and not spinning and alpha >= 1 and not glowing: stopTimer()   # idle: 0 % CPU

# ---------------------------------------------------------------- window

proc wndProc(h: HWND, msg: UINT, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_HOTKEY, WM_APP_TRIGGER: trigger()
  of WM_APP_CLOSE: close()
  of WM_TIMER: tick()
  of WM_MOUSEWHEEL:
    if ctl.state notin {osHidden, osClosing}:
      if applyWheel(wheelAccum, kTarget, GET_WHEEL_DELTA_WPARAM(wp).int, N()):
        spinning = true
        startTimer()
  of WM_LBUTTONDOWN, WM_MBUTTONDOWN, WM_RBUTTONDOWN: onClick(msg, lp)
  of WM_MOUSEMOVE:
    mouse = POINT(x: int32 GET_X_LPARAM(lp), y: int32 GET_Y_LPARAM(lp))
    if not mouseIn:
      mouseIn = true
      var tme = TTRACKMOUSEEVENT(cbSize: DWORD sizeof(TTRACKMOUSEEVENT), dwFlags: TME_LEAVE, hwndTrack: h)
      TrackMouseEvent(addr tme)
    if updateHover(): startTimer()
  of WM_MOUSELEAVE:
    mouseIn = false
    if updateHover(): startTimer()
  of WM_SETCURSOR:
    var pt: POINT                                  # sent before WM_MOUSEMOVE: use the live position
    GetCursorPos(addr pt)
    ScreenToClient(h, addr pt)
    if LOWORD(lp) == HTCLIENT and ctl.state notin {osHidden, osClosing} and slotAt(pt.x, pt.y) >= 0:   # hand = clickable
      SetCursor(LoadCursorW(0, IDC_HAND))
      return TRUE
    return DefWindowProcW(h, msg, wp, lp)
  of WM_KEYDOWN:
    if wp == VK_ESCAPE: close()
  of WM_ACTIVATE:
    if LOWORD(wp) == WA_INACTIVE: close()
  of WM_KILLFOCUS: close()
  of WM_DPICHANGED: discard        # size/position are set explicitly in open()
  of WM_PAINT:
    finishPaint(h)
    if ctl.state != osHidden: render()
  of WM_APP_TRAY:
    if isTrayClick(lp): showProgramMenu(configPath(), cfg.hotkey, reload)
  of WM_DESTROY:
    clearMouseHook()
    closeGraphics()
    closeShell()
  else: return defaultMessage(h, msg, wp, lp)
  0

proc main() =
  applyLanguage("auto")   # until the config is loaded; also decides the labels of a new config file
  enablePerMonitorDpiV2()
  clock = initClock()
  # single instance: a second start would only fail on the hotkey
  if not acquireSingleInstance("LaunchDaisy.SingleInstance"):
    warnAlreadyRunning("LaunchDaisy")
    return
  initGraphics()
  fmtLabel = textFormat(15, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  fmtLetter = textFormat(20, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  hwnd = startShell("LaunchDaisy", wndProc)
  ctl = initController(hwnd, 1, USER_TIMER_MINIMUM)
  applyConfig()
  trimWorkingSet()
  runMessageLoop()

main()
