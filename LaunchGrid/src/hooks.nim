## Globale Auslöser: Tastatur-Fallback-Hook (z.B. Win+Leertaste) und XButton1-Maus-Hook.
import winim/lean
import config

const WmToggle* = WM_APP + 2   # wird an das Zielfenster gepostet

var
  target: HWND
  hook: HHOOK
var
  kbHook: HHOOK
  hkMods, hkVk: int
  swallowUp: bool

proc kbProc(code: int32, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  ## Fallback für Hotkeys, die RegisterHotKey nicht annimmt (z.B. Win+Leertaste, vom System reserviert).
  if code == HC_ACTION:
    let vk = int cast[ptr KBDLLHOOKSTRUCT](lp).vkCode
    if vk == hkVk:
      if wp == WM_KEYDOWN or wp == WM_SYSKEYDOWN:
        let mods = (if GetAsyncKeyState(VK_MENU) < 0: 1 else: 0) or (if GetAsyncKeyState(VK_CONTROL) < 0: 2 else: 0) or
                   (if GetAsyncKeyState(VK_SHIFT) < 0: 4 else: 0) or
                   (if GetAsyncKeyState(VK_LWIN) < 0 or GetAsyncKeyState(VK_RWIN) < 0: 8 else: 0)
        if mods == hkMods:
          swallowUp = true
          PostMessageW(target, WmToggle, 1, 0)   # wParam 1 = Tastatur (Hotkey-Aufnahme in den Einstellungen)
          if (hkMods and 8) != 0:   # Dummy-Taste, damit das Loslassen der Win-Taste nicht das Startmenü öffnet
            keybd_event(0xFF, 0, 0, 0); keybd_event(0xFF, 0, KEYEVENTF_KEYUP, 0)
          return 1
      elif swallowUp and (wp == WM_KEYUP or wp == WM_SYSKEYUP):
        swallowUp = false
        return 1
  CallNextHookEx(0, code, wp, lp)


proc mouseProc(code: int32, wp: WPARAM, lp: LPARAM): LRESULT {.stdcall.} =
  ## Strikt minimal: XButton1 -> Toggle posten und schlucken (sonst löst auch "Zurück" aus).
  if code == HC_ACTION and (wp == WM_XBUTTONDOWN or wp == WM_XBUTTONUP) and
     (cast[ptr MSLLHOOKSTRUCT](lp).mouseData shr 16) == 1:
    if wp == WM_XBUTTONDOWN: PostMessageW(target, WmToggle, 0, 0)
    return 1
  CallNextHookEx(0, code, wp, lp)

proc installHotkey*(h: HWND, id: int, hotkey: string): bool =
  ## RegisterHotKey, sonst LL-Hook; false wenn beides scheitert.
  target = h
  UnregisterHotKey(h, int32 id)
  if kbHook != 0: (UnhookWindowsHookEx(kbHook); kbHook = 0)
  var hk = parseHotkey(hotkey)
  if not hk.ok: hk = (true, 8, 0x20)   # ungültig -> Win+Leertaste
  result = RegisterHotKey(h, int32 id, UINT(hk.mods or MOD_NOREPEAT), UINT hk.vk) != 0
  if not result:
    (hkMods, hkVk) = (hk.mods, hk.vk)
    kbHook = SetWindowsHookExW(WH_KEYBOARD_LL, kbProc, GetModuleHandleW(nil), 0)
    result = kbHook != 0

proc installMouse*(h: HWND, on: bool) =
  target = h
  if on and hook == 0:
    hook = SetWindowsHookExW(WH_MOUSE_LL, mouseProc, GetModuleHandleW(nil), 0)
  elif not on and hook != 0:
    UnhookWindowsHookEx(hook); hook = 0

proc hooksActive*(): bool = kbHook != 0 or hook != 0

proc dropMouseHook*() =
  if hook != 0: (UnhookWindowsHookEx(hook); hook = 0)
