## Programmstart ohne die UI zu blockieren: ShellExecuteExW läuft in einem kurzlebigen Worker-Thread.
import std/[os, strutils], winim/lean, winim/inc/[shellapi, objbase, commctrl]
import ../../core/launch_exec
from ../../core/icon_cache import ResolvedTarget

const WM_LAUNCHFAIL* = WM_APP + 2   # wParam = Win32-Fehlercode, lParam = Tag (Binding-Index)

proc expandEnv*(s: string): string =
  ## %VAR% wie in Windows ersetzen; unbekannte Variablen bleiben stehen.
  var i = 0
  while i < s.len:
    if s[i] == '%':
      let j = s.find('%', i + 1)
      if j > i + 1 and existsEnv(s[i + 1 ..< j]):
        result.add getEnv(s[i + 1 ..< j])
        i = j + 1
        continue
    result.add s[i]
    inc i

proc launch*(hwnd: HWND, target, args: string, admin: bool, tag: int, workdir = "") =
  ## Start im Worker-Thread (core/launch_exec); Fehler kommen als WM_LAUNCHFAIL mit `tag` zurück.
  let file = expandEnv(target)
  # Programme erwarten oft ihr eigenes Verzeichnis
  let dir = if workdir.len > 0: workdir elif file.isAbsolute: parentDir(file) else: ""
  if not executeTargetAsync(hwnd, ResolvedTarget(path: file, args: args, workdir: dir),
                            if admin: lvRunAsAdmin else: lvOpenNormal, WM_LAUNCHFAIL, tag, trimIfHidden = true):
    PostMessageW(hwnd, WM_LAUNCHFAIL, GetLastError().WPARAM, tag.LPARAM)

# --- Pfadauflösung & Icons (Hauptthread, beim Laden der Konfiguration) -------------

proc wbufToStr*(buf: openArray[WCHAR]): string =
  var n = 0
  while n < buf.len and buf[n] != 0: inc n
  var w = newWString(n)
  for i in 0 ..< n: w[i] = buf[i]
  $w

proc appPath(name: string): string =
  ## Registrierte "App Paths" (z. B. chrome.exe), wie ShellExecute sie auch findet.
  let sub = +$(r"SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\" & name)
  for root in [HKEY_CURRENT_USER, HKEY_LOCAL_MACHINE]:
    var buf: array[1024, WCHAR]
    var size = DWORD(sizeof(buf))
    if RegGetValueW(root, &sub, nil, RRF_RT_REG_SZ, nil, buf[0].addr, size.addr) == ERROR_SUCCESS:
      return expandEnv(wbufToStr(buf))

proc resolvePath*(target: string): string =
  ## Absoluter Dateipfad des Ziels; "" für URIs (ms-settings:) oder Unauffindbares.
  let t = expandEnv(target).strip(chars = {'"', ' '})
  if t.isAbsolute: return t
  if ':' in t: return ""
  var buf: array[MAX_PATH * 2, WCHAR]
  let wt = +$t
  let ext = +$".exe"
  if SearchPathW(nil, &wt, &ext, buf.len.DWORD, buf[0].addr, nil) > 0: return wbufToStr(buf)
  appPath(if t.contains('.'): t else: t & ".exe")

template withLink(path: string, body: untyped) =
  ## Verknüpfung laden; `link` ist im Rumpf die geladene IShellLinkW. Bei jedem Fehler: return.
  var link {.inject.}: ptr IShellLinkW
  var iid = IID_IShellLinkW
  var clsid = CLSID_ShellLink
  if FAILED(CoCreateInstance(clsid.addr, nil, CLSCTX_INPROC_SERVER, iid.addr, cast[ptr LPVOID](link.addr))): return
  defer: discard link.Release()
  var pf: ptr IPersistFile
  var iidPf = IID_IPersistFile
  if FAILED(link.QueryInterface(iidPf.addr, cast[ptr pointer](pf.addr))): return
  defer: discard pf.Release()
  let wp = +$path
  if FAILED(pf.Load(&wp, STGM_READ)): return
  body

proc lnkTarget(path: string): string =
  ## Ziel einer Verknüpfung, "" wenn nicht ermittelbar.
  withLink(path):
    var buf: array[MAX_PATH * 2, WCHAR]
    if SUCCEEDED(link.GetPath(buf[0].addr, buf.len.int32, nil, SLGP_RAWPATH)) and buf[0] != 0:
      return expandEnv(wbufToStr(buf))

proc resolveLnk(path: string): tuple[iconPath: string, iconIdx: int32] =
  ## Icon-Quelle einer Verknüpfung: explizites Icon, sonst Ziel. Leer, wenn nicht ermittelbar.
  withLink(path):
    var buf: array[MAX_PATH * 2, WCHAR]
    var idx: int32
    if SUCCEEDED(link.GetIconLocation(buf[0].addr, buf.len.int32, idx.addr)) and buf[0] != 0:
      return (expandEnv(wbufToStr(buf)), idx)
  let t = lnkTarget(path)
  if t.len > 0: return (t, 0'i32)

proc iconPixels(h: HICON): tuple[size: int, px: seq[uint32]] =
  ## HICON → quadratische 32-bit-BGRA-Pixel mit vormultipliziertem Alpha.
  var ii: ICONINFO
  if GetIconInfo(h, ii.addr) == 0: return
  defer:
    DeleteObject(ii.hbmColor)
    DeleteObject(ii.hbmMask)
  if ii.hbmColor == 0: return                       # monochrome Icons: ignorieren
  var bm: BITMAP
  GetObjectW(ii.hbmColor, sizeof(bm).int32, bm.addr)
  let n = bm.bmWidth.int
  if n <= 0 or bm.bmHeight != bm.bmWidth: return
  var bi = BITMAPINFO()
  bi.bmiHeader = BITMAPINFOHEADER(biSize: sizeof(BITMAPINFOHEADER).DWORD, biWidth: n.int32, biHeight: -n.int32,
                                  biPlanes: 1, biBitCount: 32)
  var px = newSeq[uint32](n * n)
  let dc = GetDC(0)
  defer: ReleaseDC(0, dc)
  if GetDIBits(dc, ii.hbmColor, 0, n.UINT, px[0].addr, bi.addr, DIB_RGB_COLORS) == 0: return
  var hasAlpha = false
  for p in px:
    if (p shr 24) != 0: hasAlpha = true; break
  if not hasAlpha:                                  # alte Icons: Transparenz steckt in der Maske
    var mask = newSeq[uint32](n * n)
    GetDIBits(dc, ii.hbmMask, 0, n.UINT, mask[0].addr, bi.addr, DIB_RGB_COLORS)
    for i in 0 ..< px.len:
      px[i] = if (mask[i] and 0xFFFFFF) == 0: px[i] or 0xFF000000'u32 else: 0
  for p in px.mitems:
    let a = p shr 24
    p = (a shl 24) or ((((p shr 16) and 0xFF) * a div 255) shl 16) or ((((p shr 8) and 0xFF) * a div 255) shl 8) or
        ((p and 0xFF) * a div 255)
  (n, px)

proc isRemote*(path: string): bool =
  ## UNC-Pfad oder verbundenes Netzlaufwerk: Zugriffe darauf können bis zum Netzwerk-Timeout hängen.
  if path.startsWith(r"\\"): return true
  if path.len >= 2 and path[1] == ':':
    let root = +$(path[0 .. 1] & "\\")
    return GetDriveTypeW(&root) == DRIVE_REMOTE

proc processName*(target: string): string =
  ## Exe-Dateiname, unter dem das Ziel als Prozess läuft; "" für URIs, Ordner, Dokumente, Unauffindbares.
  var p = resolvePath(target)
  if p.toLowerAscii.endsWith(".lnk"):
    if isRemote(p): return               # die .lnk zu lesen könnte am Netz hängen
    p = lnkTarget(p)
  if p.toLowerAscii.endsWith(".exe"): extractFilename(p) else: ""

proc loadIcon*(target: string, size: int): tuple[size: int, px: seq[uint32]] =
  ## Programm-Icon in etwa `size` px. Leeres Ergebnis, wenn keins gefunden wird (z. B. URIs)
  ## oder das Ziel im Netz liegt: Icons laden im UI-Thread, ein offline Server würde alles einfrieren.
  var path = resolvePath(target)
  if path.len == 0 or isRemote(path): return
  var idx = 0'i32
  if path.toLowerAscii.endsWith(".lnk"):
    let (ip, ii) = resolveLnk(path)
    if ip.len > 0 and isRemote(ip): return          # auch das Shell-Symbol der .lnk würde das Ziel anfassen
    if ip.len > 0 and fileExists(ip): (path, idx) = (ip, ii)
  var h: HICON
  let ext = splitFile(path).ext.toLowerAscii
  if ext in [".exe", ".dll", ".ico", ".icl"]:
    let wp = +$path
    if PrivateExtractIconsW(&wp, idx, size.int32, size.int32, h.addr, nil, 1, 0) != 1: h = 0
  if h == 0:                                        # Fallback: Shell-Symbol (beliebige Dateitypen, .lnk)
    var sfi: SHFILEINFOW
    let wp = +$path
    if SHGetFileInfoW(&wp, 0, sfi.addr, sizeof(sfi).UINT, SHGFI_SYSICONINDEX) != 0:
      var il: ptr IImageList
      var iid = IID_IImageList
      if SUCCEEDED(SHGetImageList(SHIL_EXTRALARGE, iid.addr, cast[ptr pointer](il.addr))):
        discard il.GetIcon(sfi.iIcon, ILD_TRANSPARENT, h.addr)
        discard il.Release()
  if h == 0: return
  result = iconPixels(h)
  DestroyIcon(h)
