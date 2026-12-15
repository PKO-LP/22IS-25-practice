@echo off
setlocal
cd /d "%~dp0"

net session >nul 2>&1
if not "%errorlevel%"=="0" (
  echo Requesting administrator rights...
  powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)

echo Starting automated practice environment installation...
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-practice.ps1"
set "RESULT=%errorlevel%"

echo.
if "%RESULT%"=="0" (
  echo Installation completed. See C:\PracticeSetup\install.log
) else (
  echo Installation ended with errors. See C:\PracticeSetup\install.log
)
echo.
pause
exit /b %RESULT%
