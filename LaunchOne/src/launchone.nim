## LaunchOne – Single-Tile Kinetic Key-Launcher.
## M1: Overlay, Per-Monitor-DPI, Tray, Renderloop. M2: config.json, Tastenstart, Trigger-/Shake-Animation, Ghost-Peek.
## M3: Icon-Cache, Modi lissajous/particles, Zuweisen per Drag-and-Drop.
import std/[os, strutils, unicode], winim/lean, winim/inc/[shellapi, objbase]
import stage, anim, config, shell, d2d, settings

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
  ErrNoAssociation = 1155
  IdmOpen = 101
  IdmReload = 102
  IdmExit = 104
  IdmSettings = 105
  IdmModeBase = 110         # + ord(AnimMode)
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
  icons: seq[ptr ID2D1Bitmap]   # parallel zu cfg.bindings
  dropPath: string              # gedroppte Datei, wartet auf ihre Taste
  dropIcon: ptr ID2D1Bitmap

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
    balloon(AppName, cfg.hotkey & " ist bereits belegt. Bitte in config.json einen anderen \"hotkey\" eintragen " &
                     "oder das Overlay per Klick auf das Tray-Icon öffnen.")

proc iconFor(target: string): ptr ID2D1Bitmap =
  # shortcut: Icons in System-DPI-Größe; auf Monitoren mit anderer DPI skaliert Direct2D. Bei Unschärfe pro DPI cachen.
  let (n, px) = loadIcon(target, scale(IconDip, GetDpiForSystem().int))
  st.makeIcon(n, px)

proc reloadConfig(initial: bool, quiet = false) =
  ## Bei Fehlern bleibt die bisherige Konfiguration aktiv (beim Start: eingebaute Defaults).
  try:
    cfg = loadConfig(cfgPath)
    if not initial and not quiet: balloon(AppName, "Konfiguration geladen: " & $cfg.bindings.len & " Tasten belegt.", warn = false)
  except CatchableError as e:
    balloon("config.json fehlerhaft", e.msg)
    if not initial: return
    cfg = parseConfig(DefaultJson)
  st.outroSec = cfg.outroMs / 1000
  st.mode = cfg.animation
  for ic in icons.mitems: release(ic)
  icons.setLen(0)
  for b in cfg.bindings: icons.add iconFor(b.target)   # einmal jetzt, damit beim Tastendruck kein I/O anfällt
  st.peekItems.setLen(0)
  for b in cfg.bindings: st.peekItems.add((cfg.displayKey(b), b.label))
  registerHotkey()

proc clearDrop() =
  st.cancelPrompt()
  dropPath = ""
  release(dropIcon)

proc hideOverlay() =
  if not visible: return
  visible = false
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
  st.start()
  discard st.frame(hwnd, posX, posY)  # erstes Frame synchron vor dem Anzeigen
  ShowWindow(hwnd, SW_SHOW)
  SetForegroundWindow(hwnd)
  SetTimer(hwnd, TimerId, FrameMs, nil)
  visible = true

proc safeShow() =
  try: showOverlay()
  except CatchableError as e: balloon(AppName, "Overlay konnte nicht angezeigt werden: " & e.msg)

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
    writeFile(cfgPath, newText(readFile(cfgPath)))
  except CatchableError as e:
    balloon("config.json nicht gespeichert", e.msg)
    return false
  reloadConfig(initial = false, quiet = true)
  true

proc assignKey(full: string) =
  if full == "?" or cfg.find(full) >= 0:        # reserviert oder schon belegt
    st.invalid(if cfg.caseSensitive: full else: unicode.toUpper(full))
    return
  let key = if cfg.caseSensitive: full else: unicode.toLower(full)
  let (path, label) = (dropPath, splitFile(dropPath).name)
  clearDrop()
  if not saveAndReload(proc(old: string): string = withBinding(old, key, label, path)): return
  let i = cfg.find(key)
  if i >= 0:
    let b = cfg.bindings[i]
    st.launch(cfg.displayKey(b), b.label, b.color, icons[i], close = false)   # Bestätigung, ohne zu starten

proc onDrop(path: string) =
  if not visible or st.busy: return
  if splitFile(path).ext.toLowerAscii notin [".exe", ".lnk"]:
    st.invalid("✕")
    balloon(AppName, "Nur .exe- und .lnk-Dateien können einer Taste zugewiesen werden.", warn = false)
    return
  clearDrop()
  dropPath = path
  dropIcon = iconFor(path)
  st.prompt(splitFile(path).name, dropIcon)
  SetForegroundWindow(hwnd)

proc setMode(m: AnimMode) =
  if saveAndReload(proc(old: string): string = withAnimation(old, m)) and visible: st.start()

proc onKey(vk: int, scan: UINT) =
  if st.busy: return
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
  if keepOpen: keepFocusUntil = GetTickCount64() + KeepFocusMs
  launch(hwnd, b.target, b.args, admin, i)      # sofort starten, Animation läuft parallel
  st.launch(cfg.displayKey(b), b.label, b.color, icons[i], close = not keepOpen)

proc onLaunchFail(err: DWORD, tag: int) =
  if tag == TagConfig and err == ErrNoAssociation:
    launch(hwnd, "notepad.exe", "\"" & cfgPath & "\"", false, TagConfig - 1)
    return
  let what = if tag in 0 ..< cfg.bindings.len: "„" & cfg.bindings[tag].label & "“" else: "config.json"
  balloon("Start fehlgeschlagen", what & ": " & osErrorMsg(OSErrorCode(err)))

proc showSettings() =
  openSettings(cfgPath,
    onSaved = proc() = reloadConfig(initial = false),
    onCapture = proc(active: bool) =
      if active: UnregisterHotKey(hwnd, HotkeyId) else: registerHotkey())

proc showTrayMenu() =
  let m = CreatePopupMenu()
  AppendMenuW(m, MF_STRING, IdmSettings, "Einstellungen …")
  SetMenuDefaultItem(m, IdmSettings, FALSE)
  AppendMenuW(m, MF_SEPARATOR, 0, nil)
  AppendMenuW(m, MF_STRING, IdmOpen, "Konfiguration öffnen")
  AppendMenuW(m, MF_STRING, IdmReload, "Konfiguration neu laden")
  let sub = CreatePopupMenu()
  const names: array[AnimMode, string] = ["Ripple (Schockwelle)", "Lissajous (Oszilloskop)", "Partikel (Funkenimpuls)"]
  for mode in AnimMode:
    AppendMenuW(sub, UINT(MF_STRING or (if mode == cfg.animation: MF_CHECKED else: 0)), UINT_PTR(IdmModeBase + ord(mode)), names[mode])
  AppendMenuW(m, MF_POPUP, cast[UINT_PTR](sub), "Animationsmodus wechseln")   # wird mit `m` zerstört
  AppendMenuW(m, MF_SEPARATOR, 0, nil)
  AppendMenuW(m, MF_STRING, IdmExit, "Beenden")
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
  of IdmExit: DestroyWindow(hwnd)
  of IdmModeBase .. IdmModeBase + ord(AnimMode.high): setMode(AnimMode(cmd - IdmModeBase))
  else: discard

proc wndProc(h: HWND, msg: UINT, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  if msg == taskbarCreated and msg != 0:
    addTray()
    return 0
  case msg
  of WM_HOTKEY:
    if visible: hideOverlay() else: safeShow()
  of WM_TIMER:
    if visible and not st.frame(h, posX, posY): hideOverlay()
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
    if LOWORD(wp) == WA_INACTIVE and visible:
      if st.busy: discard              # Ausklingen läuft weiter, das Overlay blendet sich selbst aus
      elif GetTickCount64() < keepFocusUntil: PostMessageW(h, WM_REFOCUS, 0, 0)
      else: hideOverlay()
  of WM_REFOCUS:
    if visible and SetForegroundWindow(h) == 0: hideOverlay()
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

proc main() =
  SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2)
  discard CreateMutexW(nil, TRUE, "Local\\LaunchOne.KineticLauncher")
  if GetLastError() == ERROR_ALREADY_EXISTS: return

  let inst = GetModuleHandleW(nil)
  var wc = WNDCLASSEXW(cbSize: sizeof(WNDCLASSEXW).UINT, lpfnWndProc: wndProc, hInstance: inst,
                       hCursor: LoadCursorW(0, IDC_ARROW), lpszClassName: "LaunchOneStage")
  if RegisterClassExW(wc.addr) == 0: raise newException(OSError, "RegisterClassExW fehlgeschlagen")
  hwnd = CreateWindowExW(WS_EX_TOPMOST or WS_EX_TOOLWINDOW or WS_EX_LAYERED, "LaunchOneStage", AppName,
                         WS_POPUP, 0, 0, 0, 0, 0, 0, inst, nil)
  if hwnd == 0: raise newException(OSError, "CreateWindowExW fehlgeschlagen")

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
