## Tray icon (create, re-create after an Explorer restart, balloon, remove), context menu and single instance.
import winim/lean, winim/inc/shellapi

type Tray* = object
  nid*: NOTIFYICONDATAW      ## public in case a launcher needs special cases (NIM_MODIFY)
  taskbarMsg: UINT

proc setW(destination: var openArray[WCHAR], text: string) =
  let wideText = +$text
  let copyLength = min(wideText.len, destination.high)
  for charIndex in 0 ..< copyLength: destination[charIndex] = wideText[charIndex]
  destination[copyLength] = 0

proc appIcon*(resourceId = 1): HICON =
  ## Icon from the .exe resource at the tray size of the current DPI, otherwise the Windows default icon.
  result = HICON LoadImageW(GetModuleHandleW(nil), MAKEINTRESOURCEW(resourceId), IMAGE_ICON,
                            GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON), 0)
  if result == 0: result = LoadIconW(0, IDI_APPLICATION)

proc initTray*(hwnd: HWND, callbackMsg: UINT, tip: string, icon: HICON): Tray =
  ## Prepares the icon and remembers "TaskbarCreated"; it is only shown by `add`.
  result.nid = NOTIFYICONDATAW(cbSize: sizeof(NOTIFYICONDATAW).DWORD, hWnd: hwnd, uID: 1,
                               uFlags: NIF_ICON or NIF_MESSAGE or NIF_TIP, uCallbackMessage: callbackMsg, hIcon: icon)
  setW(result.nid.szTip, tip)
  result.taskbarMsg = RegisterWindowMessageW("TaskbarCreated")

proc add*(tray: var Tray) = Shell_NotifyIconW(NIM_ADD, tray.nid.addr)
proc remove*(tray: var Tray) = Shell_NotifyIconW(NIM_DELETE, tray.nid.addr)

proc onTaskbarCreated*(tray: var Tray, message: UINT): bool =
  ## Call in the window procedure: re-creates the icon after an Explorer restart; true = message handled.
  if tray.taskbarMsg != 0 and message == tray.taskbarMsg:
    tray.add()
    return true

proc balloon*(tray: Tray, title, text: string, warning = true) =
  ## Balloon/toast message; works on a copy so that the icon itself stays unchanged.
  if tray.nid.hWnd == 0: return
  var balloonData = tray.nid
  balloonData.uFlags = NIF_INFO
  balloonData.dwInfoFlags = if warning: NIIF_WARNING else: NIIF_INFO
  setW(balloonData.szInfoTitle, title)
  setW(balloonData.szInfo, text)
  Shell_NotifyIconW(NIM_MODIFY, balloonData.addr)

proc showMenu*(hwnd: HWND, items: openArray[tuple[id: int, text: string]], checked = 0): int =
  ## Context menu at the mouse pointer; id 0 = separator, `checked` = id with a check mark. Returns the chosen id (0 = cancelled).
  var cursorPosition: POINT
  GetCursorPos(cursorPosition.addr)
  let menu = CreatePopupMenu()
  for menuItem in items:
    if menuItem.id == 0: AppendMenuW(menu, MF_SEPARATOR, 0, nil)
    else: AppendMenuW(menu, UINT(MF_STRING or (if menuItem.id == checked: MF_CHECKED else: 0)), menuItem.id.UINT_PTR, +$menuItem.text)
  SetForegroundWindow(hwnd)   # otherwise the menu does not close on a click outside
  result = TrackPopupMenu(menu, TPM_RETURNCMD or TPM_RIGHTBUTTON, cursorPosition.x, cursorPosition.y, 0, hwnd, nil).int
  PostMessageW(hwnd, WM_NULL, 0, 0)
  DestroyMenu(menu)

proc acquireSingleInstance*(name: string): bool =
  ## false if an instance with this name is already running (the mutex lives until the process ends).
  CreateMutexW(nil, TRUE, name)
  GetLastError() != ERROR_ALREADY_EXISTS
