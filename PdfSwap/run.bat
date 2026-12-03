@echo off
cd /d "%~dp0"
set "PYW="
for /f "delims=" %%I in ('py -3 -c "from pathlib import Path; import sys; print(Path(sys.executable).with_name('pythonw.exe'))"') do set "PYW=%%I"
if not exist "%PYW%" (
  echo Python 3 was not found. Install it from python.org, then run this again.
  pause
  exit /b 1
)
start "" "%PYW%" "%~dp0PdfSwap.pyw"
exit /b 0
