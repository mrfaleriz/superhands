; SuperHands Windows Installer (Inno Setup)
; Pass /DMyAppVersion=1.0.0 and optionally /DSourceDir=... from CI or local build scripts.

#ifndef MyAppVersion
  #define MyAppVersion "0.1.0"
#endif

#ifndef SourceDir
  #define SourceDir "..\apps\desktop\build\windows\x64\runner\Release"
#endif

#define MyAppName "SuperHands"
#define MyAppPublisher "SuperHands"
#define MyAppExeName "superhands_desktop.exe"

[Setup]
AppId={{8E5F3D70-9A14-4F92-8B1C-41D8C3E9F5A2}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
OutputDir=..\dist
OutputBaseFilename=SuperHands-Setup
SetupIconFile=..\apps\desktop\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a &desktop shortcut"; GroupDescription: "Additional shortcuts:"; Flags: unchecked
Name: "firewallrule"; Description: "Allow SuperHands through Windows Firewall on Private networks (TCP port 48921)"; GroupDescription: "Network setup:"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "netsh"; Parameters: "advfirewall firewall delete rule name=""SuperHands"""; Flags: runhidden; Tasks: firewallrule
Filename: "netsh"; Parameters: "advfirewall firewall add rule name=""SuperHands"" dir=in action=allow protocol=TCP localport=48921 profile=private program=""{app}\{#MyAppExeName}"""; Flags: runhidden; Tasks: firewallrule
Filename: "{app}\{#MyAppExeName}"; Description: "Launch {#MyAppName}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
Filename: "netsh"; Parameters: "advfirewall firewall delete rule name=""SuperHands"""; Flags: runhidden; RunOnceId: "RemoveSuperHandsFirewallRule"
