## .lnk-Auflösung, Icon-Extraktion (HICON -> WIC -> BGRA) und ID2D1Bitmap-Cache.
## Pixel und aufgelöste Ziele überleben D2DERR_RECREATE_TARGET; nur die GPU-/RT-gebundenen Bitmaps werden neu gebaut.
import std/[os, tables, strutils]
import winim/lean, winim/inc/shellapi
import d2d_gfx

type
  ResolvedTarget* = object
    path*, args*, workdir*: string

  Pixels* = tuple[w, h: int, px: seq[byte]]

  IconCache* = object
    wic: ptr IWICImagingFactory
    targets: Table[string, ResolvedTarget]
    pixels: Table[string, Pixels]            ## w == 0: Extraktion fehlgeschlagen (nicht erneut versuchen)
    bitmaps: Table[string, ptr ID2D1Bitmap]

type Vtbl = ptr UncheckedArray[pointer]
template vt(o: pointer, i: int, T: typedesc): untyped = cast[T](cast[ptr Vtbl](o)[][i])

proc CoCreateInstance(clsid: ptr GUID, outer: pointer, ctx: DWORD, iid: ptr GUID, o: ptr pointer): HRESULT
  {.stdcall, dynlib: "ole32", importc.}
proc SHCreateItemFromParsingName(p: ptr WCHAR, pbc: pointer, riid: ptr GUID, o: ptr pointer): HRESULT
  {.stdcall, dynlib: "shell32", importc.}
proc SHGetImageList(list: int32, riid: ptr GUID, ppv: ptr pointer): HRESULT {.stdcall, dynlib: "shell32", importc.}

proc wbufToStr(buf: openArray[WCHAR]): string =
  var n = 0
  while n < buf.len and buf[n] != 0: inc n
  if n == 0: return
  let len = WideCharToMultiByte(CP_UTF8, 0, buf[0].unsafeAddr, n.int32, nil, 0, nil, nil)
  result = newString(len)
  discard WideCharToMultiByte(CP_UTF8, 0, buf[0].unsafeAddr, n.int32, result[0].addr, len, nil, nil)

proc expandEnv*(s: string): string =
  if s.len == 0: return s
  var buf: array[2048, WCHAR]
  let n = ExpandEnvironmentStringsW(+$s, buf[0].addr, buf.len.DWORD)
  if n == 0 or n > buf.len.DWORD: s else: wbufToStr(buf)

proc resolveShortcutOrPath*(rawTarget: string): ResolvedTarget =
  ## .lnk -> Ziel/Argumente/Arbeitsordner (IShellLinkW + IPersistFile); alles andere (Pfad, URL, Protokoll) unverändert.
  ## Nicht auflösbare .lnk (z. B. UWP) bleiben als Pfad erhalten; ShellExecute öffnet sie selbst.
  let raw = expandEnv(rawTarget)
  result.path = raw
  if raw.splitFile.ext.toLowerAscii != ".lnk": return
  var clsid = DEFINE_GUID("00021401-0000-0000-c000-000000000046")
  var iidLink = DEFINE_GUID("000214f9-0000-0000-c000-000000000046")
  var iidFile = DEFINE_GUID("0000010b-0000-0000-c000-000000000046")
  var link, file: pointer
  if FAILED(CoCreateInstance(clsid.addr, nil, 1, iidLink.addr, link.addr)): return
  defer: discard vt(link, 2, proc(t: pointer): ULONG {.stdcall.})(link)
  if FAILED(vt(link, 0, proc(t: pointer, i: ptr GUID, o: ptr pointer): HRESULT {.stdcall.})(link, iidFile.addr, file.addr)): return
  defer: discard vt(file, 2, proc(t: pointer): ULONG {.stdcall.})(file)
  let wp = +$raw
  if FAILED(vt(file, 5, proc(t: pointer, p: ptr WCHAR, mode: DWORD): HRESULT {.stdcall.})(file, &wp, 0)): return
  var buf: array[MAX_PATH * 2, WCHAR]
  if SUCCEEDED(vt(link, 3, proc(t: pointer, p: ptr WCHAR, n: int32, fd: pointer, f: DWORD): HRESULT {.stdcall.})(
      link, buf[0].addr, buf.len.int32, nil, 0)):
    let t = wbufToStr(buf)
    if t.len > 0: result.path = t
  zeroMem(buf[0].addr, sizeof(buf))
  if SUCCEEDED(vt(link, 10, proc(t: pointer, p: ptr WCHAR, n: int32): HRESULT {.stdcall.})(link, buf[0].addr, buf.len.int32)):
    result.args = wbufToStr(buf)
  zeroMem(buf[0].addr, sizeof(buf))
  if SUCCEEDED(vt(link, 8, proc(t: pointer, p: ptr WCHAR, n: int32): HRESULT {.stdcall.})(link, buf[0].addr, buf.len.int32)):
    result.workdir = wbufToStr(buf)

# --- Icons --------------------------------------------------------------------

proc iconHandle(target: string): HICON =
  ## Jumbo-Icon (256 px) aus der System-Imageliste, sonst das normale große Icon. 0 bei Fehler.
  let t = expandEnv(target)
  let exists = fileExists(t) or dirExists(t)
  let useAttr = if exists: 0 else: SHGFI_USEFILEATTRIBUTES   # Protokolle/PATH-Namen: nur Dateityp-Icon
  var sfi: SHFILEINFOW
  if SHGetFileInfoW(+$t, FILE_ATTRIBUTE_NORMAL, sfi.addr, sizeof(sfi).UINT, (SHGFI_SYSICONINDEX or useAttr).UINT) != 0:
    var iid = DEFINE_GUID("46eb5926-582e-4017-9fdf-e8998daa0950")   # IImageList
    var il: pointer
    if SUCCEEDED(SHGetImageList(4, iid.addr, il.addr)):             # 4 = SHIL_JUMBO
      discard vt(il, 10, proc(t: pointer, i: int32, f: UINT, o: ptr HICON): HRESULT {.stdcall.})(il, sfi.iIcon, 1, result.addr)
      discard vt(il, 2, proc(t: pointer): ULONG {.stdcall.})(il)
    if result != 0: return
  var s2: SHFILEINFOW
  if SHGetFileInfoW(+$t, FILE_ATTRIBUTE_NORMAL, s2.addr, sizeof(s2).UINT,
                    (SHGFI_ICON or SHGFI_LARGEICON or useAttr).UINT) != 0:
    result = s2.hIcon

# --- Cache --------------------------------------------------------------------

proc initIconCache*(): IconCache =
  initCom()
  result.wic = createWicFactory()

proc resolve*(c: var IconCache, raw: string): ResolvedTarget =
  if raw notin c.targets: c.targets[raw] = resolveShortcutOrPath(raw)
  c.targets[raw]

proc invalidateBitmaps*(c: var IconCache) =
  ## Nach D2DERR_RECREATE_TARGET (oder vor Zerstören des Render Targets): Bitmaps freigeben, Rest behalten.
  for b in c.bitmaps.mvalues: release(b)
  c.bitmaps.clear()

proc onEndDraw*(c: var IconCache, hr: HRESULT): bool =
  ## true, wenn das Render Target neu erstellt werden muss; die Bitmaps sind dann bereits freigegeben.
  result = hr == D2DERR_RECREATE_TARGET
  if result: c.invalidateBitmaps()

proc shellItemPixels(c: IconCache, target: string): Pixels =
  ## Icon eines Shell-Elements ("ms-settings:" u. ä.), das keine Datei ist (IShellItemImageFactory).
  var iid = DEFINE_GUID("bcc18b79-ba16-442f-80c4-8a59c30c463b")   # IShellItemImageFactory
  var f: pointer
  let w = +$target
  if FAILED(SHCreateItemFromParsingName(&w, nil, iid.addr, f.addr)): return
  defer: discard vt(f, 2, proc(t: pointer): ULONG {.stdcall.})(f)
  var hb: HBITMAP
  let size = 96'i64 or (96'i64 shl 32)                              # SIZE{96, 96} als 8-Byte-Struktur
  if SUCCEEDED(vt(f, 3, proc(t: pointer, sz: int64, flags: uint32, o: ptr HBITMAP): HRESULT {.stdcall.})(f, size, 4, hb.addr)) and hb != 0:
    result = hbitmapToBgra(c.wic, hb)   # 4 = SIIGBF_ICONONLY
    DeleteObject(hb)

proc pixels*(c: var IconCache, raw: string): Pixels =
  ## BGRA-Pixel (vormultipliziert, 96x96) des Ziel-Icons, gecacht; w == 0 bei Fehler.
  if raw notin c.pixels:
    var p: Pixels
    let t = expandEnv(raw)
    if not (fileExists(t) or dirExists(t)) and t.find(':') >= 2:   # Protokoll wie "ms-settings:"
      p = c.shellItemPixels(t)
    if p.w == 0:
      let ic = iconHandle(raw)
      if ic != 0:
        p = hiconToBgra(c.wic, ic)
        DestroyIcon(ic)
    c.pixels[raw] = p
  c.pixels[raw]

proc bitmap*(c: var IconCache, rt: ptr ID2D1HwndRenderTarget, raw: string): ptr ID2D1Bitmap =
  ## Gecachte Bitmap für das Ziel; nil, wenn kein Icon extrahiert werden konnte.
  if raw in c.bitmaps: return c.bitmaps[raw]
  let p = c.pixels(raw)
  if p.w == 0: return nil
  try: result = createBitmap(rt, p.w, p.h, p.px[0].unsafeAddr)
  except OSError: result = nil
  c.bitmaps[raw] = result

proc clear*(c: var IconCache) =
  ## Alles verwerfen (neue Konfiguration).
  c.invalidateBitmaps()
  c.targets.clear()
  c.pixels.clear()

proc close*(c: var IconCache) =
  c.invalidateBitmaps()
  release(c.wic)
