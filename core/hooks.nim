## Globale Auslöser: Hotkey mit Tastatur-Hook als Fallback (z. B. Win+Leertaste) und ein gemeinsamer Maus-Hook
## (Mausrad umleiten, Daumentaste als Auslöser, Klick außerhalb eines Kreises = Schließen).
## Pro Prozess je ein Tastatur- und ein Maus-Hook; die Hooks laufen nur, solange sie gebraucht werden.
import winim/lean
import hotkey

# --- Tastatur ------------------------------------------------------------------

var
  kbHook: HHOOK
  kbTarget: HWND
  kbMods, kbVk: uint32
  kbMsg: UINT
  kbWParam: WPARAM
  kbSwallowUp: bool

proc pressedModifiers*(): uint32 =
  ## Modifiers physically held right now, as Hk... mask. Also right inside a keyboard hook.
  (if GetAsyncKeyState(VK_MENU) < 0: HkAlt else: 0'u32) or
    (if GetAsyncKeyState(VK_CONTROL) < 0: HkCtrl else: 0'u32) or
    (if GetAsyncKeyState(VK_SHIFT) < 0: HkShift else: 0'u32) or
    (if GetAsyncKeyState(VK_LWIN) < 0 or GetAsyncKeyState(VK_RWIN) < 0: HkWin else: 0'u32)

proc sendDummyKey*() =
  ## After a swallowed combination: otherwise releasing Win opens the start menu.
  keybd_event(0xFF, 0, 0, 0); keybd_event(0xFF, 0, KEYEVENTF_KEYUP, 0)

proc kbProc(code: int32, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  ## Fallback für Hotkeys, die RegisterHotKey nicht annimmt (z. B. Win+Leertaste, vom System reserviert).
  if code == HC_ACTION:
    let vk = cast[ptr KBDLLHOOKSTRUCT](lp).vkCode.uint32
    if vk == kbVk:
      if wp == WM_KEYDOWN or wp == WM_SYSKEYDOWN:
        if pressedModifiers() == kbMods:
          kbSwallowUp = true
          PostMessageW(kbTarget, kbMsg, kbWParam, 0)
          if (kbMods and HkWin) != 0: sendDummyKey()
          return 1
      elif kbSwallowUp and (wp == WM_KEYUP or wp == WM_SYSKEYUP):
        kbSwallowUp = false
        return 1
  CallNextHookEx(0, code, wp, lp)

proc removeHotkey*(hwnd: HWND, id: int) =
  UnregisterHotKey(hwnd, id.int32)
  if kbHook != 0: (UnhookWindowsHookEx(kbHook); kbHook = 0)

proc installHotkey*(hwnd: HWND, id: int, hk: Hotkey, postMsg: UINT = WM_HOTKEY, postWParam: int = -1): bool =
  ## RegisterHotKey; scheitert das (Taste belegt/reserviert), übernimmt ein Tastatur-Hook. Beim Auslösen kommt
  ## `postMsg` an `hwnd` (Standard: WM_HOTKEY mit wParam = id, wie bei RegisterHotKey). false = beides gescheitert.
  removeHotkey(hwnd, id)
  if not hk.ok or hk.vk == 0: return false
  result = RegisterHotKey(hwnd, id.int32, UINT(hk.mods or MOD_NOREPEAT), UINT hk.vk) != 0
  if not result:
    (kbTarget, kbMods, kbVk, kbMsg) = (hwnd, hk.mods, hk.vk, postMsg)
    kbWParam = if postWParam < 0: WPARAM id else: WPARAM postWParam
    kbHook = SetWindowsHookExW(WH_KEYBOARD_LL, kbProc, GetModuleHandleW(nil), 0)
    result = kbHook != 0

proc keyboardFallbackActive*(): bool = kbHook != 0

# --- Maus ----------------------------------------------------------------------

type MouseHookCfg* = object
  target*: HWND
  wheelRedirect*: bool      ## Mausrad an `target` umleiten (Windows 10 stellt es dem Fenster unter dem Cursor zu)
  xButton*: int             ## 0 = aus, 1/2 = Daumentaste schlucken und `triggerMsg` posten
  triggerMsg*: UINT
  outsideClose*: bool       ## Klick außerhalb des Kreises (Mitte/Radius in Bildschirmpixeln) -> `closeMsg` posten;
  outsideX*, outsideY*, outsideR*: int   ## der Klick erreicht weiter das Fenster darunter
  closeMsg*: UINT

var
  mouseHook: HHOOK
  mcfg: MouseHookCfg

proc mouseProc(code: int32, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  if code == HC_ACTION:
    let ms = cast[ptr MSLLHOOKSTRUCT](lp)
    if mcfg.wheelRedirect and wp == WM_MOUSEWHEEL:
      PostMessageW(mcfg.target, WM_MOUSEWHEEL, WPARAM(ms.mouseData.uint32 and 0xFFFF0000'u32), 0)
      return 1
    if mcfg.xButton != 0 and (wp == WM_XBUTTONDOWN or wp == WM_XBUTTONUP) and int(HIWORD(ms.mouseData)) == mcfg.xButton:
      if wp == WM_XBUTTONDOWN: PostMessageW(mcfg.target, mcfg.triggerMsg, 0, 0)
      return 1                                      # Down und Up schlucken (sonst löst auch "Zurück" aus)
    if mcfg.outsideClose and (wp == WM_LBUTTONDOWN or wp == WM_RBUTTONDOWN or wp == WM_MBUTTONDOWN):
      let (dx, dy) = (ms.pt.x.int - mcfg.outsideX, ms.pt.y.int - mcfg.outsideY)
      if dx * dx + dy * dy > mcfg.outsideR * mcfg.outsideR:
        PostMessageW(mcfg.target, mcfg.closeMsg, 0, 0)
  CallNextHookEx(0, code, wp, lp)

proc clearMouseHook*() =
  if mouseHook != 0: (UnhookWindowsHookEx(mouseHook); mouseHook = 0)
  mcfg = MouseHookCfg()

proc setMouseHook*(c: MouseHookCfg) =
  ## Übernimmt die Konfiguration; der Hook wird nur installiert, solange mindestens eine Funktion an ist.
  let want = c.wheelRedirect or c.xButton != 0 or c.outsideClose
  if not want: clearMouseHook(); return
  mcfg = c
  if mouseHook == 0:
    mouseHook = SetWindowsHookExW(WH_MOUSE_LL, mouseProc, GetModuleHandleW(nil), 0)

proc mouseHookActive*(): bool = mouseHook != 0
