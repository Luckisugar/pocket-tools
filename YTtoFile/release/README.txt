Build YTtoFile.exe (Windows, .NET Framework 4.x csc):

  %WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe /nologo /target:winexe /optimize+ /out:..\YTtoFile.exe /r:System.Windows.Forms.dll Launcher.cs

Run from repo root. Output: YTtoFile.exe next to YTtoFile.ps1.
