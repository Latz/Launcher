## Focus-or-Launch: das Fenster eines laufenden Programms finden und zuverlässig nach vorn holen.
import std/[os, strutils, unicode], winim/lean, winim/inc/dwmapi

type
  WindowFilter* = proc (window: HWND): bool
  Search = object
    accept: WindowFilter
    skip, found: HWND
    owned: bool           # second pass: windows with an owner count too

proc exePathOf*(window: HWND): string =
  ## Full path of the program that owns the window; "" if the process cannot be queried.
  var processId: DWORD
  GetWindowThreadProcessId(window, processId.addr)
  let process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, processId)   # works for elevated processes as well
  if process == 0: return
  defer: CloseHandle(process)
  var pathBuffer: array[1024, WCHAR]
  var pathLength = DWORD(pathBuffer.len)
  if QueryFullProcessImageNameW(process, 0, pathBuffer[0].addr, pathLength.addr) != 0:
    result = $cast[LPWSTR](pathBuffer[0].addr)

proc titleOf*(window: HWND): string =
  var titleBuffer: array[512, WCHAR]
  discard GetWindowTextW(window, titleBuffer[0].addr, titleBuffer.len.int32)
  $cast[LPWSTR](titleBuffer[0].addr)

proc isAppWindow*(window: HWND, owned = false): bool =
  ## Visible window the user would recognise as a program (roughly the Alt+Tab rules).
  if IsWindowVisible(window) == 0: return false
  let exStyle = GetWindowLongW(window, GWL_EXSTYLE).DWORD
  if (exStyle and WS_EX_TOOLWINDOW.DWORD) != 0: return false
  # Dialogs and popups: the main window is meant. Older programs (Delphi etc.) attach it to an invisible
  # owner window, though, or mark it with WS_EX_APPWINDOW; those only count with `owned`.
  let owner = GetWindow(window, GW_OWNER)
  if owner != 0 and (not owned or IsWindowVisible(owner) != 0 and (exStyle and WS_EX_APPWINDOW.DWORD) == 0):
    return false
  var cloaked: DWORD                                       # hidden UWP windows, other virtual desktops
  not (SUCCEEDED(DwmGetWindowAttribute(window, DWMWA_CLOAKED, cloaked.addr, sizeof(cloaked).DWORD)) and cloaked != 0)

proc enumProc(window: HWND, param: LPARAM): WINBOOL {.stdcall.} =
  let search = cast[ptr Search](param)
  if window != search.skip and isAppWindow(window, search.owned) and search.accept(window):
    search.found = window
    return FALSE
  TRUE

proc findWindow*(accept: WindowFilter, skip: HWND = 0): HWND =
  ## Topmost program window that `accept` takes (EnumWindows runs in Z order), 0 if none.
  ## Windows without an owner always win; those with an owner only count if no other matches.
  var search = Search(accept: accept, skip: skip)
  for owned in [false, true]:
    search.owned = owned
    EnumWindows(enumProc, cast[LPARAM](search.addr))
    if search.found != 0: return search.found

proc findWindow*(exe, title: string, skip: HWND = 0): HWND =
  ## `exe`: file name such as "vivaldi.exe"; `title`: optional substring, both case-insensitive.
  if exe.len == 0: return 0
  let wantedTitle = unicode.toLower(title)
  findWindow(proc (window: HWND): bool =
    cmpIgnoreCase(extractFilename(exePathOf(window)), exe) == 0 and
      (wantedTitle.len == 0 or wantedTitle in unicode.toLower(titleOf(window))), skip)

proc activate*(h: HWND): bool =
  ## Wiederherstellen und nach vorn holen. Gehört der Vordergrund einem anderen Thread, verweigert
  ## Windows den Wechsel, solange dessen Eingabe nicht kurz an unsere angehängt ist.
  ## Asynchron bzw. mit Hänge-Prüfung: ein hängendes Programm darf den Launcher nicht mit einfrieren.
  if IsHungAppWindow(h) != 0: return false
  let me = GetCurrentThreadId()
  if IsIconic(h) != 0:   # fremdes Fenster nur asynchron, das eigene gleich (kann nicht hängen)
    if GetWindowThreadProcessId(h, nil) == me: ShowWindow(h, SW_RESTORE) else: ShowWindowAsync(h, SW_RESTORE)
  let fgw = GetForegroundWindow()
  let fg = GetWindowThreadProcessId(fgw, nil)
  let attach = fg != 0 and fg != me and IsHungAppWindow(fgw) == 0
  if attach: AttachThreadInput(me, fg, TRUE)
  BringWindowToTop(h)
  result = SetForegroundWindow(h) != 0
  if attach: AttachThreadInput(me, fg, FALSE)
