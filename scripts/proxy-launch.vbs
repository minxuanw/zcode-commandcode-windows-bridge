' Launch cmdcode-proxy wrapper fully hidden and detached (no window, no taskbar icon).
Set fso = CreateObject("Scripting.FileSystemObject")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
CreateObject("WScript.Shell").Run """" & dir & "\start-cmdcode-proxy.cmd""", 0, False
