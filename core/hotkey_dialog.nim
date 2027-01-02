## Small window "press the new hotkey", opened from the tray menu; writes the result to the launcher's config file.
import winim/lean
import gettext_i18n
import config_util, core_text, dpi_window, hooks, hotkey, tray

useDomain "core"

const
  MsgCaptureDown = WM_APP + 1    # not WM_KEY_DOWN: Nim ignores underscores, it would hide WM_KEYDOWN; wParam = virtual key, lParam = modifiers
  MsgCaptureUp = WM_APP + 2
  DialogWidth = 420.0            # DIPs
  DialogHeight = 170.0

var
  dialog: HWND
  dialogDpi: int32
  keyHook: HHOOK
  shownHotkey, message: string
  heldKey: uint32                # auto-repeat must not count as pressing again
  takenHotkey: string            # refused once because another program owns it
  acceptedHotkey: string

proc keyHookProc(code: int32, wParam: WPARAM, lParam: LPARAM): LRESULT {.stdcall.} =
  ## A hook instead of WM_KEYDOWN: combinations with Win and hotkeys of other programs never reach a window.
  if code == HC_ACTION and GetForegroundWindow() == dialog:
    let virtualKey = cast[ptr KBDLLHOOKSTRUCT](lParam).vkCode.uint32
    let isModifier = virtualKey in [uint32 VK_SHIFT, VK_CONTROL, VK_MENU, VK_LWIN, VK_RWIN] or
                     virtualKey in uint32(VK_LSHIFT) .. uint32(VK_RMENU)
    let modifiers = pressedModifiers()
    # Alt+Tab, Alt+F4 and Alt+Esc keep their meaning; 0xFF is our own dummy key.
    let isSystemKey = modifiers == HkAlt and virtualKey in [uint32 VK_TAB, VK_F4, VK_ESCAPE]
    if not isModifier and not isSystemKey and virtualKey != 0xFF:
      if wParam == WM_KEYDOWN or wParam == WM_SYSKEYDOWN:
        PostMessageW(dialog, MsgCaptureDown, WPARAM virtualKey, LPARAM modifiers)
        if modifiers != 0: sendDummyKey()
        return 1
      PostMessageW(dialog, MsgCaptureUp, WPARAM virtualKey, 0)
  CallNextHookEx(0, code, wParam, lParam)

proc isFree(modifiers, virtualKey: uint32): bool =
  result = RegisterHotKey(dialog, 1, UINT modifiers, UINT virtualKey) != 0
  if result: UnregisterHotKey(dialog, 1)

proc onKeyDown(virtualKey, modifiers: uint32) =
  if virtualKey == heldKey: return
  heldKey = virtualKey
  acceptedHotkey = ""
  if virtualKey == VK_ESCAPE and modifiers == 0: DestroyWindow(dialog); return
  let pressedHotkey = hotkeyText(modifiers, virtualKey)
  if pressedHotkey.len == 0:
    message = if modifiers == 0: tr"Please press it together with Ctrl, Alt, Shift or Win."
              else: tr("This key cannot be used. Possible are A–Z, 0–9, F1–F24,\nSpace, Tab and Enter.")
  elif modifiers == HkShift and virtualKey notin 0x70'u32 .. 0x87'u32:
    message = tr"Shift alone is not enough, you could no longer type this key."
  else:
    shownHotkey = pressedHotkey
    if pressedHotkey != takenHotkey and not isFree(modifiers, virtualKey):
      takenHotkey = pressedHotkey
      message = tr("Already used by Windows or another program.\nPress it again to use it anyway, or press another one.")
    else:
      acceptedHotkey = pressedHotkey
      message = ""
  InvalidateRect(dialog, nil, TRUE)

proc drawLines(deviceContext: HDC, text: string, fontSize, weight: int32, top, bottom: float) =
  proc toPx(dip: float): int32 = int32(dip * dialogDpi.float / 96 + 0.5)
  let font = CreateFontW(-toPx(fontSize.float), 0, 0, 0, weight, 0, 0, 0, DEFAULT_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, "Segoe UI")
  let previousFont = SelectObject(deviceContext, font)
  var clientRect: RECT
  GetClientRect(dialog, clientRect.addr)
  var textRect = RECT(left: toPx(12), top: toPx(top), right: clientRect.right - toPx(12), bottom: toPx(bottom))
  DrawTextW(deviceContext, text, -1, textRect.addr, DT_CENTER or DT_NOPREFIX)
  SelectObject(deviceContext, previousFont)
  DeleteObject(font)

proc dialogProc(window: HWND, msg: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT {.stdcall.} =
  case msg
  of MsgCaptureDown: onKeyDown(uint32 wParam, uint32 lParam)
  of MsgCaptureUp:
    # Close on release: a key still held would trigger the freshly registered hotkey.
    if uint32(wParam) == heldKey:
      heldKey = 0
      if acceptedHotkey.len > 0: DestroyWindow(window)
  of WM_PAINT:
    var paintInfo: PAINTSTRUCT
    let deviceContext = BeginPaint(window, paintInfo.addr)
    SetBkMode(deviceContext, TRANSPARENT)
    SetTextColor(deviceContext, GetSysColor(COLOR_WINDOWTEXT))
    drawLines(deviceContext, shownHotkey, 26, 600, 18, 60)
    drawLines(deviceContext, message, 14, 400, 68, 120)
    EndPaint(window, paintInfo.addr)
  of WM_SYSCOMMAND:
    if (wParam and 0xFFF0) == SC_KEYMENU: return 0   # Alt alone must not open the window menu
    return DefWindowProcW(window, msg, wParam, lParam)
  of WM_DESTROY:
    UnhookWindowsHookEx(keyHook)
    (keyHook, dialog) = (HHOOK 0, HWND 0)
  else: return DefWindowProcW(window, msg, wParam, lParam)
  0

proc askHotkey(title, currentHotkey: string): string =
  ## Modal; "" = cancelled.
  let instance = GetModuleHandleW(nil)
  var windowClass = WNDCLASSEXW(cbSize: sizeof(WNDCLASSEXW).UINT, lpfnWndProc: dialogProc, hInstance: instance,
                                lpszClassName: "HotkeyDialog", hCursor: LoadCursorW(0, IDC_ARROW),
                                hbrBackground: HBRUSH(COLOR_WINDOW + 1), hIcon: appIcon())
  RegisterClassExW(windowClass.addr)      # fails harmlessly the second time
  let monitor = queryMonitorForCursor()
  dialogDpi = monitor.dpi
  let (width, height) = (monitor.dipToPx(DialogWidth), monitor.dipToPx(DialogHeight))
  let workArea = monitor.workPx
  (shownHotkey, message, heldKey, takenHotkey, acceptedHotkey) = (currentHotkey, tr("Press the new key combination.\nEsc cancels."), 0'u32, "", "")
  dialog = CreateWindowExW(WS_EX_TOPMOST, "HotkeyDialog", title, WS_CAPTION or WS_SYSMENU,
                           (workArea.left + workArea.right - width) div 2, (workArea.top + workArea.bottom - height) div 2,
                           width, height, 0, 0, instance, nil)
  if dialog == 0: return
  keyHook = SetWindowsHookExW(WH_KEYBOARD_LL, keyHookProc, instance, 0)
  showAndFocus(dialog)
  var windowMessage: MSG
  while dialog != 0 and GetMessageW(windowMessage.addr, 0, 0, 0) > 0:
    TranslateMessage(windowMessage.addr)
    DispatchMessageW(windowMessage.addr)
  if windowMessage.message == WM_QUIT: PostQuitMessage(int32 windowMessage.wParam)   # "Quit" while the dialog was open
  else: result = acceptedHotkey

proc changeHotkey*(owner: HWND, hotkeyId: int, programName, configPath, currentHotkey: string, section = ""): bool =
  ## Asks for a new hotkey and stores it. The current one is switched off meanwhile, so on `true` the caller has to
  ## load its configuration again, also after a cancel. `false`: the window is already open or the program is ending.
  if dialog != 0:
    showAndFocus(dialog)
    return false
  removeHotkey(owner, hotkeyId)
  let newHotkey = askHotkey(tr("$1 – Change hotkey", [programName]), currentHotkey)
  if newHotkey.len > 0:
    try: saveTextAtomic(configPath, withHotkey(readFile(configPath), newHotkey, section))
    except CatchableError as error:
      MessageBoxW(0, tr("The hotkey could not be saved.\n$1:\n$2", [configPath, error.msg]), programName, MB_ICONWARNING)
  IsWindow(owner) != 0
