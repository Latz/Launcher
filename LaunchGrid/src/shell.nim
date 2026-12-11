## Windows-Shell-Hilfen ohne Fensterbezug: .lnk auflösen, Pfade suchen, Starten, Autostart.
import winim/lean
import winim/inc/[shellapi, winver]
import std/[os, strutils]
import config, d2d
from ../../core/icon_cache import resolveShortcutOrPath, expandEnv
import ../../core/launch_exec as core_exec

proc coInit*(r: pointer, f: uint32): HRESULT {.stdcall, dynlib: "ole32", importc: "CoInitializeEx".}
proc coCreate*(clsid: ptr GUID, outer: pointer, ctx: uint32, iid: ptr GUID, o: ptr pointer): HRESULT
  {.stdcall, dynlib: "ole32", importc: "CoCreateInstance".}

proc wstr*(b: var array[520, WCHAR]): string = $cast[PWCHAR](addr b[0])

proc exeDescription*(path: string): string =
  ## "Dateibeschreibung" aus der Versions-Ressource (wie im Task-Manager), sonst Produktname; "" wenn keine.
  var n = GetFileVersionInfoSizeW(path, nil)
  if n == 0: return
  var data = newSeq[byte](n)
  if GetFileVersionInfoW(path, 0, n, addr data[0]) == 0: return
  var tr: ptr array[2, uint16]   # erste Sprache/Codepage aus \VarFileInfo\Translation
  var len: UINT
  if VerQueryValueW(addr data[0], r"\VarFileInfo\Translation", cast[ptr LPVOID](addr tr), addr len) == 0 or len < 4: return
  let lang = tr[0].toHex(4) & tr[1].toHex(4)
  for key in ["FileDescription", "ProductName"]:
    var p: PWCHAR
    if VerQueryValueW(addr data[0], r"\StringFileInfo\" & lang & r"\" & key, cast[ptr LPVOID](addr p), addr len) != 0 and len > 1:
      result = strip($p)
      if result.len > 0: return

proc resolveLnk*(lnk: string): Tile =
  ## Ziel, Argumente und Arbeitsverzeichnis einer .lnk (core/icon_cache). path == "" bei Fehler.
  let r = resolveShortcutOrPath(lnk)
  if r.path != expandEnv(lnk): (result.path = r.path; result.args = r.args; result.dir = r.workdir)

proc findOnPath*(p: string): string =
  ## Vollständiger Pfad auch für "notepad.exe" & Co. (PATH/System32); "" wenn nicht gefunden.
  if fileExists(p) or dirExists(p): return p
  let w = newWideCString(p)
  var b: array[520, WCHAR]
  if SearchPathW(nil, cast[LPCWSTR](unsafeAddr w[0]), nil, 520, cast[LPWSTR](addr b[0]), nil) > 0: wstr b else: ""

proc isRemote*(p: string): bool =
  p.startsWith("\\\\") or (p.len >= 3 and p[1] == ':' and GetDriveTypeW(newWideCString(p[0 .. 2])) == DRIVE_REMOTE)

proc shellRun*(verb, path, args, dir: string): bool = core_exec.shellRun(0, verb, path, args, dir)

proc setAutostart*(on: bool) =
  var k: HKEY
  if RegOpenKeyExW(HKEY_CURRENT_USER, "Software\\Microsoft\\Windows\\CurrentVersion\\Run", 0, KEY_SET_VALUE, addr k) != 0: return
  if on:
    let v = newWideCString("\"" & getAppFilename() & "\"")
    discard RegSetValueExW(k, "LaunchGrid", 0, REG_SZ, cast[ptr BYTE](unsafeAddr v[0]), DWORD((v.len + 1) * 2))
  else: discard RegDeleteValueW(k, "LaunchGrid")
  discard RegDeleteValueW(k, "SpatialLauncher")   # Eintrag aus der Zeit vor der Umbenennung
  RegCloseKey(k)
