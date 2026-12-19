## Skins: colours and drawing style of the ring. No Win32, tested in tests/tskin.nim.
import std/strutils

type
  Look* = enum lkGlass, lkNeon, lkRail, lkConsole
  Skin* = object
    name*, font*: string
    condensed*: bool              ## condensed cut of the font, if available
    look*: Look
    labelSize*: float32
    bg*, tint*, track*, rim*, accent*, text*, muted*: int
    edges*: array[3, int]         ## gradient of the neon ring or colours of the LCARS bars
    slots*: seq[int]              ## one per program in turn; empty = colour from config.json
    iconTint*, onTint*: int       ## monochrome icons and their counter tone; 0 = original colours

const Skins* = [
  Skin(name: "Klassisch", font: "Segoe UI", look: lkGlass, labelSize: 15,
       bg: 0x16181D, tint: 0x181A1F,   # LaunchOne acrylic tint 0xCC1F1A18 (ABGR)
       track: 0x3B4252, rim: 0xECEFF4, accent: 0x88C0D0, text: 0xFFFFFF, muted: 0xD8DEE9),
  Skin(name: "2044", font: "Bahnschrift", look: lkNeon, labelSize: 19,
       bg: 0x05070D, tint: 0x0A121C, track: 0x24465C, rim: 0x4FD8FF, accent: 0x5CDCFF, text: 0xE6FCFF, muted: 0x8FB9CC,
       edges: [0x4FD8FF, 0x9B6BFF, 0xFF9A4D]),
  Skin(name: "LCARS", font: "Bahnschrift", condensed: true, look: lkRail, labelSize: 24,
       bg: 0x000000, tint: 0x000000, track: 0x54401F, rim: 0x000000, accent: 0xF0942E, text: 0xFFD08A, muted: 0xD9A860,
       edges: [0xE8922F, 0xA9A9DB, 0xFFB080], slots: @[0xDDB05F, 0xFFB080, 0xA9A9DB, 0xA9CDE9, 0xFAD47A]),
  Skin(name: "Blade Runner", font: "Consolas", look: lkConsole, labelSize: 14,
       bg: 0x120804, tint: 0x24221F, track: 0x191714, rim: 0x5A564D, accent: 0xF09A38, text: 0xFFA94D, muted: 0xB98550,
       iconTint: 0xFF9E3D, onTint: 0x2A1204)]

proc findSkin*(name: string): int =
  ## Index in `Skins`; unbekannter Name = Klassisch.
  for skinIndex, skin in Skins:
    if cmpIgnoreCase(skin.name, name) == 0: return skinIndex
