## Windows-Shell-Hilfen ohne Fensterbezug: .lnk auflösen, Pfade suchen, Starten, Autostart.
import winim/lean
import winim/inc/shellapi
import std/[os, strutils]
import config, d2d

proc coInit*(r: pointer, f: uint32): HRESULT {.stdcall, dynlib: "ole32", importc: "CoInitializeEx".}
proc coCreate*(clsid: ptr GUID, outer: pointer, ctx: uint32, iid: ptr GUID, o: ptr pointer): HRESULT
  {.stdcall, dynlib: "ole32", importc: "CoCreateInstance".}

proc wstr*(b: var array[520, WCHAR]): string = $cast[PWCHAR](addr b[0])

proc resolveLnk*(lnk: string): Tile =
  ## Ziel, Argumente und Arbeitsverzeichnis einer .lnk (IShellLinkW + IPersistFile). path == "" bei Fehler.
  let z = [0xC0'u8, 0, 0, 0, 0, 0, 0, 0x46]
  var cls = guid(0x00021401, 0, 0, z)    # CLSID_ShellLink
  var iSl = guid(0x000214F9, 0, 0, z)    # IID_IShellLinkW
  var iPf = guid(0x0000010b, 0, 0, z)    # IID_IPersistFile
  var sl, pf: pointer
  if coCreate(addr cls, nil, 1, addr iSl, addr sl) < 0: return
  if cast[proc(t: pointer, i: ptr GUID, o: ptr pointer): HRESULT {.stdcall.}](vt(sl, 0))(sl, addr iPf, addr pf) >= 0:
    let w = newWideCString(lnk)
    if cast[proc(t: pointer, f: pointer, m: uint32): HRESULT {.stdcall.}](vt(pf, 5))(pf, unsafeAddr w[0], 0) >= 0:
      var a, b, c: array[520, WCHAR]
      type Get = proc(t: pointer, s: pointer, n: int32): HRESULT {.stdcall.}
      if cast[proc(t: pointer, s: pointer, n: int32, fd: pointer, fl: uint32): HRESULT {.stdcall.}](vt(sl, 3))(sl, addr a, 520, nil, 0) >= 0:
        result.path = wstr a
      discard cast[Get](vt(sl, 10))(sl, addr b, 520)   # GetArguments
      discard cast[Get](vt(sl, 8))(sl, addr c, 520)    # GetWorkingDirectory
      result.args = wstr b; result.dir = wstr c
  release pf; release sl

proc findOnPath*(p: string): string =
  ## Vollständiger Pfad auch für "notepad.exe" & Co. (PATH/System32); "" wenn nicht gefunden.
  if fileExists(p) or dirExists(p): return p
  let w = newWideCString(p)
  var b: array[520, WCHAR]
  if SearchPathW(nil, cast[LPCWSTR](unsafeAddr w[0]), nil, 520, cast[LPWSTR](addr b[0]), nil) > 0: wstr b else: ""

proc isRemote*(p: string): bool =
  p.startsWith("\\\\") or (p.len >= 3 and p[1] == ':' and GetDriveTypeW(newWideCString(p[0 .. 2])) == DRIVE_REMOTE)

proc shellRun*(verb, path, args, dir: string): bool =
  # explizite Wide-Strings statt winim-Konverter (Zeiger müssen den Aufruf überleben); leer -> nil
  let wv = newWideCString(verb)
  let wpth = newWideCString(path)
  let wa = newWideCString(args)
  let wd = newWideCString(dir)
  template p(w: WideCString, s: string): LPCWSTR = (if s.len > 0: cast[LPCWSTR](unsafeAddr w[0]) else: nil)
  cast[int](ShellExecuteW(0, p(wv, verb), p(wpth, path), p(wa, args), p(wd, dir), SW_SHOWNORMAL)) > 32

proc setAutostart*(on: bool) =
  var k: HKEY
  if RegOpenKeyExW(HKEY_CURRENT_USER, "Software\\Microsoft\\Windows\\CurrentVersion\\Run", 0, KEY_SET_VALUE, addr k) != 0: return
  if on:
    let v = newWideCString("\"" & getAppFilename() & "\"")
    discard RegSetValueExW(k, "LaunchGrid", 0, REG_SZ, cast[ptr BYTE](unsafeAddr v[0]), DWORD((v.len + 1) * 2))
  else: discard RegDeleteValueW(k, "LaunchGrid")
  discard RegDeleteValueW(k, "SpatialLauncher")   # Eintrag aus der Zeit vor der Umbenennung
  RegCloseKey(k)
