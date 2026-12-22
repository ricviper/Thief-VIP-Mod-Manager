param(
    [Parameter(Mandatory=$true)][string]$Game,
    [Parameter(Mandatory=$true)][string]$ConfigPath,
    [Parameter(Mandatory=$true)][string]$DesktopStatePath,
    [switch]$Apply,
    [string]$BackupRoot=(Join-Path $PSScriptRoot 'migration-backups')
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'VMMiProfileCodec.ps1')
$runtime=Join-Path $Game 'local\menu\lua\modscript.lua'
$cfg=Join-Path (Split-Path $ConfigPath -Parent) 'kexengine.cfg'
if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Close Thief before migration.'}
if(!(Test-Path -LiteralPath $runtime) -or !(Test-Path -LiteralPath $DesktopStatePath)){
    return [pscustomobject]@{Status='NoDesktopRuntime';Changed=$false}
}
$source=[IO.File]::ReadAllText($runtime)
if($source -match '^-- VMM INGAME LAB 002B: desktop context hooks temporarily isolated' -or $source -match '^-- VMMi: desktop runtime migrated'){
    return [pscustomobject]@{Status='DesktopAlreadyIsolated';Changed=$false}
}
$state=Get-Content -LiteralPath $DesktopStatePath -Raw|ConvertFrom-Json
if(!$state.standalone -or $state.game -ne $Game -or $state.config -ne $ConfigPath -or (Get-FileHash -LiteralPath $runtime).Hash -ne $state.runtimeHash){
    throw 'Desktop runtime ownership could not be verified; no files changed.'
}
if($source -notmatch '^-- Generated VMM [^\r\n]+ Context 07\r?\n'){throw 'Unsupported Desktop runtime revision.'}
if($source -notmatch '(?m)^-- VMM context integration: native operations only, one apply per transition\.\r?$'){throw 'Missing Desktop profile boundary.'}
$head=($source -split '(?m)^-- VMM context integration: native operations only, one apply per transition\.\r?$',2)[0]
$planPattern='^\{active=\{(?<active>(?:"(?:kpf:/mods/[A-Za-z0-9_.-]+|workshop:\d+)"(?:,"(?:kpf:/mods/[A-Za-z0-9_.-]+|workshop:\d+)")*)?)\},vip=\{(?<vip>(?:"(?:kpf:/mods/[A-Za-z0-9_.-]+|workshop:\d+)"(?:,"(?:kpf:/mods/[A-Za-z0-9_.-]+|workshop:\d+)")*)?)\}\}$'
function Pack([string]$id){
    $tag='x';$value=$id
    if($id -match '^kpf:/mods/(.+)$'){$tag='m';$value=$Matches[1]}
    elseif($id -match '^workshop:(\d+)$'){$tag='w';$value=$Matches[1]}
    $encoded=-join @([Text.Encoding]::UTF8.GetBytes($value)|ForEach-Object{
        $c=[char]$_;if([string]$c -cmatch '^[A-Za-z0-9_.-]$'){[string]$c}else{'%{0:X2}' -f $_}
    })
    return $tag+$encoded
}
function ReadPlan([string]$value){
    $match=[regex]::Match($value,$planPattern)
    if(!$match.Success){throw 'Unsupported Desktop profile declaration.'}
    $active=@([regex]::Matches($match.Groups['active'].Value,'"([^"]+)"')|ForEach-Object{$_.Groups[1].Value.ToLowerInvariant()})
    $vip=@([regex]::Matches($match.Groups['vip'].Value,'"([^"]+)"')|ForEach-Object{$_.Groups[1].Value.ToLowerInvariant()})
    if(@($active|Select-Object -Unique).Count -ne $active.Count -or @($vip|Select-Object -Unique).Count -ne $vip.Count){throw 'Duplicate mod.'}
    foreach($id in $vip){if($id -notin $active){throw 'VIP not active.'}}
    $official=@('kpf:/mods/thiefee','kpf:/mods/t1rsfx','kpf:/mods/t1fixed','kpf:/mods/thiefee.kpf','kpf:/mods/t1rsfx.kpf','kpf:/mods/t1fixed.kpf')
    foreach($id in $vip){if($id -in $official){throw 'Official VIP cannot be migrated safely.'}}
    return (@(foreach($id in $active){if($id -notin $official){$flag=if($id -in $vip){'v'}else{'n'};$flag+(Pack $id)}}) -join ',')
}
$profiles=@{}
foreach($line in $head -split '\r?\n'){
    $key='';$value=''
    if($line -match '^local vmm_default = (.+)$'){$key='__default__';$value=$Matches[1]}
    elseif($line -match '^\["([^"\\]+)"\] = (.+),$'){$key=$Matches[1];$value=$Matches[2]}
    elseif($line -match '^\['){throw 'Unsupported Desktop campaign alias.'}
    if(!$key){continue}
    if($key -ne '__default__'){
        $key=$key.ToLowerInvariant() -replace '^fms/',''
        if($key -eq 'the dark project'){$key='The Dark Project'}
        # Steam accepts Workshop IDs and native KPF names. Do not guess GOG aliases.
        if($key -ne 'The Dark Project' -and $key -notmatch '^(?:workshop:\d+|[^/\\]+\.kpf)$'){throw "Unsupported campaign alias: $key"}
    }
    $plan=ReadPlan $value
    if($profiles.ContainsKey($key) -and $profiles[$key] -cne $plan){throw "Conflicting campaign aliases: $key"}
    $profiles[$key]=$plan
}
if(!$profiles.ContainsKey('__default__')){throw 'Desktop default profile missing.'}
$parts=@('V1')+@(foreach($key in @($profiles.Keys|Sort-Object -CaseSensitive)){(Pack $key)+'!'+$profiles[$key]})+@('END')
# Lua table.sort orders ASCII bytes, not locale collation.
$keys=[string[]]@($profiles.Keys);[Array]::Sort($keys,[StringComparer]::Ordinal)
$parts=@('V1')+@(foreach($key in $keys){(Pack $key)+'!'+$profiles[$key]})+@('END')
$payload=Compress-VMMiPayload ($parts -join '@')
$original=[IO.File]::ReadAllText($cfg)
$rx=[regex]'(?m)^[ \t]*seta?[ \t]+g_region[ \t]+"([^"\r\n]*)"[ \t]*\r?$'
$matches=$rx.Matches($original)
if($matches.Count -ne 1){throw 'Expected exactly one archived g_region value.'}
$raw=$matches[0].Groups[1].Value
if($raw -ne '' -and !$raw.StartsWith('MCM1|')){throw 'Other g_region owner; no files changed.'}
if($raw -match '(?:\||;)vmm_profiles_v1='){
    throw 'VMMi profiles already exist; refusing to overwrite them or disable a competing Desktop runtime.'
}
if($raw -eq ''){$raw='MCM1|'}elseif(!$raw.EndsWith('|')){$raw+=';'}
$nextRaw=$raw+'vmm_profiles_v1='+$payload
if([Text.Encoding]::UTF8.GetByteCount($nextRaw) -gt 960){throw "Migration would exceed shared MCM capacity ($($nextRaw.Length)/960); no files changed."}
$next=$rx.Replace($original,[Text.RegularExpressions.MatchEvaluator]{param($m)'seta g_region "'+$nextRaw+'"'+$(if($m.Value.EndsWith([string][char]13)){[string][char]13}else{''})},1)
$result=[ordered]@{Status='Ready';Changed=$false;Profiles=$profiles.Count;PayloadBytes=$payload.Length;TotalBytes=$nextRaw.Length;Payload=$payload}
if(!$Apply){return [pscustomobject]$result}
$backup=Join-Path $BackupRoot ('desktop-migration-'+(Get-Date -Format yyyyMMdd-HHmmssfff))
New-Item -ItemType Directory $backup -Force|Out-Null
Copy-Item -LiteralPath $runtime,$cfg,$DesktopStatePath -Destination $backup
$enc=[Text.UTF8Encoding]::new($false)
try{
    if((Get-FileHash $runtime).Hash -ne $state.runtimeHash -or [IO.File]::ReadAllText($cfg) -cne $original){throw 'Files changed during migration.'}
    [IO.File]::WriteAllText($cfg,$next,$enc)
    [IO.File]::WriteAllText($runtime,'-- VMMi: desktop runtime migrated; VMMi owns campaign loading.'+[Environment]::NewLine,$enc)
    if([IO.File]::ReadAllText($cfg) -cne $next -or [IO.File]::ReadAllText($runtime) -notmatch '^-- VMMi: desktop runtime migrated'){throw 'Migration readback failed.'}
    $result.Status='Migrated';$result.Changed=$true;$result.Backup=$backup
}catch{
    Copy-Item -LiteralPath (Join-Path $backup 'modscript.lua') -Destination $runtime -Force
    Copy-Item -LiteralPath (Join-Path $backup 'kexengine.cfg') -Destination $cfg -Force
    throw
}
[pscustomobject]$result