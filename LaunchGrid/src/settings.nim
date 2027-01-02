## Einstellungsdialog (Direct2D, dunkle Karte wie im Mockup). Arbeitet auf einer Kopie (`draft`);
## "Speichern" übergibt sie per Callback, ESC verwirft.
import winim/lean
import std/[strutils, unicode]
import gettext_i18n
import config, d2d, theme, shadow, language, popup
import ../../core/dpi_window

useDomain "launchgrid"

template Cyan: int = (if dark: 0x3DD6F5 else: 0x0891B2)
template CCyanHov: int = (if dark: 0x6FE3F8 else: 0x0E7490)
template COnAccent: int = (if dark: 0x15171C else: 0xFFFFFF)   # Text/Knopf auf Cyan-Flächen
template CBg: int = (if dark: 0x15171C else: 0xF7F8FA)
template CRow: int = (if dark: 0x20242C else: 0xFFFFFF)
template CHov: int = (if dark: 0x2E3440 else: 0xE5E8EE)
template CHi: int = (if dark: 0x3B4252 else: 0xD5DAE3)
template CText: int = (if dark: 0xECEFF4 else: 0x1F2328)
template CMuted: int = (if dark: 0x8F98A8 else: 0x6B7280)

const
  ClsName = "LaunchGridSettings"
  BaseW = 560'f32
  Pad = 24'f32
  RowH = 32'f32
  Radius = 16
  IdClose = 1
  IdGrid = 10      # 10..13
  IdTile = 20      # 20 -, 21 +
  IdGap = 22       # 22 -, 23 +
  IdAlpha = 30
  IdHide = 31
  IdKeys = 32
  IdGlow = 33
  IdAccent = 40    # 40..43
  IdHotkey = 50
  IdQuick = 51
  IdMouse = 52
  IdNumpad = 53
  IdAuto = 54
  IdLast = 55
  IdLang = 64
  IdPageName = 70  # 70..73
  IdPageDel = 80   # 80..83
  IdPageAdd = 90
  IdReset = 60
  IdSave = 61
  GridNames = ["3×3", "4×3", "5×3", "6×2"]

type
  Kind = enum kRow, kLine, kDot, kTitle, kLabel, kSection, kSegBg, kSeg, kToggle, kStep, kValue, kChip, kBtn, kClose
  Widget = object
    kind: Kind
    r: RectF            # Basiskoordinaten (96 DPI)
    text: string
    id: int             # 0 = nicht klickbar
    on, primary: bool

var
  hw, shadowWnd: HWND
  srt, sbrush, fTitle, fLabel, fSection, fCtr: pointer
  scale = 1'f32
  draft: Config
  saveCb: proc(c: Config, origin: seq[int]) {.nimcall.}
  origin: seq[int]   # je Dialog-Seite: Index in der Config beim Öffnen (-1 = neu), für mergePages
  capturing: bool
  nameEdit = -1      # Seite, deren Name gerade getippt wird
  nameBackup: string
  baseScale = 1'f32  # DPI-Skalierung vor der Höhenanpassung
  workArea: RECT
  hoverId: int

proc accentNames(): array[4, string] = [tr"Blue", tr"Cyan", tr"Amber", tr"Slate"]   # not a constant: follows the language

proc rf(x, y, w, h: float32): RectF = RectF(l: x, t: y, r: x + w, b: y + h)

proc build(): (seq[Widget], float32) =
  ## Alle Widgets in Zeichenreihenfolge + Gesamthöhe. Wird für Zeichnen UND Hit-Test benutzt.
  var ws: seq[Widget]
  var y = 14'f32
  let right = BaseW - Pad - 12   # rechte Kante der Steuerelemente in einer Zeile
  template add(k: Kind, rect: RectF, t = "", i = 0, o = false, p = false) =
    ws.add Widget(kind: k, r: rect, text: t, id: i, on: o, primary: p)
  template section(name: string) =
    add kSection, rf(Pad, y, 360, 20), name
    y += 22
  template row(label: string) =
    add kRow, rf(Pad, y, BaseW - 2 * Pad, RowH)
    add kLabel, rf(Pad + 14, y, 300, RowH), label
  template endRow() = y += RowH + 4
  template seg(texts: openArray[string], ow: float32, id0, sel: int) =
    let total = float32(texts.len) * ow + 8
    add kSegBg, rf(right - total, y + 3, total, RowH - 6)
    for i, t in texts:
      add kSeg, rf(right - total + 4 + float32(i) * ow, y + 6, ow, RowH - 12), t, id0 + i, i == sel
  template toggle(id: int, o: bool) = add kToggle, rf(right - 42, y + 5, 42, 22), "", id, o
  template stepper(id0: int, value: string) =
    add kStep, rf(right - 26, y + 3, 26, 26), "+", id0 + 1
    add kValue, rf(right - 26 - 84, y + 3, 84, 26), value
    add kStep, rf(right - 26 - 84 - 26, y + 3, 26, 26), "−", id0

  add kDot, rf(Pad, y + 12, 8, 8)
  add kTitle, rf(Pad + 20, y, 300, 32), tr"Settings"
  add kClose, rf(BaseW - Pad - 52, y + 3, 52, 26), "ESC", IdClose
  y += 36
  add kLine, rf(0, y, BaseW, 1)
  y += 10

  section tr"GRID & GEOMETRY"
  var sel = -1
  for i, (c, r) in Presets:
    if (c, r) == (draft.cols, draft.rows): sel = i
  row tr"Grid layout"; seg(GridNames, 50, IdGrid, sel); endRow()
  row tr"Tile size"; stepper(IdTile, $draft.tileW & " × " & $draft.tileH); endRow()
  row tr"Gap"; stepper(IdGap, $draft.gap & " px"); endRow()
  y += 2
  section tr"APPEARANCE & FOCUS"
  row tr"Glass effect"; toggle(IdAlpha, draft.translucent); endRow()
  row tr"Show labels"; toggle(IdHide, not draft.hideLabels); endRow()
  row tr"Show launch keys"; toggle(IdKeys, not draft.hideKeys); endRow()
  row tr"Focus glow"; toggle(IdGlow, draft.glow); endRow()
  sel = Accents.find(draft.accent)
  row tr"Accent colour"; seg(accentNames(), 56, IdAccent, sel); endRow()
  row tr"Language"; add kChip, rf(right - 160, y + 3, 160, 26), languageName(draft.language) & "  ▾", IdLang; endRow()
  y += 2
  if draft.pages.len < 4: add kStep, rf(right - 26, y - 3, 26, 22), "+", IdPageAdd
  section tr"PAGES"
  for i, pg in draft.pages:
    row tr("Page $1", [$(i + 1)])
    let editing = nameEdit == i
    add kChip, rf(right - (if draft.pages.len > 1: 34 else: 0) - 200, y + 3, 200, 26), pg.name & (if editing: "▏" else: ""), IdPageName + i, editing
    if draft.pages.len > 1: add kStep, rf(right - 26, y + 3, 26, 26), "×", IdPageDel + i
    endRow()
  y += 2
  section tr"CONTROLS & HOTKEYS"
  row tr"Global hotkey"
  add kChip, rf(right - 160, y + 3, 160, 26), (if capturing: tr"Press a shortcut …" else: draft.hotkey), IdHotkey, capturing
  endRow()
  row tr"Single-key launch"; toggle(IdQuick, draft.quickLaunch); endRow()
  row tr"Mouse thumb button (XButton1)"; toggle(IdMouse, draft.mouseTrigger); endRow()
  row tr"Numpad keys (3×3 only)"; toggle(IdNumpad, draft.numpad); endRow()
  row tr"Preselect the last launched tile"; toggle(IdLast, draft.rememberLast); endRow()
  row tr"Start with Windows"; toggle(IdAuto, draft.autostart); endRow()
  y += 2
  add kLine, rf(0, y, BaseW, 1)
  y += 10
  add kBtn, rf(Pad, y, 190, 34), tr"Reset to defaults", IdReset
  add kBtn, rf(BaseW - Pad - 140, y, 140, 34), tr"Save", IdSave, true, true
  (ws, y + 34 + Pad)

proc sr(r: RectF): RectF =
  RectF(l: r.l * scale, t: r.t * scale, r: r.r * scale, b: r.b * scale)

proc hit(x, y: int): int =
  let (ws, _) = build()
  for i in countdown(ws.high, 0):
    let r = sr(ws[i].r)
    if ws[i].id != 0 and float32(x) >= r.l and float32(x) < r.r and float32(y) >= r.t and float32(y) < r.b:
      return ws[i].id

proc makeFonts() =
  release fTitle; release fLabel; release fSection; release fCtr
  fTitle = makeFmt(20 * scale, 600, true, 0)
  fLabel = makeFmt(13 * scale, 400, true, 0)
  fSection = makeFmt(11 * scale, 600, true, 0)
  fCtr = makeFmt(12 * scale, 600, true, 2)

proc paint() =
  var rc: RECT
  GetClientRect(hw, addr rc)
  if srt == nil: (srt, sbrush) = makeHwndTarget(hw, rc.right, rc.bottom, true)   # Alpha: weiche Ecken
  if srt == nil or fTitle == nil or fLabel == nil or fSection == nil or fCtr == nil: return
  proc fill(c: int) =
    var cc = col(c)
    setColor(sbrush, cc)
  proc rrect(r: RectF, rad: float32): RRect = RRect(rc: r, rx: rad * scale, ry: rad * scale)
  var bg = col(CBg, 0)
  beginDraw(srt)
  clear(srt, bg)
  block:
    var panel = RRect(rc: RectF(l: 0, t: 0, r: float32 rc.right, b: float32 rc.bottom), rx: Radius * scale, ry: Radius * scale)
    fill(CBg); fillRR(srt, panel, sbrush)
  let (ws, _) = build()
  for w in ws:
    var r = sr(w.r)
    let hov = w.id != 0 and w.id == hoverId
    case w.kind
    of kRow:
      var rr = rrect(r, 8); fill(CRow); fillRR(srt, rr, sbrush)
    of kLine:
      var rr = rrect(r, 0); fill(CHov); fillRR(srt, rr, sbrush)
    of kDot:
      fill(Cyan); fillEllipse(srt, (r.l + r.r) / 2, (r.t + r.b) / 2, 4 * scale, sbrush)
    of kTitle:
      fill(CText); drawText(srt, w.text, fTitle, r, sbrush)
    of kLabel:
      fill(CText); drawText(srt, w.text, fLabel, r, sbrush)
    of kSection:
      fill(CMuted); drawText(srt, w.text, fSection, r, sbrush)
    of kSegBg:
      var rr = rrect(r, 8); fill(CBg); fillRR(srt, rr, sbrush)
    of kSeg:
      if w.on:
        var rr = rrect(r, 6); fill(Cyan); fillRR(srt, rr, sbrush)
        fill(COnAccent)
      else:
        if hov: (var rr = rrect(r, 6); fill(CHov); fillRR(srt, rr, sbrush))
        fill(CText)
      drawText(srt, w.text, fCtr, r, sbrush)
    of kToggle:
      var rr = rrect(r, 11); fill(if w.on: Cyan else: CHi); fillRR(srt, rr, sbrush)
      fill(if w.on: COnAccent else: CText)
      fillEllipse(srt, (if w.on: r.r - 11 * scale else: r.l + 11 * scale), (r.t + r.b) / 2, 8 * scale, sbrush)
    of kStep, kClose, kChip:
      var rr = rrect(r, 6); fill(if hov: CHi else: CHov); fillRR(srt, rr, sbrush)
      if w.on:   # Hotkey-Aufnahme aktiv: Cyan-Rahmen
        fill(Cyan); drawRR(srt, rr, sbrush, 1.5 * scale)
      fill(if w.kind == kChip: Cyan elif w.kind == kClose: CMuted else: CText)
      drawText(srt, w.text, fCtr, r, sbrush)
    of kValue:
      fill(CText); drawText(srt, w.text, fCtr, r, sbrush)
    of kBtn:
      var rr = rrect(r, 6)
      fill(if w.primary: (if hov: CCyanHov else: Cyan) else: (if hov: CHi else: CHov)); fillRR(srt, rr, sbrush)
      fill(if w.primary: COnAccent else: CText)
      drawText(srt, w.text, fCtr, r, sbrush)
  var border = RRect(rc: RectF(l: 0.5, t: 0.5, r: float32(rc.right) - 0.5, b: float32(rc.bottom) - 0.5),
                     rx: Radius * scale, ry: Radius * scale)
  fill(CHov); drawRR(srt, border, sbrush, 1)
  if endDraw(srt) == RecreateTarget: (release sbrush; release srt)

proc closeDlg() =
  capturing = false; nameEdit = -1
  ShowWindow(hw, SW_HIDE)
  ShowWindow(shadowWnd, SW_HIDE)

proc commitName() =
  if nameEdit in 0 ..< draft.pages.len and draft.pages[nameEdit].name.strip.len == 0:
    draft.pages[nameEdit].name = tr("Page $1", [$(nameEdit + 1)])
  nameEdit = -1

proc placeShadow() =
  showShadow(shadowWnd, hw, int(Radius * scale), int(24 * scale), int(6 * scale), if dark: 0.55 else: 0.25)

proc fit(center = false) =
  ## Fenstergröße an den Inhalt (Seitenzahl) und den Bildschirm anpassen; Position bleibt, soweit möglich.
  let (_, totalH) = build()
  let avail = float32(workArea.bottom - workArea.top) - 24
  scale = baseScale
  if totalH * scale > avail: scale = avail / totalH   # kleiner Bildschirm / hohe Skalierung: verkleinern statt abschneiden
  makeFonts()
  let w = int(BaseW * scale)
  let h = int(totalH * scale)
  var rc: RECT
  GetWindowRect(hw, addr rc)
  let x = if center: max(int workArea.left, int(workArea.left + workArea.right) div 2 - w div 2) else: int rc.left
  var y = if center: int(workArea.top + workArea.bottom) div 2 - h div 2 else: int rc.top
  y = max(int workArea.top, min(y, int workArea.bottom - h))
  SetWindowPos(hw, HWND_TOPMOST, int32 x, int32 y, int32 w, int32 h, SWP_NOACTIVATE)
  if srt != nil: resizeRT(srt, w, h)
  if IsWindowVisible(hw) != 0: placeShadow()

proc chooseLanguage() =
  let choices = languages()
  var items: seq[MenuItem]
  for i, language in choices: items.add item(i + 1, languageName(language), language == draft.language)
  let choice = popupMenu(items, draft.translucent)
  if choice > 0: draft.language = choices[choice - 1]   # takes effect on saving
  SetForegroundWindow(hw)

proc activate(id: int) =
  if nameEdit >= 0 and id != IdPageName + nameEdit: commitName()
  case id
  of IdClose: closeDlg(); return
  of IdGrid .. IdGrid + 3: (draft.cols, draft.rows) = Presets[id - IdGrid]
  of IdTile: draft.tileW = max(80, draft.tileW - 8); draft.tileH = max(80, draft.tileH - 8)
  of IdTile + 1: draft.tileW = min(200, draft.tileW + 8); draft.tileH = min(200, draft.tileH + 8)
  of IdGap: draft.gap = max(0, draft.gap - 2)
  of IdGap + 1: draft.gap = min(32, draft.gap + 2)
  of IdAlpha: draft.translucent = not draft.translucent
  of IdHide: draft.hideLabels = not draft.hideLabels
  of IdKeys: draft.hideKeys = not draft.hideKeys
  of IdGlow: draft.glow = not draft.glow
  of IdAuto: draft.autostart = not draft.autostart
  of IdLast: draft.rememberLast = not draft.rememberLast
  of IdPageName .. IdPageName + 3:
    if id - IdPageName < draft.pages.len and nameEdit != id - IdPageName:
      nameEdit = id - IdPageName; nameBackup = draft.pages[nameEdit].name; capturing = false
  of IdPageDel .. IdPageDel + 3:
    let n = draft.pages.len
    removePage(draft, id - IdPageDel)
    if draft.pages.len < n: origin.delete id - IdPageDel
    fit()
  of IdPageAdd:
    let n = draft.pages.len
    addPage(draft)
    if draft.pages.len > n: origin.add -1
    fit()
  of IdAccent .. IdAccent + 3: draft.accent = Accents[id - IdAccent]
  of IdLang: chooseLanguage()
  of IdHotkey: capturing = not capturing
  of IdQuick: draft.quickLaunch = not draft.quickLaunch
  of IdMouse: draft.mouseTrigger = not draft.mouseTrigger
  of IdNumpad: draft.numpad = not draft.numpad
  of IdReset: resetSettings(draft)
  of IdSave:
    if saveCb != nil: saveCb(draft, origin)
    closeDlg(); return
  else: discard
  InvalidateRect(hw, nil, FALSE)

proc onKey(vk: int) =
  if nameEdit >= 0:   # Tippen kommt über WM_CHAR; hier nur Abbrechen
    if vk == VK_ESCAPE:
      draft.pages[nameEdit].name = nameBackup; nameEdit = -1
      InvalidateRect(hw, nil, FALSE)
    return
  if not capturing:
    if vk == VK_ESCAPE: closeDlg()
    return
  var key: string
  if vk == VK_ESCAPE: capturing = false
  elif vk in [int VK_SHIFT, VK_CONTROL, VK_MENU, VK_LWIN, VK_RWIN]: return   # reine Modifier abwarten
  else:
    if vk == VK_SPACE: key = "Space"
    elif vk in ord('A') .. ord('Z') or vk in ord('0') .. ord('9'): key = $char(vk)
    elif vk in int(VK_F1) .. int(VK_F12): key = "F" & $(vk - int(VK_F1) + 1)
    else: return   # nicht unterstützte Taste (siehe parseHotkey)
    var mods: seq[string]
    if GetKeyState(VK_LWIN) < 0 or GetKeyState(VK_RWIN) < 0: mods.add "Win"
    if GetKeyState(VK_CONTROL) < 0: mods.add "Ctrl"
    if GetKeyState(VK_MENU) < 0: mods.add "Alt"
    if GetKeyState(VK_SHIFT) < 0: mods.add "Shift"
    if mods.len == 0:
      MessageBeep(MB_ICONWARNING); return   # ohne Modifier würde die Taste überall abgefangen
    draft.hotkey = (mods & key).join("+")
    capturing = false
  InvalidateRect(hw, nil, FALSE)

proc wndProc(h: HWND, msg: UINT, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  case msg
  of WM_PAINT:
    var ps: PAINTSTRUCT
    BeginPaint(h, addr ps); paint(); EndPaint(h, addr ps)
  of WM_ERASEBKGND: return 1
  of WM_SETTINGCHANGE:
    if isThemeMsg(lp): (refreshTheme(); InvalidateRect(h, nil, FALSE); if IsWindowVisible(h) != 0: placeShadow())
  of WM_MOVE: moveShadow(shadowWnd, h, int(24 * scale))
  of WM_MOUSEMOVE:
    let id = hit(int GET_X_LPARAM(lp), int GET_Y_LPARAM(lp))
    if id != hoverId: (hoverId = id; InvalidateRect(h, nil, FALSE))
  of WM_LBUTTONDOWN:   # Kopfbereich ohne Steuerelement: Fenster ziehen
    if hit(int GET_X_LPARAM(lp), int GET_Y_LPARAM(lp)) == 0 and float32(GET_Y_LPARAM(lp)) < 64 * scale:
      ReleaseCapture()
      SendMessageW(h, WM_NCLBUTTONDOWN, HTCAPTION, 0)
  of WM_LBUTTONUP:
    let id = hit(int GET_X_LPARAM(lp), int GET_Y_LPARAM(lp))
    if id != 0: activate(id)
  of WM_KEYDOWN, WM_SYSKEYDOWN: onKey(int wp)
  of WM_CHAR:
    if nameEdit >= 0:
      let c = int wp
      if c == 13: commitName()
      elif c == 8:
        let n = draft.pages[nameEdit].name
        if n.len > 0: draft.pages[nameEdit].name = n[0 ..< n.len - lastRune(n, n.high)[1]]
      elif c >= 32 and c < 0xD800 and draft.pages[nameEdit].name.runeLen < 24: draft.pages[nameEdit].name.add $Rune(c)
      InvalidateRect(h, nil, FALSE)
  of WM_CLOSE: closeDlg()
  else: return DefWindowProcW(h, msg, wp, lp)
  0

proc captureHotkey*(hk: string): bool =
  ## Der aktuelle globale Hotkey wurde während der Aufnahme gedrückt (das System fängt ihn ab,
  ## WM_KEYDOWN kommt hier nie an): eintragen statt das Overlay umzuschalten.
  if not capturing or hw == 0 or IsWindowVisible(hw) == 0: return false
  draft.hotkey = hk
  capturing = false
  InvalidateRect(hw, nil, FALSE)
  true

proc invalidateSettings*() =
  if hw != 0 and IsWindowVisible(hw) != 0: (InvalidateRect(hw, nil, FALSE); placeShadow())

proc openSettings*(cur: Config, onSave: proc(c: Config, origin: seq[int]) {.nimcall.}) =
  draft = cur; saveCb = onSave; origin = @[]
  for i in 0 ..< cur.pages.len: origin.add i
  capturing = false; hoverId = 0; nameEdit = -1
  let inst = GetModuleHandleW(nil)
  if hw == 0:
    var wc = WNDCLASSEXW(cbSize: UINT sizeof(WNDCLASSEXW), lpfnWndProc: wndProc, hInstance: inst,
      hCursor: LoadCursorW(0, IDC_ARROW), lpszClassName: ClsName)
    RegisterClassExW(addr wc)
    hw = CreateWindowExW(WS_EX_TOPMOST or WS_EX_TOOLWINDOW, ClsName, tr"Settings", WS_POPUP, 0, 0, 100, 100, 0, 0, inst, nil)
    extendFrame(hw, true)
    shadowWnd = newShadow()
  let mm = queryMonitorForCursor()
  baseScale = float32(mm.dpi) / 96
  workArea = mm.workPx
  fit(true)
  ShowWindow(hw, SW_SHOW)
  placeShadow()
  SetForegroundWindow(hw)
  InvalidateRect(hw, nil, FALSE)
