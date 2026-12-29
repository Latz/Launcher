## The numpad: which key is which digit, where the digit sits in the 3x3 grid, and which tile is under a point.
## Pure Nim (no Win32), tested in tests/tnumpad.nim.

type
  Slot* = object
    name*, subtitle*: string
    path*: string                    ## empty = nothing assigned
    args*, workdir*: string
    icon*: string                    ## optional file to take the icon from
  SlotSet* = array[1 .. 9, Slot]     ## one layer, indexed by the digit on the key

  Box* = object                      ## DIPs, relative to the window
    left*, top*, right*, bottom*: float

const
  NoDigit* = -1

  Margin* = 10.0                     # transparent rim around the panel, room for the soft shadow
  PanelPadding = 16.0
  TileWidth = 140.0
  TileHeight = 104.0
  TileGap = 10.0
  FooterHeight = 30.0
  FooterGap = 6.0
  FooterBottom = 8.0
  WindowWidth* = 2 * (Margin + PanelPadding) + 3 * TileWidth + 2 * TileGap
  FooterTop = Margin + PanelPadding + 3 * TileHeight + 2 * TileGap + FooterGap
  WindowHeight* = FooterTop + FooterHeight + FooterBottom + Margin

# --- Keys --------------------------------------------------------------------------

proc navigationDigit(virtualKey: int): int =
  ## Digit on the numpad key that sends this code while NumLock is off (or Shift is held).
  case virtualKey
  of 0x2D: 0      # VK_INSERT
  of 0x23: 1      # VK_END
  of 0x28: 2      # VK_DOWN
  of 0x22: 3      # VK_NEXT
  of 0x25: 4      # VK_LEFT
  of 0x0C: 5      # VK_CLEAR
  of 0x27: 6      # VK_RIGHT
  of 0x24: 7      # VK_HOME
  of 0x26: 8      # VK_UP
  of 0x21: 9      # VK_PRIOR
  else: NoDigit

proc isNumpadNavigation*(virtualKey: int, isExtended: bool): bool =
  ## The separate arrow and Home/End keys send the same codes, but with the extended bit.
  not isExtended and navigationDigit(virtualKey) != NoDigit

proc keyToDigit*(virtualKey: int, isExtended = false): int =
  ## 0..9 for the digit row and the numpad (whatever the state of NumLock), otherwise NoDigit.
  case virtualKey
  of 0x30 .. 0x39: virtualKey - 0x30             # digit row
  of 0x60 .. 0x69: virtualKey - 0x60             # VK_NUMPAD0 .. VK_NUMPAD9
  else: (if isExtended: NoDigit else: navigationDigit(virtualKey))

# --- Grid --------------------------------------------------------------------------

proc cellOf*(digit: range[1 .. 9]): tuple[row, column: int] =
  ## 7 8 9 is the top row, 1 2 3 the bottom one.
  (2 - (digit - 1) div 3, (digit - 1) mod 3)

proc digitAt*(row, column: range[0 .. 2]): int = (2 - row) * 3 + column + 1

proc neighbour*(digit: range[1 .. 9], columnStep, rowStep: int): int =
  ## Next tile in that direction; stays at the edge.
  let (row, column) = cellOf(digit)
  digitAt(clamp(row + rowStep, 0, 2), clamp(column + columnStep, 0, 2))

# --- Geometry ------------------------------------------------------------------------

proc contains(box: Box, x, y: float): bool = x >= box.left and x < box.right and y >= box.top and y < box.bottom

proc tileBox*(digit: range[1 .. 9]): Box =
  let (row, column) = cellOf(digit)
  result.left = Margin + PanelPadding + column.float * (TileWidth + TileGap)
  result.top = Margin + PanelPadding + row.float * (TileHeight + TileGap)
  result.right = result.left + TileWidth
  result.bottom = result.top + TileHeight

proc panelBox*(): Box = Box(left: Margin, top: Margin, right: WindowWidth - Margin, bottom: WindowHeight - Margin)

proc footerBox*(): Box =
  ## The wide 0 key below the grid.
  Box(left: Margin + PanelPadding, top: FooterTop, right: WindowWidth - Margin - PanelPadding, bottom: FooterTop + FooterHeight)

proc digitAtPoint*(x, y: float): int =
  ## 1..9 = tile, 0 = footer, NoDigit = gap or outside.
  if footerBox().contains(x, y): return 0
  for digit in 1 .. 9:
    if tileBox(digit).contains(x, y): return digit
  NoDigit

proc insidePanel*(x, y: float): bool = panelBox().contains(x, y)
