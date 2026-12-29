import numpad

# keys -> digits: digit row, numpad with NumLock, numpad without NumLock (or with Shift)
const NavigationKeys = [0x2D, 0x23, 0x28, 0x22, 0x25, 0x0C, 0x27, 0x24, 0x26, 0x21]   # Ins End Down PgDn Left Clear Right Home Up PgUp
for digit in 0 .. 9:
  doAssert keyToDigit(0x30 + digit) == digit and keyToDigit(0x60 + digit) == digit
  doAssert keyToDigit(NavigationKeys[digit]) == digit and isNumpadNavigation(NavigationKeys[digit], false)
  # the separate arrow keys are for moving the selection
  doAssert keyToDigit(NavigationKeys[digit], isExtended = true) == NoDigit and not isNumpadNavigation(NavigationKeys[digit], true)
doAssert keyToDigit(0x2F) == NoDigit and keyToDigit(0x3A) == NoDigit and keyToDigit(0x6A) == NoDigit and keyToDigit(ord('N')) == NoDigit
doAssert not isNumpadNavigation(0x67, false)

# digits -> cells, as on the physical numpad
doAssert cellOf(keyToDigit(0x67)) == (0, 0)      # VK_NUMPAD7
doAssert cellOf(keyToDigit(0x63)) == (2, 2)      # VK_NUMPAD3
doAssert cellOf(9) == (0, 2) and cellOf(5) == (1, 1) and cellOf(1) == (2, 0)
for digit in 1 .. 9:
  let (row, column) = cellOf(digit)
  doAssert digitAt(row, column) == digit

# moving stops at the edges
doAssert neighbour(5, 1, 0) == 6 and neighbour(5, -1, 0) == 4 and neighbour(5, 0, -1) == 8 and neighbour(5, 0, 1) == 2
doAssert neighbour(7, -1, 0) == 7 and neighbour(7, 0, -1) == 7 and neighbour(3, 1, 0) == 3 and neighbour(3, 0, 1) == 3

# hit test: corners belong to the tile, the gap does not
for digit in 1 .. 9:
  let box = tileBox(digit)
  doAssert digitAtPoint((box.left + box.right) / 2, (box.top + box.bottom) / 2) == digit
  doAssert digitAtPoint(box.left, box.top) == digit and digitAtPoint(box.right - 0.1, box.bottom - 0.1) == digit
  doAssert digitAtPoint(box.right + 1, box.top + 1) == NoDigit and digitAtPoint(box.left + 1, box.top - 1) == NoDigit
  doAssert insidePanel(box.left, box.top) and insidePanel(box.right, box.bottom)
doAssert digitAtPoint(WindowWidth / 2, footerBox().top + 5) == 0 and insidePanel(footerBox().right, footerBox().bottom)
doAssert digitAtPoint(0, 0) == NoDigit and not insidePanel(1, 1) and not insidePanel(WindowWidth - 1, WindowHeight / 2)
echo "numpad ok"
