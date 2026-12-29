// Unit-Tests fuer die GUI-freie Logik von LaunchGate. Bindet main.cpp direkt ein, damit auch die
// internen static-Funktionen testbar sind (WinMain bleibt ungenutzt). Lauf: test.bat
#include "../src/main.cpp"
#include <cstdio>

static int checks = 0, failures = 0;
#define CHECK(c) do { checks++; if (!(c)) { failures++; printf("FAIL %s:%d  %s\n", __FILE__, __LINE__, #c); } } while (0)
static bool approx(float a, float b, float eps = 1e-4f) { return std::fabs(a - b) < eps; }
static bool parse(const std::string& s, J& v) { const char* p = s.c_str(); return jval(p, v, 0); }

static void testJson() {
  J v;
  CHECK(parse(R"J({"a":1,"b":[true,false,null,"x"],"c":{"d":"e"}})J", v));
  CHECK(v.t == 'o' && v.get("a") && v.get("a")->n == 1);
  const J* b = v.get("b");
  CHECK(b && b->a.size() == 4 && b->a[0].b && !b->a[1].b && b->a[3].s == "x");
  CHECK(v.get("c") && v.get("c")->get("d") && v.get("c")->get("d")->s == "e");
  CHECK(!v.get("fehlt"));

  J s; CHECK(parse(R"J("a\nb\"c\\d\u00e4\u20ac")J", s));
  CHECK(s.t == 's' && s.s == "a\nb\"c\\d\xC3\xA4\xE2\x82\xAC");  // \u00e4 -> UTF-8 (2 Byte), \u20ac -> UTF-8 (3 Byte)
  J n; CHECK(parse("-12.5e1", n) && n.t == 'n' && n.n == -125);
  J o; CHECK(parse("{}", o) && o.t == 'o' && o.o.empty());
  J a; CHECK(parse(" [ ] ", a) && a.t == 'a' && a.a.empty());

  const char* bad[] = {"", "{", "{\"a\"}", "{\"a\":}", "[1,]", "\"abc", "\"\\u12G4\"", "tru", "{'a':1}", "[1 2]"};
  for (const char* t : bad) { J x; CHECK(!parse(t, x)); }

  J deep; CHECK(parse(std::string(20, '[') + std::string(20, ']'), deep));
  J tooDeep; CHECK(!parse(std::string(40, '[') + std::string(40, ']'), tooDeep));  // Tiefenlimit 32

  CHECK(W16("a\xC3\xA4") == L"a\u00e4");
  CHECK(W16("").empty());
}

static void testHotkey() {
  UINT m, k;
  CHECK(parseHotkey("Alt+Space", m, k) && m == (MOD_ALT | MOD_NOREPEAT) && k == VK_SPACE);
  CHECK(parseHotkey("ctrl+SHIFT+f9", m, k) && m == (MOD_CONTROL | MOD_SHIFT | MOD_NOREPEAT) && k == VK_F9);
  CHECK(parseHotkey("Win+1", m, k) && m == (MOD_WIN | MOD_NOREPEAT) && k == '1');
  CHECK(parseHotkey("Control+Alt+l", m, k) && m == (MOD_CONTROL | MOD_ALT | MOD_NOREPEAT) && k == 'L');
  CHECK(parseHotkey("Alt+F24", m, k) && k == VK_F24);
  const char* bad[] = {"", "Space", "Alt", "Alt+", "Alt+Nope", "Alt+F25", "Alt+F0", "Alt+AB"};
  for (const char* t : bad) CHECK(!parseHotkey(t, m, k));
  for (const char* t : {"Win+Alt+S", "Ctrl+Shift+F9", "Alt+Space", "Win+Ctrl+Alt+Shift+0"})   // hotkeyText = Umkehrung
    CHECK(parseHotkey(t, m, k) && hotkeyText(m & ~(UINT)MOD_NOREPEAT, k) == t);
  CHECK(hotkeyText(MOD_ALT, VK_DELETE).empty() && hotkeyText(0, 'A').empty());

  CHECK(withHotkey("{ \"a\":1,\n \"hotkey\" : \"Alt+X\" }", "Win+Y") == "{ \"a\":1,\n \"hotkey\" : \"Win+Y\" }");  // Formatierung bleibt
  CHECK(withHotkey("{bad", "Win+Y").empty() && withHotkey("[]", "Win+Y").empty());
  for (const char* t : {"{}", "\xEF\xBB\xBF{\"x\": 1}", "{\"hotkey\": 5, \"x\": \"y\"}", "{\"x\": [\"hotkey\", \"a:\"]}"}) {
    std::string c = withHotkey(t, "Win+Y"); if (!c.compare(0, 3, "\xEF\xBB\xBF")) c = c.substr(3);
    J v; CHECK(parse(c, v) && v.get("hotkey") && v.get("hotkey")->s == "Win+Y" && (std::string(t) == "{}" || v.get("x")));
  }
}

static void testConfig() {
  CHECK(applyConfig(DEFAULT_JSON));
  CHECK(GATES[0].label == L"WEB" && GATES[0].color == 0x6FA8FF);
  CHECK(GATES[0].title == L"\u25B2 [W] WEB" && GATES[1].title == L"\u25C4 [A] TOOLS");
  CHECK(GATES[2].title == L"\u25BC [S] SYSTEM" && GATES[3].title == L"[D] CODE \u25BA");
  CHECK(GATES[1].items[1].target == L"notepad.exe" && GATES[3].items[0].target == L"code");
  CHECK(HOTKEY_MOD == (MOD_ALT | MOD_NOREPEAT) && HOTKEY_VK == VK_SPACE);
  CHECK(OPEN_AT_CURSOR && !SHOW_BG && approx(BASE_A, .82f) && approx(K, 1.f));
  CHECK(footer == L"2-STEP DIRECTIONAL HUD \u2022 ALT+SPACE");

  CHECK(applyConfig("{}"));  // alles fehlt -> Standardwerte
  CHECK(GATES[2].label == L"?" && GATES[2].color == 0x8899AA && GATES[2].items[3].target.empty());
  CHECK(HOTKEY_VK == VK_SPACE && OPEN_AT_CURSOR && !SHOW_BG && approx(K, 1.f) && approx(BASE_A, .82f));
  CHECK(applyConfig("\xEF\xBB\xBF{}"));  // UTF-8-BOM

  CHECK(applyConfig(R"J({"hotkey":"Ctrl+Alt+L","open_at_cursor":false,"show_background":true,"glass_opacity":0.3,
    "arm_radius_dip":400,"gates":{"left":{"label":"Spiele","color":"#102030","items":{
    "down":{"label":"\u00c4","target":"a.exe","args":"-x","workdir":"C:\\g"}}}}})J"));
  CHECK(HOTKEY_MOD == (MOD_CONTROL | MOD_ALT | MOD_NOREPEAT) && HOTKEY_VK == 'L');
  CHECK(!OPEN_AT_CURSOR && SHOW_BG && approx(BASE_A, .3f) && approx(K, 400.f / 298.f));
  CHECK(footer == L"2-STEP DIRECTIONAL HUD \u2022 CTRL+ALT+L");
  CHECK(GATES[1].label == L"Spiele" && GATES[1].color == 0x102030 && GATES[1].title == L"\u25C4 [A] Spiele");
  CHECK(GATES[1].items[2].label == L"\u00c4" && GATES[1].items[2].args == L"-x" && GATES[1].items[2].workdir == L"C:\\g");
  CHECK(GATES[1].items[0].label.empty());

  // Grenzen: arm_radius_dip auf 180..400, glass_opacity auf 0..1, Nicht-Zahlen -> Standard
  CHECK(applyConfig(R"J({"arm_radius_dip":10,"glass_opacity":5})J") && approx(K, 180.f / 298.f) && approx(BASE_A, 1.f));
  CHECK(applyConfig(R"J({"arm_radius_dip":9999,"glass_opacity":-1})J") && approx(K, 400.f / 298.f) && approx(BASE_A, 0.f));
  CHECK(applyConfig(R"J({"arm_radius_dip":"x","glass_opacity":"y","gates":{"up":{"color":"rot"}}})J"));
  CHECK(approx(K, 1.f) && approx(BASE_A, .82f) && GATES[0].color == 0x8899AA);

  // Fehler sind atomar: nichts wird veraendert
  CHECK(applyConfig(R"J({"gates":{"up":{"label":"Eins"}}})J") && GATES[0].label == L"Eins");
  const char* bad[] = {"{bad", "[]", "", R"J({"hotkey":"Alt+Nope"})J", R"J({"hotkey":5})J", R"J({"gates":{"up":{"label":"Zwei"}},"hotkey":"x"})J"};
  const UINT m0 = HOTKEY_MOD, k0 = HOTKEY_VK; const float kk = K, ba = BASE_A;
  for (const char* t : bad) {
    CHECK(!applyConfig(t));
    CHECK(GATES[0].label == L"Eins" && HOTKEY_MOD == m0 && HOTKEY_VK == k0 && approx(K, kk) && approx(BASE_A, ba));
  }
}

static void testSpring() {
  state = Branch; opac = 1; sp = {}; drawGate = 1;
  float prev = 0; bool mono = true; int frames = 0;
  for (; frames < 6; frames++) { update(1 / 60.f); mono &= sp.x >= prev; prev = sp.x; }
  CHECK(sp.x > .5f && sp.x < .9f);  // nach ~0,1 s: 1 - (1 + w*t) * exp(-w*t) ~ 0,69
  for (; frames < 120; frames++) { update(1 / 60.f); mono &= (sp.x >= prev - 1e-6f && sp.x <= 1.0001f); prev = sp.x; }
  CHECK(mono);                         // kritisch gedaempft: kein Ueberschwingen
  CHECK(sp.x == 1.f && sp.v == 0.f);   // rastet exakt ein
  CHECK(!update(1 / 60.f));            // ruhend -> Timer darf stoppen
  CHECK(drawGate == 1);                // Branch behaelt das Gate

  state = Root;  // zurueck: Feder laeuft auf 0, danach wird drawGate freigegeben
  for (int i = 0; i < 120; i++) update(1 / 60.f);
  CHECK(sp.x == 0.f && drawGate == -1);

  state = Branch; sp = {}; update(1.0f);  // grosser Zeitsprung wird auf dt = 0,05 begrenzt: 1-(1+1,2)e^-1,2 ~ 0,337
  CHECK(sp.x > .30f && sp.x < .38f);
  state = Hidden;
}

static std::wstring lower(std::wstring s) { for (auto& c : s) c = (wchar_t)towlower(c); return s; }

static void testPaths() {
  const std::wstring np = findFile(L"notepad.exe");
  CHECK(!np.empty() && lower(np).find(L"notepad.exe") != std::wstring::npos);
  CHECK(findFile(L"https://example.org").empty() && findFile(L"definitiv_nicht_da.zzz").empty());
  CHECK(!iconSource(L"ms-settings:sound").empty());      // Einstellungs-App (ab Windows 10)
  CHECK(iconSource(L"definitiv_nicht_da.zzz").empty());  // -> Platzhalter-Buchstabe
  CHECK(!iconSource(L"calc.exe").empty());

  // .lnk-Aufloesung: Verknuepfung auf notepad.exe anlegen und wieder aufloesen
  wchar_t tmp[MAX_PATH]; GetTempPathW(MAX_PATH, tmp);
  const std::wstring lnk = std::wstring(tmp) + L"lg_unittest.lnk";
  IShellLinkW* sl = nullptr; IPersistFile* pf = nullptr;
  bool made = SUCCEEDED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER, IID_IShellLinkW, (void**)&sl)) &&
              SUCCEEDED(sl->SetPath(np.c_str())) && SUCCEEDED(sl->QueryInterface(IID_IPersistFile, (void**)&pf)) &&
              SUCCEEDED(pf->Save(lnk.c_str(), TRUE));
  if (pf) pf->Release();
  if (sl) sl->Release();
  CHECK(made);
  if (made) {
    CHECK(lower(resolvePath(lnk)) == lower(np));
    CHECK(lower(resolvePath(lnk.c_str())) != lower(lnk));  // wurde wirklich aufgeloest
    DeleteFileW(lnk.c_str());
  }
  CHECK(resolvePath(L"definitiv_nicht_da.zzz").empty());
}

int main() {
  CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  testJson(); testHotkey(); testConfig(); testSpring(); testPaths();
  printf("%d Pruefungen, %d fehlgeschlagen\n", checks, failures);
  return failures ? 1 : 0;
}
