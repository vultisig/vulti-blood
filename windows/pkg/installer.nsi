; The installer: one program for one account, no administrator, as the released app's (jpackage: perUserInstall, a Start-menu entry, a shortcut).
; Built on Linux by installer.sh. UNSIGNED: signing is the owner's. No name is written here: installer.sh hands over NAME, ID and HOST (in a test build
; the experiment's own, from blood/ui_app/core/own_name.blood, so that it stands beside the released app and touches nothing of it; in a release build
; the environment's), ABOUT (what a file's properties say of it), VERSION and FOUR (the same in four places).
Unicode true
!ifndef NAME | ID | HOST | ABOUT | VERSION | FOUR
    !error "installer.sh hands over NAME, ID, HOST, ABOUT, VERSION and FOUR"
!endif
!define KEEP "Software\Microsoft\Windows\CurrentVersion\Uninstall\${ID}"
Name "${NAME}"
OutFile "${OUT}"
RequestExecutionLevel user
InstallDir "$LOCALAPPDATA\Programs\${NAME}"
InstallDirRegKey HKCU "${KEEP}" "InstallLocation"
SetCompressor /SOLID lzma
Icon "${ICON}"
UninstallIcon "${ICON}"
VIProductVersion "${FOUR}"
VIAddVersionKey "ProductName" "${NAME}"
VIAddVersionKey "FileDescription" "${ABOUT}"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "The Vulti contributors"
!include LogicLib.nsh
!include FileFunc.nsh
!include x64.nsh
!include WinVer.nsh
Page instfiles
UninstPage uninstConfirm
UninstPage instfiles

; A program that runs is neither replaced nor removed: the person is asked to close it. In silence (/S) nothing is touched. The app holds a mutex while
; it runs, of the same name (windows/ui_shell/real_app.blood: mutex_name).
!macro CLOSED un
Function ${un}Closed
    again:
    System::Call 'kernel32::OpenMutexW(i 0x100000, i 0, w "Local\${ID}") p .r0'
    ${If} $0 P<> 0
        System::Call 'kernel32::CloseHandle(p r0)'
        MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "${NAME} is open. Close it, then choose Retry." /SD IDCANCEL IDRETRY again
        SetErrorLevel 3
        Quit
    ${EndIf}
FunctionEnd
!macroend
!insertmacro CLOSED ""
!insertmacro CLOSED "un."

Function .onInit
    ; The same app may be here by the MSI (msi.py), in the same folder: Windows' own list would then name files that another program replaced.
    ReadRegDWORD $0 HKCU "Software\${ID}" "Msi"
    ${If} $0 == 1
        MessageBox MB_OK|MB_ICONSTOP "${NAME} is installed already, by its MSI. Uninstall it in Settings, Apps first: the vaults stay." /SD IDOK
        SetErrorLevel 4
        Quit
    ${EndIf}
!ifdef ARM64
    ${IfNot} ${IsNativeARM64}
        MessageBox MB_OK|MB_ICONSTOP "This is ${NAME} for PCs with an ARM processor. This PC needs the other one." /SD IDOK
        SetErrorLevel 2
        Quit
    ${EndIf}
!endif
    ${IfNot} ${RunningX64}
    ${OrIfNot} ${AtLeastBuild} 17134
        MessageBox MB_OK|MB_ICONSTOP "${NAME} needs 64-bit Windows 10, version 1803, or newer." /SD IDOK
        SetErrorLevel 2
        Quit
    ${EndIf}
!ifndef ARM64
    ; RunningX64 also matches ARM64 Windows without x64 emulation.
    ${If} ${IsNativeARM64}
        StrCpy $0 0
        System::Call 'kernel32::IsWow64GuestMachineSupported(i 0x8664, *i.r0) i.r1'
        ${If} $1 != 0
        ${OrIf} $0 == 0
            MessageBox MB_OK|MB_ICONSTOP "This PC needs the ARM version of ${NAME}. Please use the other installer." /SD IDOK
            SetErrorLevel 2
            Quit
        ${EndIf}
    ${EndIf}
!endif
FunctionEnd

; A browser or an agent may have its helper open: Windows lets a running program's file be renamed, though not replaced. What was put aside goes now, or with the
; next restart; one that is still open from the time before stays under its name till then.
!macro ASIDE f
    Delete "$INSTDIR\${f}.1.old"
    Delete "$INSTDIR\${f}.2.old"
    Delete "$INSTDIR\${f}"
    ${If} ${FileExists} "$INSTDIR\${f}"
        Rename "$INSTDIR\${f}" "$INSTDIR\${f}.1.old"
        Rename "$INSTDIR\${f}" "$INSTDIR\${f}.2.old"
    ${EndIf}
    ${If} ${FileExists} "$INSTDIR\${f}.*.old"
        Delete /REBOOTOK "$INSTDIR\${f}.1.old"
        Delete /REBOOTOK "$INSTDIR\${f}.2.old"
    ${EndIf}
!macroend

; An English-only update must not leave an older translation pack active.
; Only the installer that staged those two files sets this flag.
!macro RemoveWords
    ReadRegDWORD $0 HKCU "${KEEP}" "PackedWords"
    ${If} $0 == 1
        Delete "$INSTDIR\words.pack"
        Delete "$INSTDIR\words\en.json"
        RMDir "$INSTDIR\words"
        DeleteRegValue HKCU "${KEEP}" "PackedWords"
    ${EndIf}
!macroend

Section
    Call Closed
    SetOutPath "$INSTDIR"
    File "${FROM}/vulti.exe"
    File "${FROM}/symbols.otf"
!ifdef PACKED_WORDS
    File "${FROM}/words.pack"
    SetOutPath "$INSTDIR\words"
    File "${FROM}/words/en.json"
    SetOutPath "$INSTDIR"
    WriteRegDWORD HKCU "${KEEP}" "PackedWords" 1
!else
    !insertmacro RemoveWords
!endif
    !insertmacro ASIDE "vulti-native-host.exe"
    !insertmacro ASIDE "vulti-mcp.exe"
    File "${FROM}/vulti-native-host.exe"
    File "${FROM}/vulti-mcp.exe"
    RMDir /r "$INSTDIR\extension"
!ifdef EXTENSION
    ; The experiment's own copy of the browser extension. A release build has none: its extension comes from the browsers' stores (release/extensions.py).
    File /r "${FROM}/extension"
!endif
    File "${FROM}/LICENSE.txt"
    File "${FROM}/NOTICE"
    File "${FROM}/THIRD-PARTY-NOTICES.md"
    File "${ICON}"
    WriteUninstaller "$INSTDIR\uninstall.exe"
    CreateShortcut "$SMPROGRAMS\${NAME}.lnk" "$INSTDIR\vulti.exe" "" "$INSTDIR\vulti.ico"
    CreateShortcut "$DESKTOP\${NAME}.lnk" "$INSTDIR\vulti.exe" "" "$INSTDIR\vulti.ico"
    WriteRegStr HKCU "${KEEP}" "DisplayName" "${NAME}"
    WriteRegStr HKCU "${KEEP}" "DisplayVersion" "${VERSION}"
    WriteRegStr HKCU "${KEEP}" "DisplayIcon" "$INSTDIR\vulti.ico"
    WriteRegStr HKCU "${KEEP}" "Publisher" "The Vulti contributors"
    WriteRegStr HKCU "${KEEP}" "InstallLocation" "$INSTDIR"
    WriteRegStr HKCU "${KEEP}" "UninstallString" '"$INSTDIR\uninstall.exe"'
    WriteRegStr HKCU "${KEEP}" "QuietUninstallString" '"$INSTDIR\uninstall.exe" /S'
    WriteRegDWORD HKCU "${KEEP}" "NoModify" 1
    WriteRegDWORD HKCU "${KEEP}" "NoRepair" 1
    ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
    IntFmt $0 "0x%08X" $0
    WriteRegDWORD HKCU "${KEEP}" "EstimatedSize" "$0"
SectionEnd

; Only what was installed, by its name. The vaults lie elsewhere ($LOCALAPPDATA\${NAME}) and stay: an uninstall is not Delete vault.
Section "Uninstall"
    Call un.Closed
    Delete "$INSTDIR\vulti.exe"
    Delete "$INSTDIR\symbols.otf"
    !insertmacro RemoveWords
    !insertmacro ASIDE "vulti-native-host.exe"
    !insertmacro ASIDE "vulti-mcp.exe"
    RMDir /r "$INSTDIR\extension"
    ; What the app told the browsers (windows/ui_shell/browsers_win.blood): the program that it names is gone.
    DeleteRegKey HKCU "Software\Google\Chrome\NativeMessagingHosts\${HOST}"
    DeleteRegKey HKCU "Software\BraveSoftware\Brave-Browser\NativeMessagingHosts\${HOST}"
    DeleteRegKey HKCU "Software\Microsoft\Edge\NativeMessagingHosts\${HOST}"
    DeleteRegKey HKCU "Software\Chromium\NativeMessagingHosts\${HOST}"
    DeleteRegKey HKCU "Software\Mozilla\NativeMessagingHosts\${HOST}"
    Delete "$INSTDIR\LICENSE.txt"
    Delete "$INSTDIR\NOTICE"
    Delete "$INSTDIR\THIRD-PARTY-NOTICES.md"
    Delete "$INSTDIR\vulti.ico"
    Delete "$INSTDIR\uninstall.exe"
    RMDir /REBOOTOK "$INSTDIR"   ; with a helper still open: at the next restart, as its file; one that holds a person's own file stays
    Delete "$SMPROGRAMS\${NAME}.lnk"
    Delete "$DESKTOP\${NAME}.lnk"
    DeleteRegKey HKCU "${KEEP}"
SectionEnd
