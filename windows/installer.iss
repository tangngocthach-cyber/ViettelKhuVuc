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
UninstallDisplayIcon={app}\ViettelKhuVuc-{#VersionNumber}.ico
UninstallDisplayName={#AppTitle}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
WizardSizePercent=115
DisableWelcomePage=no
WizardImageFile=wizard\welcome.bmp
WizardSmallImageFile=wizard\header.bmp
ShowLanguageDialog=no
UsePreviousLanguage=no
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
CloseApplications=yes
RestartApplications=no
ChangesAssociations=no

[Languages]
Name: "vietnamese"; MessagesFile: "languages\Vietnamese.isl"

[Messages]
vietnamese.WelcomeLabel1=Chào mừng đến với Viettel Khu Vực
vietnamese.WelcomeLabel2=Trình cài đặt Viettel Khu Vực dành cho Windows.%n%nCài mới hoặc nâng cấp ứng dụng trên máy tính. Khi nâng cấp, trình cài đặt giữ nguyên thư mục cũ và dữ liệu tài khoản.%n%nVui lòng đóng ứng dụng Viettel Khu Vực trước khi tiếp tục.
vietnamese.FinishedHeadingLabel=Hoàn tất cài đặt Viettel Khu Vực
vietnamese.FinishedLabel=Ứng dụng đã sẵn sàng sử dụng. Chọn mở ứng dụng ngay hoặc nhấn Hoàn tất để kết thúc.
vietnamese.FinishedLabelNoIcons=Ứng dụng đã sẵn sàng sử dụng.

[Tasks]
Name: "desktopicon"; Description: "Tạo biểu tượng trên màn hình nền"; GroupDescription: "Cá nhân hóa cài đặt:"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Excludes: "*.pdb"; Flags: ignoreversion recursesubdirs createallsubdirs
; Standalone icon with a new path each version avoids stale Flutter shortcut caches.
Source: "runner\resources\app_icon.ico"; DestDir: "{app}"; DestName: "ViettelKhuVuc-{#VersionNumber}.ico"; Flags: ignoreversion

[InstallDelete]
Type: files; Name: "{group}\Viettel Khu Vuc.lnk"
Type: files; Name: "{autodesktop}\Viettel Khu Vuc.lnk"
Type: files; Name: "{group}\{#AppTitle}.lnk"
Type: files; Name: "{autodesktop}\{#AppTitle}.lnk"

[Icons]
Name: "{group}\{#AppTitle}"; Filename: "{app}\{#AppExe}"; WorkingDir: "{app}"; IconFilename: "{app}\ViettelKhuVuc-{#VersionNumber}.ico"; IconIndex: 0; AppUserModelID: "{#AppModel}"
Name: "{autodesktop}\{#AppTitle}"; Filename: "{app}\{#AppExe}"; WorkingDir: "{app}"; IconFilename: "{app}\ViettelKhuVuc-{#VersionNumber}.ico"; IconIndex: 0; AppUserModelID: "{#AppModel}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; WorkingDir: "{app}"; Description: "Mở {#AppTitle}"; Flags: nowait postinstall skipifsilent



[Code]
procedure SHChangeNotify(wEventId: Integer; uFlags: Integer; dwItem1: Integer; dwItem2: Integer);
  external 'SHChangeNotify@shell32.dll stdcall';

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
    SHChangeNotify($08000000, $0000, 0, 0);
end;
