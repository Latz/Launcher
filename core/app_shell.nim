## Everything around the overlay that is the same in every launcher: window with tray icon, messages to the user, hotkey,
## tray menu, "focus or launch". One process has one overlay, so program, window and icon are kept here as module state.
import std/strutils
import winim/lean
import gettext_i18n
import core_text, dpi_window, focus, hotkey, hotkey_dialog, hooks, icon_cache, launch_exec, tray, windows_apps
export acquireSingleInstance

useDomain "core"
setLocale "de"   # programs without a language setting stay German; the others call applyLanguage at the start

const
  WM_APP_TRAY* = WM_APP + 1
  WM_APP_FAIL* = WM_APP + 2        ## a start failed: wParam = Windows error, see startedPath; programs use WM_APP + 3 and up
  HotkeyId* = 1
  MenuHotkey = 1
  MenuReload = 2
  MenuOpenConfig = 3
  MenuExit = 4

var
  programName: string
  shellWindow: HWND
  trayIcon: Tray
  startedPaths: array[8, string]   # ring, for the error messages from the worker threads
  startCount: int

# --- Start and end -----------------------------------------------------------------

proc warn*(text: string) =
  MessageBoxW(0, +$text, +$programName, MB_ICONWARNING or MB_SETFOREGROUND)

proc warnAlreadyRunning*(program: string) =
  programName = program
  warn(tr("$1 is already running (tray icon).", [program]))

proc startShell*(program: string, windowProc: WNDPROC, perPixelAlpha = true): HWND =
  ## Creates the hidden overlay window and its tray icon. `perPixelAlpha`: soft edges and translucent surfaces.
  programName = program
  shellWindow = createOverlayWindow(GetModuleHandleW(nil), +$program, windowProc)
  doAssert shellWindow != 0
  if perPixelAlpha: enablePerPixelAlpha(shellWindow)
  trayIcon = initTray(shellWindow, WM_APP_TRAY, program, appIcon())
  trayIcon.add()
  shellWindow

proc closeShell*() =
  ## For WM_DESTROY.
  removeHotkey(shellWindow, HotkeyId)
  trayIcon.remove()
  PostQuitMessage(0)

# --- Configuration and hotkey --------------------------------------------------------

proc openConfigFile*(configPath: string) =
  if shellRun(0, "open", configPath, "", ""): return
  if not shellRun(0, "open", "notepad.exe", "\"" & configPath & "\"", ""):     # no program registered for .json
    warn(tr("The configuration could not be opened: $1", [configPath]))

proc reportConfigProblems*(configPath, error: string, warnings: openArray[string]) =
  if error.len > 0: warn(error)
  if warnings.len > 0: warn(configPath & ":\n" & warnings.join("\n"))

proc applyHotkey*(hotkeyText, configPath: string): bool =
  ## Tells the user what is wrong if the hotkey cannot be used.
  let parsedHotkey = parseHotkey(hotkeyText)
  if not parsedHotkey.ok:
    warn(tr("Invalid hotkey \"$1\" in $2", [hotkeyText, configPath]))
    return false
  result = installHotkey(shellWindow, HotkeyId, parsedHotkey)
  if not result:
    warn(tr("The hotkey $1 is already in use (for example by PowerToys Run).\nEnter another hotkey in $2. It takes effect after \"Reload configuration\" in the tray menu or after a restart.",
            [hotkeyText, configPath]))

proc showProgramMenu*(configPath, hotkeyText: string, reload: proc (), section = "") =
  ## `section`: object in the configuration that holds "hotkey", if it is not at the top level.
  case showMenu(shellWindow, [(MenuHotkey, tr"Change hotkey …"), (MenuReload, tr"Reload configuration"),
                              (MenuOpenConfig, tr"Open configuration"), (0, ""), (MenuExit, tr"Quit")])
  of MenuHotkey:
    if changeHotkey(shellWindow, HotkeyId, programName, configPath, hotkeyText, section): reload()
  of MenuReload: reload()
  of MenuOpenConfig: openConfigFile(configPath)
  of MenuExit: DestroyWindow(shellWindow)
  else: discard

proc isTrayClick*(lParam: LPARAM): bool =
  ## For WM_APP_TRAY.
  LOWORD(lParam) in [WORD WM_RBUTTONUP, WM_LBUTTONUP]

# --- Starting programs ---------------------------------------------------------------

proc startProgram*(path, args, workdir: string) =
  ## Without `workdir` the program starts in its own folder. Failures are shown at the tray icon, see defaultMessage.
  let slot = startCount mod startedPaths.len
  inc startCount
  startedPaths[slot] = path
  let workingDirectory = if workdir.len > 0: workdir else: defaultWorkdir(path)
  if not executeTargetAsync(shellWindow, ResolvedTarget(path: path, args: args, workdir: workingDirectory), lvOpenNormal,
                            WM_APP_FAIL, tag = slot, trimIfHidden = true):
    trayIcon.balloon(programName, tr("Launch failed: $1", [path]))

proc focusOrStart*(path, args, workdir: string, forceNew = false, windowPath = "") =
  ## Brings the running program to the front; starts it if it is not running or `forceNew` is set.
  ## `windowPath`: what its windows report as their path, if that differs from `path` (shortcuts, bare exe names).
  let runningWindow = if forceNew: 0 else: findProgramWindow(if windowPath.len > 0: windowPath else: path, shellWindow)
  if runningWindow != 0: discard activate(runningWindow)
  else: startProgram(path, args, workdir)

# --- Messages --------------------------------------------------------------------------

proc defaultMessage*(window: HWND, msg: UINT, wParam: WPARAM, lParam: LPARAM): LRESULT =
  ## For the `else` branch of a window procedure.
  case msg
  of WM_CHAR, WM_SYSCHAR: 0                                       # no beep for Alt+letter
  of WM_ERASEBKGND: 1
  of WM_APP_FAIL:
    trayIcon.balloon(programName, tr("Launch failed (error $1): $2",
                                      [$wParam, startedPaths[lParam.int and startedPaths.high]]))
    0
  else:
    if msg == WM_SYSCOMMAND and (wParam and 0xFFF0) == SC_KEYMENU: 0   # otherwise releasing Alt opens the menu mode
    elif trayIcon.onTaskbarCreated(msg): 0
    else: DefWindowProcW(window, msg, wParam, lParam)
