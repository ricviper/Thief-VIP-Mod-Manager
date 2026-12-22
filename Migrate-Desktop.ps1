param([string]$Game='', [switch]$CheckOnly)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'VMMiMcmCompatibility.ps1')
if(!$Game){$Game=Find-Game Steam}
if(!$Game){throw 'Steam installation not found.'}
if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Close Thief first.'}
$desktop=@(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'"|Where-Object{$_.ProcessId -ne $PID -and $_.CommandLine -match '(?i)-File\s+"?[^"\r\n]*\\(?:Launch-VMM-V034|PriorityManager-V034)\.ps1\b'})
if($desktop.Count){throw 'Close VMMd first.'}
$inventory=Get-Inventory $Game Steam
$ini=$inventory.config
$cfg=Join-Path (Split-Path $ini -Parent) 'kexengine.cfg'
$root=Join-Path $env:LOCALAPPDATA 'ThiefVIPPriorityManager'
$state=Join-Path $root 'context-test-Steam.json'
$store=Join-Path $root 'context-profiles-Steam.json'
$menu=Join-Path $Game 'local\menu'
$runtime=Join-Path $menu 'lua\modscript.lua'
$manifest=Get-Content (Join-Path $PSScriptRoot 'integrated-manifest.json') -Raw|ConvertFrom-Json
if((Get-FileHash (Join-Path $Game 'base.kpf')).Hash -ne $manifest.baseHash){throw 'Unsupported game build.'}
$record=Join-Path $menu 'vmm-mcm-ownership.json'
if(Test-Path $record){throw 'Existing MCM ownership record protected.'}
$mcm=Get-VMMiMcmPlan $menu $PSScriptRoot
if(!(Test-Path $state) -or !(Test-Path $runtime) -or !(Test-Path $store)){throw 'Expected existing Desktop configuration not found.'}
$src=Join-Path $PSScriptRoot 'Integrated'
foreach($f in $manifest.files){
    if($f.path -notmatch '^(?:lua\\)?[A-Za-z0-9_.-]+\.(lua|rml)$'){throw 'Invalid package path.'}
    if((Get-FileHash (Join-Path $src $f.path)).Hash -ne $f.sha256){throw 'Package integrity failure.'}
    if($f.path -notin 'lua\modscript.lua','main_extras.rml' -and !($mcm -and $mcm.ContainsKey($f.path)) -and (Test-Path (Join-Path $menu $f.path))){throw "Existing override protected: $($f.path)"}
}
$backupRoot=Join-Path $root 'migration-backups'
$helper=Join-Path $PSScriptRoot 'Import-DesktopProfiles.ps1'
$pre=& $helper -Game $Game -ConfigPath $ini -DesktopStatePath $state -BackupRoot $backupRoot
if($pre.Status -ne 'Ready'){throw "Migration not ready: $($pre.Status)"}
# Refuse migrations containing missing active mods or unresolved campaign IDs.
. (Join-Path $PSScriptRoot 'Engine.ps1')
. (Join-Path $PSScriptRoot 'ContextEngine.ps1')
$known=@{}
foreach($m in $inventory.mods){$known[$m.id]=$true}
foreach($part in (Expand-VMMiPayload $pre.Payload).Split('@')){
    if($part -notmatch '^([^!]+)!(.*)$'){continue}
    $campaign=Convert-VMMiToken $Matches[1];$tokens=$Matches[2]
    if($campaign -ne '__default__'){
        $match=@($inventory.campaigns|Where-Object{if($_.source -eq 'Workshop'){$_.id -eq $campaign}elseif($_.source -eq 'Base'){$_.title -eq $campaign}else{[IO.Path]::GetFileName($_.path) -eq $campaign}})
        if($match.Count -ne 1){throw "Unresolved campaign: $campaign"}
    }
    if($tokens){foreach($token in $tokens.Split(',')){
        $id=Path-ModId (Convert-VMMiToken $token.Substring(1))
        if(!$known.ContainsKey($id)){throw "Active mod not found: $id"}
    }}
}
if($CheckOnly){return $pre}
$backup=Join-Path $backupRoot ('rc1-'+(Get-Date -Format yyyyMMdd-HHmmssfff)+'-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($backup)
foreach($path in @($runtime,$cfg,$ini,$state,$store)){Copy-Item -LiteralPath $path -Destination $backup}
$written=@()
$replaced=@()
$recordWritten=$false
if($mcm){
    foreach($k in $mcm.Keys){
        $dest=Join-Path (Join-Path $backup 'MCM') $k
        [void][IO.Directory]::CreateDirectory((Split-Path $dest -Parent))
        [IO.File]::WriteAllBytes($dest,$mcm[$k].original)
    }
}
$oldRuntimeHash=(Get-FileHash $runtime).Hash
try{
    $result=& $helper -Game $Game -ConfigPath $ini -DesktopStatePath $state -BackupRoot $backupRoot -Apply
    if($result.Status -ne 'Migrated' -or $result.Payload -cne $pre.Payload){throw 'Migration result did not match preflight.'}
    foreach($f in $manifest.files){
        if($mcm -and $mcm.ContainsKey($f.path)){continue}
        if($f.path -eq 'main_extras.rml' -and (Test-Path -LiteralPath (Join-Path $menu $f.path))){continue}
        $dest=Join-Path $menu $f.path
        if($f.path -ne 'lua\modscript.lua'){
            if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Game started during migration.'}
            $bytes=[IO.File]::ReadAllBytes((Join-Path $src $f.path))
            $stream=[IO.File]::Open($dest,[IO.FileMode]::CreateNew)
            $written+=$dest
            try{$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
        }
        if((Get-FileHash $dest).Hash -ne $f.sha256){throw "Install readback failure: $($f.path)"}
    }
    if($mcm){
        foreach($k in $mcm.Keys){
            if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Game started during MCM migration.'}
            $dest=Join-Path $menu $k;$v=$mcm[$k]
            if((Get-FileHash -LiteralPath $dest).Hash -ne $v.originalHash){throw "MCM override changed: $k"}
            $tmp=$dest+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
            try{[IO.File]::WriteAllBytes($tmp,$v.patched);[IO.File]::Replace($tmp,$dest,((Join-Path (Join-Path $backup 'MCM') $k)+'.atomic'));$replaced+=$k}finally{if(Test-Path $tmp){Remove-Item -LiteralPath $tmp -Force}}
            if((Get-FileHash -LiteralPath $dest).Hash -ne $v.mergedHash){throw "MCM merge readback failed: $k"}
        }
        $json=(New-VMMiMcmRecord $Game $mcm)|ConvertTo-Json -Depth 8
        $stream=[IO.File]::Open($record,[IO.FileMode]::CreateNew)
        $recordWritten=$true
        try{$bytes=[Text.UTF8Encoding]::new($false).GetBytes($json);$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
        $verified=Read-VMMiMcmRecord $Game $PSScriptRoot
        if(!$verified -or $verified.Count -ne $mcm.Count){throw 'MCM ownership verification failed.'}
    }
    $read=Read-VMMiStore $inventory $Game
    if($read.payload -cne $pre.Payload -or $read.missing.Count -or $read.unmapped.Count){throw 'Migrated profiles failed Desktop readback.'}
    # Retire the old runtime ownership record only after successful migration.
    # Preserve the user's original JSON store and backup directory.
    [IO.File]::Move($state,(Join-Path $backup 'retired-context-test-Steam.json'))
    [pscustomobject]@{Status='Migrated';MCM=[bool]$mcm;Profiles=$read.count;Payload=$read.payload;Backup=$backup;Files=($written.Count+1)}
}catch{
    if($recordWritten -and (Test-Path $record)){Remove-Item -LiteralPath $record -Force}
    foreach($k in $replaced){Copy-Item -LiteralPath (Join-Path (Join-Path $backup 'MCM') $k) -Destination (Join-Path $menu $k) -Force}
    foreach($path in $written){if(Test-Path $path){Remove-Item -LiteralPath $path -Force}}
    foreach($path in @($runtime,$cfg,$ini,$state)){Copy-Item -LiteralPath (Join-Path $backup ([IO.Path]::GetFileName($path))) -Destination $path -Force}
    throw
}