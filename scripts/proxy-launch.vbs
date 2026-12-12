' Launch cmdcode-proxy wrapper fully hidden and detached (no window, no taskbar icon).
' 在后台隐藏启动 cmdcode-proxy（无窗口、无任务栏图标）。
Set fso = CreateObject("Scripting.FileSystemObject")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
CreateObject("WScript.Shell").Run """" & dir & "\start-cmdcode-proxy.cmd""", 0, False
