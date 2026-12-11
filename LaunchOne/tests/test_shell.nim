## Pfad-, Verknüpfungs- und Icon-Auflösung gegen echte Windows-Dateien.
import std/[unittest, os, strutils]
import winim/lean, winim/inc/[shellapi, objbase]
import ../src/shell

proc premultiplied(px: seq[uint32]): bool =
  for p in px:
    let a = p shr 24
    if ((p shr 16) and 0xFF) > a or ((p shr 8) and 0xFF) > a or (p and 0xFF) > a: return false
  true

proc makeLnk(lnk, target: string) =
  var link: ptr IShellLinkW
  var clsid = CLSID_ShellLink
  var iid = IID_IShellLinkW
  doAssert SUCCEEDED(CoCreateInstance(clsid.addr, nil, CLSCTX_INPROC_SERVER, iid.addr, cast[ptr LPVOID](link.addr)))
  defer: discard link.Release()
  let t = +$target
  doAssert SUCCEEDED(link.SetPath(&t))
  var pf: ptr IPersistFile
  var iidPf = IID_IPersistFile
  doAssert SUCCEEDED(link.QueryInterface(iidPf.addr, cast[ptr pointer](pf.addr)))
  defer: discard pf.Release()
  let p = +$lnk
  doAssert SUCCEEDED(pf.Save(&p, TRUE))

discard CoInitializeEx(nil, COINIT_APARTMENTTHREADED)
let sys = getEnv("SystemRoot") / "System32"

suite "shell":
  test "expandEnv":
    putEnv("LAUNCHONE_TEST", "C:\\x")
    check expandEnv("%LAUNCHONE_TEST%\\a.exe") == "C:\\x\\a.exe"
    check expandEnv("%GIBT_ES_NICHT_123%\\a") == "%GIBT_ES_NICHT_123%\\a"
    check expandEnv("100%") == "100%"
    check expandEnv("%%") == "%%"
    check expandEnv("a%LAUNCHONE_TEST%b%LAUNCHONE_TEST%") == "aC:\\xbC:\\x"

  test "resolvePath":
    check resolvePath("cmd.exe").toLowerAscii == (sys / "cmd.exe").toLowerAscii
    check resolvePath("cmd").toLowerAscii == (sys / "cmd.exe").toLowerAscii      # .exe wird ergänzt
    check resolvePath("%SystemRoot%\\System32\\cmd.exe").toLowerAscii == (sys / "cmd.exe").toLowerAscii
    check resolvePath("\"C:\\Pfad mit Leerzeichen\\x.exe\"") == "C:\\Pfad mit Leerzeichen\\x.exe"
    check resolvePath("ms-settings:") == ""
    check resolvePath("gibt_es_sicher_nicht_4711.exe") == ""

  test "Icon einer Exe: Größe und vormultipliziertes Alpha":
    let (n, px) = loadIcon("cmd.exe", 48)
    check n == 48
    check px.len == n * n
    check premultiplied(px)
    var opaque = 0
    for p in px:
      if (p shr 24) == 255: inc opaque
    check opaque > 0 and opaque < px.len          # Icon hat sichtbare und transparente Pixel

  test "Icon über Verknüpfung (.lnk)":
    let dir = getTempDir() / "launchone_lnk_" & $getCurrentProcessId()
    createDir(dir)
    defer: removeDir(dir)
    let lnk = dir / "Rechner.lnk"
    makeLnk(lnk, sys / "cmd.exe")
    let (n, px) = loadIcon(lnk, 32)
    check n > 0 and px.len == n * n
    check premultiplied(px)
    check processName(lnk).toLowerAscii == "cmd.exe"            # Prozessname über das Ziel der Verknüpfung

  test "kein Icon für URIs und Unauffindbares":
    check loadIcon("ms-settings:", 48).px.len == 0
    check loadIcon("gibt_es_sicher_nicht_4711.exe", 48).px.len == 0

  test "Netzpfade werden erkannt und bekommen kein Icon":
    check isRemote(r"\\server\share\app.exe")
    check not isRemote(r"C:\Windows\notepad.exe")
    check not isRemote("notepad.exe")
    check loadIcon(r"\\server-gibt-es-nicht-4711\share\app.exe", 48).px.len == 0   # sofort, ohne Netz-Timeout

  test "processName: Exe-Name für Focus-or-Launch":
    check processName("notepad.exe").toLowerAscii == "notepad.exe"
    check processName("notepad").toLowerAscii == "notepad.exe"              # Suchpfad ergänzt .exe
    check processName(r"%WINDIR%\System32\cmd.exe").toLowerAscii == "cmd.exe"
    check processName("ms-settings:") == ""
    check processName(getTempDir()) == ""                                    # Ordner
    check processName(r"\\server-gibt-es-nicht-4711\s\app.lnk") == ""       # Netz-.lnk wird nicht gelesen

  test "wbufToStr stoppt an der Null":
    var buf: array[8, WCHAR]
    for i, c in "ab": buf[i] = WCHAR(c)
    check wbufToStr(buf) == "ab"
    check wbufToStr(buf[0 .. 1]) == "ab"            # ohne Null-Terminator
