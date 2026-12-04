; Inno Setup script for the Windows installer of Şebbo (GitHub Releases).
; Built by .github/workflows/release-windows.yml:
;   ISCC /DAppVersion=0.1.0 /DSourceDir=<Release folder> /DOutputDir=<dir> sebbo.iss
; Per-user install (no admin rights). User data does not live here but in
; %APPDATA%\com.yerdema\dijital_dunyam, so updates and uninstalls keep it.

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\build\windows\x64\runner\Release"
#endif
#ifndef OutputDir
  #define OutputDir "..\..\build\installer"
#endif

[Setup]
; Never change AppId: it ties updates and uninstall to earlier installs.
AppId={{FE51C50F-8DEF-4B62-A59B-3DB02A933ABC}
AppName=Şebbo
AppVersion={#AppVersion}
AppVerName=Şebbo {#AppVersion}
AppPublisher=Yusuf Erdem Aykaç
AppPublisherURL=https://yerdema.github.io/dijital-dunyam/
AppSupportURL=https://yerdema.github.io/dijital-dunyam/
DefaultDirName={localappdata}\Programs\Sebbo
DefaultGroupName=Şebbo
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
OutputDir={#OutputDir}
OutputBaseFilename=Sebbo-Kurulum-{#AppVersion}
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\dijital_dunyam.exe
UninstallDisplayName=Şebbo
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes

[Languages]
Name: "turkish"; MessagesFile: "compiler:Languages\Turkish.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"
Name: "startup"; Description: "Windows açılınca Şebbo'yu bildirim alanında başlat (hatırlatmalar için)"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

; Same value the app's setting writes (lib/core/platform/app_tray_io.dart:
; LaunchAtLogin id "Sebbo"), so either one can turn it off.
[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "Sebbo"; ValueData: """{app}\dijital_dunyam.exe"" --minimized"; Tasks: startup; Flags: uninsdeletevalue

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Şebbo"; Filename: "{app}\dijital_dunyam.exe"
Name: "{autodesktop}\Şebbo"; Filename: "{app}\dijital_dunyam.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\dijital_dunyam.exe"; Description: "{cm:LaunchProgram,Şebbo}"; Flags: nowait postinstall skipifsilent
