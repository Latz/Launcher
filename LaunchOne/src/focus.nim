## Focus-or-Launch: das Fenster eines laufenden Programms finden und zuverlässig nach vorn holen.
import std/[os, strutils, unicode], winim/lean, winim/inc/dwmapi
import shell

type Search = object
  exe, title: string    # title klein geschrieben
  skip, found: HWND
  owned: bool           # zweiter Durchgang: auch Fenster mit Besitzer

proc exeOf(h: HWND): string =
  var pid: DWORD
  GetWindowThreadProcessId(h, pid.addr)
  let p = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid)   # klappt auch bei erhöhten Prozessen
  if p == 0: return
  defer: CloseHandle(p)
  var buf: array[MAX_PATH * 2, WCHAR]
  var n = DWORD(buf.len)
  if QueryFullProcessImageNameW(p, 0, buf[0].addr, n.addr) != 0: extractFilename(wbufToStr(buf)) else: ""

proc titleOf(h: HWND): string =
  var buf: array[512, WCHAR]
  discard GetWindowTextW(h, buf[0].addr, buf.len.int32)
  wbufToStr(buf)

proc matches(h: HWND, s: Search): bool =
  if h == s.skip or IsWindowVisible(h) == 0: return false
  let ex = GetWindowLongW(h, GWL_EXSTYLE).DWORD
  if (ex and WS_EX_TOOLWINDOW.DWORD) != 0: return false
  # Dialoge und Popups: gemeint ist das Hauptfenster. Ältere Programme (Delphi u. a.) hängen es aber an
  # ein unsichtbares Besitzerfenster oder markieren es mit WS_EX_APPWINDOW – nur im zweiten Durchgang.
  let owner = GetWindow(h, GW_OWNER)
  if owner != 0 and (not s.owned or IsWindowVisible(owner) != 0 and (ex and WS_EX_APPWINDOW.DWORD) == 0):
    return false
  var cloaked: DWORD                                       # versteckte UWP-Fenster, andere virtuelle Desktops
  if SUCCEEDED(DwmGetWindowAttribute(h, DWMWA_CLOAKED, cloaked.addr, sizeof(cloaked).DWORD)) and cloaked != 0:
    return false
  if cmpIgnoreCase(exeOf(h), s.exe) != 0: return false
  s.title.len == 0 or unicode.toLower(titleOf(h)).contains(s.title)

proc enumProc(h: HWND, lp: LPARAM): WINBOOL {.stdcall.} =
  let s = cast[ptr Search](lp)
  if matches(h, s[]):
    s.found = h
    return FALSE
  TRUE

proc findWindow*(exe, title: string, skip: HWND = 0): HWND =
  ## Oberstes passendes Fenster (EnumWindows liefert in Z-Reihenfolge), 0 wenn keins.
  ## `exe`: Dateiname wie "vivaldi.exe"; `title`: optionaler Teilstring, beides ohne Groß/klein.
  ## Fenster ohne Besitzer gewinnen immer; erst wenn keins passt, zählen solche mit Besitzer.
  if exe.len == 0: return 0
  var s = Search(exe: exe, title: unicode.toLower(title), skip: skip)
  for owned in [false, true]:
    s.owned = owned
    EnumWindows(enumProc, cast[LPARAM](s.addr))
    if s.found != 0: return s.found

proc activate*(h: HWND): bool =
  ## Wiederherstellen und nach vorn holen. Gehört der Vordergrund einem anderen Thread, verweigert
  ## Windows den Wechsel, solange dessen Eingabe nicht kurz an unsere angehängt ist.
  ## Asynchron bzw. mit Hänge-Prüfung: ein hängendes Programm darf LaunchOne nicht mit einfrieren.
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
