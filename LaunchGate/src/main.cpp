// LaunchGate - Meilenstein 2: + config.json, .lnk-Aufloesung, DIP-Hit-Testing, Maus-Aktionen.
#define UNICODE
#define _UNICODE
#define WINVER 0x0A00
#define _WIN32_WINNT 0x0A00
#include <windows.h>
#include <shellapi.h>
#include <shellscalingapi.h>
#include <d2d1.h>
#include <d2d1helper.h>
#include <dwrite.h>
#include <cmath>
#include <cwchar>
#include <algorithm>
#include <string>
#include <vector>
#include <cstring>
#include <cctype>
#include <windowsx.h>
#include <shlobj.h>
#include <shlwapi.h>
#include <commoncontrols.h>
#include <cstdint>
using namespace D2D1;


// ---- Geometrie in DIPs (96-DPI-Basis); Fenster = W x H, Kreuzmitte (MX,MY) ----
static const float W = 900, H = 650, MX = 450, MY = 304, CORE_R = 88;
static const float UX[4] = {0, -1, 0, 1}, UY[4] = {-1, 0, 1, 0};   // Richtungsvektoren
static const float PD[4] = {221, 298, 221, 298}, PH[4] = {67, 138, 67, 138};  // Root-Panel: Abstand / halbe Ausdehnung
static const float ID[4] = {172, 210, 172, 210}, IH[4] = {56, 52, 56, 52};    // Branch-Kachel
static const wchar_t *DG[4] = {L"▲", L"◄", L"▼", L"►"}, *KEYS[4] = {L"W", L"A", L"S", L"D"};

// ---- Konfiguration (config.json) ----
struct Item { std::wstring label, target, args, workdir; };
struct Gate { std::wstring label, title; UINT32 color = 0x8899AA; Item items[4]; };
static Gate GATES[4];
static bool OPEN_AT_CURSOR = true, SHOW_BG = false;
static float BASE_A = .82f;  // glass_opacity: Deckkraft des dunklen Milchglases unter Panels/Kern/Fusszeile (ohne Karte)
static UINT HOTKEY_MOD = MOD_ALT | MOD_NOREPEAT, HOTKEY_VK = VK_SPACE;
static float K = 1;  // arm_radius_dip / 298: skaliert das gesamte Kreuz
static std::wstring cfgPath, footer;
static const char* DN[4] = {"up", "left", "down", "right"};

static const char* DEFAULT_JSON = R"JSON({
  "hotkey": "Alt+Space",
  "open_at_cursor": true,
  "show_background": false,
  "glass_opacity": 0.82,
  "arm_radius_dip": 298,
  "gates": {
    "up": { "label": "WEB", "color": "#6FA8FF", "items": {
      "up":    { "label": "Browser", "target": "https://duckduckgo.com", "args": "", "workdir": "" },
      "left":  { "label": "Mail", "target": "mailto:", "args": "", "workdir": "" },
      "down":  { "label": "Chat", "target": "https://web.telegram.org", "args": "", "workdir": "" },
      "right": { "label": "Feeds", "target": "https://news.ycombinator.com", "args": "", "workdir": "" } } },
    "left": { "label": "TOOLS", "color": "#5FD6A0", "items": {
      "up":    { "label": "Calc", "target": "calc.exe", "args": "", "workdir": "" },
      "left":  { "label": "Notepad", "target": "notepad.exe", "args": "", "workdir": "" },
      "down":  { "label": "Paint", "target": "mspaint.exe", "args": "", "workdir": "" },
      "right": { "label": "Snip", "target": "snippingtool.exe", "args": "", "workdir": "" } } },
    "down": { "label": "SYSTEM", "color": "#F07F85", "items": {
      "up":    { "label": "Files", "target": "explorer.exe", "args": "", "workdir": "" },
      "left":  { "label": "TaskMgr", "target": "taskmgr.exe", "args": "", "workdir": "" },
      "down":  { "label": "Settings", "target": "ms-settings:", "args": "", "workdir": "" },
      "right": { "label": "Audio", "target": "ms-settings:sound", "args": "", "workdir": "" } } },
    "right": { "label": "CODE", "color": "#F2A65A", "items": {
      "up":    { "label": "Editor", "target": "code", "args": "", "workdir": "" },
      "left":  { "label": "Terminal", "target": "cmd.exe", "args": "", "workdir": "" },
      "down":  { "label": "Git", "target": "https://github.com", "args": "", "workdir": "" },
      "right": { "label": "Shell", "target": "powershell.exe", "args": "", "workdir": "" } } }
  }
}
)JSON";

// Minimaler JSON-Parser (UTF-8). shortcut: keine Surrogate-Paare in \u-Escapes, bei Bedarf erweitern.
struct J {
  char t = 0; std::string s; double n = 0; bool b = false;
  std::vector<J> a; std::vector<std::pair<std::string, J>> o;
  const J* get(const char* k) const { for (auto& p : o) if (p.first == k) return &p.second; return nullptr; }
};
static void jws(const char*& p) { while (*p == ' ' || *p == '\t' || *p == '\n' || *p == '\r') p++; }
static bool jstr(const char*& p, std::string& out) {  // p steht auf '"'
  p++;
  while (*p && *p != '"') {
    if (*p != '\\') { out += *p++; continue; }
    p++;
    switch (*p) {
      case 'n': out += '\n'; break; case 't': out += '\t'; break; case 'r': out += '\r'; break;
      case 'b': out += '\b'; break; case 'f': out += '\f'; break;
      case 'u': {
        unsigned cp = 0;
        for (int i = 1; i <= 4; i++) {
          if (!isxdigit((unsigned char)p[i])) return false;
          cp = cp * 16 + (p[i] <= '9' ? p[i] - '0' : (p[i] | 32) - 'a' + 10);
        }
        p += 4;
        if (cp < 0x80) out += (char)cp;
        else if (cp < 0x800) { out += (char)(0xC0 | cp >> 6); out += (char)(0x80 | (cp & 63)); }
        else { out += (char)(0xE0 | cp >> 12); out += (char)(0x80 | ((cp >> 6) & 63)); out += (char)(0x80 | (cp & 63)); }
        break;
      }
      case 0: return false;
      default: out += *p;  // \" \\ \/
    }
    p++;
  }
  if (*p != '"') return false;
  p++; return true;
}
static bool jval(const char*& p, J& v, int depth) {
  if (depth > 32) return false;
  jws(p);
  if (*p == '"') { v.t = 's'; return jstr(p, v.s); }
  if (*p == '{' || *p == '[') {
    const bool obj = *p == '{'; const char close = obj ? '}' : ']';
    v.t = obj ? 'o' : 'a'; p++; jws(p);
    if (*p == close) { p++; return true; }
    for (;;) {
      std::string k; jws(p);
      if (obj) { if (*p != '"' || !jstr(p, k)) return false; jws(p); if (*p != ':') return false; p++; }
      J c; if (!jval(p, c, depth + 1)) return false;
      if (obj) v.o.emplace_back(std::move(k), std::move(c)); else v.a.push_back(std::move(c));
      jws(p);
      if (*p == ',') { p++; continue; }
      if (*p == close) { p++; return true; }
      return false;
    }
  }
  if (!strncmp(p, "true", 4)) { v.t = 'b'; v.b = true; p += 4; return true; }
  if (!strncmp(p, "false", 5)) { v.t = 'b'; p += 5; return true; }
  if (!strncmp(p, "null", 4)) { p += 4; return true; }
  char* end; v.n = strtod(p, &end);
  if (end == p) return false;
  v.t = 'n'; p = end; return true;
}

static std::wstring W16(const std::string& s) {
  int n = MultiByteToWideChar(CP_UTF8, 0, s.data(), (int)s.size(), nullptr, 0);
  std::wstring w(n, 0); MultiByteToWideChar(CP_UTF8, 0, s.data(), (int)s.size(), w.data(), n);
  return w;
}
static std::wstring str(const J* j, const wchar_t* def) { return j && j->t == 's' ? W16(j->s) : def; }

static bool parseHotkey(const std::string& s, UINT& mod, UINT& vk) {  // z.B. "Alt+Space", "Ctrl+Shift+F9"
  mod = MOD_NOREPEAT; vk = 0;
  for (size_t i = 0; i <= s.size();) {
    size_t j = s.find('+', i); if (j == std::string::npos) j = s.size();
    std::string t = s.substr(i, j - i);
    for (auto& c : t) c = (char)tolower((unsigned char)c);
    int fn = t.size() >= 2 && t[0] == 'f' ? atoi(t.c_str() + 1) : 0;
    if (t == "alt") mod |= MOD_ALT; else if (t == "ctrl" || t == "control") mod |= MOD_CONTROL;
    else if (t == "shift") mod |= MOD_SHIFT; else if (t == "win") mod |= MOD_WIN;
    else if (t == "space") vk = VK_SPACE;
    else if (t.size() == 1 && isalnum((unsigned char)t[0])) vk = (UINT)toupper((unsigned char)t[0]);
    else if (fn >= 1 && fn <= 24) vk = VK_F1 + fn - 1;
    else return false;
    i = j + 1;
  }
  return vk && (mod & ~(UINT)MOD_NOREPEAT);
}

// Parst und uebernimmt die Konfiguration atomar: bei Fehler bleibt alles unveraendert.
static bool applyConfig(const std::string& txt) {
  const char* p = txt.c_str();
  if (!strncmp(p, "\xEF\xBB\xBF", 3)) p += 3;
  J root;
  if (!jval(p, root, 0) || root.t != 'o') return false;
  UINT mod, vk; std::string hk = "Alt+Space";
  if (const J* j = root.get("hotkey")) { if (j->t != 's') return false; hk = j->s; }
  if (!parseHotkey(hk, mod, vk)) return false;
  Gate g[4];
  const J* gs = root.get("gates");
  for (int d = 0; d < 4; d++) {
    const J* gj = gs ? gs->get(DN[d]) : nullptr;
    g[d].label = str(gj ? gj->get("label") : nullptr, L"?");
    std::wstring c = str(gj ? gj->get("color") : nullptr, L"");
    if (c.size() == 7 && c[0] == L'#') g[d].color = (UINT32)wcstoul(c.c_str() + 1, nullptr, 16);
    const J* items = gj ? gj->get("items") : nullptr;
    for (int i = 0; i < 4; i++) {
      const J* ij = items ? items->get(DN[i]) : nullptr;
      g[d].items[i] = {str(ij ? ij->get("label") : nullptr, L""), str(ij ? ij->get("target") : nullptr, L""),
                       str(ij ? ij->get("args") : nullptr, L""), str(ij ? ij->get("workdir") : nullptr, L"")};
    }
    g[d].title = d == 3 ? L"[D] " + g[d].label + L" " + DG[3]
                        : std::wstring(DG[d]) + L" [" + KEYS[d] + L"] " + g[d].label;
  }
  const J* oc = root.get("open_at_cursor"); const J* ar = root.get("arm_radius_dip");
  std::copy(g, g + 4, GATES);
  HOTKEY_MOD = mod; HOTKEY_VK = vk;
  OPEN_AT_CURSOR = oc && oc->t == 'b' ? oc->b : true;
  const J* sb = root.get("show_background"); SHOW_BG = sb && sb->t == 'b' ? sb->b : false;
  const J* go = root.get("glass_opacity"); BASE_A = std::clamp(go && go->t == 'n' ? (float)go->n : .82f, 0.f, 1.f);
  K = std::clamp(ar && ar->t == 'n' ? (float)ar->n : 298.f, 180.f, 400.f) / 298.f;
  footer = L"2-STEP DIRECTIONAL HUD • ";
  for (char c : hk) footer += (wchar_t)toupper((unsigned char)c);
  return true;
}

static std::string readFile(const std::wstring& p) {
  std::string s;
  HANDLE f = CreateFileW(p.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_EXISTING, 0, nullptr);
  if (f == INVALID_HANDLE_VALUE) return s;
  DWORD sz = GetFileSize(f, nullptr), got = 0;
  if (sz < (1u << 20)) { s.resize(sz); ReadFile(f, s.data(), sz, &got, nullptr); s.resize(got); }
  CloseHandle(f); return s;
}
static void writeFile(const std::wstring& p, const std::string& s) {
  HANDLE f = CreateFileW(p.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, 0, nullptr);
  if (f == INVALID_HANDLE_VALUE) return;
  DWORD w; WriteFile(f, s.data(), (DWORD)s.size(), &w, nullptr); CloseHandle(f);
}

#include "hotkey_dialog.h"

// ---- Icon-Cache: 48x48-BGRA (premultiplied) je Item im RAM; ID2D1Bitmaps entstehen lazy pro Render-Target ----
static const UINT ICON_PX = 48;
static std::vector<uint32_t> pix[4][4];
static ID2D1Bitmap* bm[4][4];
static void freeBitmaps() { for (auto& r : bm) for (auto& b : r) if (b) { b->Release(); b = nullptr; } }

// Ziel -> vorhandene Datei (direkt oder per PATH-Suche); leer bei URLs/Protokollen/Unbekanntem.
static std::wstring findFile(const std::wstring& t) {
  wchar_t buf[MAX_PATH];
  if (GetFileAttributesW(t.c_str()) != INVALID_FILE_ATTRIBUTES) { if (!GetFullPathNameW(t.c_str(), MAX_PATH, buf, nullptr)) return L""; }
  else if (!SearchPathW(nullptr, t.c_str(), L".exe", MAX_PATH, buf, nullptr)) return L"";
  return buf;
}
// Datei, deren Icon das Ziel repraesentiert: echte Datei, Windows-Zuordnung eines URL-Schemas (https:, mailto:, ...)
// oder das Programm hinter einem .cmd-Shim (z.B. "code"). Leer -> Platzhalter-Buchstabe.
static std::wstring iconSource(const std::wstring& t) {
  std::wstring f = findFile(t);
  if (!f.empty()) return f;
  wchar_t b[MAX_PATH]; DWORD n = MAX_PATH;
  const size_t c = t.find(L':');
  if (c >= 2 && c < 32) {  // Schema; c >= 2 schliesst Laufwerksbuchstaben aus
    const std::wstring scheme = t.substr(0, c);
    if (!_wcsicmp(scheme.c_str(), L"ms-settings")) {  // hat keine Zuordnung: Einstellungs-App direkt
      GetWindowsDirectoryW(b, MAX_PATH);
      std::wstring s = std::wstring(b) + L"\\ImmersiveControlPanel\\SystemSettings.exe";
      return GetFileAttributesW(s.c_str()) != INVALID_FILE_ATTRIBUTES ? s : L"";
    }
    return SUCCEEDED(AssocQueryStringW(ASSOCF_NOTRUNCATE, ASSOCSTR_EXECUTABLE, scheme.c_str(), nullptr, b, &n)) ? b : L"";
  }
  if (SearchPathW(nullptr, t.c_str(), L".cmd", MAX_PATH, b, nullptr)) {  // Shim in <App>\bin -> <App>\<name>.exe
    const std::wstring p = b;
    const size_t s = p.find_last_of(L'\\'), d = p.find_last_of(L'.'), s2 = s ? p.find_last_of(L'\\', s - 1) : std::wstring::npos;
    if (s2 != std::wstring::npos) {
      const std::wstring exe = p.substr(0, s2 + 1) + p.substr(s + 1, d - s - 1) + L".exe";
      if (GetFileAttributesW(exe.c_str()) != INVALID_FILE_ATTRIBUTES) return exe;
    }
    return p;
  }
  return L"";
}
static bool loadIconPixels(const std::wstring& path, std::vector<uint32_t>& out) {
  SHFILEINFOW fi{};
  if (!SHGetFileInfoW(path.c_str(), 0, &fi, sizeof fi, SHGFI_SYSICONINDEX)) return false;
  IImageList* il = nullptr;
  if (FAILED(SHGetImageList(SHIL_EXTRALARGE, __uuidof(IImageList), (void**)&il))) return false;
  HICON h = nullptr; il->GetIcon(fi.iIcon, ILD_TRANSPARENT, &h); il->Release();
  if (!h) return false;
  BITMAPINFO bi{}; bi.bmiHeader = {sizeof(BITMAPINFOHEADER), (LONG)ICON_PX, -(LONG)ICON_PX, 1, 32, BI_RGB};
  void* bits = nullptr; HDC dc = CreateCompatibleDC(nullptr);
  HBITMAP b = CreateDIBSection(dc, &bi, DIB_RGB_COLORS, &bits, nullptr, 0);
  HGDIOBJ old = SelectObject(dc, b);
  memset(bits, 0, ICON_PX * ICON_PX * 4);  // transparenter Hintergrund -> DrawIconEx liefert premultiplied Alpha
  DrawIconEx(dc, 0, 0, h, ICON_PX, ICON_PX, 0, nullptr, DI_NORMAL);
  out.assign((uint32_t*)bits, (uint32_t*)bits + ICON_PX * ICON_PX);
  SelectObject(dc, old); DeleteObject(b); DeleteDC(dc); DestroyIcon(h);
  bool anyAlpha = false; for (uint32_t p : out) if (p >> 24) { anyAlpha = true; break; }
  if (!anyAlpha) for (auto& p : out) p |= 0xFF000000;  // alphalose Alt-Icons: opak darstellen
  return true;
}
static void loadIcons() {
  for (int g = 0; g < 4; g++) for (int i = 0; i < 4; i++) {
    pix[g][i].clear();
    std::wstring f = iconSource(GATES[g].items[i].target);
    if (!f.empty() && !loadIconPixels(f, pix[g][i])) pix[g][i].clear();  // leer -> Platzhalter-Buchstabe
  }
}

// Suchreihenfolge: neben der .exe, dann %APPDATA%\LaunchGate; fehlt beides, wird dort die Standardkonfiguration angelegt.
static void loadConfig(bool reload = false) {
  wchar_t exe[MAX_PATH]; GetModuleFileNameW(nullptr, exe, MAX_PATH);
  std::wstring a(exe); a.resize(a.find_last_of(L'\\') + 1); a += L"config.json";
  std::wstring b; wchar_t ap[MAX_PATH];
  if (GetEnvironmentVariableW(L"APPDATA", ap, MAX_PATH)) b = std::wstring(ap) + L"\\LaunchGate\\config.json";
  if (GetFileAttributesW(a.c_str()) != INVALID_FILE_ATTRIBUTES) cfgPath = a;
  else if (!b.empty() && GetFileAttributesW(b.c_str()) != INVALID_FILE_ATTRIBUTES) cfgPath = b;
  else {
    cfgPath = b.empty() ? a : b;
    CreateDirectoryW(cfgPath.substr(0, cfgPath.find_last_of(L'\\')).c_str(), nullptr);
    writeFile(cfgPath, DEFAULT_JSON);
  }
  if (!applyConfig(readFile(cfgPath))) {
    MessageBoxW(nullptr, ((reload ? L"Ungueltige Konfiguration, bisherige Werte bleiben:\n" : L"Ungueltige Konfiguration, Standardwerte aktiv:\n") + cfgPath).c_str(),
                L"LaunchGate", MB_ICONWARNING);
    if (!reload) applyConfig(DEFAULT_JSON);
  }
  loadIcons();
}

enum State { Hidden, Opening, Root, Branch, Closing };
static State state = Hidden;
static int activeGate = -1;  // Logik (sofort)
static int drawGate = -1;    // Darstellung (bleibt waehrend der Rueckwaerts-Animation)
static float opac = 0;
static struct { float x = 0, v = 0; } sp;  // Feder: t in [0,1]
static UINT dpi = 96;
static bool timerOn = false;
static LARGE_INTEGER qf, lastT;
static HWND hwnd;

static ID2D1Factory* fac; static IDWriteFactory* dw;
static ID2D1DCRenderTarget* rt; static ID2D1SolidColorBrush* br;
static IDWriteTextFormat *fTitle, *fLabel, *fBig, *fSmall, *fKey, *fIcon;

static IDWriteTextFormat* mk(float sz, DWRITE_FONT_WEIGHT w, DWRITE_TEXT_ALIGNMENT al = DWRITE_TEXT_ALIGNMENT_CENTER) {
  IDWriteTextFormat* f = nullptr;
  dw->CreateTextFormat(L"Segoe UI", nullptr, w, DWRITE_FONT_STYLE_NORMAL, DWRITE_FONT_STRETCH_NORMAL, sz, L"", &f);
  f->SetTextAlignment(al);
  f->SetParagraphAlignment(DWRITE_PARAGRAPH_ALIGNMENT_CENTER);
  f->SetWordWrapping(DWRITE_WORD_WRAPPING_NO_WRAP);
  return f;
}

// ---- Zeichen-Helfer ----
static void col(UINT32 rgb, float a) { br->SetColor(ColorF(rgb, a)); }
static void ctext(const wchar_t* s, IDWriteTextFormat* f, float x, float y, float w, float h) {
  rt->DrawText(s, (UINT32)wcslen(s), f, RectF(x - w / 2, y - h / 2, x + w / 2, y + h / 2), br);
}
static Matrix3x2F base() { return Matrix3x2F::Scale(K, K); }  // DIP-Layout -> arm_radius_dip-Skalierung
static void xf(float x, float y, float s) { rt->SetTransform(Matrix3x2F::Scale(s * K, s * K) * Matrix3x2F::Translation(x * K, y * K)); }
static void glass(float hw, float hh, float rad, UINT32 c, float a) {
  auto rr = RoundedRect(RectF(-hw, -hh, hw, hh), rad, rad);
  if (!SHOW_BG) { col(0x0B1220, BASE_A * a); rt->FillRoundedRectangle(rr, br); }  // ohne Karte: dunkles Milchglas als Lesbarkeits-Basis
  col(0xFFFFFF, .07f * a); rt->FillRoundedRectangle(rr, br);
  col(c, .16f * a);        rt->FillRoundedRectangle(rr, br);
  col(c, .85f * a);        rt->DrawRoundedRectangle(rr, br, 2);
}
static ID2D1Bitmap* bitmapFor(int g, int i) {  // lazy aus dem RAM-Cache; leer -> nullptr
  if (!bm[g][i] && !pix[g][i].empty())
    rt->CreateBitmap(SizeU(ICON_PX, ICON_PX), pix[g][i].data(), ICON_PX * 4,
                     BitmapProperties(PixelFormat(DXGI_FORMAT_B8G8R8A8_UNORM, D2D1_ALPHA_MODE_PREMULTIPLIED)), &bm[g][i]);
  return bm[g][i];
}
// Glas-Chip mit Programm-Icon; ohne Icon (URL, unbekannt) der Anfangsbuchstabe des Labels
static void icon(int g, int i, UINT32 c, float a, float x, float y, float sz) {
  auto rr = RoundedRect(RectF(x - sz / 2, y - sz / 2, x + sz / 2, y + sz / 2), sz * .24f, sz * .24f);
  col(c, .30f * a); rt->FillRoundedRectangle(rr, br);
  col(c, .75f * a); rt->DrawRoundedRectangle(rr, br, 1.5f);
  if (ID2D1Bitmap* b = bitmapFor(g, i)) {
    const float h = sz * .38f;
    rt->DrawBitmap(b, RectF(x - h, y - h, x + h, y + h), a, D2D1_BITMAP_INTERPOLATION_MODE_LINEAR);
  } else {
    wchar_t s[2] = {GATES[g].items[i].label.c_str()[0], 0};
    col(0xFFFFFF, .95f * a); ctext(s, fIcon, x, y, sz, sz);
  }
}
static void stub(int g, float len, float a, UINT32 c) {  // Verbindungssteg + Richtungs-Dreieck
  col(c, (SHOW_BG ? .28f : .6f) * a);
  rt->DrawLine(Point2F(MX + UX[g] * (CORE_R - 4), MY + UY[g] * (CORE_R - 4)), Point2F(MX + UX[g] * len, MY + UY[g] * len), br, 8);
  col(c, .9f * a);
  ctext(DG[g], fSmall, MX + UX[g] * 108, MY + UY[g] * 108, 20, 20);
}

// Pro-Pixel-Alpha: D2D zeichnet (premultiplied) in eine 32-Bit-DIB, UpdateLayeredWindow zeigt sie an.
static HDC memDC; static HBITMAP dib; static int surfW, surfH;
static void makeSurface(int w, int h) {
  if (memDC && w == surfW && h == surfH) return;
  if (memDC) { DeleteDC(memDC); DeleteObject(dib); }
  BITMAPINFO bi{}; bi.bmiHeader = {sizeof(BITMAPINFOHEADER), w, -h, 1, 32, BI_RGB};
  void* bits; HDC sdc = GetDC(nullptr);
  memDC = CreateCompatibleDC(sdc); dib = CreateDIBSection(sdc, &bi, DIB_RGB_COLORS, &bits, nullptr, 0);
  ReleaseDC(nullptr, sdc); SelectObject(memDC, dib); surfW = w; surfH = h;
}
static bool ensureRT() {
  if (rt) return true;
  auto pr = RenderTargetProperties(D2D1_RENDER_TARGET_TYPE_DEFAULT, PixelFormat(DXGI_FORMAT_B8G8R8A8_UNORM, D2D1_ALPHA_MODE_PREMULTIPLIED));
  if (FAILED(fac->CreateDCRenderTarget(&pr, &rt))) return false;
  rt->SetDpi((float)dpi, (float)dpi);  // ab hier zeichnen wir in DIPs
  rt->SetTextAntialiasMode(D2D1_TEXT_ANTIALIAS_MODE_GRAYSCALE);  // ClearType waere auf Alpha-Flaechen falsch
  rt->CreateSolidColorBrush(ColorF(0), &br);
  return true;
}

static void draw() {
  if (state == Hidden || !memDC || !ensureRT()) return;
  const float t = std::clamp(sp.x, 0.f, 1.f);
  const int dg = drawGate;
  RECT dr{0, 0, surfW, surfH}; rt->BindDC(memDC, &dr);
  rt->BeginDraw();
  rt->SetTransform(base());
  rt->Clear(ColorF(0, 0, 0, 0));  // vollstaendig transparent
  if (SHOW_BG) {
  auto bg = RoundedRect(RectF(0, 0, W, H), 30, 30);
  col(0x0B1220, 1); rt->FillRoundedRectangle(bg, br);
  col(0xFFFFFF, .10f); rt->DrawRoundedRectangle(RoundedRect(RectF(.5f, .5f, W - .5f, H - .5f), 30, 30), br, 1);
  }

  // 1. Verbindungsstege
  for (int g = 0; g < 4; g++) if (1 - t > .01f) stub(g, PD[g] - PH[g], 1 - t, GATES[g].color);
  if (dg >= 0 && t > .01f)
    for (int i = 0; i < 4; i++) stub(i, (ID[i] - IH[i]) * t, t, GATES[dg].color);

  // 2a. Root: vier Gate-Panels (aktives gleitet ins Zentrum, andere blenden aus)
  if (1 - t > .01f) for (int g = 0; g < 4; g++) {
    const Gate& G = GATES[g]; const float a = 1 - t;
    float px = MX + UX[g] * PD[g], py = MY + UY[g] * PD[g], s = 1;
    if (g == dg) { px += (MX - px) * t; py += (MY - py) * t; s = 1 - .55f * t; }
    xf(px, py, s);
    glass(138, 67, 16, G.color, a);
    col(G.color, a); ctext(G.title.c_str(), fTitle, 0, -44, 270, 30);
    for (int i = 0; i < 4; i++) {
      float x = (i - 1.5f) * 62;
      icon(g, i, G.color, a, x, 0, 46);
      col(0xDDE5F8, .9f * a); ctext(G.items[i].label.c_str(), fLabel, x, 39, 64, 20);
    }
  }
  // 2b. Branch: vier Ziel-Kacheln fahren aus dem Zentrum nach aussen
  if (dg >= 0 && t > .01f) for (int i = 0; i < 4; i++) {
    const Gate& G = GATES[dg];
    xf(MX + UX[i] * ID[i] * t, MY + UY[i] * ID[i] * t, .6f + .4f * t);
    glass(52, 56, 16, G.color, t);
    col(G.color, .9f * t); rt->DrawText(KEYS[i], 1, fKey, RectF(-46, -54, -20, -38), br);
    icon(dg, i, G.color, t, 0, -12, 52);
    col(0xDDE5F8, .95f * t); ctext(G.items[i].label.c_str(), fLabel, 0, 32, 100, 22);
  }
  rt->SetTransform(base());

  // 3. Zentraler Knoten: neutral (Root) <-> gewaehltes Gate (Branch)
  auto core = Ellipse(Point2F(MX, MY), CORE_R, CORE_R);
  if (!SHOW_BG) { col(0x0B1220, BASE_A); rt->FillEllipse(core, br); }
  if (1 - t > .01f) {
    const float a = 1 - t;
    col(0xFFFFFF, .08f * a); rt->FillEllipse(core, br);
    col(0xFFFFFF, .35f * a); rt->DrawEllipse(core, br, 3);
    col(0xFFFFFF, .15f * a); rt->DrawEllipse(Ellipse(Point2F(MX, MY), CORE_R - 9, CORE_R - 9), br, 1);
    col(0xFFFFFF, a); ctext(L"LAUNCHGATE", fBig, MX, MY - 4, 170, 30);
    col(0xB8C4E0, .8f * a); ctext(L"W • A • S • D", fSmall, MX, MY + 22, 150, 14);
    ctext(L"ESC TO CANCEL", fSmall, MX, MY + 36, 150, 14);
  }
  if (dg >= 0 && t > .01f) {
    const UINT32 c = GATES[dg].color;
    col(c, .22f * t); rt->FillEllipse(core, br);
    col(c, .9f * t); rt->DrawEllipse(core, br, 3);
    ctext(GATES[dg].label.c_str(), fBig, MX, MY - 4, 170, 30);
    col(0xB8C4E0, .8f * t); ctext(L"SPACE / BACKSPACE = BACK", fSmall, MX, MY + 24, 160, 14);
  }
  // Fusszeile
  auto pill = RoundedRect(RectF(MX - 150, 611, MX + 150, 637), 13, 13);
  if (!SHOW_BG) { col(0x0B1220, BASE_A); rt->FillRoundedRectangle(pill, br); }
  col(0xFFFFFF, .07f); rt->FillRoundedRectangle(pill, br);
  col(0xFFFFFF, .18f); rt->DrawRoundedRectangle(pill, br, 1);
  col(0xB8C4E0, .9f); ctext(footer.c_str(), fSmall, MX, 624, 300, 26);

  if (rt->EndDraw() == D2DERR_RECREATE_TARGET) {  // Geraet verloren: neu aufbauen
    freeBitmaps();
    if (br) { br->Release(); br = nullptr; }
    rt->Release(); rt = nullptr;
    return;
  }
  // Fensterdeckkraft (Ein-/Ausblenden) kommt aus der Blend-Konstante, die Form aus dem Pixel-Alpha
  POINT src{0, 0}; SIZE sz{surfW, surfH};
  BLENDFUNCTION bf{AC_SRC_OVER, 0, (BYTE)std::lround(255 * std::clamp(opac, 0.f, 1.f)), AC_SRC_ALPHA};
  UpdateLayeredWindow(hwnd, nullptr, nullptr, &sz, memDC, &src, 0, &bf, ULW_ALPHA);
}

// ---- Zustandsmaschine ----
static void wake() {
  if (timerOn) return;
  SetTimer(hwnd, 1, 16, nullptr); timerOn = true;
  QueryPerformanceCounter(&lastT);
}
static void hide() {
  KillTimer(hwnd, 1); timerOn = false;
  ShowWindow(hwnd, SW_HIDE);
  state = Hidden; activeGate = drawGate = -1; sp = {}; opac = 0;
  SetProcessWorkingSetSize(GetCurrentProcess(), (SIZE_T)-1, (SIZE_T)-1);  // Ruhe-RAM minimieren
}

// true = es animiert noch (Timer weiterlaufen lassen)
static bool update(float dt) {
  dt = std::min(dt, 0.05f);
  const float tg = state == Branch ? 1.f : 0.f, w0 = 24.f, e = std::exp(-w0 * dt);
  const float d = sp.x - tg, tmp = sp.v + w0 * d;   // kritisch gedaempfte Feder (geschlossene Loesung)
  sp.x = tg + (d + tmp * dt) * e;
  sp.v = (sp.v - w0 * tmp * dt) * e;
  const bool springDone = std::fabs(sp.x - tg) < 1e-3f && std::fabs(sp.v) < 1e-3f;
  if (springDone) { sp.x = tg; sp.v = 0; if (tg == 0) drawGate = -1; }

  if (state == Closing) {
    opac -= dt / 0.09f;
    if (opac <= 0) { hide(); return false; }
    return true;
  }
  if (opac < 1) { opac = std::min(1.f, opac + dt / 0.08f); }
  if (state == Opening && opac >= 1) state = Root;
  return !springDone || opac < 1;
}

static void closeOverlay() { if (state != Hidden && state != Closing) { state = Closing; wake(); } }

static void show() {
  POINT pt; GetCursorPos(&pt);
  HMONITOR m = MonitorFromPoint(pt, MONITOR_DEFAULTTONEAREST);
  MONITORINFO mi{sizeof mi}; GetMonitorInfoW(m, &mi);
  UINT dx = 96, dy = 96; GetDpiForMonitor(m, MDT_EFFECTIVE_DPI, &dx, &dy); dpi = dx;
  const int w = (int)std::lround(W * K * dpi / 96), h = (int)std::lround(H * K * dpi / 96);
  const RECT& wa = mi.rcWork;
  int x = OPEN_AT_CURSOR ? pt.x - w / 2 : (wa.left + wa.right - w) / 2;
  int y = OPEN_AT_CURSOR ? pt.y - h / 2 : (wa.top + wa.bottom - h) / 2;
  x = std::max<int>(wa.left, std::min<int>(x, wa.right - w));
  y = std::max<int>(wa.top, std::min<int>(y, wa.bottom - h));
  SetWindowPos(hwnd, HWND_TOPMOST, x, y, w, h, SWP_NOACTIVATE);

  state = Opening; activeGate = drawGate = -1; sp = {}; opac = 0;
  makeSurface(w, h);
  if (rt) rt->SetDpi((float)dpi, (float)dpi);
  draw();
  ShowWindow(hwnd, SW_SHOWNA);

  HWND fg = GetForegroundWindow();
  DWORD ft = fg ? GetWindowThreadProcessId(fg, nullptr) : 0, me = GetCurrentThreadId();
  const bool att = ft && ft != me && AttachThreadInput(me, ft, TRUE);
  SetForegroundWindow(hwnd);
  if (att) AttachThreadInput(me, ft, FALSE);
  wake();
}

static void launch(int g, int i, const wchar_t* verb = L"open") {  // verb: "open" oder "runas" (Admin)
  const Item& it = GATES[g].items[i];
  auto n = [](const std::wstring& s) { return s.empty() ? nullptr : s.c_str(); };
  if (it.target.empty()) return;
  ShellExecuteW(nullptr, verb, it.target.c_str(), n(it.args), n(it.workdir), SW_SHOWNORMAL);
}

// Ziel -> echter Dateipfad (PATH-Suche, .lnk wird auf sein Ziel aufgeloest); leer bei URLs/Protokollen.
static std::wstring resolvePath(const std::wstring& t) {
  std::wstring p = findFile(t);
  if (p.size() > 4 && !_wcsicmp(p.c_str() + p.size() - 4, L".lnk")) {
    const bool co = SUCCEEDED(CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED));
    IShellLinkW* sl = nullptr; IPersistFile* pf = nullptr; wchar_t tgt[MAX_PATH] = L"";
    if (SUCCEEDED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER, IID_IShellLinkW, (void**)&sl)) &&
        SUCCEEDED(sl->QueryInterface(IID_IPersistFile, (void**)&pf)) && SUCCEEDED(pf->Load(p.c_str(), STGM_READ))) {
      sl->Resolve(nullptr, SLR_NO_UI | SLR_NOUPDATE | SLR_NOSEARCH);
      sl->GetPath(tgt, MAX_PATH, nullptr, 0);
    }
    if (pf) pf->Release();
    if (sl) sl->Release();
    if (co) CoUninitialize();
    if (*tgt) p = tgt;  // UWP-/Shell-Verknuepfungen ohne Pfad: .lnk selbst markieren
  }
  return p;
}
static void openFolder(int g, int i) {
  std::wstring p = resolvePath(GATES[g].items[i].target);
  if (p.empty()) return;
  std::wstring a = L"/select,\"" + p + L"\"";
  ShellExecuteW(nullptr, L"open", L"explorer.exe", a.c_str(), nullptr, SW_SHOWNORMAL);
}

static void selectGate(int d) { activeGate = drawGate = d; state = Branch; wake(); }

// Maus: Hit-Test in DIPs (Client-px -> DIP ueber Monitor-DPI und arm_radius-Skalierung)
static void onMouse(LPARAM lp, int btn) {  // btn: 0 links, 1 mitte, 2 rechts
  if (state == Hidden || state == Closing) return;
  const float x = GET_X_LPARAM(lp) * 96.f / dpi / K, y = GET_Y_LPARAM(lp) * 96.f / dpi / K;
  const bool inBranch = state == Branch;
  const float hw = inBranch ? 52 : 138, hh = inBranch ? 56 : 67;  // Kachel- bzw. Panel-Halbmasse
  int hit = -1;
  for (int d = 0; d < 4; d++) {
    const float r = inBranch ? ID[d] : PD[d];
    if (std::fabs(x - (MX + UX[d] * r)) <= hw && std::fabs(y - (MY + UY[d] * r)) <= hh) hit = d;
  }
  if (hit < 0) { if (btn != 1) closeOverlay(); return; }  // ausserhalb des Kreuzes
  int g = activeGate, item = hit;
  if (!inBranch) {  // Stufe 1: auch die Mini-Icons im Panel sind direkt anklickbar (gleiche Masse wie in draw())
    g = hit; item = -1;
    const float lx = x - (MX + UX[hit] * PD[hit]), ly = y - (MY + UY[hit] * PD[hit]);
    for (int i = 0; i < 4; i++)
      if (std::fabs(lx - (i - 1.5f) * 62) <= 31 && ly >= -24 && ly <= 52) item = i;
    if (item < 0) { if (btn == 0) selectGate(hit); return; }  // Titel/Panelflaeche: Gate waehlen
  }
  if (btn == 0) launch(g, item);
  else if (btn == 1) launch(g, item, L"runas");
  else openFolder(g, item);
  closeOverlay();
}

static void onKey(WPARAM vk) {
  if (state == Hidden || state == Closing) return;
  int d = -1;
  switch (vk) {
    case VK_UP: case 'W': d = 0; break;
    case VK_LEFT: case 'A': d = 1; break;
    case VK_DOWN: case 'S': d = 2; break;
    case VK_RIGHT: case 'D': d = 3; break;
  }
  if (vk == VK_ESCAPE) {
    closeOverlay();
  } else if (state == Opening || state == Root) {       // Opening: erster Impuls ohne Verzoegerung
    if (d >= 0) selectGate(d);
  } else if (d >= 0) {                                  // Branch: sofort starten
    launch(activeGate, d); closeOverlay();
  } else if (vk == VK_BACK || vk == VK_SPACE) {
    state = Root; activeGate = -1; wake();
  }
}

// ---- Tray-Icon ----
static const UINT WM_TRAY = WM_APP + 1;
static UINT wmTaskbar;
static HICON trayIcon;
static void addTray() {
  NOTIFYICONDATAW n{sizeof n}; n.hWnd = hwnd; n.uID = 1; n.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
  n.uCallbackMessage = WM_TRAY; n.hIcon = trayIcon; wcscpy(n.szTip, L"LaunchGate");
  Shell_NotifyIconW(NIM_ADD, &n);
}
static bool regHotkey() { return RegisterHotKey(hwnd, 1, HOTKEY_MOD, HOTKEY_VK); }
static void reloadConfig() {
  if (state != Hidden) hide();
  const UINT om = HOTKEY_MOD, ov = HOTKEY_VK;
  freeBitmaps(); loadConfig(true);
  if (om == HOTKEY_MOD && ov == HOTKEY_VK) return;
  UnregisterHotKey(hwnd, 1);
  if (!regHotkey()) {  // neuer Hotkey belegt: alten behalten
    MessageBoxW(nullptr, L"Neuer Hotkey konnte nicht registriert werden (belegt?), der alte bleibt aktiv.", L"LaunchGate", MB_ICONWARNING);
    HOTKEY_MOD = om; HOTKEY_VK = ov; regHotkey();
  }
}
static void changeHotkey() {
  if (hkDialog) { SetForegroundWindow(hkDialog); return; }
  UnregisterHotKey(hwnd, 1);             // free it, so that it can be pressed and chosen again
  const std::string hk = askHotkey(hotkeyText(HOTKEY_MOD & ~(UINT)MOD_NOREPEAT, HOTKEY_VK));
  if (!hk.empty()) {
    if (saveHotkey(cfgPath, hk)) reloadConfig();
    else MessageBoxW(nullptr, (L"Hotkey konnte nicht gespeichert werden:\n" + cfgPath).c_str(), L"LaunchGate", MB_ICONWARNING);
  }
  regHotkey();                           // cancelled or unchanged; fails harmlessly if reloadConfig has already done it
}
static void trayMenu() {
  HMENU m = CreatePopupMenu();
  AppendMenuW(m, MF_STRING, 4, L"Hotkey ändern …");
  AppendMenuW(m, MF_STRING, 1, L"Konfiguration neu laden");
  AppendMenuW(m, MF_STRING, 2, L"Konfiguration öffnen");
  AppendMenuW(m, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(m, MF_STRING, 3, L"Beenden");
  POINT pt; GetCursorPos(&pt);
  SetForegroundWindow(hwnd);  // sonst schliesst das Menue nicht per Klick daneben
  const int c = TrackPopupMenu(m, TPM_RETURNCMD | TPM_RIGHTBUTTON | TPM_BOTTOMALIGN, pt.x, pt.y, 0, hwnd, nullptr);
  PostMessageW(hwnd, WM_NULL, 0, 0); DestroyMenu(m);
  if (c == 1) reloadConfig();
  else if (c == 2) ShellExecuteW(nullptr, L"open", L"notepad.exe", (L"\"" + cfgPath + L"\"").c_str(), nullptr, SW_SHOWNORMAL);
  else if (c == 3) DestroyWindow(hwnd);
  else if (c == 4) changeHotkey();
}

static LRESULT CALLBACK WndProc(HWND h, UINT msg, WPARAM wp, LPARAM lp) {
  if (msg == wmTaskbar) { addTray(); return 0; }  // Explorer neu gestartet: Tray-Icon neu anlegen
  switch (msg) {
    case WM_HOTKEY: if (state == Hidden) show(); else closeOverlay(); return 0;
    case WM_TIMER: {
      LARGE_INTEGER now; QueryPerformanceCounter(&now);
      float dt = (float)(now.QuadPart - lastT.QuadPart) / (float)qf.QuadPart; lastT = now;
      bool anim = update(dt);
      if (state == Hidden) return 0;
      draw();
      if (!anim) { KillTimer(h, 1); timerOn = false; }  // ruhend: 0 % CPU
      return 0;
    }
    case WM_KEYDOWN: case WM_SYSKEYDOWN: onKey(wp); return 0;
    case WM_LBUTTONDOWN: onMouse(lp, 0); return 0;
    case WM_MBUTTONDOWN: onMouse(lp, 1); return 0;
    case WM_RBUTTONDOWN: onMouse(lp, 2); return 0;
    case WM_SYSCHAR: case WM_CHAR: return 0;
    case WM_ACTIVATE: if (LOWORD(wp) == WA_INACTIVE) closeOverlay(); return 0;
    case WM_KILLFOCUS: closeOverlay(); return 0;
    case WM_ERASEBKGND: return 1;
    case WM_PAINT: { PAINTSTRUCT ps; BeginPaint(h, &ps); draw(); EndPaint(h, &ps); return 0; }
    case WM_TRAY:
      if (lp == WM_RBUTTONUP || lp == WM_CONTEXTMENU) trayMenu();
      else if (lp == WM_LBUTTONUP && state == Hidden) show();
      return 0;
    case WM_DESTROY: { NOTIFYICONDATAW n{sizeof n}; n.hWnd = h; n.uID = 1; Shell_NotifyIconW(NIM_DELETE, &n); PostQuitMessage(0); return 0; }
  }
  return DefWindowProcW(h, msg, wp, lp);
}

int WINAPI WinMain(HINSTANCE hi, HINSTANCE, LPSTR, int) {
  SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
  CreateMutexW(nullptr, TRUE, L"LaunchGate.Single");
  if (GetLastError() == ERROR_ALREADY_EXISTS) return 0;
  CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  QueryPerformanceFrequency(&qf);
  loadConfig();

  D2D1CreateFactory(D2D1_FACTORY_TYPE_SINGLE_THREADED, __uuidof(ID2D1Factory), nullptr, (void**)&fac);
  DWriteCreateFactory(DWRITE_FACTORY_TYPE_SHARED, __uuidof(IDWriteFactory), (IUnknown**)&dw);
  fTitle = mk(17, DWRITE_FONT_WEIGHT_SEMI_BOLD); fLabel = mk(12, DWRITE_FONT_WEIGHT_NORMAL);
  fBig = mk(20, DWRITE_FONT_WEIGHT_BOLD); fSmall = mk(9.5f, DWRITE_FONT_WEIGHT_NORMAL);
  fKey = mk(11, DWRITE_FONT_WEIGHT_BOLD, DWRITE_TEXT_ALIGNMENT_LEADING); fIcon = mk(20, DWRITE_FONT_WEIGHT_SEMI_BOLD);

  WNDCLASSW wc{}; wc.lpfnWndProc = WndProc; wc.hInstance = hi; wc.lpszClassName = L"LaunchGateWnd";
  wc.hCursor = LoadCursor(nullptr, IDC_ARROW);
  RegisterClassW(&wc);
  hwnd = CreateWindowExW(WS_EX_TOPMOST | WS_EX_TOOLWINDOW | WS_EX_LAYERED, wc.lpszClassName, L"LaunchGate",
                         WS_POPUP, 0, 0, (int)(W * K), (int)(H * K), nullptr, nullptr, hi, nullptr);
  trayIcon = (HICON)LoadImageW(hi, MAKEINTRESOURCEW(1), IMAGE_ICON, GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON), 0);
  wmTaskbar = RegisterWindowMessageW(L"TaskbarCreated"); addTray();
  if (!regHotkey()) {
    MessageBoxW(nullptr, L"Hotkey konnte nicht registriert werden (belegt?). Siehe config.json.", L"LaunchGate", MB_ICONERROR);
    return 1;
  }
  MSG m;
  while (GetMessageW(&m, nullptr, 0, 0) > 0) { TranslateMessage(&m); DispatchMessageW(&m); }
  return 0;
}
