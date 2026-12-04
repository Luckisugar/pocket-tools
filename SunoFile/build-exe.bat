@echo off
cd /d "%~dp0"
set CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe
if not exist "%CSC%" set CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe
if not exist "%CSC%" (
  echo csc.exe was not found. The .NET Framework compiler ships with Windows.
  pause
  exit /b 1
)
"%CSC%" /nologo /target:winexe /r:System.Windows.Forms.dll /out:"%~dp0SunoFile.exe" "%~dp0src\Launcher.cs"
if errorlevel 1 (
  echo Build failed.
  pause
  exit /b 1
)
echo Built SunoFile.exe
exit /b 0
