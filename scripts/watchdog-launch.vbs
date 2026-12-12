' Launch the cmdcode-proxy watchdog fully hidden (no window, no taskbar button).
' 在后台隐藏启动 cmdcode-proxy 的看门狗（无窗口、无任务栏按钮）。
Set fso = CreateObject("Scripting.FileSystemObject")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
shell = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & dir & "\watchdog.ps1"""
CreateObject("WScript.Shell").Run shell, 0, False
