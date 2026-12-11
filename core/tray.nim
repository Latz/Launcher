## Tray-Icon (Anlegen, Neuanlegen nach Explorer-Neustart, Ballon, Entfernen), Kontextmenü und Einzelinstanz.
import winim/lean, winim/inc/shellapi

type Tray* = object
  nid*: NOTIFYICONDATAW      ## öffentlich, falls ein Launcher Sonderfälle braucht (NIM_MODIFY)
  taskbarMsg: UINT

proc setW(dst: var openArray[WCHAR], s: string) =
  let w = +$s
  let n = min(w.len, dst.high)
  for i in 0 ..< n: dst[i] = w[i]
  dst[n] = 0

proc appIcon*(resourceId = 1): HICON =
  ## Icon aus der .exe-Ressource in Tray-Größe der aktuellen DPI, sonst das Windows-Standardsymbol.
  result = HICON LoadImageW(GetModuleHandleW(nil), MAKEINTRESOURCEW(resourceId), IMAGE_ICON,
                            GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON), 0)
  if result == 0: result = LoadIconW(0, IDI_APPLICATION)

proc initTray*(hwnd: HWND, callbackMsg: UINT, tip: string, icon: HICON): Tray =
  ## Bereitet das Icon vor und merkt sich "TaskbarCreated"; angezeigt wird es erst mit `add`.
  result.nid = NOTIFYICONDATAW(cbSize: sizeof(NOTIFYICONDATAW).DWORD, hWnd: hwnd, uID: 1,
                               uFlags: NIF_ICON or NIF_MESSAGE or NIF_TIP, uCallbackMessage: callbackMsg, hIcon: icon)
  setW(result.nid.szTip, tip)
  result.taskbarMsg = RegisterWindowMessageW("TaskbarCreated")

proc add*(t: var Tray) = Shell_NotifyIconW(NIM_ADD, t.nid.addr)
proc remove*(t: var Tray) = Shell_NotifyIconW(NIM_DELETE, t.nid.addr)

proc onTaskbarCreated*(t: var Tray, msg: UINT): bool =
  ## In der Fensterprozedur aufrufen: legt das Icon nach einem Explorer-Neustart neu an; true = Nachricht behandelt.
  if t.taskbarMsg != 0 and msg == t.taskbarMsg:
    t.add()
    return true

proc balloon*(t: Tray, title, text: string, warning = true) =
  ## Ballon-/Toast-Meldung; arbeitet auf einer Kopie, damit das Icon selbst unverändert bleibt.
  if t.nid.hWnd == 0: return
  var n = t.nid
  n.uFlags = NIF_INFO
  n.dwInfoFlags = if warning: NIIF_WARNING else: NIIF_INFO
  setW(n.szInfoTitle, title)
  setW(n.szInfo, text)
  Shell_NotifyIconW(NIM_MODIFY, n.addr)

proc showMenu*(hwnd: HWND, items: openArray[tuple[id: int, text: string]]): int =
  ## Kontextmenü am Mauszeiger; id 0 = Trennlinie. Liefert die gewählte id (0 = Abbruch).
  var pt: POINT
  GetCursorPos(pt.addr)
  let menu = CreatePopupMenu()
  for it in items:
    if it.id == 0: AppendMenuW(menu, MF_SEPARATOR, 0, nil)
    else: AppendMenuW(menu, MF_STRING, it.id.UINT_PTR, +$it.text)
  SetForegroundWindow(hwnd)   # sonst schließt das Menü nicht bei Klick daneben
  result = TrackPopupMenu(menu, TPM_RETURNCMD or TPM_RIGHTBUTTON, pt.x, pt.y, 0, hwnd, nil).int
  PostMessageW(hwnd, WM_NULL, 0, 0)
  DestroyMenu(menu)

proc acquireSingleInstance*(name: string): bool =
  ## false, wenn bereits eine Instanz mit diesem Namen läuft (der Mutex lebt bis zum Prozessende).
  CreateMutexW(nil, TRUE, name)
  GetLastError() != ERROR_ALREADY_EXISTS
