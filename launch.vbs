' YTtoFile hidden launcher - no console window
' Double-click this, or use run.bat (which calls this and exits).
Option Explicit
Dim sh, fso, root, ps1, cmd, args, i
Set sh = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
root = fso.GetParentFolderName(WScript.ScriptFullName)
ps1 = root & "\YTtoFile.ps1"
If Not fso.FileExists(ps1) Then
  MsgBox "YTtoFile.ps1 not found next to launch.vbs", 16, "YTtoFile"
  WScript.Quit 1
End If
args = ""
For i = 0 To WScript.Arguments.Count - 1
  args = args & " " & QuoteArg(WScript.Arguments(i))
Next
' 0 = hidden window, False = do not wait
cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File " & QuoteArg(ps1) & args
sh.CurrentDirectory = root
sh.Run cmd, 0, False

Function QuoteArg(s)
  QuoteArg = """" & Replace(s, """", """""") & """"
End Function
