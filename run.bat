@echo off
REM Launches YTtoFile with no console (via launch.vbs).
cd /d "%~dp0"
wscript //nologo "%~dp0launch.vbs" %*
exit /b 0
