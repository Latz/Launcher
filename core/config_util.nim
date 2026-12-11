## Kleine Konfigurations-Helfer, die jeder Launcher braucht. Kein Win32.
import std/[os, strutils]

proc parseHexColor*(s: string): int =
  ## "#RRGGBB" oder "RRGGBB" -> 0xRRGGBB; -1 bei ungültiger Eingabe.
  let h = s.strip.strip(trailing = false, chars = {'#'})
  if h.len != 6 or not h.allCharsInSet(HexDigits): return -1
  parseHexInt(h)

proc appDataConfigPath*(dirName: string): string =
  ## %APPDATA%\<dirName>\config.json
  getEnv("APPDATA") / dirName / "config.json"

proc portableConfigPath*(dirName: string): string =
  ## Neben der .exe, falls dort eine config.json liegt (portabel); sonst %APPDATA%\<dirName>\config.json.
  let local = getAppDir() / "config.json"
  if fileExists(local): local else: appDataConfigPath(dirName)
