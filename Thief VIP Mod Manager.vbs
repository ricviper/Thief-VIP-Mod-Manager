Option Explicit
Dim sh, fs, dir, ps, runner, cmd, rc, q, log, smoke
Set sh = CreateObject("WScript.Shell")
Set fs = CreateObject("Scripting.FileSystemObject")
dir = fs.GetParentFolderName(WScript.ScriptFullName)
runner = fs.BuildPath(dir, "Launch-VMM-V034.ps1")
ps = sh.ExpandEnvironmentStrings("%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe")
log = sh.ExpandEnvironmentStrings("%LOCALAPPDATA%\ThiefVIPPriorityManager\logs\launcher-v034-last.log")
q = Chr(34)
If Not fs.FileExists(runner) Then
    MsgBox "VMM: inicializador ausente.", 16, "Thief VIP Mod Manager"
    WScript.Quit 1
End If
cmd = q & ps & q & " -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File " & q & runner & q
smoke = WScript.Arguments.Named.Exists("smoke")
If smoke Then cmd = cmd & " -SmokeTest"
rc = sh.Run(cmd, 0, True)
If rc <> 0 Then
    If Not smoke Then MsgBox "Nao foi possivel iniciar o VMM. Consulte: " & log, 16, "Thief VIP Mod Manager"
End If
WScript.Quit rc