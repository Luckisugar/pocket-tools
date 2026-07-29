@echo off
setlocal
set "SRC=%~dp0RandomSlicer.py"
set "DEST=%APPDATA%\Blackmagic Design\DaVinci Resolve\Support\Fusion\Scripts\Utility"
if not exist "%SRC%" (
  echo Missing RandomSlicer.py next to this installer.
  pause
  exit /b 1
)
if not exist "%DEST%" mkdir "%DEST%"
copy /Y "%SRC%" "%DEST%\RandomSlicer.py" >nul
if errorlevel 1 (
  echo Copy failed.
  pause
  exit /b 1
)
echo.
echo Installed:
echo   %DEST%\RandomSlicer.py
echo.
echo In DaVinci Resolve:
echo   1. Preferences - System - General - External scripting = Local
echo   2. Open a project + timeline
echo   3. Workspace - Scripts - RandomSlicer
echo.
echo If the menu is empty: restart Resolve once.
echo.
pause
endlocal
