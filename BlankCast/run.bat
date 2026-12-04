@echo off
cd /d "%~dp0"
if exist "%~dp0BlankCast.exe" (
  start "" "%~dp0BlankCast.exe"
  exit /b 0
)
where pwsh >nul 2>&1
if %errorlevel%==0 (
  start "" pwsh.exe -NoProfile -STA -WindowStyle Hidden -File "%~dp0src\BlankCast.ps1"
  exit /b 0
)
start "" powershell.exe -NoProfile -STA -WindowStyle Hidden -File "%~dp0src\BlankCast.ps1"
