## Kachel-Editor: kleines Fenster mit klassischen Win32-Controls (Name, Pfad, Argumente, Arbeitsverzeichnis, Admin).
## Enter = OK, Esc = Abbrechen (über IsDialogMessage in der Hauptschleife).
import winim/lean
import winim/inc/commdlg
import std/os
import config, d2d

const
  Cls = "SpatialLauncherTileEdit"
  Labels = ["Name", "Programm / Datei / Ordner / Adresse", "Argumente", "Arbeitsverzeichnis"]

var
  hw: HWND
  edits: array[4, HWND]
  chk: HWND
  font: HFONT
  cb: proc(t: Tile) {.nimcall.}

proc text(h: HWND): string =
  var b: array[1024, WCHAR]
  GetWindowTextW(h, cast[LPWSTR](addr b[0]), 1024)
  $cast[PWCHAR](addr b[0])

proc browse() =
  var buf: array[1024, WCHAR]
  var flt: seq[WCHAR]   # Filter-Liste ist NUL-getrennt, deshalb zeichenweise
  for c in "Programme und Dateien\0*.exe;*.lnk;*.bat;*.cmd;*.msc\0Alle Dateien\0*.*\0\0": flt.add WCHAR c
  var ofn = OPENFILENAMEW(lStructSize: DWORD sizeof(OPENFILENAMEW), hwndOwner: hw, lpstrFilter: cast[LPCWSTR](addr flt[0]),
    lpstrFile: cast[LPWSTR](addr buf[0]), nMaxFile: 1024, Flags: OFN_FILEMUSTEXIST or OFN_PATHMUSTEXIST or OFN_NOCHANGEDIR or OFN_EXPLORER)
  if GetOpenFileNameW(addr ofn) != 0:
    let f = $cast[PWCHAR](addr buf[0])
    SetWindowTextW(edits[1], f)
    if text(edits[0]).len == 0: SetWindowTextW(edits[0], f.splitFile.name)

proc wndProc(h: HWND, msg: UINT, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_COMMAND:
    case int LOWORD(wp)
    of IDOK:
      var t = Tile(name: text(edits[0]), path: text(edits[1]), args: text(edits[2]), dir: text(edits[3]),
                   admin: SendMessageW(chk, BM_GETCHECK, 0, 0) == BST_CHECKED)
      if t.path.len > 0 and t.name.len == 0: t.name = t.path.splitFile.name   # Name leer: aus dem Pfad
      if t.path.len == 0: t = Tile()                                          # ohne Pfad = Kachel leeren
      if cb != nil: cb(t)
      DestroyWindow(h)
    of IDCANCEL: DestroyWindow(h)
    of 30: browse()
    else: discard
  of WM_CLOSE: DestroyWindow(h)
  of WM_DESTROY:
    DeleteObject(font); hw = 0
  else: return DefWindowProcW(h, msg, wp, lp)
  0

proc handleMsg*(m: var MSG): bool =
  ## In die Nachrichtenschleife einhängen (Tab/Enter/Esc).
  hw != 0 and IsDialogMessageW(hw, addr m) != 0

proc openTileEdit*(t: Tile, onOk: proc(t: Tile) {.nimcall.}) =
  if hw != 0: DestroyWindow(hw)
  cb = onOk
  let inst = GetModuleHandleW(nil)
  var wc = WNDCLASSEXW(cbSize: UINT sizeof(WNDCLASSEXW), lpfnWndProc: wndProc, hInstance: inst,
    hCursor: LoadCursorW(0, IDC_ARROW), hbrBackground: HBRUSH(COLOR_BTNFACE + 1), lpszClassName: Cls)
  RegisterClassExW(addr wc)   # schlägt ab dem 2. Aufruf harmlos fehl
  var pt: POINT
  GetCursorPos(addr pt)
  let mon = MonitorFromPoint(pt, MONITOR_DEFAULTTONEAREST)
  var mi = MONITORINFO(cbSize: DWORD sizeof(MONITORINFO))
  GetMonitorInfoW(mon, addr mi)
  var dx, dy: UINT
  if getDpiMon(mon, 0, addr dx, addr dy) < 0: dx = 96
  template s(v: int): int32 = int32((v * int(dx) + 48) div 96)
  let style = WS_POPUP or WS_CAPTION or WS_SYSMENU
  var rc = RECT(left: 0, top: 0, right: s(440), bottom: s(4 * 54 + 130))
  AdjustWindowRectEx(addr rc, style, FALSE, WS_EX_TOPMOST)
  let (w, h) = (rc.right - rc.left, rc.bottom - rc.top)
  let wa = mi.rcWork
  hw = CreateWindowExW(WS_EX_TOPMOST, Cls, "Kachel bearbeiten", style,
    (wa.left + wa.right - w) div 2, (wa.top + wa.bottom - h) div 2, w, h, 0, 0, inst, nil)
  font = CreateFontW(-s(15), 0, 0, 0, 400, 0, 0, 0, DEFAULT_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, "Segoe UI")
  proc child(cls, txt: string, style: DWORD, x, y, w, h, id: int): HWND =
    result = CreateWindowExW(0, cls, txt, WS_CHILD or WS_VISIBLE or style, s(x), s(y), s(w), s(h), hw, HMENU id, inst, nil)
    SendMessageW(result, WM_SETFONT, WPARAM font, TRUE)
  let vals = [t.name, t.path, t.args, t.dir]
  for i in 0 .. 3:
    discard child("STATIC", Labels[i], 0, 16, 12 + i * 54, 408, 18, 0)
    edits[i] = child("EDIT", vals[i], WS_BORDER or WS_TABSTOP or ES_AUTOHSCROLL, 16, 32 + i * 54, (if i == 1: 296 else: 408), 24, 10 + i)
  discard child("BUTTON", "Durchsuchen …", WS_TABSTOP, 320, 32 + 54, 104, 24, 30)
  chk = child("BUTTON", "Als Administrator starten", WS_TABSTOP or BS_AUTOCHECKBOX, 16, 4 * 54 + 16, 408, 22, 20)
  SendMessageW(chk, BM_SETCHECK, if t.admin: BST_CHECKED else: BST_UNCHECKED, 0)
  discard child("BUTTON", "OK", WS_TABSTOP or BS_DEFPUSHBUTTON, 224, 4 * 54 + 56, 96, 30, IDOK)
  discard child("BUTTON", "Abbrechen", WS_TABSTOP, 328, 4 * 54 + 56, 96, 30, IDCANCEL)
  ShowWindow(hw, SW_SHOW)
  SetForegroundWindow(hw)
  SetFocus(edits[1])
