@echo off
cd /d "%~dp0"
if exist "%~dp0SunoFile.exe" (
  start "" "%~dp0SunoFile.exe"
  exit /b 0
)
where pwsh >nul 2>&1
if errorlevel 1 goto nopwsh
start "" pwsh.exe -NoProfile -STA -WindowStyle Hidden -File "%~dp0src\SunoFile.ps1" %*
exit /b 0

:nopwsh
echo SunoFile needs PowerShell 7.
echo.
echo winget install --id Microsoft.PowerShell -e
echo https://aka.ms/powershell
echo.
pause
exit /b 1
