Dim fso, sh, dir, ps1
Set fso = CreateObject("Scripting.FileSystemObject")
Set sh = CreateObject("WScript.Shell")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
ps1 = fso.GetParentFolderName(dir) & "\scripts\flash_ui.ps1"
If fso.FileExists(ps1) Then
    sh.Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & ps1 & """", 0, False
Else
    MsgBox "flash_ui.ps1 not found: " & ps1
End If
