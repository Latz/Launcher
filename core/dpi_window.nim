## Layered Popup, Per-Monitor-DPI v2, Zielmonitor per Cursor, rcWork-Clamping, Fokus.
import winim/lean

type MonitorMetrics* = object
  workPx*: RECT       ## rcWork des Monitors unter dem Cursor
  dpi*: int32
  cursor*: POINT

proc GetDpiForMonitor(m: HMONITOR, typ: int32, x, y: ptr UINT): HRESULT {.stdcall, dynlib: "shcore", importc.}
proc SetProcessDpiAwarenessContext(c: HANDLE): WINBOOL {.stdcall, dynlib: "user32", importc.}

proc DwmExtendFrameIntoClientArea(h: HWND, m: ptr array[4, int32]): HRESULT {.stdcall, dynlib: "dwmapi", importc.}

proc enablePerMonitorDpiV2*() =
  discard SetProcessDpiAwarenessContext(cast[HANDLE](-4))   # PER_MONITOR_AWARE_V2

proc scaleToDip*(m: MonitorMetrics, px: float32): float32 = px * 96'f32 / m.dpi.float32
proc dipToPx*(m: MonitorMetrics, dip: float32): int32 = int32(dip * m.dpi.float32 / 96'f32 + 0.5'f32)

proc queryMonitorForCursor*(): MonitorMetrics =
  GetCursorPos(result.cursor.addr)
  let mon = MonitorFromPoint(result.cursor, MONITOR_DEFAULTTONEAREST)
  var mi = MONITORINFO(cbSize: sizeof(MONITORINFO).DWORD)
  GetMonitorInfoW(mon, mi.addr)
  result.workPx = mi.rcWork
  var dx, dy: UINT
  result.dpi = if SUCCEEDED(GetDpiForMonitor(mon, 0, dx.addr, dy.addr)) and dx > 0: dx.int32 else: 96

proc clampRectToWork*(xPx, yPx, wPx, hPx: int32; work: RECT): POINT =
  ## Obere linke Ecke so, dass das Rechteck in `work` liegt (zu große Rechtecke docken links/oben an).
  POINT(x: max(work.left, min(xPx, work.right - wPx)), y: max(work.top, min(yPx, work.bottom - hPx)))

proc createOverlayWindow*(hInst: HINSTANCE; className: LPCWSTR; wndProc: WNDPROC): HWND =
  ## Unsichtbares 1x1-Fenster; Position/Größe setzt der Aufrufer per SetWindowPos.
  var wc = WNDCLASSEXW(cbSize: sizeof(WNDCLASSEXW).UINT, lpfnWndProc: wndProc, hInstance: hInst,
                       lpszClassName: className, hCursor: LoadCursor(0, IDC_ARROW))
  if RegisterClassExW(wc.addr) == 0 and GetLastError() != ERROR_CLASS_ALREADY_EXISTS: return 0
  result = CreateWindowExW(WS_EX_TOPMOST or WS_EX_TOOLWINDOW or WS_EX_LAYERED, className, nil, WS_POPUP,
                           0, 0, 1, 1, 0, 0, hInst, nil)
  if result != 0: SetLayeredWindowAttributes(result, 0, 0, LWA_ALPHA)

proc setOverlayAlpha*(hwnd: HWND; alpha: byte) =
  SetLayeredWindowAttributes(hwnd, 0, alpha, LWA_ALPHA)

proc showAndFocus*(hwnd: HWND) =
  ## Vordergrund zuverlässig übernehmen: Eingabe-Thread des aktuellen Vordergrundfensters kurz ankoppeln.
  let fg = GetForegroundWindow()
  let fgThread = if fg != 0: GetWindowThreadProcessId(fg, nil) else: 0
  let me = GetCurrentThreadId()
  let attach = fgThread != 0 and fgThread != me and AttachThreadInput(me, fgThread, TRUE) != 0
  ShowWindow(hwnd, SW_SHOWNOACTIVATE)
  SetForegroundWindow(hwnd)
  SetFocus(hwnd)   # Tastatureingabe (Esc) landet sonst nicht im Overlay
  if attach: AttachThreadInput(me, fgThread, FALSE)

proc enablePerPixelAlpha*(hwnd: HWND) =
  ## Weiche Kanten: das Render Target (premultiplied) bestimmt die Deckkraft pro Pixel.
  var margins = [-1'i32, -1, -1, -1]
  discard DwmExtendFrameIntoClientArea(hwnd, margins.addr)

proc finishPaint*(hwnd: HWND) =
  ## Call first in WM_PAINT when drawing happens through Direct2D. ValidateRect is not enough: it leaves an
  ## "internal paint" request pending, and the hidden overlay then gets WM_PAINT in an endless loop
  ## (one core at 100 %, WM_TIMER starves).
  var paintInfo: PAINTSTRUCT
  BeginPaint(hwnd, paintInfo.addr)
  EndPaint(hwnd, paintInfo.addr)
