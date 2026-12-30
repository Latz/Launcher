## Smoke-Test für core/: kompiliert alle Module und prüft die reine Logik per assert. Aufruf: siehe Plan/README.
import ../core/[spring, dpi_window, state_machine, d2d_gfx, icon_cache, launch_exec, hotkey, config_util, tray, hooks, theme, focus, hotkey_dialog,
                app_shell, overlay_renderer, usage, windows_apps]
import std/[os, json]
import winim/lean
import std/strutils

# spring
assert wrapDelta(7, 8) == -1 and wrapDelta(-5, 8) == 3 and wrapDelta(4, 8) == -4 and wrapDelta(0.5, 8) == 0.5
var s = Spring1D(pos: 0, vel: 0, target: 3, omega: 20)
for _ in 0 ..< 600: discard stepSpring(s, 1.0 / 60)
assert isSettled(s) and abs(s.pos - 3) < 0.001
var s2 = Spring1D(target: 1, omega: 10)
discard stepSpring(s2, 5.0)                       # dt wird auf 0.05 geklemmt: kein Sprung ans Ziel
assert s2.pos < 0.5

# dpi_window
let work = RECT(left: 0, top: 0, right: 1920, bottom: 1040)
assert clampRectToWork(1900, -10, 100, 100, work) == POINT(x: 1820, y: 0)
assert clampRectToWork(10, 1000, 100, 100, work) == POINT(x: 10, y: 940)
let mm = queryMonitorForCursor()
assert mm.dpi >= 96 and mm.workPx.right > mm.workPx.left
assert abs(mm.scaleToDip(mm.dipToPx(100).float32) - 100) < 1

# state_machine
var oc = initController(0)
assert not oc.beginClose()                        # aus osHidden nichts zu schließen
assert oc.beginOpen() and oc.state == osOpening and oc.timerOn
oc.settleOpen()
assert oc.state == osActive and not oc.timerOn    # Ruhe: kein Timer
assert oc.beginClose() and oc.state == osClosing
assert not oc.beginOpen()                         # Doppelstart-Schutz in osClosing
oc.finishClose()
assert oc.state == osHidden and not oc.timerOn and oc.beginOpen()
var clk = initClock()
assert clk.tick() <= 0.05'f32

# fade: opens, closes, then reports that nothing is left to draw
block:
  var progress = 0.0
  var fading = initController(0)
  assert fading.beginOpen() and fading.isInteractive
  assert fading.fade(progress, 0.6) and progress == 0.6 and fading.state == osOpening
  assert fading.fade(progress, 0.6) and progress == 1.0 and fading.state == osActive and not fading.timerOn
  assert fading.beginClose() and not fading.isInteractive
  assert fading.fade(progress, 0.6) and not fading.fade(progress, 0.6) and fading.state == osHidden

# placement: centred, at a share of the height, shrunk only if too large
block:
  var monitor = MonitorMetrics(workPx: work, dpi: 96)
  assert monitor.centredBounds(400, 200) == (760'i32, 420'i32, 400'i32, 200'i32)
  assert monitor.centredBounds(400, 200, verticalShare = 0.95).y == 840       # stays inside the work area
  monitor.shrinkToFit(400, 200)
  assert monitor.dpi == 96
  monitor.shrinkToFit(400, 2080)
  assert monitor.dpi == 48
  var mouse: POINT
  GetCursorPos(mouse.addr)
  mouse.x -= 1
  assert mouseMoved(mouse)

# launch_exec / icon_cache
assert isUrlOrProtocol("https://x.de") and isUrlOrProtocol("ms-settings:display")
assert not isUrlOrProtocol("C:\\Windows") and not isUrlOrProtocol("C:/x") and not isUrlOrProtocol("notepad.exe")
initCom()
assert resolveShortcutOrPath("C:\\Windows\\notepad.exe").path == "C:\\Windows\\notepad.exe"
assert not executeTarget(0, ResolvedTarget(), lvOpenNormal)
var cache = initIconCache()
assert cache.resolve("https://x.de").path == "https://x.de"

# ring-helfer
assert ringIndex(0, 1, 12) == 11 and ringIndex(11, -1, 12) == 0
var acc = 0
assert accumulateWheel(acc, 60) == 0 and accumulateWheel(acc, 60) == 1 and acc == 0
assert accumulateWheel(acc, -240) == -2 and accumulateWheel(acc, -119) == 0 and acc == -119
var rs = Spring1D(pos: 11, target: 1, omega: 20)       # 11 -> 1 über den Rand (kurzer Weg: +2)
var steps = 0
while not stepRingSpring(rs, 12, 1.0 / 60) and steps < 600: inc steps
assert steps < 120 and rs.pos == 1 and rs.vel == 0
assert defaultWorkdir("C:\\Windows\\notepad.exe") == "C:\\Windows" or defaultWorkdir("C:\\Windows\\notepad.exe") == ""
assert defaultWorkdir("ms-settings:") == ""
# hotkey text is the inverse of parseHotkey; the config keeps its formatting when the hotkey changes
for hotkeyName in ["Win+Alt+S", "Ctrl+Shift+F9", "Alt+Space", "Win+Enter", "Alt+Tab", "Ctrl+0", "Win+Ctrl+Alt+Shift+F24"]:
  let parsed = parseHotkey(hotkeyName)
  assert parsed.ok and hotkeyText(parsed.mods, parsed.vk) == hotkeyName
assert hotkeyText(HkAlt, 0x2E) == "" and hotkeyText(0, 0x41) == ""
assert withHotkey("{ \"a\":1,\n\t\"hotkey\" : \"Alt+X\", \"b\": [1,2] }", "Win+Y") == "{ \"a\":1,\n\t\"hotkey\" : \"Win+Y\", \"b\": [1,2] }"
assert parseJson(withHotkey("""{"settings": {"hotkey": "Alt+X", "columns": 3}}""", "Win+Y", "settings")) ==
       parseJson("""{"settings": {"hotkey": "Win+Y", "columns": 3}}""")
for (text, section) in [("{}", ""), ("{}", "settings"), ("""{"settings": {"columns": 3}}""", "settings"),
                        ("""{"hotkey": 5, "x": "y"}""", ""), ("""{"items": [{"label": "hotkey"}, "a:"]}""", "")]:
  let changed = parseJson(withHotkey(text, "Win+Y", section))
  assert (if section.len > 0: changed[section] else: changed)["hotkey"].getStr == "Win+Y"
  for key in parseJson(text).keys: assert key == "hotkey" or key == section or changed[key] == parseJson(text)[key]
doAssertRaises(CatchableError): discard withHotkey("{kaputt", "Win+Y")
assert findWindow("", "") == 0                      # focus: no search without a program name
trimWorkingSet()

# async-Start: Fehler kommt als Nachricht an
proc probeProc(h: HWND, m: UINT, w: WPARAM, l: LPARAM): LRESULT {.stdcall.} = DefWindowProcW(h, m, w, l)
let probe = createOverlayWindow(GetModuleHandleW(nil), L"CoreSmoke", probeProc)
assert probe != 0
const FailMsg = WM_APP + 9
assert executeTargetAsync(probe, ResolvedTarget(path: "C:\\nirgendwo\\x.exe"), lvOpenNormal, FailMsg, 42)
var got = false
let t0 = GetTickCount()
var msg: MSG
while not got and GetTickCount() - t0 < 5000:
  if PeekMessageW(msg.addr, 0, 0, 0, PM_REMOVE) != 0:
    if msg.message == FailMsg: (got = true; assert msg.lParam == 42 and msg.wParam != 0)
    DispatchMessageW(msg.addr)
  else: Sleep(10)
assert got

# Render-Pfad (unsichtbares Fenster): Target, Bitmap, Bitmap-Pinsel, Icons aus dem Cache
enablePerPixelAlpha(probe)
SetWindowPos(probe, HWND_TOPMOST, 0, 0, 128, 128, SWP_NOACTIVATE)
let fac = createD2DFactory()
var rt = createHwndRenderTarget(fac, probe, 128, 128, 96, rkSoftware, premultiplied = true)
var br = createSolidBrush(rt)
var px = newSeq[uint32](16 * 16)
for v in px.mitems: v = 0xFF2040C0'u32
var bmp = createBitmap(rt, 16, 16, px[0].addr)
var bb = createBitmapBrush(rt, bmp)
assert bb != nil
bb.setScale(8, 8)
br.setOpacity(0.5)
rt.beginDraw()
rt.clear(D2D1_COLOR_F())
rt.fillEllipse(D2D1_ELLIPSE(point: D2D1_POINT_2F(x: 64, y: 64), radiusX: 60, radiusY: 60), bb)
let ic = cache.bitmap(rt, "notepad.exe")
assert ic != nil
rt.drawBitmap(ic, D2D1_RECT_F(left: 32, top: 32, right: 96, bottom: 96), 1)
assert rt.endDraw() == 0
assert cache.onEndDraw(D2DERR_RECREATE_TARGET) and cache.bitmap(rt, "notepad.exe") != nil   # Neuaufbau nach Invalidate
release bb; release bmp; release br; release rt
cache.close()

# overlay_renderer: the target survives a frame and is rebuilt after a change of size
block:
  initGraphics()
  discard textFormat(12, 400, DWRITE_TEXT_ALIGNMENT_CENTER, ellipsis = true)
  var discarded = 0
  onDiscardTarget = proc () = inc discarded
  assert beginFrame(probe, 96)
  assert not prepareGlass(128, 128)                 # nothing captured
  paint(0x2040C0, 0.5)
  renderTarget.fillRoundedRect(rounded(4, 4, 60, 60, 8), brush)
  endFrame()
  assert not beginFrame(probe, 96)
  endFrame()
  SetWindowPos(probe, 0, 0, 0, 64, 64, SWP_NOACTIVATE)
  captureGlass(0, 0, 64, 64)
  assert beginFrame(probe, 96) and discarded == 1 and prepareGlass(64, 64) and backdropBrush != nil
  endFrame()
  closeGraphics()

# hotkey
block:
  let a = parseHotkey("Alt+Space")
  assert a.ok and a.mods == HkAlt and a.vk == 0x20
  let b = parseHotkey(" strg + Umschalt + F24 ")
  assert b.ok and b.mods == (HkCtrl or HkShift) and b.vk == 0x87
  assert parseHotkey("Win+Enter").vk == 0x0D and parseHotkey("Shift+Tab").vk == 0x09 and parseHotkey("Alt+1").vk == 0x31
  assert parseHotkey("Ctrl+Alt+Shift+Win+Z").mods == 15
  assert parseHotkey("Space").err == heNoModifier
  assert parseHotkey("Hyper+K").err == heBadModifier and parseHotkey("Hyper+K").token == "Hyper"
  assert parseHotkey("Alt+Banane").err == heBadKey and parseHotkey("Alt+F25").err == heBadKey
  assert parseHotkey("Alt+A+B").err == heBadModifier       # Taste nur am Ende
  assert parseHotkey("Alt+").err == heBadKey and parseHotkey("").err == heBadKey and parseHotkey("Alt").err == heBadKey
# config_util
assert parseHexColor("#4C8BF5") == 0x4C8BF5 and parseHexColor("4c8bf5") == 0x4C8BF5
assert parseHexColor("#12345") == -1 and parseHexColor("zzzzzz") == -1 and parseHexColor("") == -1
assert appDataConfigPath("X") == getEnv("APPDATA") / "X" / "config.json"
assert portableConfigPath("X").endsWith("config.json")
# tray (nur Hilfen; das Icon selbst wird nicht angezeigt)
assert acquireSingleInstance("LaunchSmoke.Test") and not acquireSingleInstance("LaunchSmoke.Test")
assert appIcon() != 0
# hooks: Hotkey (erst direkt, zweiter Versuch mit gleicher id faellt auf den Hook zurueck), Maus-Hook an/aus
block:
  let h = parseHotkey("Ctrl+Alt+Shift+F23")
  assert installHotkey(probe, 77, h) and not keyboardFallbackActive()
  let other = createOverlayWindow(GetModuleHandleW(nil), L"CoreSmoke", probeProc)   # zweites Fenster: gleiche Taste ist belegt
  assert installHotkey(other, 78, h) and keyboardFallbackActive()
  removeHotkey(other, 78)
  assert not keyboardFallbackActive()
  assert not installHotkey(probe, 77, parseHotkey("Space"))        # ungueltig
  removeHotkey(probe, 77)
  DestroyWindow(other)
  setMouseHook(MouseHookCfg(target: probe, wheelRedirect: true))
  assert mouseHookActive()
  setMouseHook(MouseHookCfg(target: probe))                        # nichts mehr an -> Hook weg
  assert not mouseHookActive()
  setMouseHook(MouseHookCfg(target: probe, xButton: 1, triggerMsg: WM_APP + 1))
  assert mouseHookActive()
  clearMouseHook()
  assert not mouseHookActive()
DestroyWindow(probe)
# theme
discard systemDark()                      # liest die Registry; Wert ist systemabhaengig
var immersive = +$"ImmersiveColorSet"
assert isThemeChangeMsg(cast[LPARAM](&immersive)) and not isThemeChangeMsg(0)
var other = +$"intl"
assert not isThemeChangeMsg(cast[LPARAM](&other))
# config_util: expandVars, atomar speichern, laden (neu / ok / kaputt)
putEnv("CORE_SMOKE_V", "C:\\x")
assert expandVars("%CORE_SMOKE_V%\\a") == "C:\\x\\a" and expandVars("%NOPE_CS%\\a") == "%NOPE_CS%\\a"
assert expandVars("100%") == "100%" and expandVars("%%") == "%%"
block:
  let dir = getTempDir() / "core_smoke_cfg"
  removeDir dir
  let f = dir / "sub" / "config.json"
  let parse = proc (t: string): int = parseJson(t)["n"].getInt
  let defs = proc (): int = 7
  var r = loadConfigFile(f, "{\"n\": 3}", parse, defs)          # neu: Datei wird angelegt
  assert r.err == leNone and r.cfg == 7 and fileExists(f)
  r = loadConfigFile(f, "{}", parse, defs)
  assert r.err == leNone and r.cfg == 3
  saveTextAtomic(f, "{\"n\": 5}", keepBackup = true)
  assert readFile(f & ".bak") == "{\"n\": 3}" and loadConfigFile(f, "{}", parse, defs).cfg == 5
  assert not fileExists(f & ".tmp")
  writeFile(f, "kaputt")
  r = loadConfigFile(f, "{}", parse, defs, backupBroken = true)   # kaputt: Standardwerte, Datei bleibt
  assert r.err == leBroken and r.cfg == 7 and readFile(f) == "kaputt" and readFile(f & ".broken") == "kaputt"
  type Settings = object
    theme: Theme
    ignored, warnings: seq[string]
  const DefaultJson = """{"ignoreProcesses": ["a.exe"]}"""
  proc parseSettings(text: string): Settings =
    let rootNode = parseJson(text)
    result.theme = parseTheme(rootNode, result.warnings)
    result.ignored = parseIgnoreList(rootNode, DefaultJson)
  removeFile f
  assert loadConfigOrDefaults(f, DefaultJson, parseSettings) == (Settings(ignored: @["a.exe"]), "") and readFile(f) == DefaultJson
  writeFile(f, """{"theme": "pink", "ignoreProcesses": []}""")
  let odd = loadConfigOrDefaults(f, DefaultJson, parseSettings)
  assert odd.error == "" and odd.cfg.theme == themeAuto and odd.cfg.warnings.len == 1 and odd.cfg.ignored.len == 0
  writeFile(f, "kaputt")
  assert loadConfigOrDefaults(f, DefaultJson, parseSettings).error.startsWith(f) and readFile(f) == "kaputt"
  removeDir dir
assert programConfigPath("LaunchX") == getEnv("APPDATA") / "LaunchX" / "launchx.json"
assert themeDark.isDark and not themeLight.isDark
# usage: what counts as a new use
block:
  var tracker: UseTracker
  assert tracker.isNewUse("C:\\a.exe") and not tracker.isNewUse("c:\\A.exe")
  tracker.launchedPath = "C:\\b.exe"                  # counted by the launcher already
  assert tracker.isNewUse("C:\\c.exe") and not tracker.isNewUse("C:\\b.exe") and tracker.launchedPath == ""
  assert tracker.isNewUse("C:\\a.exe") and tracker.isNewUse("C:\\b.exe")
  assert isIgnored("A.exe", "Titel", ["a.exe"]) and isIgnored("b.exe", " ", []) and not isIgnored("b.exe", "Titel", ["a.exe"])
  assert findProgramWindow("C:\\nirgendwo\\x.exe") == 0
echo "core_smoke: ok"
