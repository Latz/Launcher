## Mehrsprachigkeit: Englisch (Standard) und Deutsch, gewählt nach der Windows-Anzeigesprache.
## Neue Sprache: Lang erweitern und jede Zeile der Tabelle ergänzen (der Compiler prüft die Vollständigkeit).
import std/strutils

type
  Lang* = enum en, de
  Txt* = enum
    # Kachel
    mHint, mPromptKey, mEscCancel, mNoBindings, mFooter, mAllKeys, mMoreKeys
    # Tray & Meldungen
    mKeyTaken, mKeyReserved, mHotkeyTaken, mConfigLoaded, mConfigInvalid, mShowFailed, mConfigNotSaved, mDropOnlyExe, mLaunchFailed, mFailed
    mMenuSettings, mMenuOpenConfig, mMenuReload, mMenuLight, mMenuAutostart, mMenuExit, mAutostartFailed
    mMenuSkin, mMenuSkinDir, mSkinInvalid, mErrSkinField, mErrSkinMissing, mNewSkin
    # config.json-Prüfung
    mErrModifier, mErrHotkeyKey, mErrNoModifier, mErrNotObject, mErrTheme, mErrBindingsObj,
    mErrKeyLen, mErrKeyDup, mErrNoTarget, mErrType, mErrNoSteps, mErrStepTarget
    # Standardbelegung
    mDefCmd, mDefSettings, mDefCalc
    # Einstellungsfenster
    mSetTitle, mSetWindow, mTabKeys, mTabGeneral
    mFieldKey, mFieldLabel, mFieldTarget, mFieldArgs
    mUnnamed, mMacroInfo, mFocusOrLaunch, mNewKey, mNoSelection, mBrowse, mDeleteKey, mConfirmDelete, mDelete
    mHotkeyLabel, mPressCombo, mClickToChange
    mCaseSens, mAtCursor, mOutro, mCancel, mSave, mConfirmDiscard, mDiscard, mFilterPrograms, mFilterAll
    mConfigBroken, mBadHotkeyKey, mNeedModifier, mKeySpace, mKeyCtrl, mKeyShift

const T: array[Txt, array[Lang, string]] = [
  mHint: ["Press a key · ? for overview", "Taste drücken · ? für Belegung"],
  mPromptKey: ["Press the desired key …", "Gewünschte Taste drücken …"],
  mEscCancel: ["Esc = cancel", "Esc = Abbrechen"],
  mNoBindings: ["No keys assigned", "Keine Tasten belegt"],
  mFooter: ["SHIFT + KEY = KEEP OPEN  //  CTRL + KEY = ADMIN", "UMSCHALT + TASTE = OFFEN HALTEN  //  STRG + TASTE = ADMIN"],
  mAllKeys: ["Overview", "Belegung"],
  mMoreKeys: ["+$1 more", "+$1 weitere"],

  mKeyTaken: ["Key \"$1\" is already assigned to \"$2\".\nPress a different key or Esc to cancel.",
              "Die Taste „$1“ ist bereits mit „$2“ belegt.\nBitte eine andere Taste drücken oder mit Esc abbrechen."],
  mKeyReserved: ["\"?\" is reserved for the key overview.\nPress a different key or Esc to cancel.",
                 "„?“ ist für die Tastenübersicht reserviert.\nBitte eine andere Taste drücken oder mit Esc abbrechen."],
  mHotkeyTaken: ["$1 is already in use. Choose another hotkey in the settings or open the overlay by clicking the tray icon.",
                 "$1 ist bereits belegt. Bitte in den Einstellungen einen anderen Hotkey wählen oder das Overlay per Klick auf das Tray-Icon öffnen."],
  mConfigLoaded: ["Configuration loaded: $1 keys assigned.", "Konfiguration geladen: $1 Tasten belegt."],
  mConfigInvalid: ["config.json is invalid", "config.json fehlerhaft"],
  mShowFailed: ["Could not show the overlay: $1", "Overlay konnte nicht angezeigt werden: $1"],
  mConfigNotSaved: ["config.json not saved", "config.json nicht gespeichert"],
  mDropOnlyExe: ["Only .exe and .lnk files can be assigned to a key.", "Nur .exe- und .lnk-Dateien können einer Taste zugewiesen werden."],
  mLaunchFailed: ["Launch failed", "Start fehlgeschlagen"],
  mFailed: ["$1 failed", "$1 fehlgeschlagen"],
  mMenuSettings: ["Settings …", "Einstellungen …"],
  mMenuOpenConfig: ["Open configuration file", "Konfiguration öffnen"],
  mMenuReload: ["Reload configuration", "Konfiguration neu laden"],
  mMenuLight: ["Light mode", "Heller Modus"],
  mMenuAutostart: ["Start with Windows", "Mit Windows starten"],
  mMenuExit: ["Exit", "Beenden"],
  mAutostartFailed: ["Could not change the autostart entry.", "Autostart-Eintrag konnte nicht geändert werden."],
  mMenuSkin: ["Skin", "Skin"],
  mMenuSkinDir: ["Open skin folder", "Skin-Ordner öffnen"],
  mSkinInvalid: ["Skin \"$1\" could not be loaded", "Skin „$1“ konnte nicht geladen werden"],
  mErrSkinField: ["Invalid value for \"$1\"", "Ungültiger Wert für \"$1\""],
  mErrSkinMissing: ["There is no skin with this name.", "Es gibt keinen Skin mit diesem Namen."],
  mNewSkin: ["My Skin", "Mein Skin"],

  mErrModifier: ["Unknown modifier in hotkey: $1", "Unbekannter Modifier im Hotkey: $1"],
  mErrHotkeyKey: ["Unknown key in hotkey: $1", "Unbekannte Taste im Hotkey: $1"],
  mErrNoModifier: ["Hotkey needs at least one modifier: $1", "Hotkey braucht mindestens einen Modifier: $1"],
  mErrNotObject: ["config.json must be a JSON object", "config.json muss ein JSON-Objekt sein"],
  mErrTheme: ["Unknown theme (system, dark or light): $1", "Unbekanntes Design (system, dark oder light): $1"],
  mErrBindingsObj: ["\"bindings\" must be an object", "\"bindings\" muss ein Objekt sein"],
  mErrKeyLen: ["Key must be exactly one character: \"$1\"", "Taste muss genau ein Zeichen sein: \"$1\""],
  mErrKeyDup: ["Key assigned twice: \"$1\"", "Taste doppelt belegt: \"$1\""],
  mErrNoTarget: ["Key \"$1\": \"target\" is missing", "Taste \"$1\": \"target\" fehlt"],
  mErrType: ["Key \"$1\": unknown type \"$2\" (single or macro)", "Taste \"$1\": unbekannter Typ \"$2\" (single oder macro)"],
  mErrNoSteps: ["Key \"$1\": a macro needs a \"steps\" list with 1–255 entries", "Taste \"$1\": ein Makro braucht eine Liste \"steps\" mit 1–255 Einträgen"],
  mErrStepTarget: ["Key \"$1\", step $2: \"target\" is missing", "Taste \"$1\", Schritt $2: \"target\" fehlt"],

  mDefCmd: ["Command Prompt", "Eingabeaufforderung"],
  mDefSettings: ["Settings", "Einstellungen"],
  mDefCalc: ["Calculator", "Rechner"],

  mSetTitle: ["LaunchOne  ·  Settings", "LaunchOne  ·  Einstellungen"],
  mSetWindow: ["LaunchOne – Settings", "LaunchOne – Einstellungen"],
  mTabKeys: ["Keys", "Tasten"],
  mTabGeneral: ["General", "Allgemein"],
  mFieldKey: ["Key", "Taste"],
  mFieldLabel: ["Label", "Bezeichnung"],
  mFieldTarget: ["Target (program, file, folder or address)", "Ziel (Programm, Datei, Ordner oder Adresse)"],
  mFieldArgs: ["Arguments (optional)", "Argumente (optional)"],
  mUnnamed: ["(no label)", "(ohne Bezeichnung)"],
  mMacroInfo: ["Macro · $1 steps (edit in config.json)", "Makro · $1 Schritte (in config.json bearbeiten)"],
  mFocusOrLaunch: ["Bring running window to front instead of starting again", "Laufendes Fenster nach vorn holen statt neu starten"],
  mNewKey: ["+  New key", "+  Neue Taste"],
  mNoSelection: ["No key selected", "Keine Taste ausgewählt"],
  mBrowse: ["Browse …", "Durchsuchen …"],
  mDeleteKey: ["Delete key", "Taste löschen"],
  mConfirmDelete: ["Delete key \"$1\" ($2)?", "Taste „$1“ ($2) löschen?"],
  mDelete: ["Delete", "Löschen"],
  mHotkeyLabel: ["Hotkey to open", "Hotkey zum Öffnen"],
  mPressCombo: ["Press a new combination …  (Esc = cancel)", "Neue Kombination drücken …  (Esc = abbrechen)"],
  mClickToChange: ["Click to change", "Zum Ändern anklicken"],
  mCaseSens: ["Case-sensitive keys (t and T can be assigned separately)", "Groß-/Kleinschreibung unterscheiden (t und T getrennt belegbar)"],
  mAtCursor: ["Open at the mouse pointer instead of the screen center", "Am Mauszeiger öffnen statt in der Bildschirmmitte"],
  mOutro: ["Fade-out after launch: $1 ms", "Ausklingdauer nach dem Start: $1 ms"],
  mCancel: ["Cancel", "Abbrechen"],
  mSave: ["Save", "Speichern"],
  mConfirmDiscard: ["Discard unsaved changes?", "Ungespeicherte Änderungen verwerfen?"],
  mDiscard: ["Discard", "Verwerfen"],
  mFilterPrograms: ["Programs and shortcuts", "Programme und Verknüpfungen"],
  mFilterAll: ["All files", "Alle Dateien"],
  mConfigBroken: ["config.json is invalid ($1). Saving will overwrite it.", "config.json fehlerhaft ($1). Speichern überschreibt sie."],
  mBadHotkeyKey: ["This key cannot be used as a hotkey (allowed: A–Z, 0–9, F1–F24, Space, Tab, Enter).",
                  "Diese Taste geht nicht als Hotkey (erlaubt: A–Z, 0–9, F1–F24, Leertaste, Tab, Enter)."],
  mNeedModifier: ["Please also hold Ctrl, Alt, Shift or Win.", "Bitte zusätzlich Strg, Alt, Umschalt oder Win gedrückt halten."],
  mKeySpace: ["Space", "Leertaste"],
  mKeyCtrl: ["Ctrl", "Strg"],
  mKeyShift: ["Shift", "Umschalt"],
]

proc langFromId*(langId: uint16): Lang =
  ## Windows-LANGID → Sprache; Primärsprache 0x07 = Deutsch (alle Varianten), sonst Englisch.
  if (langId and 0x3FF) == 0x07: de else: en

proc GetUserDefaultUILanguage(): uint16 {.stdcall, dynlib: "kernel32", importc.}

var lang* = langFromId(GetUserDefaultUILanguage())

proc tr*(m: Txt, args: varargs[string, `$`]): string =
  ## Text in der aktuellen Sprache; $1, $2 … werden durch args ersetzt.
  T[m][lang] % args

proc rawText*(m: Txt, l: Lang): string = T[m][l]   # für Tests
