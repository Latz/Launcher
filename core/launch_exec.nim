## Start-Aktionen: öffnen, als Admin, im Explorer markieren.
import std/[os, strutils]
import winim/lean, winim/inc/[shellapi, objbase]
import icon_cache

type LaunchVerb* = enum lvOpenNormal, lvRunAsAdmin, lvRevealInExplorer

proc isUrlOrProtocol*(s: string): bool =
  ## "https://x", "ms-settings:" ja; "C:\x" und "C:/x" nein (Schema >= 2 Zeichen).
  let i = s.find(':')
  i >= 2 and s[0 ..< i].allCharsInSet({'a'..'z', 'A'..'Z', '0'..'9', '+', '-', '.'})

proc shellRun*(owner: HWND, verb, file, args, dir: string): bool =
  let v = +$verb
  let a = +$args
  let d = +$dir
  ShellExecuteW(owner, if verb.len > 0: &v else: nil, +$file, if args.len > 0: &a else: nil,
                if dir.len > 0: &d else: nil, SW_SHOWNORMAL) > 32

proc executeTarget*(owner: HWND; item: ResolvedTarget; verb: LaunchVerb): bool =
  if item.path.len == 0: return false
  let verb = if verb == lvRevealInExplorer and (isUrlOrProtocol(item.path) or not (fileExists(item.path) or dirExists(item.path))):
               lvOpenNormal else: verb
  case verb
  of lvOpenNormal: shellRun(owner, "open", item.path, expandEnv(item.args), expandEnv(item.workdir))
  of lvRunAsAdmin: shellRun(owner, "runas", item.path, expandEnv(item.args), expandEnv(item.workdir))
  of lvRevealInExplorer: shellRun(owner, "open", "explorer.exe", "/select,\"" & item.path & "\"", "")

proc defaultWorkdir*(path: string): string =
  ## Programme erwarten oft ihr eigenes Verzeichnis: Ordner einer vorhandenen Datei, sonst "".
  if path.isAbsolute and fileExists(path): path.parentDir else: ""

# --- Path lookup ---------------------------------------------------------------

proc appPath(name: string): string =
  ## Registered "App Paths" (e.g. chrome.exe), the way ShellExecute finds them too.
  let subKey = +$(r"SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\" & name)
  for root in [HKEY_CURRENT_USER, HKEY_LOCAL_MACHINE]:
    var pathBuffer: array[1024, WCHAR]
    var size = DWORD(sizeof(pathBuffer))
    if RegGetValueW(root, &subKey, nil, RRF_RT_REG_SZ, nil, pathBuffer[0].addr, size.addr) == ERROR_SUCCESS:
      return expandEnv($cast[LPWSTR](pathBuffer[0].addr))

proc resolvePath*(target: string): string =
  ## Absolute file path of the target; "" for URIs (ms-settings:) and anything that cannot be found.
  let expandedTarget = expandEnv(target).strip(chars = {'"', ' '})
  if expandedTarget.isAbsolute: return expandedTarget
  if ':' in expandedTarget: return ""
  var pathBuffer: array[MAX_PATH * 2, WCHAR]
  let wideTarget = +$expandedTarget
  let defaultExtension = +$".exe"
  if SearchPathW(nil, &wideTarget, &defaultExtension, pathBuffer.len.DWORD, pathBuffer[0].addr, nil) > 0:
    return $cast[LPWSTR](pathBuffer[0].addr)
  appPath(if expandedTarget.contains('.'): expandedTarget else: expandedTarget & ".exe")

# --- asynchron (für UIs, die beim ShellExecute nicht einfrieren dürfen) ---------

type Job = object
  owner: HWND
  failMsg: UINT
  tag: int
  trimIfHidden: bool
  verb: array[16, WCHAR]
  file, args, dir: array[2048, WCHAR]   # shortcut: Ziel/Argumente auf 2047 Zeichen begrenzt

proc copyW(dst: var openArray[WCHAR], s: string) =
  let w = +$s
  let n = min(w.len, dst.high)
  for i in 0 ..< n: dst[i] = w[i]
  dst[n] = 0

proc worker(p: pointer): DWORD {.stdcall.} =
  # Nur Win32-Aufrufe, keine Nim-Allokationen: dieser Thread gehört nicht der Nim-Runtime.
  let job = cast[ptr Job](p)
  discard CoInitializeEx(nil, COINIT_APARTMENTTHREADED or COINIT_DISABLE_OLE1DDE)
  var sei = SHELLEXECUTEINFOW(cbSize: sizeof(SHELLEXECUTEINFOW).DWORD, fMask: SEE_MASK_NOASYNC or SEE_MASK_FLAG_NO_UI,
                              lpVerb: job.verb[0].addr, lpFile: job.file[0].addr, nShow: SW_SHOWNORMAL)
  if job.args[0] != 0: sei.lpParameters = job.args[0].addr
  if job.dir[0] != 0: sei.lpDirectory = job.dir[0].addr
  if ShellExecuteExW(sei.addr) == 0:
    let err = GetLastError()
    if err != ERROR_CANCELLED and job.failMsg != 0:   # UAC abgelehnt ist kein Fehler
      PostMessageW(job.owner, job.failMsg, err.WPARAM, job.tag.LPARAM)
  CoUninitialize()
  # ShellExecute lädt Shell-DLLs nach dem Ausblenden nach: Speicher dann erneut freigeben.
  if job.trimIfHidden and IsWindowVisible(job.owner) == 0:
    SetProcessWorkingSetSize(GetCurrentProcess(), cast[SIZE_T](-1), cast[SIZE_T](-1))
  deallocShared(job)
  0

proc executeTargetAsync*(owner: HWND; item: ResolvedTarget; verb: LaunchVerb; failMsg: UINT = 0; tag = 0; trimIfHidden = false): bool =
  ## Wie executeTarget, aber in einem kurzlebigen Worker-Thread. Fehler kommen als Nachricht `failMsg`
  ## (wParam = Win32-Fehlercode, lParam = tag) an `owner`. false nur, wenn der Thread nicht startet.
  if item.path.len == 0: return false
  var file = expandEnv(item.path)
  var args = expandEnv(item.args)
  if verb == lvRevealInExplorer and not isUrlOrProtocol(file) and (fileExists(file) or dirExists(file)):
    args = "/select,\"" & file & "\""
    file = "explorer.exe"
  let job = cast[ptr Job](allocShared0(sizeof(Job)))
  job.owner = owner
  job.failMsg = failMsg
  job.tag = tag
  job.trimIfHidden = trimIfHidden
  copyW(job.verb, if verb == lvRunAsAdmin: "runas" else: "open")
  copyW(job.file, file)
  copyW(job.args, args)
  copyW(job.dir, expandEnv(item.workdir))
  let th = CreateThread(nil, 0, worker, job, 0, nil)
  if th == 0:
    deallocShared(job)
    return false
  CloseHandle(th)
  true
