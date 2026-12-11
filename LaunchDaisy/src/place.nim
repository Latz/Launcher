## Rand-Platzierung des Overlays (make.md §2.1) auf Basis von core/dpi_window.
import winim/lean
import ../../core/dpi_window

export dipToPx

type Placement* = object
  x*, y*, w*, h*: int32      ## Fenster in Pixeln
  dpi*: int32
  right*: bool               ## Rad am rechten Rand (Bogen wölbt sich nach links)
  yFocusDip*: float          ## Fokuslinie im Client, in DIPs

proc GetDpiForWindow*(h: HWND): UINT {.stdcall, dynlib: "user32", importc.}

proc place*(side: string, wDip, hDip: float): Placement =
  ## `side`: "left" | "right" | "auto" (nach Cursor-X relativ zur Monitor-Mitte).
  let m = queryMonitorForCursor()
  let wa = m.workPx
  result.dpi = m.dpi
  result.w = min(m.dipToPx(wDip.float32), wa.right - wa.left)
  result.h = min(m.dipToPx(hDip.float32), wa.bottom - wa.top)
  result.right = case side
    of "left": false
    of "right": true
    else: m.cursor.x >= (wa.left + wa.right) div 2
  # vertikal um den Cursor zentrieren, auf rcWork geklemmt
  let p = clampRectToWork(if result.right: wa.right - result.w else: wa.left, m.cursor.y - result.h div 2,
                          result.w, result.h, wa)
  result.x = p.x
  result.y = p.y
  let hAct = m.scaleToDip(result.h.float32).float
  let fy = m.scaleToDip((m.cursor.y - result.y).float32).float
  result.yFocusDip = clamp(fy, 0.2 * hAct, 0.8 * hAct)
