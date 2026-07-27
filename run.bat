@echo off
setlocal
cd /d "%~dp0"
title WinKBLang
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0WinKBLang.ps1" %*
set ERR=%ERRORLEVEL%
if %ERR% neq 0 (
  echo.
  echo WinKBLang exited with code %ERR%.
  pause
)
endlocal & exit /b %ERR%
