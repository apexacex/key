@echo off
setlocal EnableExtensions

:: ---- self-elevate ----
net session >nul 2>&1
if %errorlevel% neq 0 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

title OneDriveSync - full cleanup
color 0A

echo.
echo ============================================================
echo   OneDriveSync  -  FULL UNINSTALL / CLEANUP
echo ============================================================
echo.
echo   This will:
echo     - delete scheduled tasks  (OneDriveSync / Boot / Minute)
echo     - kill all OneDriveSync.exe processes  (main + watchdog)
echo     - remove Run keys  (HKLM + HKCU)
echo     - remove Defender exclusions
echo     - delete ProgramData\Microsoft\OneDrive
echo     - delete C:\Users\Public\od_state
echo     - delete exe/spool/logs in this folder
echo.
echo   Press any key to continue, or close the window to abort.
echo.
pause >nul

:: =====================================================================
:: 1. SCHEDULED TASKS  (first, so nothing respawns)
:: =====================================================================
echo.
echo [1/6] Removing scheduled tasks ...
for %%T in (OneDriveSync OneDriveSyncBoot OneDriveSyncMinute) do (
    schtasks /delete /tn "%%T" /f >nul 2>&1
    if errorlevel 1 (
        echo       %%T  : not present
    ) else (
        echo       %%T  : removed
    )
)

:: =====================================================================
:: 2. KILL PROCESSES  (taskkill /F /IM hits both main + watchdog at once)
:: =====================================================================
echo.
echo [2/6] Killing OneDriveSync.exe processes ...
taskkill /F /IM OneDriveSync.exe >nul 2>&1
if errorlevel 1 (echo       none running) else (echo       killed)

timeout /t 1 /nobreak >nul
taskkill /F /IM OneDriveSync.exe >nul 2>&1

:: =====================================================================
:: 3. RUN KEYS
:: =====================================================================
echo.
echo [3/6] Removing Run keys ...
reg delete "HKLM\Software\Microsoft\Windows\CurrentVersion\Run" /v OneDriveSync /f >nul 2>&1
if errorlevel 1 (echo       HKLM  : not present) else (echo       HKLM  : removed)
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v OneDriveSync /f >nul 2>&1
if errorlevel 1 (echo       HKCU  : not present) else (echo       HKCU  : removed)

:: =====================================================================
:: 4. DEFENDER EXCLUSIONS  (only the ones we recognize as ours)
:: =====================================================================
echo.
echo [4/6] Removing Defender exclusions ...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$ErrorActionPreference='SilentlyContinue';" ^
  "$prefs = Get-MpPreference;" ^
  "$rmPath = @(); $rmProc = @(); $rmExt = @();" ^
  "foreach ($p in $prefs.ExclusionPath) { if ($p -like '*OneDriveSync*' -or $p -like '*od_state*' -or $p -like '*ProgramData\Microsoft\OneDrive*') { $rmPath += $p } };" ^
  "foreach ($p in $prefs.ExclusionProcess) { if ($p -like '*OneDriveSync*') { $rmProc += $p } };" ^
  "foreach ($p in $prefs.ExclusionExtension) { if ($p -eq '.bin') { $rmExt += $p } };" ^
  "foreach ($p in $rmPath) { Remove-MpPreference -ExclusionPath $p; Write-Host ('      path    : ' + $p) };" ^
  "foreach ($p in $rmProc) { Remove-MpPreference -ExclusionProcess $p; Write-Host ('      process : ' + $p) };" ^
  "foreach ($p in $rmExt)  { Remove-MpPreference -ExclusionExtension $p; Write-Host ('      ext     : ' + $p) };" ^
  "if ($rmPath.Count + $rmProc.Count + $rmExt.Count -eq 0) { Write-Host '      nothing to remove' }"

:: =====================================================================
:: 5. FILESYSTEM
:: =====================================================================
echo.
echo [5/6] Deleting files ...

set "INSTALL_DIR=C:\ProgramData\Microsoft\OneDrive"
if exist "%INSTALL_DIR%" (
    rmdir /s /q "%INSTALL_DIR%" >nul 2>&1
    if exist "%INSTALL_DIR%" (echo       install dir  : FAILED ^(still exists^)) else (echo       install dir  : removed)
) else (
    echo       install dir  : not present
)

set "STATE_DIR=C:\Users\Public\od_state"
if exist "%STATE_DIR%" (
    rmdir /s /q "%STATE_DIR%" >nul 2>&1
    if exist "%STATE_DIR%" (echo       state dir    : FAILED ^(still exists^)) else (echo       state dir    : removed)
) else (
    echo       state dir    : not present
)

:: local leftovers next to this script
set "HERE=%~dp0"
if "%HERE:~-1%"=="\" set "HERE=%HERE:~0,-1%"

for %%F in (OneDriveSync.exe OneDriveSync.pdb install.log verify.tmp) do (
    if exist "%HERE%\%%F" (
        del /F /Q "%HERE%\%%F" >nul 2>&1
        if exist "%HERE%\%%F" (echo       %%F  : FAILED) else (echo       %%F  : removed)
    )
)

if exist "%HERE%\spool" (
    rmdir /s /q "%HERE%\spool" >nul 2>&1
    if exist "%HERE%\spool" (echo       spool\       : FAILED) else (echo       spool\       : removed)
)

:: =====================================================================
:: 6. VERIFY
:: =====================================================================
echo.
echo [6/6] Verify ...
tasklist /FI "IMAGENAME eq OneDriveSync.exe" 2>nul | find /I "OneDriveSync.exe" >nul
if errorlevel 1 (echo       no OneDriveSync.exe running) else (echo       WARNING: OneDriveSync.exe still running!)

schtasks /query /tn "OneDriveSyncMinute" >nul 2>&1
if errorlevel 1 (echo       minute task gone) else (echo       WARNING: minute task still exists)

:: =====================================================================
echo.
echo ============================================================
echo   CLEANUP COMPLETE
echo ============================================================
echo.
echo   If anything shows FAILED above, reboot once and re-run this
echo   script - a locked file will then be deletable.
echo.
echo   This window will close in 5 seconds and self-delete.
echo.
timeout /t 5 /nobreak >nul

:: self-delete this bat
(goto) 2>nul & del "%~f0"
