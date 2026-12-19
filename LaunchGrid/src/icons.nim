## High-resolution icons (SHIL_EXTRALARGE) as Direct2D bitmaps, cached per path.
import winim/lean
import winim/inc/shellapi
import std/[strutils, tables]
import d2d, shell, theme
from layout import tintPixel

proc shGetImageList(listIndex: int32, iid: ptr GUID, output: ptr pointer): HRESULT
  {.stdcall, dynlib: "shell32", importc: "SHGetImageList".}

proc iconBitmap(renderTarget: pointer, iconHandle: HICON, inverse = false): pointer

proc loadIcon(renderTarget: pointer, path: string, inverse: bool): pointer =
  ## 48x48 icon (SHIL_EXTRALARGE) -> premultiplied ID2D1Bitmap. nil if nothing was found.
  var targetPath = path
  if targetPath.toLowerAscii.endsWith(".lnk") and not isRemote(targetPath):
    let resolved = resolveLnk(targetPath)
    if resolved.path.len > 0: targetPath = resolved.path
  let remote = isRemote(targetPath)   # network paths: no disk access at startup (icon by extension), otherwise it hangs on offline servers
  if not remote:
    targetPath = findOnPath(targetPath)
    if targetPath.len == 0: return nil
  let widePath = newWideCString(targetPath)
  var fileInfo: SHFILEINFOW
  if SHGetFileInfoW(cast[LPCWSTR](unsafeAddr widePath[0]), DWORD FILE_ATTRIBUTE_NORMAL, addr fileInfo, UINT sizeof(fileInfo),
                    UINT(if remote: SHGFI_SYSICONINDEX or SHGFI_USEFILEATTRIBUTES else: SHGFI_SYSICONINDEX)) == 0: return nil
  var iid = guid(0x46EB5926, 0x582E, 0x4017, [0x9F'u8, 0xDF, 0xE8, 0x99, 0x8D, 0xAA, 0x09, 0x50])  # IID_IImageList
  var imageList: pointer
  var iconHandle: HICON
  if shGetImageList(2, addr iid, addr imageList) < 0: return nil
  discard cast[proc(self: pointer, index: int32, flags: uint32, output: ptr HICON): HRESULT {.stdcall.}](vt(imageList, 10))(imageList, fileInfo.iIcon, 1, addr iconHandle)
  release imageList
  if iconHandle == 0: return nil
  result = iconBitmap(renderTarget, iconHandle, inverse)
  discard DestroyIcon(iconHandle)

proc iconBitmap(renderTarget: pointer, iconHandle: HICON, inverse = false): pointer =
  ## HICON -> premultiplied ID2D1Bitmap (the caller keeps the icon itself), tinted if the skin asks for it.
  var iconInfo: ICONINFO
  if GetIconInfo(iconHandle, addr iconInfo) != 0:
    var bitmapInfoHeader: BITMAP
    discard GetObjectW(iconInfo.hbmColor, int32 sizeof(BITMAP), addr bitmapInfoHeader)
    let (width, height) = (int bitmapInfoHeader.bmWidth, int bitmapInfoHeader.bmHeight)
    if width > 0 and height > 0:
      var bitmapInfo: BITMAPINFO
      bitmapInfo.bmiHeader.biSize = DWORD sizeof(BITMAPINFOHEADER)
      bitmapInfo.bmiHeader.biWidth = LONG width
      bitmapInfo.bmiHeader.biHeight = LONG(-height)   # top-down
      bitmapInfo.bmiHeader.biPlanes = 1
      bitmapInfo.bmiHeader.biBitCount = 32
      var pixels = newSeq[uint32](width * height)
      let deviceContext = GetDC(0)
      discard GetDIBits(deviceContext, iconInfo.hbmColor, 0, UINT height, addr pixels[0], addr bitmapInfo, DIB_RGB_COLORS)
      discard ReleaseDC(0, deviceContext)
      var anyAlpha = false
      for pixel in pixels:
        if pixel shr 24 != 0: (anyAlpha = true; break)
      for pixel in pixels.mitems:   # straight -> premultiplied; Icons ohne Alphakanal: voll deckend (shortcut: Maske ignoriert)
        let alpha = if anyAlpha: pixel shr 24 else: 255'u32
        if look.iconTint != 0: pixel = tintPixel(pixel, int look.iconTint, int look.onTile, inverse)
        pixel = (alpha shl 24) or ((((pixel shr 16) and 255) * alpha div 255) shl 16) or
            ((((pixel shr 8) and 255) * alpha div 255) shl 8) or ((pixel and 255) * alpha div 255)
      var bitmapProperties = BmpProps(fmt: 87, alpha: 1, dx: 96, dy: 96)   # B8G8R8A8_UNORM, premultiplied
      discard cast[proc(self: pointer, size: SizeU, data: pointer, pitch: uint32, properties: ptr BmpProps, output: ptr pointer): HRESULT {.stdcall.}](
        vt(renderTarget, 4))(renderTarget, SizeU(w: uint32 width, h: uint32 height), addr pixels[0], uint32(width * 4), addr bitmapProperties, addr result)
    discard DeleteObject(iconInfo.hbmColor); discard DeleteObject(iconInfo.hbmMask)

var iconCache*: Table[string, pointer]   # path -> ID2D1Bitmap (nil = no icon)

proc clearIcons*() =
  for cachedBitmap in iconCache.mvalues: release cachedBitmap
  iconCache.clear()

proc getIcon*(renderTarget: pointer, path: string, inverse = false): pointer =
  ## inverse: dark variant for a light background (monochrome icons only).
  if path.len == 0 or renderTarget == nil: return nil
  let key = if inverse: path & "\0inv" else: path
  if key notin iconCache: iconCache[key] = loadIcon(renderTarget, path, inverse)
  iconCache[key]

proc getShield*(renderTarget: pointer): pointer =
  ## UAC shield (system icon, shared: do not release) for admin tiles.
  const key = "\0shield"   # cannot be a file path
  if renderTarget == nil: return nil
  if key notin iconCache: iconCache[key] = iconBitmap(renderTarget, LoadIconW(0, IDI_SHIELD))
  iconCache[key]
