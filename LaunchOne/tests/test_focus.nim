## Fenstersuche und Aktivierung an echten Fenstern dieses Testprozesses.
import std/[unittest, os, strutils]
import winim/lean
import ../../core/focus

let me = extractFilename(getAppFilename())   # Exe-Name dieses Tests

proc makeWindow(title: string, exStyle: DWORD = 0, owner: HWND = 0): HWND =
  var wc = WNDCLASSEXW(cbSize: sizeof(WNDCLASSEXW).UINT, lpfnWndProc: DefWindowProcW,
                       hInstance: GetModuleHandleW(nil), lpszClassName: "LaunchOneFocusTest")
  RegisterClassExW(wc.addr)   # zweiter Aufruf scheitert harmlos: Klasse existiert schon
  result = CreateWindowExW(exStyle, "LaunchOneFocusTest", title, WS_OVERLAPPEDWINDOW,
                           -2000, -2000, 200, 100, owner, 0, GetModuleHandleW(nil), nil)
  doAssert result != 0
  ShowWindow(result, SW_SHOWNOACTIVATE)

suite "focus":
  let w = makeWindow("LaunchOne Fokus-Test 4711")

  test "findet das Fenster über Exe-Namen und Titel, ohne Groß/klein":
    check findWindow(me, "") != 0
    check findWindow(me.toUpperAscii, "fokus-test 4711") == w
    check findWindow(me, "gibt es nicht 0815") == 0
    check findWindow("gibt_es_nicht_4711.exe", "") == 0
    check findWindow("", "") == 0                                  # ohne Exe-Namen keine Suche

  test "übergeht das eigene, unsichtbare, Tool- und Besitzer-Fenster":
    check findWindow(me, "Fokus-Test 4711", skip = w) == 0
    let tool = makeWindow("LaunchOne Tool-Test 4712", WS_EX_TOOLWINDOW)
    check findWindow(me, "Tool-Test 4712") == 0
    ShowWindow(w, SW_HIDE)
    check findWindow(me, "Fokus-Test 4711") == 0
    ShowWindow(w, SW_SHOWNOACTIVATE)
    DestroyWindow(tool)

  test "Fenster mit Besitzer: nur Alt+Tab-artige und nur, wenn kein Hauptfenster passt":
    let popup = makeWindow("LaunchOne Fokus-Test 4711 Popup", owner = w)
    check findWindow(me, "Fokus-Test 4711 Popup") == 0           # Dialog eines sichtbaren Fensters
    let app = makeWindow("LaunchOne Fokus-Test 4711 App", WS_EX_APPWINDOW, owner = w)
    check findWindow(me, "Fokus-Test 4711 App") == app
    BringWindowToTop(app)
    check findWindow(me, "Fokus-Test 4711") == w                 # Hauptfenster gewinnt trotz Z-Reihenfolge
    ShowWindow(w, SW_HIDE)                                       # unsichtbarer Besitzer (Delphi-Muster)
    check findWindow(me, "Fokus-Test 4711 Popup") == popup
    ShowWindow(w, SW_SHOWNOACTIVATE)
    DestroyWindow(app)
    DestroyWindow(popup)

  test "activate stellt ein minimiertes Fenster wieder her":
    ShowWindow(w, SW_MINIMIZE)
    check IsIconic(w) != 0
    discard activate(w)          # Vordergrund bekommt ein Test ohne eigenen Fokus evtl. nicht, das Wiederherstellen schon
    check IsIconic(w) == 0

  DestroyWindow(w)
