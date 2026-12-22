param([switch]$SmokeTest,[string]$Language="",[switch]$Integrated,[switch]$WorkshopTest,[string]$GameExe="",[string[]]$GameArguments=@())
if($Integrated -or $WorkshopTest){
# VMMi pre-launch adapter. Reuses the same Workshop helper as the Desktop.
# Steam passes the original game executable and arguments via %command%.
$ErrorActionPreference='Stop'
$original=@($GameExe)+@($GameArguments)+@($args)
$dryRun=[bool]$WorkshopTest
if($original.Count -gt 0 -and $original[0] -ceq '--vmm-test'){
    $dryRun=$true
    $original=@($original|Select-Object -Skip 1)
}
if(!$original.Count){throw 'Missing Steam game command'}
$exe=[IO.Path]::GetFullPath([string]$original[0])
if([IO.Path]::GetFileName($exe) -ine 'Thief1Remastered.exe' -or !(Test-Path -LiteralPath $exe -PathType Leaf)){throw 'Unexpected game executable'}
$game=Split-Path $exe -Parent
$gameArgs=@($original|Select-Object -Skip 1)
$logDir=Join-Path $env:LOCALAPPDATA 'ThiefVIPPriorityManager\logs'
[void][IO.Directory]::CreateDirectory($logDir)
$log=Join-Path $logDir 'vmmi-workshop-prelaunch.log'
function Log([string]$s){Add-Content -LiteralPath $log -Value ((Get-Date -Format o)+' '+$s) -Encoding UTF8}
if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){Log 'Game already running; preparation skipped';exit 0}
Log ("Workshop preparation started; game arguments="+($gameArgs -join " "))
try{
    try{
        . (Join-Path $PSScriptRoot 'VMMiMcmCompatibility.ps1')
        $repair=Repair-VMMiMcmIntegration $game $PSScriptRoot
        Log ("MCM integration: "+$repair.status+" repaired="+$repair.repaired)
    }catch{Log ("MCM repair deferred: "+$_)}
    $r=& (Join-Path $PSScriptRoot 'Prepare-VMMiWorkshop.ps1') -Game $game
    Log ("Created="+$r.Created+" Updated="+$r.Updated+" Migrated="+$r.Migrated+" Mapped="+$r.Mapped+" Warnings="+($r.Warnings -join '; ')+" Orphans="+($r.Orphans -join ',')+" Removed="+$r.Removed+" ProfileRefs="+$r.ProfileRefs+" IniRefs="+$r.IniRefs)
}catch{
    Log ("Preparation failed: "+$_)
    if($dryRun){throw}
    # Fail open: a Workshop error must not prevent starting the game.
}
if($dryRun){Log 'Dry run; game not started';Get-Content $log -Tail 3;exit 0}
Log 'Launching original Steam game command'
Push-Location $game
try{& $exe @gameArgs;exit $LASTEXITCODE}finally{Pop-Location}
}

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