## Which program does a window belong to, what is it called, and when does the foreground change?
import std/[os, strutils]
import winim/lean, winim/inc/[shellapi, winver, objbase]
import focus
from usage import isIgnored

const
  AppsFolder = r"shell:AppsFolder\"
  FrameHostExe* = "ApplicationFrameHost.exe"

proc GetApplicationUserModelId(process: HANDLE, length: ptr uint32, id: ptr WCHAR): int32
  {.stdcall, dynlib: "kernel32", importc.}

# --- Identity ------------------------------------------------------------------

proc contentWindowOf(window: HWND): HWND =
  ## Store apps live in a frame that belongs to ApplicationFrameHost.exe; the app itself owns the CoreWindow inside.
  let coreWindow = FindWindowExW(window, 0, "Windows.UI.Core.CoreWindow", nil)
  if coreWindow != 0: coreWindow else: window

proc exeNameOf*(window: HWND): string = extractFilename(exePathOf(contentWindowOf(window)))

proc frameAppId(window: HWND): string =
  ## AUMID the frame carries as a window property. Needed while the app is minimised: the CoreWindow is not inside then.
  var propertyStore: ptr IPropertyStore
  if FAILED(SHGetPropertyStoreForWindow(window, IID_IPropertyStore.unsafeAddr, cast[ptr pointer](propertyStore.addr))): return
  defer: propertyStore.Release()
  var key = PROPERTYKEY(fmtid: DEFINE_GUID("9f4c2855-9f79-4b39-a8d0-e1d42de1d5f3"), pid: 5)   # PKEY_AppUserModel_ID
  var value: PROPVARIANT
  if SUCCEEDED(propertyStore.GetValue(key.addr, value.addr)):
    if value.vt == VT_LPWSTR: result = $value.pwszVal
    PropVariantClear(value.addr)

proc appPathOf*(window: HWND): string =
  ## Exe path, for packaged apps shell:AppsFolder\<AUMID>: their folder changes with every update and
  ## must not be started directly. ShellExecute and the icon cache understand both forms. "" if unknown.
  let contentWindow = contentWindowOf(window)
  if contentWindow == window and cmpIgnoreCase(extractFilename(exePathOf(window)), FrameHostExe) == 0:
    let appId = frameAppId(window)
    if appId.len > 0: return AppsFolder & appId
  var processId: DWORD
  GetWindowThreadProcessId(contentWindow, processId.addr)
  let process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, processId)
  if process != 0:
    defer: CloseHandle(process)
    var idBuffer: array[256, WCHAR]
    var idLength = uint32(idBuffer.len)
    if GetApplicationUserModelId(process, idLength.addr, idBuffer[0].addr) == ERROR_SUCCESS:
      return AppsFolder & $cast[LPWSTR](idBuffer[0].addr)
  exePathOf(contentWindow)

proc findProgramWindow*(path: string, skip: HWND = 0): HWND =
  ## Topmost window of the program with this path (see appPathOf), 0 if it is not running.
  findWindow(proc (window: HWND): bool = cmpIgnoreCase(appPathOf(window), path) == 0, skip)

# --- Display name ----------------------------------------------------------------

proc shellDisplayName(path: string): string =
  ## Name as shown in the start menu.
  var itemIdList: PIDLIST_ABSOLUTE
  if FAILED(SHParseDisplayName(path, nil, itemIdList.addr, 0, nil)): return
  defer: CoTaskMemFree(itemIdList)
  var displayName: PWSTR
  if SUCCEEDED(SHGetNameFromIDList(itemIdList, 0, displayName.addr)):    # 0 = SIGDN_NORMALDISPLAY
    result = $displayName
    CoTaskMemFree(displayName)

proc fileDescription(path: string): string =
  ## "FileDescription" from the version resource, in the first language the file offers.
  let infoSize = GetFileVersionInfoSizeW(path, nil)
  if infoSize == 0: return
  var versionInfo = newSeq[byte](infoSize)
  if GetFileVersionInfoW(path, 0, infoSize, versionInfo[0].addr) == 0: return
  var valuePointer: LPVOID
  var valueLength: UINT
  if VerQueryValueW(versionInfo[0].addr, r"\VarFileInfo\Translation", valuePointer.addr, valueLength.addr) == 0 or
     valueLength < 4: return
  let translation = cast[ptr array[2, uint16]](valuePointer)[]           # language, code page
  let valueName = r"\StringFileInfo\" & toHex(translation[0]) & toHex(translation[1]) & r"\FileDescription"
  if VerQueryValueW(versionInfo[0].addr, valueName, valuePointer.addr, valueLength.addr) != 0 and valueLength > 0:
    result = strip($cast[LPWSTR](valuePointer))

proc displayNameOf*(path: string): string =
  result = if path.startsWith(AppsFolder): shellDisplayName(path) else: fileDescription(path)
  if result.len == 0: result = path.splitFile.name

# --- Foreground changes ------------------------------------------------------------

var
  focusHook: HWINEVENTHOOK
  notifyWindow: HWND
  notifyTimer: UINT_PTR
  notifyDelayMs: UINT

proc onForegroundChange(hook: HWINEVENTHOOK, event: DWORD, window: HWND, objectId, childId: LONG,
                        eventThread, eventTime: DWORD) {.stdcall.} =
  ## Only (re)starts a one-shot timer: flicking through Alt+Tab must not count as using the programs.
  SetTimer(notifyWindow, notifyTimer, notifyDelayMs, nil)

proc startFocusHook*(window: HWND, timerId: UINT_PTR, delayMs: int) =
  ## `window` gets WM_TIMER with `timerId` once the foreground has been stable for `delayMs`.
  ## Calling it again only changes the delay.
  (notifyWindow, notifyTimer, notifyDelayMs) = (window, timerId, UINT delayMs)
  if focusHook == 0:
    focusHook = SetWinEventHook(EVENT_SYSTEM_FOREGROUND, EVENT_SYSTEM_FOREGROUND, 0, onForegroundChange, 0, 0,
                                WINEVENT_OUTOFCONTEXT or WINEVENT_SKIPOWNPROCESS)

proc stopFocusHook*() =
  if focusHook != 0: (UnhookWinEvent(focusHook); focusHook = 0)

const MaxFrameRetries = 10
var frameRetries: int

proc trackedProgram*(window: HWND, delayMs: int, ignoreProcesses: openArray[string]): tuple[path, title: string] =
  ## The program to record for the window in front, after startFocusHook reported it. Empty path = nothing to record.
  let exeName = exeNameOf(window)
  # A starting Store app first shows an empty frame; the app moves in seconds later without another event.
  # Look again a limited number of times.
  if cmpIgnoreCase(exeName, FrameHostExe) == 0 and frameRetries < MaxFrameRetries:
    inc frameRetries
    SetTimer(notifyWindow, notifyTimer, UINT max(delayMs, 300), nil)
    return
  frameRetries = 0
  let title = titleOf(window)
  if not isAppWindow(window, owned = true) or isIgnored(exeName, title, ignoreProcesses): return
  (appPathOf(window), title)

proc transparencyEnabled*(): bool =
  ## Windows setting "transparency effects"; a missing value means on.
  var value: DWORD
  var size = DWORD(sizeof(value))
  RegGetValueW(HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize",
               "EnableTransparency", RRF_RT_REG_DWORD, nil, value.addr, size.addr) != ERROR_SUCCESS or value != 0
