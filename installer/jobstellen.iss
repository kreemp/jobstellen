; Inno Setup script for Jobstellen. Build with scripts\build_release.ps1
; (run after `flutter build windows --release`).
#define AppName "Jobstellen"
; The version comes from pubspec.yaml via build_release.ps1 (/DAppVersion=x.y.z).
#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#define BuildDir "..\build\windows\x64\runner\Release"

[Setup]
; Fixed AppId - never change it, upgrades and the uninstaller rely on it.
AppId={{B1696F99-008B-45C6-8FDC-EFA317EF6485}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
DefaultDirName={autopf}\Jobstellen
DefaultGroupName=Jobstellen
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=..\dist
OutputBaseFilename=JobstellenSetup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\jobstellen.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Languages]
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "german"; MessagesFile: "compiler:Languages\German.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#BuildDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Jobstellen"; Filename: "{app}\jobstellen.exe"
Name: "{autodesktop}\Jobstellen"; Filename: "{app}\jobstellen.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\jobstellen.exe"; Description: "{cm:LaunchProgram,Jobstellen}"; Flags: nowait postinstall skipifsilent
