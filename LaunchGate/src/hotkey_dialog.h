// Small window "press the new hotkey", opened from the tray menu. Same behaviour as core/hotkey_dialog.nim of the
// Nim launchers, except that a hotkey owned by another program is always refused (LaunchGate has no hook fallback).
// Included by main.cpp after parseHotkey/readFile.
#pragma once

static std::string hotkeyText(UINT mods, UINT vk) {  // inverse of parseHotkey, "" = not supported
  std::string key;
  if ((vk >= '0' && vk <= '9') || (vk >= 'A' && vk <= 'Z')) key = (char)vk;
  else if (vk >= VK_F1 && vk <= VK_F24) key = "F" + std::to_string(vk - VK_F1 + 1);
  else if (vk == VK_SPACE) key = "Space";
  if (key.empty() || !mods) return "";
  return std::string(mods & MOD_WIN ? "Win+" : "") + (mods & MOD_CONTROL ? "Ctrl+" : "") + (mods & MOD_ALT ? "Alt+" : "") +
         (mods & MOD_SHIFT ? "Shift+" : "") + key;
}

// Config text with a new top-level "hotkey" value; everything else stays as the user wrote it. "" = text is not valid.
static std::string withHotkey(const std::string& text, const std::string& hotkey) {
  const size_t start = text.compare(0, 3, "\xEF\xBB\xBF") ? 0 : 3;
  auto parse = [&](const std::string& t, J& root) { const char* p = t.c_str() + start; return jval(p, root, 0) && root.t == 'o'; };
  auto stored = [&](const J& root) { const J* j = root.get("hotkey"); return j && j->t == 's' && j->s == hotkey; };
  J before; if (!parse(text, before)) return "";
  const size_t key = text.find("\"hotkey\"");
  if (key != std::string::npos) {
    const size_t colon = text.find(':', key + 8), open = text.find('"', colon + 1), close = text.find('"', open + 1);
    if (colon != std::string::npos && open != std::string::npos && close != std::string::npos) {
      const std::string changed = text.substr(0, open + 1) + hotkey + text.substr(close);
      J after; if (parse(changed, after) && stored(after) && after.o.size() == before.o.size()) return changed;
    }
  }
  // Key missing or not a plain string: insert it in front, the first occurrence wins when reading.
  const size_t brace = text.find('{');
  return text.substr(0, brace + 1) + "\n  \"hotkey\": \"" + hotkey + "\"" + (before.o.empty() ? "" : ",") + text.substr(brace + 1);
}

static HWND hkDialog;
static HHOOK hkHook;
static UINT hkDpi = 96, hkHeld;          // hkHeld: auto-repeat must not count as pressing again
static std::wstring hkShown, hkMessage;
static std::string hkAccepted;
static const UINT WM_HK_DOWN = WM_APP + 1, WM_HK_UP = WM_APP + 2;

// A hook instead of WM_KEYDOWN: combinations with Win and hotkeys of other programs never reach a window.
static LRESULT CALLBACK hkHookProc(int code, WPARAM wp, LPARAM lp) {
  if (code == HC_ACTION && GetForegroundWindow() == hkDialog) {
    const UINT vk = ((KBDLLHOOKSTRUCT*)lp)->vkCode;
    auto held = [](int k) { return GetAsyncKeyState(k) < 0; };
    const UINT mods = (held(VK_MENU) ? MOD_ALT : 0) | (held(VK_CONTROL) ? MOD_CONTROL : 0) | (held(VK_SHIFT) ? MOD_SHIFT : 0) |
                      (held(VK_LWIN) || held(VK_RWIN) ? MOD_WIN : 0);
    const bool modifier = vk == VK_SHIFT || vk == VK_CONTROL || vk == VK_MENU || vk == VK_LWIN || vk == VK_RWIN || (vk >= VK_LSHIFT && vk <= VK_RMENU);
    const bool systemKey = mods == MOD_ALT && (vk == VK_TAB || vk == VK_F4 || vk == VK_ESCAPE);
    if (!modifier && !systemKey && vk != 0xFF) {   // 0xFF: our own dummy key
      if (wp == WM_KEYDOWN || wp == WM_SYSKEYDOWN) {
        PostMessageW(hkDialog, WM_HK_DOWN, vk, mods);
        if (mods) { keybd_event(0xFF, 0, 0, 0); keybd_event(0xFF, 0, KEYEVENTF_KEYUP, 0); }   // releasing Win must not open the start menu
        return 1;
      }
      PostMessageW(hkDialog, WM_HK_UP, vk, 0);
    }
  }
  return CallNextHookEx(nullptr, code, wp, lp);
}

static void hkKeyDown(UINT vk, UINT mods) {
  if (vk == hkHeld) return;
  hkHeld = vk; hkAccepted.clear();
  if (vk == VK_ESCAPE && !mods) { DestroyWindow(hkDialog); return; }
  const std::string text = hotkeyText(mods, vk);
  if (text.empty()) hkMessage = !mods ? L"Bitte zusammen mit Strg, Alt, Umschalt oder Win drücken."
                                      : L"Diese Taste geht nicht. Möglich sind A–Z, 0–9, F1–F24\nund die Leertaste.";
  else if (mods == MOD_SHIFT && (vk < VK_F1 || vk > VK_F24)) hkMessage = L"Umschalt allein reicht nicht, die Taste würde beim Tippen fehlen.";
  else {
    hkShown = W16(text);
    if (RegisterHotKey(hkDialog, 1, mods, vk)) { UnregisterHotKey(hkDialog, 1); hkAccepted = text; hkMessage.clear(); }
    else hkMessage = L"Schon von Windows oder einem anderen Programm belegt.\nBitte eine andere Kombination drücken.";
  }
  InvalidateRect(hkDialog, nullptr, TRUE);
}

static LRESULT CALLBACK hkProc(HWND h, UINT msg, WPARAM wp, LPARAM lp) {
  auto px = [](float dip) { return (int)(dip * hkDpi / 96 + .5f); };
  switch (msg) {
    case WM_HK_DOWN: hkKeyDown((UINT)wp, (UINT)lp); return 0;
    case WM_HK_UP:   // close on release: a key still held would trigger the freshly registered hotkey
      if (wp == hkHeld) { hkHeld = 0; if (!hkAccepted.empty()) DestroyWindow(h); }
      return 0;
    case WM_PAINT: {
      PAINTSTRUCT ps; HDC dc = BeginPaint(h, &ps);
      SetBkMode(dc, TRANSPARENT); SetTextColor(dc, GetSysColor(COLOR_WINDOWTEXT));
      RECT rc; GetClientRect(h, &rc);
      auto lines = [&](const std::wstring& s, float size, int weight, float top, float bottom) {
        HFONT f = CreateFontW(-px(size), 0, 0, 0, weight, 0, 0, 0, DEFAULT_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, L"Segoe UI");
        HGDIOBJ old = SelectObject(dc, f);
        RECT r{px(12), px(top), rc.right - px(12), px(bottom)};
        DrawTextW(dc, s.c_str(), -1, &r, DT_CENTER | DT_NOPREFIX);
        SelectObject(dc, old); DeleteObject(f);
      };
      lines(hkShown, 26, 600, 18, 60); lines(hkMessage, 14, 400, 68, 120);
      EndPaint(h, &ps); return 0;
    }
    case WM_SYSCOMMAND: if ((wp & 0xFFF0) == SC_KEYMENU) return 0; break;   // Alt alone must not open the window menu
    case WM_DESTROY: UnhookWindowsHookEx(hkHook); hkHook = nullptr; hkDialog = nullptr; return 0;
  }
  return DefWindowProcW(h, msg, wp, lp);
}

// Modal; "" = cancelled or the program is ending.
static std::string askHotkey(const std::string& current) {
  HINSTANCE inst = GetModuleHandleW(nullptr);
  WNDCLASSW wc{}; wc.lpfnWndProc = hkProc; wc.hInstance = inst; wc.lpszClassName = L"LaunchGateHotkey";
  wc.hCursor = LoadCursor(nullptr, IDC_ARROW); wc.hbrBackground = (HBRUSH)(COLOR_WINDOW + 1); wc.hIcon = LoadIconW(inst, MAKEINTRESOURCEW(1));
  RegisterClassW(&wc);                   // fails harmlessly the second time
  POINT pt; GetCursorPos(&pt);
  HMONITOR mon = MonitorFromPoint(pt, MONITOR_DEFAULTTONEAREST);
  MONITORINFO mi{sizeof mi}; GetMonitorInfoW(mon, &mi);
  UINT dx, dy; hkDpi = SUCCEEDED(GetDpiForMonitor(mon, MDT_EFFECTIVE_DPI, &dx, &dy)) ? dx : 96;
  const int w = MulDiv(420, hkDpi, 96), h = MulDiv(170, hkDpi, 96);
  hkShown = W16(current); hkMessage = L"Neue Tastenkombination drücken.\nEsc bricht ab."; hkHeld = 0; hkAccepted.clear();
  hkDialog = CreateWindowExW(WS_EX_TOPMOST, wc.lpszClassName, L"LaunchGate – Hotkey ändern", WS_CAPTION | WS_SYSMENU,
                             (mi.rcWork.left + mi.rcWork.right - w) / 2, (mi.rcWork.top + mi.rcWork.bottom - h) / 2, w, h, nullptr, nullptr, inst, nullptr);
  if (!hkDialog) return "";
  hkHook = SetWindowsHookExW(WH_KEYBOARD_LL, hkHookProc, inst, 0);
  ShowWindow(hkDialog, SW_SHOW); SetForegroundWindow(hkDialog);
  MSG m{};
  while (hkDialog && GetMessageW(&m, nullptr, 0, 0) > 0) { TranslateMessage(&m); DispatchMessageW(&m); }
  if (m.message == WM_QUIT) { PostQuitMessage((int)m.wParam); return ""; }   // "Beenden" while the dialog was open
  return hkAccepted;
}

// Write next to the file first, then replace it: an abort in between leaves the old config intact.
static bool saveHotkey(const std::wstring& path, const std::string& hotkey) {
  const std::string text = withHotkey(readFile(path), hotkey);
  const std::wstring tmp = path + L".tmp";
  if (text.empty()) return false;
  writeFile(tmp, text);
  return readFile(tmp) == text && MoveFileExW(tmp.c_str(), path.c_str(), MOVEFILE_REPLACE_EXISTING);
}
