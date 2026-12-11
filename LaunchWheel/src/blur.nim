## Box blur on BGRA pixels (three passes ~ Gaussian). Pure Nim, tested in tests/tblur.nim.

proc blurPass(src: openArray[uint32], dst: var seq[uint32], w, h, r, step, lineStep: int) =
  ## One 1-D running-sum pass; step = 1 (rows) or w (columns). Edges are clamped.
  let (n, lines) = if step == 1: (w, h) else: (h, w)
  let span = 2 * r + 1
  for line in 0 ..< lines:
    let base = line * lineStep
    var sb, sg, sr = 0
    template px(i: int): uint32 = src[base + clamp(i, 0, n - 1) * step]
    for i in -r .. r:
      let p = px(i)
      sb += int(p and 0xFF); sg += int((p shr 8) and 0xFF); sr += int((p shr 16) and 0xFF)
    for i in 0 ..< n:
      dst[base + i * step] = 0xFF000000'u32 or uint32(sr div span) shl 16 or
                             uint32(sg div span) shl 8 or uint32(sb div span)
      let a = px(i + r + 1)
      let b = px(i - r)
      sb += int(a and 0xFF) - int(b and 0xFF)
      sg += int((a shr 8) and 0xFF) - int((b shr 8) and 0xFF)
      sr += int((a shr 16) and 0xFF) - int((b shr 16) and 0xFF)

proc boxBlur*(px: var seq[uint32], w, h, r: int, passes = 3) =
  ## In place; result is opaque (alpha 255), as the screen capture behind the wheel.
  var tmp = newSeq[uint32](px.len)
  for _ in 1 .. passes:
    blurPass(px, tmp, w, h, r, 1, w)    # rows
    blurPass(tmp, px, w, h, r, w, 1)    # columns
