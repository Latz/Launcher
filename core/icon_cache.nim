## .lnk resolution, icon extraction (HICON -> WIC -> BGRA) and the ID2D1Bitmap cache.
## Pixels and resolved targets survive D2DERR_RECREATE_TARGET; only the GPU/RT-bound bitmaps are rebuilt.
import std/[os, tables, strutils]
import winim/lean, winim/inc/shellapi
import d2d_gfx
from skin_util import tintPremultiplied

type
  ResolvedTarget* = object
    path*, args*, workdir*: string

  Pixels* = tuple[width, height: int, bgra: seq[byte]]

  IconCache* = object
    tint*, tintDark*: int                    ## einfarbige Icons (Skin); tint 0 = Originalfarben. Danach invalidateBitmaps
    wic: ptr IWICImagingFactory
    targets: Table[string, ResolvedTarget]
    pixels: Table[string, Pixels]            ## width == 0: extraction failed (do not try again)
    bitmaps: Table[string, ptr ID2D1Bitmap]

type Vtbl = ptr UncheckedArray[pointer]
template vt(comObject: pointer, methodIndex: int, T: typedesc): untyped = cast[T](cast[ptr Vtbl](comObject)[][methodIndex])

proc CoCreateInstance(clsid: ptr GUID, outer: pointer, context: DWORD, iid: ptr GUID, output: ptr pointer): HRESULT
  {.stdcall, dynlib: "ole32", importc.}
proc SHCreateItemFromParsingName(name: ptr WCHAR, pbc: pointer, riid: ptr GUID, output: ptr pointer): HRESULT
  {.stdcall, dynlib: "shell32", importc.}
proc SHGetImageList(list: int32, riid: ptr GUID, ppv: ptr pointer): HRESULT {.stdcall, dynlib: "shell32", importc.}

proc wbufToStr(buf: openArray[WCHAR]): string =
  var length = 0
  while length < buf.len and buf[length] != 0: inc length
  if length == 0: return
  let len = WideCharToMultiByte(CP_UTF8, 0, buf[0].unsafeAddr, length.int32, nil, 0, nil, nil)
  result = newString(len)
  discard WideCharToMultiByte(CP_UTF8, 0, buf[0].unsafeAddr, length.int32, result[0].addr, len, nil, nil)

proc expandEnv*(text: string): string =
  if text.len == 0: return text
  var buf: array[2048, WCHAR]
  let expandedLength = ExpandEnvironmentStringsW(+$text, buf[0].addr, buf.len.DWORD)
  if expandedLength == 0 or expandedLength > buf.len.DWORD: text else: wbufToStr(buf)

proc resolveShortcutOrPath*(rawTarget: string): ResolvedTarget =
  ## .lnk -> target/arguments/working directory (IShellLinkW + IPersistFile); everything else (path, URL, protocol) unchanged.
  ## Unresolvable .lnk files (e.g. UWP) stay as a path; ShellExecute opens them itself.
  let raw = expandEnv(rawTarget)
  result.path = raw
  if raw.splitFile.ext.toLowerAscii != ".lnk": return
  var clsid = DEFINE_GUID("00021401-0000-0000-c000-000000000046")
  var iidLink = DEFINE_GUID("000214f9-0000-0000-c000-000000000046")
  var iidFile = DEFINE_GUID("0000010b-0000-0000-c000-000000000046")
  var link, file: pointer
  if FAILED(CoCreateInstance(clsid.addr, nil, 1, iidLink.addr, link.addr)): return
  defer: discard vt(link, 2, proc(self: pointer): ULONG {.stdcall.})(link)
  if FAILED(vt(link, 0, proc(self: pointer, interfaceId: ptr GUID, output: ptr pointer): HRESULT {.stdcall.})(link, iidFile.addr, file.addr)): return
  defer: discard vt(file, 2, proc(self: pointer): ULONG {.stdcall.})(file)
  let wp = +$raw
  if FAILED(vt(file, 5, proc(self: pointer, buffer: ptr WCHAR, mode: DWORD): HRESULT {.stdcall.})(file, &wp, 0)): return
  var buf: array[MAX_PATH * 2, WCHAR]
  if SUCCEEDED(vt(link, 3, proc(self: pointer, buffer: ptr WCHAR, bufferLength: int32, findData: pointer, flags: DWORD): HRESULT {.stdcall.})(
      link, buf[0].addr, buf.len.int32, nil, 0)):
    let t = wbufToStr(buf)
    if t.len > 0: result.path = t
  zeroMem(buf[0].addr, sizeof(buf))
  if SUCCEEDED(vt(link, 10, proc(self: pointer, buffer: ptr WCHAR, bufferLength: int32): HRESULT {.stdcall.})(link, buf[0].addr, buf.len.int32)):
    result.args = wbufToStr(buf)
  zeroMem(buf[0].addr, sizeof(buf))
  if SUCCEEDED(vt(link, 8, proc(self: pointer, buffer: ptr WCHAR, bufferLength: int32): HRESULT {.stdcall.})(link, buf[0].addr, buf.len.int32)):
    result.workdir = wbufToStr(buf)

# --- Icons --------------------------------------------------------------------

proc iconHandle(target: string): HICON =
  ## Jumbo icon (256 px) from the system image list, otherwise the normal large icon. 0 on failure.
  let expandedTarget = expandEnv(target)
  let exists = fileExists(expandedTarget) or dirExists(expandedTarget)
  let useAttr = if exists: 0 else: SHGFI_USEFILEATTRIBUTES   # protocols/PATH names: file-type icon only
  var fileInfo: SHFILEINFOW
  if SHGetFileInfoW(+$expandedTarget, FILE_ATTRIBUTE_NORMAL, fileInfo.addr, sizeof(fileInfo).UINT, (SHGFI_SYSICONINDEX or useAttr).UINT) != 0:
    var imageListIid = DEFINE_GUID("46eb5926-582e-4017-9fdf-e8998daa0950")   # IImageList
    var imageList: pointer
    if SUCCEEDED(SHGetImageList(4, imageListIid.addr, imageList.addr)):             # 4 = SHIL_JUMBO
      discard vt(imageList, 10, proc(self: pointer, index: int32, flags: UINT, output: ptr HICON): HRESULT {.stdcall.})(imageList, fileInfo.iIcon, 1, result.addr)
      discard vt(imageList, 2, proc(self: pointer): ULONG {.stdcall.})(imageList)
    if result != 0: return
  var largeIconInfo: SHFILEINFOW
  if SHGetFileInfoW(+$expandedTarget, FILE_ATTRIBUTE_NORMAL, largeIconInfo.addr, sizeof(largeIconInfo).UINT,
                    (SHGFI_ICON or SHGFI_LARGEICON or useAttr).UINT) != 0:
    result = largeIconInfo.hIcon

# --- Cache --------------------------------------------------------------------

proc initIconCache*(): IconCache =
  initCom()
  result.wic = createWicFactory()

proc resolve*(cache: var IconCache, raw: string): ResolvedTarget =
  if raw notin cache.targets: cache.targets[raw] = resolveShortcutOrPath(raw)
  cache.targets[raw]

proc invalidateBitmaps*(cache: var IconCache) =
  ## After D2DERR_RECREATE_TARGET (or before destroying the render target): release the bitmaps, keep the rest.
  for bitmap in cache.bitmaps.mvalues: release(bitmap)
  cache.bitmaps.clear()

proc onEndDraw*(cache: var IconCache, hr: HRESULT): bool =
  ## true if the render target has to be recreated; the bitmaps have already been released then.
  result = hr == D2DERR_RECREATE_TARGET
  if result: cache.invalidateBitmaps()

proc shellItemPixels(cache: IconCache, target: string): Pixels =
  ## Icon of a shell item ("ms-settings:" and similar) that is not a file (IShellItemImageFactory).
  var iid = DEFINE_GUID("bcc18b79-ba16-442f-80c4-8a59c30c463b")   # IShellItemImageFactory
  var imageFactory: pointer
  let wideTarget = +$target
  if FAILED(SHCreateItemFromParsingName(&wideTarget, nil, iid.addr, imageFactory.addr)): return
  defer: discard vt(imageFactory, 2, proc(self: pointer): ULONG {.stdcall.})(imageFactory)
  var bitmapHandle: HBITMAP
  let size = 96'i64 or (96'i64 shl 32)                              # SIZE{96, 96} as an 8-byte structure
  if SUCCEEDED(vt(imageFactory, 3, proc(self: pointer, size: int64, flags: uint32, output: ptr HBITMAP): HRESULT {.stdcall.})(imageFactory, size, 4, bitmapHandle.addr)) and bitmapHandle != 0:
    result = hbitmapToBgra(cache.wic, bitmapHandle)   # 4 = SIIGBF_ICONONLY
    DeleteObject(bitmapHandle)

proc pixels*(cache: var IconCache, raw: string): Pixels =
  ## BGRA pixels (premultiplied, 96x96) of the target's icon, cached; width == 0 on failure.
  if raw notin cache.pixels:
    var iconPixels: Pixels
    let expandedTarget = expandEnv(raw)
    if not (fileExists(expandedTarget) or dirExists(expandedTarget)) and expandedTarget.find(':') >= 2:   # Protokoll wie "ms-settings:"
      iconPixels = cache.shellItemPixels(expandedTarget)
    if iconPixels.width == 0:
      let iconHandleValue = iconHandle(raw)
      if iconHandleValue != 0:
        iconPixels = hiconToBgra(cache.wic, iconHandleValue)
        DestroyIcon(iconHandleValue)
    cache.pixels[raw] = iconPixels
  cache.pixels[raw]

proc bitmap*(c: var IconCache, renderTarget: ptr ID2D1HwndRenderTarget, raw: string, inverse = false): ptr ID2D1Bitmap =
  ## Cached bitmap for the target; nil if no icon could be extracted.
  ## inverse: dark variant for a light background (only with `tint`).
  let key = if inverse: raw & "\0inv" else: raw
  if key in c.bitmaps: return c.bitmaps[key]
  var iconPixels = c.pixels(raw)
  if iconPixels.width == 0: return nil
  if c.tint != 0:
    let pixelData = cast[ptr UncheckedArray[uint32]](iconPixels.bgra[0].addr)
    for pixelIndex in 0 ..< iconPixels.bgra.len div 4: pixelData[pixelIndex] = tintPremultiplied(pixelData[pixelIndex], c.tint, c.tintDark, inverse)
  try: result = createBitmap(renderTarget, iconPixels.width, iconPixels.height, iconPixels.bgra[0].unsafeAddr)
  except OSError: result = nil
  c.bitmaps[key] = result

proc clear*(cache: var IconCache) =
  ## Alles verwerfen (neue Konfiguration).
  cache.invalidateBitmaps()
  cache.targets.clear()
  cache.pixels.clear()

proc close*(cache: var IconCache) =
  cache.invalidateBitmaps()
  release(cache.wic)
