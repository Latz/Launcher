## Weicher Schatten hinter einem Fenster: eigenes, klickdurchlässiges Layered-Fenster (per-Pixel-Alpha),
## damit Größe und Koordinaten des eigentlichen Fensters unverändert bleiben.
import winim/lean
import std/math
import theme

proc rrDist(x, y, cx, cy, hw, hh, r: float): float =
  ## Vorzeichenbehafteter Abstand zu einem abgerundeten Rechteck (außen > 0).
  let qx = abs(x - cx) - (hw - r)
  let qy = abs(y - cy) - (hh - r)
  hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - r

proc shadowAlpha*(x, y, w, h, r, m, dy, strength: float): float =
  ## Deckkraft an (x, y) im Schattenfenster ((w+2m) x (h+2m)); unter dem Fenster selbst 0,
  ## damit durchscheinende Fenster (Blur) nicht abgedunkelt werden.
  if rrDist(x, y, m + w / 2, m + h / 2, w / 2, h / 2, r) <= 0: return 0
  let t = clamp(rrDist(x, y, m + w / 2, m + h / 2 + dy, w / 2, h / 2, r) / m, 0, 1)
  strength * (1 - t) ^ 3

const Cls = "LaunchGridShadow"

proc newShadow*(): HWND =
  var wc = WNDCLASSEXW(cbSize: UINT sizeof(WNDCLASSEXW), lpfnWndProc: DefWindowProcW,
    hInstance: GetModuleHandleW(nil), lpszClassName: Cls)
  RegisterClassExW(addr wc)   # zweiter Aufruf scheitert harmlos (Klasse existiert)
  CreateWindowExW(WS_EX_LAYERED or WS_EX_TRANSPARENT or WS_EX_TOOLWINDOW or WS_EX_NOACTIVATE or WS_EX_TOPMOST,
    Cls, "", WS_POPUP, 0, 0, 0, 0, 0, 0, GetModuleHandleW(nil), nil)

proc showShadow*(sh, owner: HWND, radius, margin, dy: int, strength: float) =
  ## Schattenbild für die aktuelle Fenstergröße erzeugen und direkt unter `owner` einblenden.
  var rc: RECT
  GetWindowRect(owner, addr rc)
  let (w, h) = (int(rc.right - rc.left), int(rc.bottom - rc.top))
  let (sw, sh2) = (w + 2 * margin, h + 2 * margin)
  var bi = BITMAPINFO(bmiHeader: BITMAPINFOHEADER(biSize: DWORD sizeof(BITMAPINFOHEADER),
    biWidth: int32 sw, biHeight: -int32 sh2, biPlanes: 1, biBitCount: 32))
  var bits: pointer
  let scr = GetDC(0)
  let dc = CreateCompatibleDC(scr)
  let bmp = CreateDIBSection(dc, addr bi, DIB_RGB_COLORS, addr bits, 0, 0)
  if bmp != 0:
    let px = cast[ptr UncheckedArray[uint32]](bits)
    for y in 0 ..< sh2:
      for x in 0 ..< sw:
        let a = uint32(255 * shadowAlpha(float(x) + 0.5, float(y) + 0.5, float w, float h,
                                         float radius, float margin, float dy, strength))
        px[y * sw + x] = a shl 24   # schwarz, premultiplied
    let old = SelectObject(dc, bmp)
    var pos = POINT(x: rc.left - int32 margin, y: rc.top - int32 margin)
    var sz = SIZE(cx: int32 sw, cy: int32 sh2)
    var src: POINT
    var bf = BLENDFUNCTION(BlendOp: AC_SRC_OVER, SourceConstantAlpha: 255, AlphaFormat: AC_SRC_ALPHA)
    UpdateLayeredWindow(sh, scr, addr pos, addr sz, dc, addr src, 0, addr bf, ULW_ALPHA)
    SelectObject(dc, old)
    DeleteObject(bmp)
  DeleteDC(dc)
  ReleaseDC(0, scr)
  SetWindowPos(sh, owner, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE or SWP_SHOWWINDOW)

proc moveShadow*(sh, owner: HWND, margin: int) =
  ## Beim Verschieben nur mitziehen (Bild bleibt gleich).
  var rc: RECT
  GetWindowRect(owner, addr rc)
  SetWindowPos(sh, owner, rc.left - int32 margin, rc.top - int32 margin, 0, 0, SWP_NOSIZE or SWP_NOACTIVATE)

proc dwmExtend(h: HWND, m: ptr int32): HRESULT {.stdcall, dynlib: "dwmapi", importc: "DwmExtendFrameIntoClientArea".}

proc extendFrame*(h: HWND, on: bool) =
  ## Per-Pixel-Alpha im Client-Bereich (für weiche, kantengeglättete Ecken ohne Fenster-Region).
  var m = if on: [-1'i32, -1, -1, -1] else: [0'i32, 0, 0, 0]
  discard dwmExtend(h, addr m[0])

type
  AccentPolicy = object
    state, flags, color, anim: int32
  WinCompAttr = object
    attr: int32
    data: pointer
    size: csize_t

proc setWca(h: HWND, d: ptr WinCompAttr): WINBOOL {.stdcall, dynlib: "user32", importc: "SetWindowCompositionAttribute".}

proc setAcrylic*(h: HWND, on: bool) =
  ## Acrylic-Blur (undokumentierte API, Win10+), getönt nach Hell/Dunkel.
  var ap = AccentPolicy(state: if on: 4 else: 0, flags: 2, color: cast[int32](if dark: 0x66181A1F'u32 else: 0x66F6F4F3'u32))   # AABBGGRR
  var d = WinCompAttr(attr: 19, data: addr ap, size: csize_t sizeof(ap))   # WCA_ACCENT_POLICY
  discard setWca(h, addr d)
