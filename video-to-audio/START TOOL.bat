@echo off
setlocal
title Video to Audio — ttv drigotine
cd /d "%~dp0"

echo.
echo  Video to Audio  (v1.1.0)
echo  Starting...
echo.

rem Prefer 'py' launcher if available (recommended on Windows)
where py >nul 2>&1
if %errorlevel%==0 (
    py -3 "%~dp0video-to-audio.py"
    goto :done
)

rem Fallback to python on PATH
where python >nul 2>&1
if %errorlevel%==0 (
    python "%~dp0video-to-audio.py"
    goto :done
)

echo.
echo  ERROR: Python was not found on this PC.
echo.
echo  Install Python from https://www.python.org/downloads/
echo  During install, make sure to check the box:
echo    "Add python.exe to PATH"
echo.
pause
exit /b 1

:done
echo.
if %errorlevel% neq 0 (
    echo  Something went wrong. Error code: %errorlevel%
    echo.
)
pause
endlocal
