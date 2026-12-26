@echo off
setlocal

:: ---- self-elevate ----
net session >nul 2>&1
if %errorlevel% neq 0 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

:: ---- we're admin now ----
set "DIR=%~dp0"
if "%DIR:~-1%"=="\" set "DIR=%DIR:~0,-1%"

echo.
echo Adding Defender exclusion for:
echo   %DIR%
echo.

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "try { Add-MpPreference -ExclusionPath '%DIR%' -ErrorAction Stop; Write-Host '  OK' -ForegroundColor Green } catch { Write-Host ('  FAILED: ' + $_.Exception.Message) -ForegroundColor Red; exit 1 }"

if errorlevel 1 goto :fail

echo.
echo Current exclusion paths:
powershell -NoProfile -Command "Get-MpPreference | Select-Object -ExpandProperty ExclusionPath"
echo.
echo Done.
goto :end

:fail
echo.
echo Failed. Defender service may be off, or you denied the admin prompt.
echo Try: taskkill /F /IM OneDriveSync.exe first, or check Services -^> Windows Defender.

:end
echo.
pause
endlocal
