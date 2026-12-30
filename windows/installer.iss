#define AppTitle "Viettel Khu Vực"
#define AppExe "vinhhung_app.exe"
#define AppModel "ViettelKhuVuc.VinhHung"
#ifndef VersionNumber
  #error Supply the numeric EXE version to ISCC
#endif

[Setup]
; Preserve the existing installation identity and upgrade destination.
AppId={{A1B2C3D4-E5F6-4A5B-8C9D-VINHHUNGAPP01}}
AppName={#AppTitle}
AppVersion={#VersionNumber}
VersionInfoVersion={#VersionNumber}
VersionInfoDescription=Cài đặt {#AppTitle}
AppPublisher=Viettel Khu Vực Vĩnh Hưng
AppPublisherURL=https://viettelkhuvuc.com/
DefaultDirName={autopf}\Viettel Khu Vuc
DefaultGroupName=Viettel Khu Vuc
DisableProgramGroupPage=yes
UsePreviousAppDir=yes
OutputDir=..\installer_output
OutputBaseFilename=Viettelkhuvuc-Setup
SetupIconFile=runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppTitle}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
; Giao diện: trang chào mừng có ảnh thương hiệu, hoàn toàn tiếng Việt.
DisableWelcomePage=no
WizardImageFile=branding\ben-164.bmp,branding\ben-328.bmp
WizardSmallImageFile=branding\dau-55.bmp,branding\dau-110.bmp
WizardSizePercent=110
ShowLanguageDialog=no
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
CloseApplications=yes
RestartApplications=no
ChangesAssociations=no

[Languages]
Name: "vietnamese"; MessagesFile: "compiler:Default.isl,Vietnamese.isl"

[Tasks]
Name: "desktopicon"; Description: "Tạo biểu tượng trên màn hình nền"; GroupDescription: "Lối tắt"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Excludes: "*.pdb"; Flags: ignoreversion recursesubdirs createallsubdirs

[InstallDelete]
Type: files; Name: "{group}\Viettel Khu Vuc.lnk"
Type: files; Name: "{autodesktop}\Viettel Khu Vuc.lnk"

[Icons]
Name: "{group}\{#AppTitle}"; Filename: "{app}\{#AppExe}"; WorkingDir: "{app}"; AppUserModelID: "{#AppModel}"
Name: "{autodesktop}\{#AppTitle}"; Filename: "{app}\{#AppExe}"; WorkingDir: "{app}"; AppUserModelID: "{#AppModel}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; WorkingDir: "{app}"; Description: "Mở {#AppTitle}"; Flags: nowait postinstall skipifsilent
