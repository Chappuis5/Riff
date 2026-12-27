Unicode true
!include "MUI2.nsh"
!include "x64.nsh"
!include "FileFunc.nsh"
!define APPKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\Riff"
!define MUI_ICON "Riff.ico"
!define MUI_UNICON "Riff.ico"
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\Riff.exe"
Name "Riff"
OutFile "..\dist\Riff-Setup-Windows-x64.exe"
InstallDir "$LOCALAPPDATA\Programs\Riff"
RequestExecutionLevel user
SetCompressor /SOLID lzma
VIProductVersion "2.3.0.0"
VIAddVersionKey "ProductName" "Riff"
VIAddVersionKey "FileDescription" "Installation de Riff"
VIAddVersionKey "LegalCopyright" "Riff"
VIAddVersionKey "FileVersion" "2.3.0"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "French"

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_ICONSTOP "Riff nécessite Windows 64 bits."
    Abort
  ${EndIf}
FunctionEnd

Section
  SetShellVarContext current
  SetOutPath "$INSTDIR"
  File "..\dist\Riff\Riff.exe"
  File "..\dist\Riff\Riff.exe.config"
  File "..\dist\Riff\*.dll"
  File "..\dist\Riff\*.txt"
  SetOutPath "$INSTDIR\site"
  File "..\dist\Riff\site\index.html"
  SetOutPath "$INSTDIR"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\Riff.lnk" "$INSTDIR\Riff.exe"
  WriteRegStr HKCU "${APPKEY}" "DisplayName" "Riff"
  WriteRegStr HKCU "${APPKEY}" "DisplayVersion" "2.3.0"
  WriteRegStr HKCU "${APPKEY}" "DisplayIcon" "$INSTDIR\Riff.exe"
  WriteRegStr HKCU "${APPKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${APPKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKCU "${APPKEY}" "QuietUninstallString" '"$INSTDIR\Uninstall.exe" /S'
  WriteRegDWORD HKCU "${APPKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${APPKEY}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  SetShellVarContext current
  Delete "$SMPROGRAMS\Riff.lnk"
  Delete "$INSTDIR\Riff.exe"
  Delete "$INSTDIR\Riff.exe.config"
  Delete "$INSTDIR\Microsoft.Web.WebView2.Core.dll"
  Delete "$INSTDIR\Microsoft.Web.WebView2.WinForms.dll"
  Delete "$INSTDIR\WebView2Loader.dll"
  Delete "$INSTDIR\WebView2-LICENSE.txt"
  Delete "$INSTDIR\WebView2-NOTICE.txt"
  Delete "$INSTDIR\site\index.html"
  RMDir "$INSTDIR\site"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  DeleteRegKey HKCU "${APPKEY}"
SectionEnd
