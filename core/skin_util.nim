## Shared building blocks for skins as JSON files: find files in the skin folder, read fields with checks. No Win32.
import std/[json, math, os, strutils]
import config_util

type SkinFieldError* = object of ValueError   ## msg = name of the invalid field

proc badField*(field: string) {.noreturn.} = raise newException(SkinFieldError, field)

proc section*(skinJson: JsonNode, name: string): JsonNode =
  ## Sub-object or nil if it is missing.
  result = skinJson{name}
  if result != nil and result.kind != JObject: badField(name)

proc read*(skinJson: JsonNode, name: string, value: var float, minimum, maximum: float) =
  ## If the field is missing, `v` stays unchanged (applies to all read variants).
  let fieldNode = skinJson{name}
  if fieldNode == nil: return
  if fieldNode.kind notin {JInt, JFloat}: badField(name)
  value = clamp(fieldNode.getFloat, minimum, maximum)

proc read*(skinJson: JsonNode, name: string, value: var bool) =
  let fieldNode = skinJson{name}
  if fieldNode == nil: return
  if fieldNode.kind != JBool: badField(name)
  value = fieldNode.getBool

proc read*(skinJson: JsonNode, name: string, value: var string) =
  let fieldNode = skinJson{name}
  if fieldNode == nil: return
  if fieldNode.kind != JString or fieldNode.getStr.len == 0: badField(name)
  value = fieldNode.getStr

proc readColor*(skinJson: JsonNode, name: string, value: var uint32) =
  ## "#RRGGBB"
  let fieldNode = skinJson{name}
  if fieldNode == nil: return
  let parsedColor = parseHexColor(fieldNode.getStr)
  if parsedColor < 0: badField(name)
  value = parsedColor.uint32

proc readColors*(skinJson: JsonNode, name: string, value: var seq[uint32]) =
  ## List of "#RRGGBB"; an empty list clears the inherited one.
  let list = skinJson{name}
  if list == nil: return
  if list.kind != JArray: badField(name)
  value = @[]
  for entryNode in list:
    let parsedColor = parseHexColor(entryNode.getStr)
    if parsedColor < 0: badField(name)
    value.add parsedColor.uint32

iterator skinFiles(dir: string): tuple[name, path: string] =
  for (kind, path) in walkDir(dir):
    let fileParts = splitFile(path)
    if kind in {pcFile, pcLinkToFile} and cmpIgnoreCase(fileParts.ext, ".json") == 0: yield (fileParts.name, path)

proc skinFile*(dir, name: string): string =
  ## File of a skin or "". Only compared against the names in the folder: a name never becomes a path.
  for (fileName, path) in skinFiles(dir):
    if cmpIgnoreCase(fileName, name) == 0: return path

proc listSkins*(dir: string, builtin: openArray[string]): seq[string] =
  ## Built-in skins first, then the custom ones. A file of the same name replaces the built-in skin.
  result = @builtin
  for (fileName, _) in skinFiles(dir):
    var known = false
    for builtinName in builtin: known = known or cmpIgnoreCase(builtinName, fileName) == 0
    if not known: result.add fileName

# --- colours and shapes ----------------------------------------------------------

proc mixColor*(fromColor, toColor: int, mixRatio: float32): int =
  ## Lineare Mischung zweier 0xRRGGBB-Farben (mixRatio = 0 -> fromColor, 1 -> toColor).
  for shift in [16, 8, 0]:
    let (fromChannel, toChannel) = ((fromColor shr shift) and 255, (toColor shr shift) and 255)
    result = result or (int(float32(fromChannel) + float32(toChannel - fromChannel) * mixRatio + 0.5) shl shift)

proc tintPixel*(argb: uint32, tint, dark: int, inverse: bool): uint32 =
  ## Tint pixels (0xAARRGGBB, not alpha-multiplied) by brightness. inverse = for a light background:
  ## bright areas become `dark`. The pedestal keeps black icons visible on a black background.
  let lum = float32(((argb shr 16) and 255) * 299 + ((argb shr 8) and 255) * 587 + (argb and 255) * 114) / 255000
  let tintedColor = if inverse: mixColor(tint, dark, 0.55 + 0.45 * lum) else: mixColor(dark, tint, 0.3 + 0.7 * lum)
  (argb and 0xFF000000'u32) or uint32(tintedColor)

proc tintPremultiplied*(argb: uint32, tint, dark: int, inverse = false): uint32 =
  ## Like tintPixel for pixels with premultiplied alpha.
  let alpha = argb shr 24
  if alpha == 0: return 0
  template each(packedPixel: uint32, channelExpression: untyped): uint32 =
    var packed = alpha shl 24
    for shift {.inject.} in [0, 8, 16]:
      let channel {.inject.} = (packedPixel shr shift) and 255
      packed = packed or (channelExpression shl shift)
    packed
  let straight = each(argb, min(255'u32, channel * 255 div alpha))
  each(tintPixel(straight, tint, dark, inverse), channel * alpha div 255)

proc elbow*(left, top, right, bottom, rail, bar, outer, inner: float32): seq[(float32, float32)] =
  ## Elbow from a rail (width `rail`) and a bar (height `bar`) with round outer and inner corner at (left, top).
  ## top > bottom spiegelt senkrecht: Winkel unten links.
  const Steps = 10
  let direction = if bottom > top: 1'f32 else: -1'f32
  for stepIndex in 0 .. Steps:   # outer corner, from the left edge to the bar
    let angle = float32(PI) / 2 * float32(stepIndex) / Steps
    result.add (left + outer * (1 - cos(angle)), top + direction * outer * (1 - sin(angle)))
  result.add (right, top)
  result.add (right, top + direction * bar)
  for stepIndex in 0 .. Steps:   # inner corner back to the rail
    let angle = float32(PI) / 2 * float32(stepIndex) / Steps
    result.add (left + rail + inner * (1 - sin(angle)), top + direction * (bar + inner * (1 - cos(angle))))
  result.add (left + rail, bottom)
  result.add (left, bottom)
