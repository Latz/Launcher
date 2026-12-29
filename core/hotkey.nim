## Hotkey-Strings ("Alt+Space", "Ctrl+Shift+F9", "Win+Enter") -> RegisterHotKey-Modifier + Virtual-Key. Kein Win32.
import std/strutils

const
  HkAlt* = 1'u32
  HkCtrl* = 2'u32
  HkShift* = 4'u32
  HkWin* = 8'u32

type
  HotkeyError* = enum heNone, heBadModifier, heBadKey, heNoModifier
  Hotkey* = object
    mods*, vk*: uint32
    err*: HotkeyError
    token*: string          ## der fehlerhafte Teil (bei heBadModifier/heBadKey)

proc ok*(h: Hotkey): bool = h.err == heNone

proc keyCode(t: string): uint32 =
  ## Virtual-Key einer Taste (klein geschrieben); 0 = keine gültige Taste.
  if t.len == 1 and t[0] in {'a' .. 'z', '0' .. '9'}: return ord(t[0].toUpperAscii).uint32
  if t.len in 2 .. 3 and t[0] == 'f' and t[1 .. ^1].allCharsInSet(Digits) and parseInt(t[1 .. ^1]) in 1 .. 24:
    return 0x6F'u32 + parseInt(t[1 .. ^1]).uint32
  case t
  of "space", "leertaste": 0x20
  of "tab": 0x09
  of "enter": 0x0D
  else: 0

proc parseHotkey*(s: string): Hotkey =
  ## Modifier (alt, ctrl/control/strg, shift/umschalt, win) in beliebiger Reihenfolge, genau eine Taste am Ende,
  ## mindestens ein Modifier. Bei Fehler steht in `err`/`token`, was nicht passt.
  let parts = s.split('+')
  for i, raw in parts:
    let t = raw.strip.toLowerAscii
    let last = i == parts.high
    case t
    of "alt": result.mods = result.mods or HkAlt
    of "ctrl", "control", "strg": result.mods = result.mods or HkCtrl
    of "shift", "umschalt": result.mods = result.mods or HkShift
    of "win": result.mods = result.mods or HkWin
    else:
      let vk = keyCode(t)
      if last and vk != 0: result.vk = vk
      else:
        # Unbekanntes Wort vor der Taste (oder Taste mitten drin) = falscher Modifier, am Ende = falsche Taste
        return Hotkey(err: if last: heBadKey else: heBadModifier, token: raw.strip)
    if last and result.vk == 0: return Hotkey(err: heBadKey, token: raw.strip)   # Hotkey endet auf einem Modifier
  if result.mods == 0: return Hotkey(err: heNoModifier, token: s)

proc hotkeyText*(mods, virtualKey: uint32): string =
  ## Inverse of parseHotkey: "Win+Alt+S". "" if the key is not supported or no modifier is held.
  let keyName =
    case virtualKey
    of 0x30 .. 0x39, 0x41 .. 0x5A: $chr(virtualKey.int)
    of 0x70 .. 0x87: "F" & $(virtualKey - 0x6F)
    of 0x20: "Space"
    of 0x09: "Tab"
    of 0x0D: "Enter"
    else: ""
  if keyName.len == 0 or mods == 0: return
  for (modifier, modifierName) in [(HkWin, "Win+"), (HkCtrl, "Ctrl+"), (HkAlt, "Alt+"), (HkShift, "Shift+")]:
    if (mods and modifier) != 0: result.add modifierName
  result.add keyName
