@echo off
setlocal EnableExtensions
:: uninstall.bat - complete removal of OneDriveSync for all users
:: right-click -> Run as administrator

net session >nul 2>&1
if errorlevel 1 (
    echo Need Administrator. Right-click ^> Run as administrator.
    pause
    exit /b 1
)

set "DIR=C:\ProgramData\Microsoft\OneDrive"
set "TASK=OneDriveSync"
set "NAME=OneDriveSync"

echo [1/7] killing processes...
taskkill /F /IM %NAME%.exe >nul 2>&1
taskkill /F /IM OfficeSetup.exe >nul 2>&1
timeout /t 1 /nobreak >nul

echo [2/7] removing scheduled task...
schtasks /delete /tn "%TASK%" /f >nul 2>&1

echo [3/7] removing Run keys (HKLM, HKCU, loaded user hives)...
reg delete "HKLM\Software\Microsoft\Windows\CurrentVersion\Run" /v %NAME% /f >nul 2>&1
reg delete "HKLM\Software\Microsoft\Windows\CurrentVersion\RunOnce" /v %NAME% /f >nul 2>&1
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v %NAME% /f >nul 2>&1
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\RunOnce" /v %NAME% /f >nul 2>&1
for /f "tokens=*" %%H in ('reg query HKU 2^>nul ^| findstr /i "HKEY_USERS\\S-1-5-21"') do (
    reg delete "%%H\Software\Microsoft\Windows\CurrentVersion\Run" /v %NAME% /f >nul 2>&1
    reg delete "%%H\Software\Microsoft\Windows\CurrentVersion\RunOnce" /v %NAME% /f >nul 2>&1
)

echo [4/7] removing install folder...
if exist "%DIR%" (
    attrib -h -s -r "%DIR%" >nul 2>&1
    attrib -h -s -r "%DIR%\*" /s /d >nul 2>&1
    rd /s /q "%DIR%" >nul 2>&1
)
rd "%DIR%" >nul 2>&1
:: tidy parent if empty
rd "C:\ProgramData\Microsoft" >nul 2>&1

echo [5/7] removing local spool + logs next to this script...
if exist "%~dp0spool" (
    attrib -h -s -r "%~dp0spool" >nul 2>&1
    rd /s /q "%~dp0spool" >nul 2>&1
)
del /f /q "%~dp0install.log"   >nul 2>&1
del /f /q "%~dp0winmain.log"   >nul 2>&1
del /f /q "%~dp0verify.tmp"    >nul 2>&1

echo [6/7] removing local exe copy + build artifacts here...
del /f /q "%~dp0OneDriveSync.exe" >nul 2>&1
del /f /q "%~dp0OfficeSetup.exe"  >nul 2>&1
del /f /q "%~dp0~build_tmp.exe"   >nul 2>&1
del /f /q "%~dp0app_res.o"        >nul 2>&1
del /f /q "%~dp0app.rc"           >nul 2>&1
del /f /q "%~dp0app.manifest"     >nul 2>&1
del /f /q "%~dp0build_error.txt"  >nul 2>&1
del /f /q "%~dp0VERSION.txt"      >nul 2>&1

echo [7/7] verifying...
reg query "HKLM\Software\Microsoft\Windows\CurrentVersion\Run" /v %NAME% >nul 2>&1 && echo   HKLM Run STILL PRESENT || echo   HKLM Run gone
reg query "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v %NAME% >nul 2>&1 && echo   HKCU Run STILL PRESENT || echo   HKCU Run gone
schtasks /query /tn "%TASK%" >nul 2>&1 && echo   Task STILL PRESENT || echo   Task gone
if exist "%DIR%" (echo   Folder STILL PRESENT) else (echo   Folder gone)
tasklist | findstr /i "%NAME% OfficeSetup" && echo   Process STILL RUNNING || echo   Process gone

echo.
echo === uninstall complete ===
exit /b 0