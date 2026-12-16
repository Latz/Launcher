; Installer fuer ein Programm: ISCC /DProgram=LaunchOne /DVersion=0.1.0 /DMutex=... /DAutostart=1 installer.iss
; Aufruf normalerweise ueber release.ps1. Nur fuer den aktuellen Benutzer, ohne Administratorrechte.
#define Exe LowerCase(Program) + ".exe"
[Setup]
AppId=Latz.{#Program}
AppName={#Program}
AppVersion={#Version}
AppPublisher=Latz
AppPublisherURL=https://github.com/Latz/Launcher
VersionInfoVersion={#Version}.0
VersionInfoDescription={#Program} Setup
DefaultDirName={autopf}\{#Program}
DefaultGroupName={#Program}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
AppMutex={#Mutex}
UninstallDisplayIcon={app}\{#Exe}
OutputDir=build\release
OutputBaseFilename={#LowerCase(Program)}-setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "german"; MessagesFile: "compiler:Languages\German.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Files]
Source: "build\release\{#Exe}"; DestDir: "{app}"; Flags: ignoreversion
Source: "LICENSE"; DestDir: "{app}"

[Icons]
Name: "{autoprograms}\{#Program}"; Filename: "{app}\{#Exe}"

[Tasks]
#if Autostart == "1"
Name: "autostart"; Description: "{cm:Autostart}"; Flags: unchecked
#endif

[CustomMessages]
german.Autostart=Mit Windows starten
english.Autostart=Start with Windows

#if Autostart == "1"
[Registry]
; gleicher Wertname und gleiches Format wie core/autostart.nim
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "{#Program}"; ValueData: """{app}\{#Exe}"""; Tasks: autostart
#endif

[Run]
Filename: "{app}\{#Exe}"; Description: "{cm:LaunchProgram,{#Program}}"; Flags: nowait postinstall skipifsilent

[Code]
procedure CurUninstallStepChanged(Step: TUninstallStep);
var
  Key, Value: String;
begin
  // Autostart-Eintrag nur entfernen, wenn er auf die installierte Exe zeigt (auch den, den das Programm selbst angelegt hat)
  if Step = usUninstall then begin
    Key := 'Software\Microsoft\Windows\CurrentVersion\Run';
    if RegQueryStringValue(HKCU, Key, '{#Program}', Value) and (CompareText(Value, '"' + ExpandConstant('{app}\{#Exe}') + '"') = 0) then
      RegDeleteValue(HKCU, Key, '{#Program}');
  end;
end;
