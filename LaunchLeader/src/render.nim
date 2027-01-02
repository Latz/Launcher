## Direct2D overlay in "stealth glass" style: header line (path), grid of the current level, footer line.
## Drawing only happens on fade-in and on a key press.
import std/[math, os]
import winim/lean
import gettext_i18n
import config, leader
import ../../core/overlay_renderer

useDomain "launchleader"

const
  W* = 720.0               # width in DIPs
  Radius = 12.0
  Head = 54.0
  Foot = 46.0
  RowH = 46.0
  GridPad = 12.0
  Side = 22.0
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
  ## Height in DIPs for a level with `items` entries.
  Head + 2 * GridPad + ceil(items / columns).float * RowH + Foot

proc hline(lineY, totalHeight: float) =
  paint(White, 0.06)
  renderTarget.drawLine(D2D1_POINT_2F(x: Side.float32, y: lineY.float32), D2D1_POINT_2F(x: float32(W - Side), y: lineY.float32), brush, 1)

proc draw*(hwnd: HWND, dpi: int32, leader: Leader, cfg: Config) =
  let currentLevel = leader.level
  let totalHeight = heightFor(currentLevel.children.len, cfg.columns)
  beginFrame(hwnd, dpi)                                         # transparent: only the rounded box is visible
  let box = rounded(rect(0.5, 0.5, W - 0.5, totalHeight - 0.5), Radius)
  paint(Bg, 0.92); renderTarget.fillRoundedRect(box, brush)
  paint(White, 0.08); renderTarget.drawRoundedRect(box, brush, 1)

  # header line
  paint(TextColor); renderTarget.drawText(leader.pathText, pathTextFormat, rect(Side, 0, W - 260, Head), brush)
  paint(DimColor); renderTarget.drawText(tr("DELAY: $1 ms  •  ESC TO CANCEL", [$cfg.delayMs]), infoTextFormat, rect(W - 300, 0, W - Side, Head), brush)
  hline(Head, totalHeight)

  # grid
  let columnWidth = (W - 2 * Side) / cfg.columns.float
  for childIndex, childNode in currentLevel.children:
    let cellX = Side + (childIndex mod cfg.columns).float * columnWidth
    let cellY = Head + GridPad + (childIndex div cfg.columns).float * RowH
    let badge = rect(cellX, cellY + 8, cellX + 40, cellY + RowH - 8)
    paint(BadgeBg); renderTarget.fillRoundedRect(rounded(badge, 4), brush)
    paint(White, 0.05); renderTarget.drawRoundedRect(rounded(badge, 4), brush, 1)
    paint(Accent); renderTarget.drawText("[" & $childNode.key & "]", badgeTextFormat, badge, brush)
    let group = childNode.children.len > 0
    if group: paint(Accent) else: paint(TextColor)
    renderTarget.drawText((if group: "+ " & childNode.label & "…" else: childNode.label), labelTextFormat, rect(cellX + 50, cellY, cellX + columnWidth - 8, cellY + RowH), brush, clip = true)

  # footer line
  let footerY = totalHeight - Foot
  hline(footerY, totalHeight)
  var footerText = ""
  if leader.stack.len > 1:
    let currentKey = leader.level.key
    footerText.add tr("[⌫] Back ($1)", [if currentKey == RecentKey: tr"Space" else: $currentKey]) & "      "
  footerText.add tr"[Esc] Cancel"
  if leader.stack.len == 1 and leader.recent.len > 0: footerText.add "      " & tr"[Space] Recent programs"
  paint(DimColor); renderTarget.drawText(footerText, footerTextFormat, rect(Side, footerY, W - Side, totalHeight), brush)
  endFrame()
