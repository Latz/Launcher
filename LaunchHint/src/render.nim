## Direct2D overlay in the style of LaunchLeader: header line with input, tiles with abbreviation, footer line.
## Drawing only happens on open and on a key press.
import std/[math, os, strutils]
import winim/lean
import gettext_i18n
import config
import ../../core/overlay_renderer

useDomain "launchhint"

const
  W* = 720.0               # width in DIPs
  Radius = 12.0
  Head = 54.0
  Foot = 46.0
  RowH = 46.0
  GridPad = 12.0
  Side = 22.0
  Icon = 20.0
  # Colours
  Bg = 0x0F141C
  White = 0xFFFFFF
  TextColor = 0xE6EDF3
  DimColor = 0x7D8590
  BadgeBg = 0x1B2432
  Accent = 0x5CE1E6

var
  pathTextFormat, infoTextFormat, badgeTextFormat, labelTextFormat, footerTextFormat: ptr IDWriteTextFormat

proc initRenderer*() =
  initGraphics()
  # Cascadia Mono only exists from Windows 11; a missing name would fall back to a proportional font
  let monospaceFont = if fileExists(getEnv("WINDIR") / "Fonts" / "CascadiaMono.ttf"): "Cascadia Mono" else: "Consolas"
  pathTextFormat = textFormat(16, 400, DWRITE_TEXT_ALIGNMENT_LEADING, family = monospaceFont)
  infoTextFormat = textFormat(12, 400, DWRITE_TEXT_ALIGNMENT_TRAILING)
  badgeTextFormat = textFormat(15, 400, DWRITE_TEXT_ALIGNMENT_CENTER, family = monospaceFont)
  labelTextFormat = textFormat(15, 400, DWRITE_TEXT_ALIGNMENT_LEADING, ellipsis = true)
  footerTextFormat = textFormat(12.5, 400, DWRITE_TEXT_ALIGNMENT_LEADING)

proc heightFor*(items, columns: int): float =
  ## Height in DIPs for `items` tiles.
  Head + 2 * GridPad + ceil(items / columns).float * RowH + Foot

proc hline(lineY: float) =
  paint(White, 0.06)
  renderTarget.drawLine(D2D1_POINT_2F(x: Side.float32, y: lineY.float32), D2D1_POINT_2F(x: float32(W - Side), y: lineY.float32), brush, 1)

proc draw*(hwnd: HWND, dpi: int32, cfg: Config, hints, iconSources: seq[string], typed: string) =
  let totalHeight = heightFor(cfg.items.len, cfg.columns)
  beginFrame(hwnd, dpi)                                         # transparent: only the rounded box is visible
  let box = rounded(rect(0.5, 0.5, W - 0.5, totalHeight - 0.5), Radius)
  paint(Bg, 0.92); renderTarget.fillRoundedRect(box, brush)
  paint(White, 0.08); renderTarget.drawRoundedRect(box, brush, 1)

  # header line
  paint(TextColor); renderTarget.drawText("HINT  >  " & typed.toUpperAscii & "_", pathTextFormat, rect(Side, 0, W - 260, Head), brush)
  paint(DimColor); renderTarget.drawText(tr"TWO KEYS TO LAUNCH  •  ESC TO CANCEL", infoTextFormat, rect(W - 320, 0, W - Side, Head), brush)
  hline(Head)

  # tiles: matching ones bright, the rest dimmed
  let columnWidth = (W - 2 * Side) / cfg.columns.float
  for itemIndex, item in cfg.items:
    let cellX = Side + (itemIndex mod cfg.columns).float * columnWidth
    let cellY = Head + GridPad + (itemIndex div cfg.columns).float * RowH
    let hit = hints[itemIndex].len > 0 and hints[itemIndex].startsWith(typed)
    let alpha = if hit: 1.0 else: 0.3
    let badge = rect(cellX, cellY + 8, cellX + 40, cellY + RowH - 8)
    paint(BadgeBg, alpha); renderTarget.fillRoundedRect(rounded(badge, 4), brush)
    paint(White, 0.05 * alpha); renderTarget.drawRoundedRect(rounded(badge, 4), brush, 1)
    paint(Accent, alpha); renderTarget.drawText(hints[itemIndex].toUpperAscii, badgeTextFormat, badge, brush)
    let iconY = cellY + (RowH - Icon) / 2
    let iconBitmap = icons.bitmap(renderTarget, iconSources[itemIndex])
    if iconBitmap != nil: renderTarget.drawBitmap(iconBitmap, rect(cellX + 50, iconY, cellX + 50 + Icon, iconY + Icon), alpha.float32)
    paint(TextColor, alpha)
    renderTarget.drawText(item.label, labelTextFormat, rect(cellX + 58 + Icon, cellY, cellX + columnWidth - 8, cellY + RowH), brush, clip = true)

  # footer line
  let footerY = totalHeight - Foot
  hline(footerY)
  paint(DimColor)
  renderTarget.drawText((if typed.len > 0: tr"[⌫] Back" & "      " else: "") & tr"[Esc] Cancel", footerTextFormat, rect(Side, footerY, W - Side, totalHeight), brush)
  endFrame()
