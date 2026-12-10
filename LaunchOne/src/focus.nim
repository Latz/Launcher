## Focus-or-Launch: das Fenster eines laufenden Programms finden und zuverlässig nach vorn holen.
import std/[os, strutils, unicode], winim/lean, winim/inc/dwmapi
import shell

type Search = object
  exe, title: string    # title klein geschrieben
  skip, found: HWND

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
  if (GetWindowLongW(h, GWL_EXSTYLE).DWORD and WS_EX_TOOLWINDOW.DWORD) != 0: return false
  if GetWindow(h, GW_OWNER) != 0: return false            # Dialoge und Popups: gemeint ist das Hauptfenster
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
  if exe.len == 0: return 0
  var s = Search(exe: exe, title: unicode.toLower(title), skip: skip)
  EnumWindows(enumProc, cast[LPARAM](s.addr))
  s.found

proc activate*(h: HWND): bool =
  ## Wiederherstellen und nach vorn holen. Gehört der Vordergrund einem anderen Thread, verweigert
  ## Windows den Wechsel, solange dessen Eingabe nicht kurz an unsere angehängt ist.
  if IsIconic(h) != 0: ShowWindow(h, SW_RESTORE)
  let fg = GetWindowThreadProcessId(GetForegroundWindow(), nil)
  let me = GetCurrentThreadId()
  let attach = fg != 0 and fg != me
  if attach: AttachThreadInput(me, fg, TRUE)
  BringWindowToTop(h)
  result = SetForegroundWindow(h) != 0
  if attach: AttachThreadInput(me, fg, FALSE)
