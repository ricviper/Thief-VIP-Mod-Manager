param([string]$Game='', [switch]$CheckOnly)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'VMMiMcmCompatibility.ps1')
. (Join-Path $PSScriptRoot 'VMMiProfileRecovery.ps1')
if(!$Game){$Game=Find-Game Steam}
if(!$Game -or !(Test-Path -LiteralPath (Join-Path $Game 'Thief1Remastered.exe'))){throw 'Thief installation not found.'}
if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Close Thief before installing.'}
$manifest=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'integrated-manifest.json') -Raw|ConvertFrom-Json
if((Get-FileHash -LiteralPath (Join-Path $Game 'base.kpf')).Hash -ne $manifest.baseHash){throw 'Unsupported game build; no changes made.'}
$menu=Join-Path $Game 'local\menu'
$src=Join-Path $PSScriptRoot 'Integrated'
$record=Join-Path $menu 'vmm-mcm-ownership.json'
if(Test-Path -LiteralPath $record){throw 'Existing ownership record protected.'}
$plan=Get-VMMiMcmPlan $menu $PSScriptRoot
$written=@();$replaced=@();$recordWritten=$false
foreach($f in $manifest.files){
    if($f.path -notmatch '^(?:lua\\)?[A-Za-z0-9_.-]+\.(lua|rml)$'){throw 'Invalid package path.'}
    if((Get-FileHash -LiteralPath (Join-Path $src $f.path)).Hash -ne $f.sha256){throw 'Package integrity check failed.'}
    if($f.path -ne 'main_extras.rml' -and (Test-Path -LiteralPath (Join-Path $menu $f.path)) -and !($plan -and $plan.ContainsKey($f.path))){throw "Existing override protected: $($f.path)"}
}
$inventory=Get-Inventory $Game Steam
$cfg=Join-Path (Split-Path $inventory.config -Parent) 'kexengine.cfg'
$recovery=Get-VMMiRecoveryPlan $Game $cfg
if($CheckOnly){return [pscustomobject]@{Status='Ready';Game=$Game;Files=$manifest.files.Count;MCM=[bool]$plan;RecoverProfiles=($recovery -and [bool]$recovery.payload)}}
$backup=$null
$recoveryBackup=$null
$configTouched=$false
$archiveConsumed=$false
try{
    if($plan){
        $backup=Join-Path $env:LOCALAPPDATA ('ThiefVIPPriorityManager\mcm-install-backups\'+(Get-Date -Format yyyyMMdd-HHmmssfff)+'-'+[guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory($backup)
        foreach($k in $plan.Keys){$dest=Join-Path $backup $k;[void][IO.Directory]::CreateDirectory((Split-Path $dest -Parent));[IO.File]::WriteAllBytes($dest,$plan[$k].original)}
    }
    if($recovery){
        $recoveryBackup=Join-Path $env:LOCALAPPDATA ('ThiefVIPPriorityManager\profile-recovery-backups\'+(Get-Date -Format yyyyMMdd-HHmmssfff)+'-'+[guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory($recoveryBackup)
        Copy-Item -LiteralPath $cfg -Destination (Join-Path $recoveryBackup 'kexengine.cfg')
        Copy-Item -LiteralPath $recovery.path -Destination (Join-Path $recoveryBackup 'profile-recovery.json')
    }
    foreach($f in $manifest.files){
        if($plan -and $plan.ContainsKey($f.path)){continue}
        if($f.path -eq 'main_extras.rml' -and (Test-Path -LiteralPath (Join-Path $menu $f.path))){continue}
        if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Game started during installation.'}
        $dest=Join-Path $menu $f.path
        [void][IO.Directory]::CreateDirectory((Split-Path $dest -Parent))
        $bytes=[IO.File]::ReadAllBytes((Join-Path $src $f.path))
        $stream=[IO.File]::Open($dest,[IO.FileMode]::CreateNew)
        $written+=$dest
        try{$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
        if((Get-FileHash -LiteralPath $dest).Hash -ne $f.sha256){throw 'Install readback failed.'}
    }
    if($plan){
        foreach($k in $plan.Keys){
            if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Game started during installation.'}
            $dest=Join-Path $menu $k;$v=$plan[$k]
            if((Get-FileHash -LiteralPath $dest).Hash -ne $v.originalHash){throw "MCM file changed: $k"}
            $tmp=$dest+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
            try{[IO.File]::WriteAllBytes($tmp,$v.patched);[IO.File]::Replace($tmp,$dest,((Join-Path $backup $k)+'.atomic'));$replaced+=$k}finally{if(Test-Path $tmp){Remove-Item -LiteralPath $tmp -Force}}
            if((Get-FileHash -LiteralPath $dest).Hash -ne $v.mergedHash){throw "MCM merge readback failed: $k"}
        }
        $json=(New-VMMiMcmRecord $Game $plan)|ConvertTo-Json -Depth 8
        $stream=[IO.File]::Open($record,[IO.FileMode]::CreateNew)
        $recordWritten=$true
        try{$bytes=[Text.UTF8Encoding]::new($false).GetBytes($json);$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
        $verified=Read-VMMiMcmRecord $Game $PSScriptRoot
        if(!$verified -or $verified.Count -ne $plan.Count){throw 'MCM ownership verification failed.'}
    }
    if($recovery){
        if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Game started during profile recovery.'}
        if([IO.File]::ReadAllText($cfg) -cne $recovery.old -or [IO.File]::ReadAllText($recovery.path) -cne $recovery.archiveRaw){throw 'Recovery source changed during installation.'}
        if($recovery.next -cne $recovery.old){
            $configTouched=$true
            Write-VMMiArchiveAtomic $cfg $recovery.next (Join-Path $recoveryBackup 'kexengine.cfg.atomic') -PreserveBom
            . (Join-Path $PSScriptRoot 'Engine.ps1')
            . (Join-Path $PSScriptRoot 'ContextEngine.ps1')
            $verified=Read-VMMiStore $inventory $Game
            if(!$verified -or $verified.payload -cne $recovery.payload){throw 'Profile recovery readback failed.'}
            # Missing mods and campaigns retain saved intent; restoration remains valid.
        }
        [IO.File]::Move($recovery.path,(Join-Path $recoveryBackup 'consumed-profile-recovery.json'))
        $archiveConsumed=$true
    }
}catch{
    if($archiveConsumed){Copy-Item -LiteralPath (Join-Path $recoveryBackup 'profile-recovery.json') -Destination $recovery.path -Force}
    if($configTouched){Copy-Item -LiteralPath (Join-Path $recoveryBackup 'kexengine.cfg') -Destination $cfg -Force}
    if($recordWritten -and (Test-Path $record)){Remove-Item -LiteralPath $record -Force}
    foreach($k in $replaced){Copy-Item -LiteralPath (Join-Path $backup $k) -Destination (Join-Path $menu $k) -Force}
    foreach($f in $written){if(Test-Path -LiteralPath $f){Remove-Item -LiteralPath $f -Force}}
    throw
}
[pscustomobject]@{Status='Installed';ProfilesRecovered=($recovery -and [bool]$recovery.payload);RecoveryBackup=$recoveryBackup;Game=$Game;Files=$manifest.files.Count;MCM=[bool]$plan;Backup=$backup}