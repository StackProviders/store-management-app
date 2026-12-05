; My Store for Windows: the installer the web Download page offers.
; Built by tool/package_windows.ps1 with Inno Setup 6:
;   ISCC /DAppVersion=1.2.3 /DBuildNumber=45 /DSourceDir=<Release dir> /DOutputDir=<dir> /DOutputName=<name> my_store.iss
;
; Installs for the current user (%LOCALAPPDATA%\Programs\My Store): no
; administrator prompt, and updating never touches other Windows accounts.
; Sign-in and settings live in the user's AppData, so updating or
; uninstalling keeps them. Never change AppId: Windows uses it to see that a
; new installer is the same app (upgrade in place, one uninstall entry).

#ifndef AppVersion
  #error Pass /DAppVersion=x.y.z (tool/package_windows.ps1 does)
#endif
#ifndef BuildNumber
  #define BuildNumber "0"
#endif

[Setup]
AppId={{CE93CE28-EF4C-4347-B43C-72352FAFF549}
AppName=My Store
AppVersion={#AppVersion}
AppVerName=My Store {#AppVersion}
AppPublisher=StackProvider
AppPublisherURL=https://mystore.stackprovider.com
AppSupportURL=https://mystore.stackprovider.com/download
AppUpdatesURL=https://mystore.stackprovider.com/download
VersionInfoVersion={#AppVersion}.{#BuildNumber}
VersionInfoProductName=My Store
VersionInfoDescription=My Store installer
DefaultDirName={autopf}\My Store
DisableProgramGroupPage=yes
DisableDirPage=auto
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; Windows 10 1809 or newer, like the Flutter engine.
MinVersion=10.0.17763
OutputDir={#OutputDir}
OutputBaseFilename={#OutputName}
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\my_store.exe
UninstallDisplayName=My Store
WizardStyle=modern
Compression=lzma2/ultra64
SolidCompression=yes
; An open My Store is closed (and asked to save) before its files are replaced.
CloseApplications=yes
RestartApplications=no

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[InstallDelete]
; Assets of the previous version: an update never mixes old and new files.
Type: filesandordirs; Name: "{app}\data"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\My Store"; Filename: "{app}\my_store.exe"
Name: "{autodesktop}\My Store"; Filename: "{app}\my_store.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\my_store.exe"; Description: "{cm:LaunchProgram,My Store}"; Flags: nowait postinstall skipifsilent
; The in-app updater (lib/core/update/app_updater.dart) runs this setup with
; /SILENT /RELAUNCH=1 after closing My Store: open it again once it is updated.
Filename: "{app}\my_store.exe"; Flags: nowait skipifnotsilent; Check: RelaunchRequested

[Code]
function RelaunchRequested: Boolean;
begin
  Result := ExpandConstant('{param:RELAUNCH|0}') = '1';
end;
