## Autostart über HKCU\...\Run: Eintrag `name` = "<Pfad dieser Exe>".
import std/[os, strutils], winim/lean

const RunKey = r"Software\Microsoft\Windows\CurrentVersion\Run"

proc command(): string = "\"" & getAppFilename() & "\""

proc isAutostart*(name: string): bool =
  ## Nur ein Eintrag auf genau diese Exe zählt; ein veralteter Pfad gilt als aus.
  var buf: array[1024, WCHAR]
  var size = DWORD(sizeof(buf))
  if RegGetValueW(HKEY_CURRENT_USER, RunKey, name, RRF_RT_REG_SZ, nil, buf[0].addr, size.addr) != ERROR_SUCCESS:
    return false
  cmpIgnoreCase($cast[LPWSTR](buf[0].addr), command()) == 0

proc setAutostart*(name: string, on: bool): bool =
  ## true bei Erfolg.
  var k: HKEY
  if RegOpenKeyExW(HKEY_CURRENT_USER, RunKey, 0, KEY_SET_VALUE, k.addr) != ERROR_SUCCESS: return false
  defer: RegCloseKey(k)
  if on:
    let v = +$command()
    RegSetValueExW(k, name, 0, REG_SZ, cast[ptr BYTE](&v), DWORD((v.len + 1) * sizeof(WCHAR))) == ERROR_SUCCESS
  else:
    let r = RegDeleteValueW(k, name)
    r == ERROR_SUCCESS or r == ERROR_FILE_NOT_FOUND
