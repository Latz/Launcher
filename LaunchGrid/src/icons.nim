## Hochauflösende Icons (SHIL_EXTRALARGE) als Direct2D-Bitmaps, gecacht je Pfad.
import winim/lean
import winim/inc/shellapi
import std/[strutils, tables]
import d2d, shell

proc shGetImageList(i: int32, iid: ptr GUID, o: ptr pointer): HRESULT
  {.stdcall, dynlib: "shell32", importc: "SHGetImageList".}

proc iconBitmap(rt: pointer, hic: HICON): pointer

proc loadIcon(rt: pointer, path: string): pointer =
  ## 48x48-Icon (SHIL_EXTRALARGE) -> premultiplied ID2D1Bitmap. nil wenn nichts gefunden.
  var p = path
  if p.toLowerAscii.endsWith(".lnk") and not isRemote(p):
    let r = resolveLnk(p)
    if r.path.len > 0: p = r.path
  let remote = isRemote(p)   # Netzpfade: kein Plattenzugriff beim Start (Icon nach Endung), sonst hängt er bei Offline-Servern
  if not remote:
    p = findOnPath(p)
    if p.len == 0: return nil
  let wp = newWideCString(p)
  var fi: SHFILEINFOW
  if SHGetFileInfoW(cast[LPCWSTR](unsafeAddr wp[0]), DWORD FILE_ATTRIBUTE_NORMAL, addr fi, UINT sizeof(fi),
                    UINT(if remote: SHGFI_SYSICONINDEX or SHGFI_USEFILEATTRIBUTES else: SHGFI_SYSICONINDEX)) == 0: return nil
  var iid = guid(0x46EB5926, 0x582E, 0x4017, [0x9F'u8, 0xDF, 0xE8, 0x99, 0x8D, 0xAA, 0x09, 0x50])  # IID_IImageList
  var il: pointer
  var hic: HICON
  if shGetImageList(2, addr iid, addr il) < 0: return nil
  discard cast[proc(t: pointer, i: int32, f: uint32, h: ptr HICON): HRESULT {.stdcall.}](vt(il, 10))(il, fi.iIcon, 1, addr hic)
  release il
  if hic == 0: return nil
  result = iconBitmap(rt, hic)
  discard DestroyIcon(hic)

proc iconBitmap(rt: pointer, hic: HICON): pointer =
  ## HICON -> premultiplied ID2D1Bitmap (das Icon selbst bleibt beim Aufrufer).
  var ii: ICONINFO
  if GetIconInfo(hic, addr ii) != 0:
    var bm: BITMAP
    discard GetObjectW(ii.hbmColor, int32 sizeof(BITMAP), addr bm)
    let (w, h) = (int bm.bmWidth, int bm.bmHeight)
    if w > 0 and h > 0:
      var bi: BITMAPINFO
      bi.bmiHeader.biSize = DWORD sizeof(BITMAPINFOHEADER)
      bi.bmiHeader.biWidth = LONG w
      bi.bmiHeader.biHeight = LONG(-h)   # top-down
      bi.bmiHeader.biPlanes = 1
      bi.bmiHeader.biBitCount = 32
      var px = newSeq[uint32](w * h)
      let dc = GetDC(0)
      discard GetDIBits(dc, ii.hbmColor, 0, UINT h, addr px[0], addr bi, DIB_RGB_COLORS)
      discard ReleaseDC(0, dc)
      var anyAlpha = false
      for v in px:
        if v shr 24 != 0: (anyAlpha = true; break)
      for v in px.mitems:   # straight -> premultiplied; Icons ohne Alphakanal: voll deckend (shortcut: Maske ignoriert)
        let a = if anyAlpha: v shr 24 else: 255'u32
        v = (a shl 24) or ((((v shr 16) and 255) * a div 255) shl 16) or
            ((((v shr 8) and 255) * a div 255) shl 8) or ((v and 255) * a div 255)
      var bp = BmpProps(fmt: 87, alpha: 1, dx: 96, dy: 96)   # B8G8R8A8_UNORM, premultiplied
      discard cast[proc(t: pointer, s: SizeU, d: pointer, pitch: uint32, p: ptr BmpProps, o: ptr pointer): HRESULT {.stdcall.}](
        vt(rt, 4))(rt, SizeU(w: uint32 w, h: uint32 h), addr px[0], uint32(w * 4), addr bp, addr result)
    discard DeleteObject(ii.hbmColor); discard DeleteObject(ii.hbmMask)

var iconCache*: Table[string, pointer]   # Pfad -> ID2D1Bitmap (nil = kein Icon)

proc clearIcons*() =
  for v in iconCache.mvalues: release v
  iconCache.clear()

proc getIcon*(rt: pointer, path: string): pointer =
  if path.len == 0 or rt == nil: return nil
  if path notin iconCache: iconCache[path] = loadIcon(rt, path)
  iconCache[path]

proc getShield*(rt: pointer): pointer =
  ## UAC-Schild (System-Icon, geteilt: nicht freigeben) für Admin-Kacheln.
  const key = "\0shield"   # kann kein Dateipfad sein
  if rt == nil: return nil
  if key notin iconCache: iconCache[key] = iconBitmap(rt, LoadIconW(0, IDI_SHIELD))
  iconCache[key]
