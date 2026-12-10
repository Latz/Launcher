## LaunchOne – Single-Tile Kinetic Key-Launcher.
## M1: Overlay, Per-Monitor-DPI, Tray, Renderloop. M2: config.json, Tastenstart, Trigger-/Shake-Animation, Ghost-Peek.
## M3: Icon-Cache, zufällige Animationsmodi, Zuweisen per Drag-and-Drop.
import std/[os, sequtils, strutils, unicode], winim/lean, winim/inc/[shellapi, objbase]
import stage, anim, config, shell, d2d, settings, i18n, msgbox, theme, focus

{.link: currentSourcePath().parentDir() / ".." / "res" / "launchone.res".}   # App-Icon (ID 1), neu bauen: nimble icon

const
  AppName = "LaunchOne"
  WM_TRAY = WM_APP + 1
  WM_REFOCUS = WM_APP + 3
  HotkeyId = 1
  TimerId = 1
  FrameMs = 16              # ~60 FPS, nur solange sichtbar
  KeepFocusMs = 2000        # nach Umschalt+Taste: Fokus vom gestarteten Programm zurückholen
  TagConfig = -1            # WM_LAUNCHFAIL-Tag für "Konfiguration öffnen"
  MacroTag = 1 shl 20       # WM_LAUNCHFAIL-Tag eines Makro-Schritts: MacroTag + Binding * 256 + Schritt
  ErrNoAssociation = 1155
  IdmOpen = 101
  IdmReload = 102
  IdmExit = 104
  IdmSettings = 105
  IdmLight = 106
  WM_COPYGLOBALDATA = 0x0049
  DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 = HANDLE(-4)
  MDT_EFFECTIVE_DPI = 0'i32

proc SetProcessDpiAwarenessContext(v: HANDLE): BOOL {.stdcall, dynlib: "user32", importc, discardable.}
proc GetDpiForMonitor(m: HMONITOR, typ: int32, x, y: ptr UINT): HRESULT {.stdcall, dynlib: "shcore", importc.}
proc GetDpiForSystem(): UINT {.stdcall, dynlib: "user32", importc.}

var
  st: Stage
  cfg: Config
  cfgPath: string
  hwnd: HWND
  nid: NOTIFYICONDATAW
  taskbarCreated: UINT
  visible: bool
  posX, posY: int32
  keepFocusUntil: ULONGLONG
  icons: seq[seq[ptr ID2D1Bitmap]]   # parallel zu cfg.bindings; je Taste ein Icon, bei Makros eins pro Schritt
  dropPath: string              # gedroppte Datei, wartet auf ihre Taste
  dropIcon: ptr ID2D1Bitmap
  inDialog: bool                # Fehlerfenster offen: Fokusverlust schließt die Kachel nicht
  dragTicks: int                # >0: Fokus beim Ziehen einer Datei verloren, zählt Frames nach dem Loslassen
  macroIdx: int                 # laufendes Makro: Binding-Index und Startart seiner Schritte
  macroElevate, macroForceNew: bool

proc setW[N: static int](dst: var array[N, WCHAR], s: string) =
  let w = +$s
  let n = min(w.len, N - 1)
  for i in 0 ..< n: dst[i] = w[i]
  dst[n] = 0

proc balloon(title, msg: string, warn = true) =
  nid.uFlags = NIF_INFO
  setW(nid.szInfoTitle, title)
  setW(nid.szInfo, msg)
  nid.dwInfoFlags = if warn: NIIF_WARNING else: NIIF_INFO
  Shell_NotifyIconW(NIM_MODIFY, nid.addr)

proc addTray() =
  nid.cbSize = sizeof(nid).DWORD
  nid.hWnd = hwnd
  nid.uID = 1
  nid.uFlags = NIF_ICON or NIF_MESSAGE or NIF_TIP
  nid.uCallbackMessage = WM_TRAY
  if nid.hIcon == 0:   # kleines Icon in Tray-Größe der aktuellen DPI, sonst Windows-Standardsymbol
    nid.hIcon = LoadImageW(GetModuleHandleW(nil), MAKEINTRESOURCE(1), IMAGE_ICON,
                           GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON), 0)
    if nid.hIcon == 0: nid.hIcon = LoadIconW(0, IDI_APPLICATION)
  setW(nid.szTip, AppName)
  Shell_NotifyIconW(NIM_ADD, nid.addr)

proc registerHotkey() =
  UnregisterHotKey(hwnd, HotkeyId)
  if RegisterHotKey(hwnd, HotkeyId, UINT(cfg.hotMods or MOD_NOREPEAT), UINT(cfg.hotVk)) == 0:
    balloon(AppName, tr(mHotkeyTaken, cfg.hotkey))

proc iconFor(target: string): ptr ID2D1Bitmap =
  # shortcut: Icons in System-DPI-Größe; auf Monitoren mit anderer DPI skaliert Direct2D. Bei Unschärfe pro DPI cachen.
  let (n, px) = loadIcon(target, scale(IconDip, GetDpiForSystem().int))
  st.makeIcon(n, px)

proc hideOverlay()

proc reloadConfig(initial: bool, quiet = false) =
  ## Bei Fehlern bleibt die bisherige Konfiguration aktiv (beim Start: eingebaute Defaults).
  if st.busy: hideOverlay()   # Rest des Makros noch mit der alten Belegung starten; die Kachel zeichnet gleich freigegebene Icons
  try:
    cfg = loadConfig(cfgPath)
    if not initial and not quiet: balloon(AppName, tr(mConfigLoaded, cfg.bindings.len), warn = false)
  except CatchableError as e:
    balloon(tr(mConfigInvalid), e.msg)
    if not initial: return
    cfg = parseConfig(defaultJson())
  st.outroSec = cfg.outroMs / 1000
  applyTheme(cfg.theme)
  refreshSettings()
  for ics in icons.mitems:
    for ic in ics.mitems: release(ic)
  icons.setLen(0)
  for b in cfg.bindings.mitems:   # einmal jetzt, damit beim Tastendruck kein I/O anfällt
    if b.kind == bkMacro:
      icons.add @[]
      for s in b.steps.mitems:
        icons[^1].add iconFor(s.target)
        if s.focusOrLaunch and s.matchProcess.len == 0: s.matchProcess = processName(s.target)
    else:
      icons.add @[iconFor(b.target)]
      if b.focusOrLaunch and b.matchProcess.len == 0: b.matchProcess = processName(b.target)
  st.peekItems.setLen(0)
  for b in cfg.bindings: st.peekItems.add((cfg.displayKey(b), b.label))
  registerHotkey()

proc mouseDown(): bool =
  # GetAsyncKeyState fragt die physische Taste ab, bei Linkshänder-Belegung ist das die rechte.
  GetAsyncKeyState(if GetSystemMetrics(SM_SWAPBUTTON) != 0: VK_RBUTTON else: VK_LBUTTON) < 0

proc clearDrop() =
  st.cancelPrompt()
  dropPath = ""
  release(dropIcon)

proc runningWindow(b: Binding, admin, forceNew: bool): HWND =
  ## Laufendes Fenster für Focus-or-Launch, 0 = neu starten. Als Admin wird immer neu gestartet.
  if b.focusOrLaunch and not admin and not forceNew: findWindow(b.matchProcess, b.matchTitle, hwnd) else: 0

proc startOrFocus(b: Binding, w: HWND, admin: bool, tag: int) =
  # Erst nach st.launch aufrufen: activate entzieht der Kachel sofort den Fokus, im Ausklingen bleibt sie stehen.
  if w != 0: discard activate(w)
  else: launch(hwnd, b.target, b.args, admin, tag, b.workdir)

proc fireDueSteps(all = false) =
  ## Makro-Schritte starten, die die Kachel freigibt (Takt: stagger_ms über den Render-Timer, kein Sleep).
  while true:
    let k = st.dueStep(all)
    if k < 0: return
    if macroIdx >= cfg.bindings.len or k >= cfg.bindings[macroIdx].steps.len: return   # Konfiguration neu geladen
    let s = cfg.bindings[macroIdx].steps[k]
    let w = runningWindow(s, macroElevate, macroForceNew)
    st.stepStarted(k, focused = w != 0)
    startOrFocus(s, w, macroElevate, MacroTag + macroIdx * 256 + k)

proc hideOverlay() =
  if not visible: return
  fireDueSteps(all = true)   # ein vorzeitig geschlossenes Makro startet seine restlichen Schritte trotzdem
  visible = false
  dragTicks = 0
  clearDrop()
  keepFocusUntil = 0
  KillTimer(hwnd, TimerId)
  ShowWindow(hwnd, SW_HIDE)
  # Arbeitsspeicher an das System zurückgeben, solange wir im Hintergrund warten.
  SetProcessWorkingSetSize(GetCurrentProcess(), cast[SIZE_T](-1), cast[SIZE_T](-1))

proc showOverlay() =
  var pt: POINT
  GetCursorPos(pt.addr)
  let mon = MonitorFromPoint(pt, MONITOR_DEFAULTTONEAREST)
  var mi = MONITORINFO(cbSize: sizeof(MONITORINFO).DWORD)
  GetMonitorInfoW(mon, mi.addr)
  var dx, dy: UINT
  if FAILED(GetDpiForMonitor(mon, MDT_EFFECTIVE_DPI, dx.addr, dy.addr)): dx = 96
  st.resize(dx.int)
  let w = mi.rcWork
  let (x, y) =
    if cfg.openAtCursor: clampInto(pt.x - st.px div 2, pt.y - st.px div 2, st.px, st.px, w.left, w.top, w.right, w.bottom)
    else: centerIn(st.px, st.px, w.left, w.top, w.right, w.bottom)
  posX = x.int32
  posY = y.int32
  st.shuffle()
  st.start()
  discard st.frame(hwnd, posX, posY)  # erstes Frame synchron vor dem Anzeigen
  ShowWindow(hwnd, SW_SHOW)
  SetForegroundWindow(hwnd)
  SetTimer(hwnd, TimerId, FrameMs, nil)
  visible = true

proc safeShow() =
  try: showOverlay()
  except CatchableError as e: balloon(AppName, tr(mShowFailed, e.msg))

proc keyChar(vk: int, scan: UINT, ks: var array[256, BYTE]): string =
  ## Zeichen der Taste unter dem gegebenen Tastaturzustand. Tottasten (^, ´) liefern ihr Zeichen sofort.
  var buf: array[8, WCHAR]
  let n = ToUnicode(vk.UINT, scan, ks[0].addr, buf[0].addr, buf.len.int32, 4)  # 4 = Tottasten-Zustand nicht verändern
  let cnt = if n < 0: 1 else: n.int
  if cnt <= 0 or buf[0] < 0x20 or buf[0] == 0x7F: return ""
  var w = newWString(cnt)
  for i in 0 ..< cnt: w[i] = buf[i]
  $w

proc saveAndReload(newText: proc(old: string): string): bool =
  ## config.json umschreiben und neu laden; Fehler (z. B. von Hand kaputt editiert) melden statt überschreiben.
  try:
    saveText(cfgPath, newText(readFile(cfgPath)))
  except CatchableError as e:
    balloon(tr(mConfigNotSaved), e.msg)
    return false
  reloadConfig(initial = false, quiet = true)
  true

proc assignKey(full: string) =
  let taken = cfg.find(full)
  if full == "?" or taken >= 0:                 # reserviert oder schon belegt
    st.invalid(if cfg.caseSensitive: full else: unicode.toUpper(full))
    let msg = if taken >= 0: (let b = cfg.bindings[taken]; tr(mKeyTaken, cfg.displayKey(b), if b.label.len > 0: b.label else: b.target))
              else: tr(mKeyReserved)
    inDialog = true
    glassMessage(hwnd, AppName, msg)   # Kachel wartet danach weiter auf eine Taste
    inDialog = false
    return
  let key = if cfg.caseSensitive: full else: unicode.toLower(full)
  let (path, label) = (dropPath, splitFile(dropPath).name)
  clearDrop()
  if not saveAndReload(proc(old: string): string = withBinding(old, key, label, path)): return
  let i = cfg.find(key)
  if i >= 0:
    let b = cfg.bindings[i]
    st.launch(cfg.displayKey(b), b.label, icons[i][0], close = false)   # Bestätigung, ohne zu starten

proc onDrop(path: string) =
  if not visible or st.busy: return
  if splitFile(path).ext.toLowerAscii notin [".exe", ".lnk"]:
    st.invalid("✕")
    balloon(AppName, tr(mDropOnlyExe), warn = false)
    return
  clearDrop()
  dropPath = path
  dropIcon = iconFor(path)
  st.prompt(splitFile(path).name, dropIcon)
  dragTicks = 0
  discard activate(hwnd)   # nach einem Drop gehört der Vordergrund dem Explorer

proc onKey(vk: int, scan: UINT) =
  if st.busy:
    if vk == VK_ESCAPE: hideOverlay()   # vorzeitig schließen: restliche Makro-Schritte starten sofort
    return
  case vk
  of VK_ESCAPE:
    if dropPath.len > 0: clearDrop() else: hideOverlay()
    return
  of VK_F1, VK_TAB: st.setPeek(true); return
  of VK_SHIFT, VK_CONTROL, VK_MENU, VK_LWIN, VK_RWIN, VK_CAPITAL: return
  else: discard
  var ks: array[256, BYTE]
  GetKeyboardState(ks[0].addr)
  let shift = (ks[VK_SHIFT] and 0x80) != 0
  let admin = (ks[VK_CONTROL] and 0x80) != 0 and (ks[VK_MENU] and 0x80) == 0   # AltGr = Strg+Alt → kein Admin
  if admin:
    for k in [VK_CONTROL, VK_LCONTROL, VK_RCONTROL]: ks[k] = 0
  let full = keyChar(vk, scan, ks)
  for k in [VK_SHIFT, VK_LSHIFT, VK_RSHIFT, VK_CAPITAL]: ks[k] = 0
  let base = keyChar(vk, scan, ks)
  if full.len == 0: return                      # Pfeile, Entf, Funktionstasten …
  if dropPath.len > 0:
    assignKey(full)
    return
  if full == "?":
    st.setPeek(st.state != peek)
    return
  let (i, keepOpen) = cfg.lookup(full, base, shift)
  if i < 0:
    st.invalid(if cfg.caseSensitive: full else: unicode.toUpper(full))
    return
  let b = cfg.bindings[i]
  let focusable = b.focusOrLaunch or b.steps.anyIt(it.focusOrLaunch)
  let forceNew = admin and shift and focusable  # Strg+Umschalt: bewusst neue Instanz statt Fokus
  let elevate = admin and not forceNew
  let keep = keepOpen and not forceNew
  if keep: keepFocusUntil = GetTickCount64() + KeepFocusMs
  if b.kind == bkMacro:
    (macroIdx, macroElevate, macroForceNew) = (i, elevate, forceNew)
    var steps: seq[tuple[label: string, icon: ptr ID2D1Bitmap]]
    for k, s in b.steps: steps.add (s.label, icons[i][k])
    st.launchMacro(cfg.displayKey(b), b.label, steps, b.staggerMs / 1000, b.closeAfterMs / 1000, close = not keep)
    fireDueSteps()                                   # erster Schritt sofort, der Rest im Takt des Timers
  else:
    let w = runningWindow(b, elevate, forceNew)
    st.launch(cfg.displayKey(b), b.label, icons[i][0], close = not keep, focused = w != 0)
    startOrFocus(b, w, elevate, i)   # Start läuft im Hintergrund-Thread, die Animation parallel

proc onLaunchFail(err: DWORD, tag: int) =
  if tag == TagConfig and err == ErrNoAssociation:
    launch(hwnd, "notepad.exe", "\"" & cfgPath & "\"", false, TagConfig - 1)
    return
  if tag >= MacroTag:   # Makro-Schritt: rot aufblitzen, die übrigen Schritte laufen weiter
    st.stepFailed()
    let (i, k) = ((tag - MacroTag) div 256, (tag - MacroTag) mod 256)
    let what = if i < cfg.bindings.len and k < cfg.bindings[i].steps.len:
                 "„" & cfg.bindings[i].label & "“ › " & cfg.bindings[i].steps[k].label else: "?"
    balloon(tr(mLaunchFailed), what & ": " & osErrorMsg(OSErrorCode(err)))
    return
  let what = if tag in 0 ..< cfg.bindings.len: "„" & cfg.bindings[tag].label & "“" else: "config.json"
  balloon(tr(mLaunchFailed), what & ": " & osErrorMsg(OSErrorCode(err)))

proc showSettings() =
  openSettings(cfgPath,
    onSaved = proc() = reloadConfig(initial = false),
    onCapture = proc(active: bool) =
      if active: UnregisterHotKey(hwnd, HotkeyId) else: registerHotkey())

proc showTrayMenu() =
  let m = CreatePopupMenu()
  AppendMenuW(m, MF_STRING, IdmSettings, +$tr(mMenuSettings))
  SetMenuDefaultItem(m, IdmSettings, FALSE)
  AppendMenuW(m, MF_SEPARATOR, 0, nil)
  AppendMenuW(m, MF_STRING, IdmOpen, +$tr(mMenuOpenConfig))
  AppendMenuW(m, MF_STRING, IdmReload, +$tr(mMenuReload))
  AppendMenuW(m, UINT(MF_STRING or (if dark: 0 else: MF_CHECKED)), IdmLight, +$tr(mMenuLight))
  AppendMenuW(m, MF_SEPARATOR, 0, nil)
  AppendMenuW(m, MF_STRING, IdmExit, +$tr(mMenuExit))
  var pt: POINT
  GetCursorPos(pt.addr)
  SetForegroundWindow(hwnd)            # sonst schließt das Menü nicht bei Klick daneben
  let cmd = TrackPopupMenu(m, TPM_RETURNCMD or TPM_RIGHTBUTTON, pt.x, pt.y, 0, hwnd, nil)
  PostMessageW(hwnd, WM_NULL, 0, 0)
  DestroyMenu(m)
  case cmd
  of IdmSettings: showSettings()
  of IdmOpen: launch(hwnd, cfgPath, "", false, TagConfig)
  of IdmReload: reloadConfig(initial = false)
  of IdmLight: discard saveAndReload(proc(old: string): string = withTheme(old, if dark: tmLight else: tmDark))
  of IdmExit: DestroyWindow(hwnd)
  else: discard

proc handle(h: HWND, msg: UINT, wp: WPARAM, lp: LPARAM): LRESULT =
  if msg == taskbarCreated and msg != 0:
    addTray()
    return 0
  case msg
  of WM_HOTKEY:
    if visible: hideOverlay() else: safeShow()
  of WM_TIMER:
    let wasMacro = st.state == macroSeq
    if visible and not st.frame(h, posX, posY): hideOverlay()
    elif visible and wasMacro:
      fireDueSteps()
      if st.state == idle: PostMessageW(h, WM_REFOCUS, 0, 0)   # Umschalt-Makro ist durch: Kachel zurückholen
    elif dragTicks > 0 and not mouseDown():
      inc dragTicks                      # Drop-Nachricht kommt kurz nach dem Loslassen, ~130 ms abwarten
      if dragTicks > 8:
        dragTicks = 0
        if dropPath.len == 0 and GetForegroundWindow() != h: hideOverlay()
  of WM_KEYDOWN:
    if (lp and (1 shl 30)) == 0:         # Autorepeat ignorieren: eine Taste = ein Start
      onKey(wp.int, UINT((lp shr 16) and 0xFF))
  of WM_KEYUP:
    if wp == VK_F1 or wp == VK_TAB: st.setPeek(false)
  of WM_CHAR, WM_DEADCHAR:
    discard                            # Zeichen werden in WM_KEYDOWN per ToUnicode ermittelt
  of WM_SYSKEYDOWN, WM_SYSKEYUP, WM_SYSCHAR:
    discard                            # Alt vom Hotkey darf kein Systemmenü / Alt+F4 auslösen
  of WM_ACTIVATE:
    if LOWORD(wp) == WA_INACTIVE and visible and not inDialog:
      if st.busy: discard              # Ausklingen läuft weiter, das Overlay blendet sich selbst aus
      elif GetTickCount64() < keepFocusUntil: PostMessageW(h, WM_REFOCUS, 0, 0)
      elif mouseDown(): dragTicks = 1     # evtl. wird gerade eine Datei hergezogen
      else: hideOverlay()
  of WM_REFOCUS:
    if visible and not activate(h): hideOverlay()   # nach Makros gehört der Vordergrund einem anderen Prozess
  of WM_SETTINGCHANGE:
    if lp != 0 and $cast[LPCWSTR](lp) == "ImmersiveColorSet" and cfg.theme == tmSystem:   # Windows-App-Modus gewechselt
      applyTheme(tmSystem)
      refreshSettings()
  of WM_DROPFILES:
    var buf: array[MAX_PATH * 4, WCHAR]
    let ok = DragQueryFileW(HDROP(wp), 0, buf[0].addr, buf.len.UINT) > 0
    DragFinish(HDROP(wp))
    if ok: onDrop(wbufToStr(buf))
  of WM_LAUNCHFAIL:
    onLaunchFail(wp.DWORD, lp.int)
  of WM_TRAY:
    case LOWORD(lp)
    of WM_LBUTTONUP: safeShow()
    of WM_LBUTTONDBLCLK: showSettings()
    of WM_RBUTTONUP, WM_CONTEXTMENU: showTrayMenu()
    else: discard
  of WM_DESTROY:
    Shell_NotifyIconW(NIM_DELETE, nid.addr)
    UnregisterHotKey(h, HotkeyId)
    PostQuitMessage(0)
  else:
    return DefWindowProcW(h, msg, wp, lp)
  0

proc wndProc(h: HWND, msg: UINT, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  # Eine Exception darf nicht durch Windows hindurch laufen: melden und weiterarbeiten.
  try: handle(h, msg, wp, lp)
  except CatchableError as e:
    balloon(AppName, e.msg)
    0

proc main() =
  SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2)
  discard CreateMutexW(nil, TRUE, "Local\\LaunchOne.KineticLauncher")
  if GetLastError() == ERROR_ALREADY_EXISTS: return

  let inst = GetModuleHandleW(nil)
  var wc = WNDCLASSEXW(cbSize: sizeof(WNDCLASSEXW).UINT, lpfnWndProc: wndProc, hInstance: inst,
                       hCursor: LoadCursorW(0, IDC_ARROW), lpszClassName: "LaunchOneStage")
  if RegisterClassExW(wc.addr) == 0: raise newException(OSError, tr(mFailed, "RegisterClassExW"))
  hwnd = CreateWindowExW(WS_EX_TOPMOST or WS_EX_TOOLWINDOW or WS_EX_LAYERED, "LaunchOneStage", AppName,
                         WS_POPUP, 0, 0, 0, 0, 0, 0, inst, nil)
  if hwnd == 0: raise newException(OSError, tr(mFailed, "CreateWindowExW"))

  discard CoInitializeEx(nil, COINIT_APARTMENTTHREADED)   # für IShellLink / Shell-Icons
  DragAcceptFiles(hwnd, TRUE)
  for msg in [WM_DROPFILES, WM_COPYDATA, WM_COPYGLOBALDATA]:   # Drops aus nicht erhöhten Prozessen, falls wir als Admin laufen
    ChangeWindowMessageFilterEx(hwnd, msg.UINT, MSGFLT_ALLOW, nil)
  st.init()
  st.resize(96)
  taskbarCreated = RegisterWindowMessageW("TaskbarCreated")
  addTray()
  cfgPath = configPath()
  reloadConfig(initial = true)
  SetProcessWorkingSetSize(GetCurrentProcess(), cast[SIZE_T](-1), cast[SIZE_T](-1))

  var m: MSG
  while GetMessageW(m.addr, 0, 0, 0) > 0:
    TranslateMessage(m.addr)
    DispatchMessageW(m.addr)

try:
  main()
except CatchableError as e:
  MessageBoxW(0, +$e.msg, AppName, MB_ICONERROR)
