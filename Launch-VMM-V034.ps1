param([switch]$SmokeTest,[string]$Language="")
$ErrorActionPreference='Stop'
$dir=Join-Path $env:LOCALAPPDATA 'ThiefVIPPriorityManager\logs'
New-Item -ItemType Directory -Path $dir -Force|Out-Null
$log=Join-Path $dir 'launcher-v034-last.log'
[IO.File]::WriteAllText($log,("VMM startup "+(Get-Date -Format o)+[Environment]::NewLine))
try{
    if($SmokeTest){& (Join-Path $PSScriptRoot 'PriorityManager-V034.ps1') -ContextTest -Language $Language -SmokeTest *>> $log}
    else{& (Join-Path $PSScriptRoot 'PriorityManager-V034.ps1') -ContextTest -Language $Language *>> $log}
    exit 0
}catch{
    ($_|Out-String)|Add-Content -LiteralPath $log
    exit 1
}