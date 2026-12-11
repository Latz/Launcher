## LaunchWheel: Overlay, Hotkey, Zustandsmaschine, Feder, Direct2D-Ring, Klick-Aktionen,
## config.json, Icon-Cache, Tray-Menü, optionaler Maus-Trigger.
import std/[math, algorithm, os, strutils, unicode]
import winim/lean, winim/inc/shellapi
import ringmath, config, blur
import ../../core/[spring, dpi_window, state_machine, launch_exec, d2d_gfx, icon_cache]

const
  WM_APP_TRIGGER = WM_APP + 1
  WM_APP_TRAY = WM_APP + 2
  WM_APP_CLOSE = WM_APP + 3
  MenuReload = 1
  MenuOpenConfig = 2
  MenuExit = 3
  WM_DPICHANGED = 0x02E0
  HotkeyId = 1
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
  BackScale = 4                  # backdrop is captured at 1/4 resolution (cheap blur, smooth upscale)
  BlurRadius = 3                 # in backdrop pixels, 3 box passes
  GlowTime = 0.12                # s for the hover glow to fade fully in or out

var
  cfg: Config
  backdrop: seq[uint32]              # blurred screen behind the wheel (BGRA, opaque), backW x backW
  backW: int
  winPos: POINT                     # window origin; capture pending while backPending
  backPending = false
  backBmp: ptr ID2D1Bitmap
  backBrush: ptr ID2D1BitmapBrush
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
  dpi: UINT = 96
  sizePx: int32
  factory: ptr ID2D1Factory
  dwrite: ptr IDWriteFactory
  fmtLabel, fmtLetter: ptr IDWriteTextFormat
  rt: ptr ID2D1HwndRenderTarget
  brush: ptr ID2D1SolidColorBrush
  labels, letters: seq[string]       # slot label / its first character (shown when there is no icon)
  icons: IconCache                   # pixels + ID2D1Bitmap cache (core/icon_cache)
  iconKeys: seq[string]              # resolved target per slot
  nid: NOTIFYICONDATAW
  wmTaskbarCreated: UINT
  mouseHook: HHOOK
  hookButton: WORD                   # XBUTTON1/2 swallowed by the hook, 0 = off


# ---------------------------------------------------------------- rendering

proc discardBackdrop() =
  if backBrush != nil: backBrush.release(); backBrush = nil
  if backBmp != nil: backBmp.release(); backBmp = nil

proc discardTarget() =
  discardBackdrop()
  icons.invalidateBitmaps()
  release brush
  release rt

proc ensureTarget() =
  if rt == nil:
    rt = createHwndRenderTarget(factory, hwnd, sizePx, sizePx, dpi.float32, rkDefault, premultiplied = true)
    brush = createSolidBrush(rt)
  else:
    rt.setDpi(dpi.float32)
    rt.resize(sizePx, sizePx)

proc col(hex: int, a = 1.0): D2D1_COLOR_F =
  D2D1_COLOR_F(r: float32((hex shr 16) and 0xFF) / 255, g: float32((hex shr 8) and 0xFF) / 255,
               b: float32(hex and 0xFF) / 255, a: a.float32)

proc ellipse(x, y, r: float): D2D1_ELLIPSE =
  D2D1_ELLIPSE(point: D2D1_POINT_2F(x: x.float32, y: y.float32), radiusX: r.float32, radiusY: r.float32)

proc rect(l, t, r, b: float): D2D1_RECT_F =
  D2D1_RECT_F(left: l.float32, top: t.float32, right: r.float32, bottom: b.float32)

proc paint(color: int, opacity = 1.0) =
  brush.setColor(col(color))
  brush.setOpacity(opacity.float32)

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
  let x = xPx.float * 96 / dpi.float
  let y = yPx.float * 96 / dpi.float
  let (s, order) = layout()
  for j in countdown(N() - 1, 0):
    let i = order[j]
    if hypot(x - s[i].x, y - s[i].y) <= s[i].r * 1.1: return i
  -1

proc render() =
  ensureTarget()
  rt.beginDraw()
  rt.setTransform(D2D1_MATRIX_3X2_F(m11: 1, m22: 1))
  rt.clear(D2D1_COLOR_F())                     # fully transparent outside the disc
  var e = ellipse(Half, Half, Half - 2)
  if backBrush == nil and backdrop.len > 0:
    try:
      backBmp = rt.createBitmap(backW, backW, addr backdrop[0])
      backBrush = rt.createBitmapBrush(backBmp)
    except OSError: discard
  if backBrush != nil:
    let k = float32(2 * Half / backW.float)          # backdrop pixels -> DIPs
    backBrush.setScale(k, k)
    rt.fillEllipse(e, backBrush)
    paint(TintColor, 0.80); rt.fillEllipse(e, brush)
    paint(BgColor, 0.25); rt.fillEllipse(e, brush)
  else:
    paint(BgColor, 0.88); rt.fillEllipse(e, brush)
  paint(RimColor, 0.10); rt.drawEllipse(e, brush, 1)   # light glass edge
  e = ellipse(Half, Half, RingR)
  paint(TrackColor); rt.drawEllipse(e, brush, 2)
  # fixed focus marker at 12 o'clock
  e = ellipse(Half, Half - RingR, SlotR * 1.2 + 5)
  paint(AccentColor, 0.9); rt.drawEllipse(e, brush, 2.5)

  let (s, order) = layout()
  for i in order:
    let (x, y, r, w) = s[i]
    let icon = icons.bitmap(rt, iconKeys[i])
    let g = glow[i]
    if g > 0.01:                                   # hover glow: soft accent halo fading outwards
      for k in 1 .. 8:
        let f = 1 - k / 9
        e = ellipse(x, y, r + 1.6 * k.float)
        paint(AccentColor, g * 0.7 * f * f); rt.drawEllipse(e, brush, 2.4)
    e = ellipse(x, y, r)
    paint(cfg.slots[i].color, min(1.0, (if icon != nil: 0.35 else: 0.55) + 0.45 * w + 0.3 * g))
    rt.fillEllipse(e, brush)
    if max(w, g) > 0.01:
      paint(AccentColor, max(w, g)); rt.drawEllipse(e, brush, 2)
    if icon != nil:
      let a = r * 0.68                         # half side of the icon square, stays inside the circle
      rt.drawBitmap(icon, rect(x - a, y - a, x + a, y + a), float32(0.6 + 0.4 * w))
    else:
      paint(0xFFFFFF, 0.6 + 0.4 * w)
      rt.drawText(letters[i], fmtLetter, rect(x - r, y - r, x + r, y + r), brush)

  let f = order[^1]
  paint(0xFFFFFF, 0.95)
  rt.drawText(labels[f], fmtLabel, rect(Half - RingR + SlotR, Half - 20, Half + RingR - SlotR, Half + 20), brush)

  if icons.onEndDraw(rt.endDraw()): discardTarget()

# ---------------------------------------------------------------- state machine

proc startTimer() =
  if not ctl.timerOn: discard clock.tick()
  ctl.startTimer()

proc stopTimer() = ctl.stopTimer()

proc setAlpha() = setOverlayAlpha(hwnd, BYTE(alpha * 255))

proc mouseProc(code: int32, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  ## Thumb-button trigger, and while the wheel is shown: a click beside the disc closes it.
  ## Only posts messages; the click itself still reaches the window under the cursor.
  if code == HC_ACTION:
    let ms = cast[ptr MSLLHOOKSTRUCT](lp)
    if hookButton != 0 and wp in [WPARAM WM_XBUTTONDOWN, WM_XBUTTONUP] and HIWORD(ms.mouseData) == hookButton:
      if wp == WM_XBUTTONDOWN: PostMessageW(hwnd, WM_APP_TRIGGER, 0, 0)
      return 1                                      # swallow down and up (no browser "back")
    if ctl.state notin {osHidden, osClosing} and wp in [WPARAM WM_LBUTTONDOWN, WM_RBUTTONDOWN, WM_MBUTTONDOWN]:
      let r = sizePx / 2
      if hypot(float(ms.pt.x - winPos.x) - r, float(ms.pt.y - winPos.y) - r) > r:
        PostMessageW(hwnd, WM_APP_CLOSE, 0, 0)
  CallNextHookEx(0, code, wp, lp)

proc updateHook() =
  ## The hook exists only while needed: thumb-button trigger configured, or wheel visible.
  let want = hookButton != 0 or ctl.state != osHidden
  if want and mouseHook == 0:
    mouseHook = SetWindowsHookExW(WH_MOUSE_LL, mouseProc, GetModuleHandleW(nil), 0)
  elif not want and mouseHook != 0:
    UnhookWindowsHookEx(mouseHook)
    mouseHook = 0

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

proc captureBackdrop(x, y: int32) =
  ## Screen behind the wheel, downscaled and blurred. Plain BitBlt/StretchBlt (no CAPTUREBLT)
  ## skips layered windows, so the already shown wheel is not part of its own backdrop.
  backW = max(1, sizePx div BackScale)
  var bi = BITMAPINFO(bmiHeader: BITMAPINFOHEADER(biSize: DWORD sizeof(BITMAPINFOHEADER),
    biWidth: int32 backW, biHeight: -int32 backW, biPlanes: 1, biBitCount: 32))
  var bits: pointer
  let scr = GetDC(0)
  let dc = CreateCompatibleDC(scr)
  let bmp = CreateDIBSection(dc, addr bi, DIB_RGB_COLORS, addr bits, 0, 0)
  backdrop.setLen(0)
  if bmp != 0:
    let old = SelectObject(dc, bmp)
    SetStretchBltMode(dc, COLORONCOLOR)            # fast; the blur hides the aliasing
    if StretchBlt(dc, 0, 0, int32 backW, int32 backW, scr, x, y, sizePx, sizePx, SRCCOPY) != 0:
      backdrop.setLen(backW * backW)
      copyMem(addr backdrop[0], bits, backdrop.len * 4)
      boxBlur(backdrop, backW, backW, BlurRadius)
    SelectObject(dc, old)
    DeleteObject(bmp)
  DeleteDC(dc)
  ReleaseDC(0, scr)
  discardBackdrop()

proc open() =
  let m = queryMonitorForCursor()
  dpi = m.dpi.UINT
  sizePx = int32(round(2 * Half * dpi.float / 96))
  # centred on the cursor (cursor untouched) or on the work area, clamped to the work area
  let wa = m.workPx
  let c = if cfg.openAtCursor: m.cursor
          else: POINT(x: (wa.left + wa.right) div 2, y: (wa.top + wa.bottom) div 2)
  let (x, y) = (let p = clampRectToWork(c.x - sizePx div 2, c.y - sizePx div 2, sizePx, sizePx, wa); (p.x, p.y))
  alpha = 0
  setAlpha()
  # capture later (first tick): the screen readback costs ~20 ms and would delay the opening
  winPos = POINT(x: x, y: y)
  backPending = true
  backdrop.setLen(0)
  discardBackdrop()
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
  if result < 0 and hypot(xPx.float * 96 / dpi.float - Half, yPx.float * 96 / dpi.float - Half) <= Half:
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

proc warn(text: string) =
  MessageBoxW(0, +$text, L"LaunchWheel", MB_ICONWARNING or MB_SETFOREGROUND)

proc runSlot(i: int, verb: LaunchVerb) =
  let s = cfg.slots[i]
  let dir = if s.workdir.len > 0: s.workdir
            elif fileExists(s.target): s.target.parentDir
            else: ""
  if not executeTarget(hwnd, ResolvedTarget(path: s.target, args: s.args, workdir: dir), verb) and
     GetLastError() != ERROR_CANCELLED:   # UAC prompt declined: no message
    warn("Start fehlgeschlagen:\n" & s.target)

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
  ## Startup and "Konfiguration neu laden": slots, icons, hotkey, mouse hook.
  let (loaded, err) = loadConfig()
  if err.len > 0: warn(err)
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

  UnregisterHotKey(hwnd, HotkeyId)
  let hk = parseHotkey(cfg.hotkey)
  if hk.vk == 0:
    warn("Ungültiger Hotkey \"" & cfg.hotkey & "\" in " & configPath())
  elif RegisterHotKey(hwnd, HotkeyId, UINT(hk.mods or MOD_NOREPEAT), UINT(hk.vk)) == 0:
    warn("Hotkey " & cfg.hotkey & " ist bereits belegt (z. B. von PowerToys Run).\n" &
         "Anderen Hotkey in " & configPath() & " eintragen und über das Tray-Menü neu laden.")

  hookButton = WORD(cfg.mouseTrigger)
  updateHook()

proc addTrayIcon() =
  nid.cbSize = sizeof(nid).DWORD
  nid.hWnd = hwnd
  nid.uID = 1
  nid.uFlags = NIF_ICON or NIF_MESSAGE or NIF_TIP
  nid.uCallbackMessage = WM_APP_TRAY
  # IDI_APP_ICON (assets/app.rc) at small-icon size: picks the 16/24 px tray frames
  nid.hIcon = HICON LoadImageW(GetModuleHandleW(nil), MAKEINTRESOURCEW(1), IMAGE_ICON,
                               GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON), 0)
  if nid.hIcon == 0: nid.hIcon = LoadIconW(0, IDI_APPLICATION)   # built without assets/app.ico
  for i, c in "LaunchWheel": nid.szTip[i] = WCHAR(c)
  Shell_NotifyIconW(NIM_ADD, addr nid)

proc trayMenu() =
  let m = CreatePopupMenu()
  AppendMenuW(m, MF_STRING, MenuReload, L"Konfiguration neu laden")
  AppendMenuW(m, MF_STRING, MenuOpenConfig, L"Konfiguration öffnen")
  AppendMenuW(m, MF_SEPARATOR, 0, nil)
  AppendMenuW(m, MF_STRING, MenuExit, L"Beenden")
  var pt: POINT
  GetCursorPos(addr pt)
  SetForegroundWindow(hwnd)                   # otherwise the menu does not close on outside clicks
  let cmd = TrackPopupMenu(m, TPM_RETURNCMD or TPM_RIGHTBUTTON, pt.x, pt.y, 0, hwnd, nil)
  DestroyMenu(m)
  case cmd
  of MenuReload:
    if ctl.state != osHidden: hide()
    applyConfig()
  of MenuOpenConfig:
    if ShellExecuteW(0, L"open", +$configPath(), nil, nil, SW_SHOWNORMAL) <= 32:   # no .json handler
      ShellExecuteW(0, L"open", L"notepad.exe", +$("\"" & configPath() & "\""), nil, SW_SHOWNORMAL)
  of MenuExit: DestroyWindow(hwnd)
  else: discard

proc trigger() =
  case ctl.state
  of osHidden: open()
  of osClosing: discard
  else: close()

proc tick() =
  let dt = clock.tick().float
  if backPending:
    backPending = false
    captureBackdrop(winPos.x, winPos.y)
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
  of WM_ERASEBKGND: return 1
  of WM_PAINT:
    ValidateRect(h, nil)
    if ctl.state != osHidden: render()
  of WM_APP_TRAY:
    if LOWORD(lp) in [WORD WM_RBUTTONUP, WM_LBUTTONUP]: trayMenu()
  of WM_DESTROY:
    Shell_NotifyIconW(NIM_DELETE, addr nid)
    if mouseHook != 0: UnhookWindowsHookEx(mouseHook)
    PostQuitMessage(0)
  else:
    if msg == wmTaskbarCreated and msg != 0: addTrayIcon()   # explorer restarted
    else: return DefWindowProcW(h, msg, wp, lp)
  0

proc main() =
  enablePerMonitorDpiV2()
  clock = initClock()
  # single instance: a second start would only fail on the hotkey
  CreateMutexW(nil, TRUE, L"LaunchWheel.SingleInstance")
  if GetLastError() == ERROR_ALREADY_EXISTS:
    warn("LaunchWheel läuft bereits (Tray-Icon).")
    return
  initCom()
  icons = initIconCache()
  factory = createD2DFactory()
  dwrite = createDWriteFactory()
  fmtLabel = dwrite.createTextFormat("Segoe UI", 15, 600, DWRITE_TEXT_ALIGNMENT_CENTER)
  fmtLetter = dwrite.createTextFormat("Segoe UI", 20, 600, DWRITE_TEXT_ALIGNMENT_CENTER)

  let inst = GetModuleHandleW(nil)
  hwnd = createOverlayWindow(inst, L"LaunchWheel", wndProc)
  ctl = initController(hwnd, 1, USER_TIMER_MINIMUM)
  doAssert hwnd != 0
  enablePerPixelAlpha(hwnd)                        # per-pixel alpha of the render target (soft edges)
  wmTaskbarCreated = RegisterWindowMessageW(L"TaskbarCreated")
  addTrayIcon()
  applyConfig()
  trimWorkingSet()
  var m: MSG
  while GetMessageW(addr m, 0, 0, 0) > 0:
    TranslateMessage(addr m)
    DispatchMessageW(addr m)

main()
