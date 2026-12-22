Unicode true
RequestExecutionLevel user
Name "AG Remote 3.2"
OutFile "..\build\AGRemote.exe"
InstallDir "$LOCALAPPDATA\Programs\AGRemote\3.2"
Icon "..\AGRemote.ico"
UninstallIcon "..\AGRemote.ico"
VIProductVersion "3.2.0.0"
VIAddVersionKey "CompanyName" "Lý Trần"
VIAddVersionKey "LegalCopyright" "© Lý Trần"
VIAddVersionKey "ProductName" "AG Remote"
VIAddVersionKey "FileDescription" "AG Remote 3.2 • Lý Trần"
VIAddVersionKey "FileVersion" "3.2.0"
VIAddVersionKey "ProductVersion" "3.2.0"
SetCompressor zlib
Page instfiles
AutoCloseWindow true
Section
 IfFileExists "$INSTDIR\AGRemote.exe" launch 0
 SetOutPath "$INSTDIR"
 File /r "..\build\desktop\*"
 WriteUninstaller "$INSTDIR\Uninstall.exe"
 CreateShortcut "$SMPROGRAMS\AG Remote.lnk" "$INSTDIR\AGRemote.exe"
 WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\AGRemote3" "DisplayName" "AG Remote 3.2"
 WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\AGRemote3" "Publisher" "Lý Trần"
 WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\AGRemote3" "UninstallString" '"$INSTDIR\Uninstall.exe"'
 launch:
 Exec '"$INSTDIR\AGRemote.exe"'
SectionEnd
Section "Uninstall"
 Delete "$SMPROGRAMS\AG Remote.lnk"
 DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\AGRemote3"
 Delete "$INSTDIR\Uninstall.exe"
 Delete "$INSTDIR\AGRemote.exe"
 Delete "$INSTDIR\*.dll"
 Delete "$INSTDIR\*.pak"
 Delete "$INSTDIR\*.bin"
 Delete "$INSTDIR\*.dat"
 Delete "$INSTDIR\vk_swiftshader_icd.json"
 Delete "$INSTDIR\LICENSE*"
 Delete "$INSTDIR\version"
 RMDir /r "$INSTDIR\resources"
 RMDir /r "$INSTDIR\locales"
 RMDir "$INSTDIR"
SectionEnd