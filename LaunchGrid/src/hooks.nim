## Globale Auslöser von LaunchGrid: Hotkey (mit Tastatur-Fallback, z.B. Win+Leertaste) und XButton1-Maus-Hook.
## Die Hooks selbst stecken in core/hooks.nim; hier nur die Grid-Besonderheiten (Standard-Hotkey, WmToggle).
import winim/lean
import config
from ../../core/hotkey import Hotkey
import ../../core/hooks as core

const WmToggle* = WM_APP + 2   # wird an das Zielfenster gepostet

proc installHotkey*(h: HWND, id: int, hotkey: string): bool =
  ## RegisterHotKey, sonst LL-Hook; false wenn beides scheitert. wParam 1 = Tastatur (Hotkey-Aufnahme in den Einstellungen).
  var hk = parseHotkey(hotkey)
  if not hk.ok: hk = (true, 8, 0x20)   # ungültig -> Win+Leertaste
  core.installHotkey(h, id, Hotkey(mods: hk.mods.uint32, vk: hk.vk.uint32), WmToggle, 1)

proc installMouse*(h: HWND, on: bool) =
  if on: core.setMouseHook(core.MouseHookCfg(target: h, xButton: 1, triggerMsg: WmToggle))   # XButton1 -> Toggle, sonst auch "Zurück"
  else: core.clearMouseHook()

proc hooksActive*(): bool = core.keyboardFallbackActive() or core.mouseHookActive()

proc dropMouseHook*() = core.clearMouseHook()
