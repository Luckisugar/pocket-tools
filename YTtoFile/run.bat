@echo off
cd /d "%~dp0"
REM Prefer EXE (dumb-user path). Fallback: hidden PowerShell.
if exist "%~dp0YTtoFile.exe" (
  start "" "%~dp0YTtoFile.exe" %*
  exit /b 0
)
start "" /min powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0YTtoFile.ps1" %*
exit /b 0
