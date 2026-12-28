Unicode true
!include "MUI2.nsh"
!include "x64.nsh"
Name "Android Thạch"
Caption "Cài đặt Android Thạch 2.0.5"
UninstallCaption "Gỡ cài đặt Android Thạch"
BrandingText "Android Thạch   •   2.0.5"
OutFile "${DEST}\AndroidThach-2.0.5-Windows-x64.exe"
RequestExecutionLevel user
InstallDir "$LOCALAPPDATA\Programs\AndroidThach"
SetCompressor /SOLID lzma
VIProductVersion 2.0.5.0
VIAddVersionKey "ProductName" "Android Thạch"
VIAddVersionKey "FileDescription" "Cài đặt Android Thạch cho tài khoản hiện tại"
VIAddVersionKey "FileVersion" "2.0.5"
VIAddVersionKey "LegalCopyright" "GPL 3.0 • Derived from VietDroid © 2026 Vietdroid.com"
!define MUI_ICON "${APP}\AndroidThach.ico"
!define MUI_UNICON "${APP}\AndroidThach.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "${__FILEDIR__}\banner.bmp"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_RIGHT
!define MUI_HEADERIMAGE_BITMAP "${__FILEDIR__}\header.bmp"
!define MUI_HEADERIMAGE_UNBITMAP "${__FILEDIR__}\header.bmp"
!define MUI_FINISHPAGE_TITLE "Đã cài Android Thạch"
!define MUI_FINISHPAGE_TEXT "Chọn Hoàn tất để mở ứng dụng. Nếu chưa có Android SDK, chọn Cài Android trong ứng dụng để tải hệ thống cho máy ảo đầu tiên."
!define MUI_FINISHPAGE_RUN_TEXT "Mở Android Thạch"
!define MUI_LICENSEPAGE_TEXT_TOP "Android Thạch sử dụng giấy phép GNU GPL phiên bản 3. Nội dung giấy phép gốc được giữ nguyên bên dưới."
!define MUI_LICENSEPAGE_TEXT_BOTTOM "Bạn có quyền sử dụng, nghiên cứu, sửa đổi và chia sẻ theo điều kiện của giấy phép. Nhấn Tiếp tục để cài đặt."
!define MUI_LICENSEPAGE_BUTTON "Tiếp tục"
!define MUI_UNCONFIRMPAGE_TEXT_TOP "Gỡ chương trình và lối tắt Android Thạch trên tài khoản này. Dữ liệu máy ảo và Android SDK sẽ được giữ lại."
!define MUI_WELCOMEPAGE_TITLE "Cài đặt Android Thạch 2.0.5"
!define MUI_WELCOMEPAGE_TEXT "Bản này bổ sung chế độ tương thích khi màn hình bị đen và hỗ trợ xem điện thoại qua USB bằng trình hiển thị đi kèm.$\r$\n$\r$\nNếu đã cài Android Thạch, hãy dừng máy ảo và chọn Thoát trong ứng dụng trước khi tiếp tục.$\r$\n$\r$\nBạn không cần gỡ bản cũ. Trình cài đặt giữ lại thư mục dữ liệu và danh sách máy ảo của bạn."
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "${APP}\LICENSE"
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN
!define MUI_FINISHPAGE_RUN_FUNCTION LaunchThach
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!define MUI_UNFINISHPAGE_TITLE "Đã gỡ Android Thạch"
!define MUI_UNFINISHPAGE_TEXT "Các máy ảo và thư mục dữ liệu của bạn vẫn được giữ nguyên."
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "${__FILEDIR__}\banner.bmp"
!insertmacro MUI_UNPAGE_FINISH
!insertmacro MUI_LANGUAGE "Vietnamese"
Function LaunchThach
 SetOutPath "$INSTDIR\app"
 Exec '"$INSTDIR\runtime\pythonw.exe" "$INSTDIR\app\AndroidThach.py"'
FunctionEnd
Function .onInit
 ${IfNot} ${RunningX64}
  MessageBox MB_ICONSTOP "Cần Windows x64."
  Abort
 ${EndIf}
FunctionEnd
!define UKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\AndroidThach"
Section
 SetShellVarContext current
 SetOutPath "$INSTDIR\runtime"
 File /r "${RUNTIME}\*"
 SetOutPath "$INSTDIR\app"
 File /r "${APP}\*"
 CreateShortCut "$DESKTOP\Android Thạch.lnk" "$INSTDIR\runtime\pythonw.exe" '"$INSTDIR\app\AndroidThach.py"' "$INSTDIR\app\AndroidThach.ico"
 CreateShortCut "$SMPROGRAMS\Android Thạch.lnk" "$INSTDIR\runtime\pythonw.exe" '"$INSTDIR\app\AndroidThach.py"' "$INSTDIR\app\AndroidThach.ico"
 WriteUninstaller "$INSTDIR\Uninstall.exe"
 WriteRegStr HKCU "${UKEY}" "DisplayName" "Android Thạch"
 WriteRegStr HKCU "${UKEY}" "DisplayVersion" "2.0.5"
 WriteRegStr HKCU "${UKEY}" "DisplayIcon" "$INSTDIR\app\AndroidThach.ico"
 WriteRegStr HKCU "${UKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
SectionEnd
Section "Uninstall"
 SetShellVarContext current
 Delete "$SMPROGRAMS\Android Thạch.lnk"
 Delete "$DESKTOP\Android Thạch.lnk"
 DeleteRegKey HKCU "${UKEY}"
 !include "${MANIFEST}"
 Delete "$INSTDIR\Uninstall.exe"
 RMDir "$INSTDIR"
SectionEnd
