. (Join-Path $PSScriptRoot 'VMMiProfileCodec.ps1')
# A pending archive is scoped to the exact game and config paths.
# Only the VMM key is saved/restored; MCM's current metadata is never replaced.
function Get-VMMiArchivePath([string]$Game,[string]$Config){
    $identity=[IO.Path]::GetFullPath($Game).TrimEnd('\').ToLowerInvariant()+'|'+[IO.Path]::GetFullPath($Config).ToLowerInvariant()
    $sha=[Security.Cryptography.SHA256]::Create()
    try{$id=([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($identity)))).Replace('-','')}finally{$sha.Dispose()}
    return (Join-Path $env:LOCALAPPDATA ('ThiefVIPPriorityManager\profile-recovery\'+$id+'.json'))
}
function Get-VMMiRegion([string]$Raw){
    $rx=[regex]'(?m)^[ \t]*seta?[ \t]+g_region[ \t]+"(?<value>[^"\r\n]*)"[ \t]*\r?$'
    if($rx.Matches($Raw).Count -ne 1){throw 'Unexpected archived configuration.'}
    $v=$rx.Match($Raw).Groups['value']
    if($v.Value -ne '' -and !$v.Value.StartsWith('MCM1|',[StringComparison]::Ordinal)){throw 'Archived configuration belongs to another mod.'}
    $tokens=if($v.Value.Length){@($v.Value.Substring(5).Split(';'))}else{@()}
    $keys=@($tokens|Where-Object{$_ -cmatch '^(?:vmm_profiles_v1=|~vmm_profiles_v1$)'})
    if($keys.Count -gt 1 -or ($keys.Count -and $keys[0] -cnotmatch '^vmm_profiles_v1=.+$')){throw 'Invalid VMM profile key.'}
    $payload=if($keys.Count){$keys[0].Substring(16)}else{''}
    return @{group=$v;payload=[string]$payload}
}
function Convert-VMMiArchivedPayload([string]$Payload,$Map){
    if(!$Payload){return ''}
    if($Payload.Length -gt 960){throw 'Unsupported profile archive.'}
    $parts=(Expand-VMMiPayload $Payload).Split('@')
    $campaigns=@{}
    for($i=1;$i -lt $parts.Count-1;$i++){
        $pair=$parts[$i].Split('!')
        if($pair.Count -ne 2 -or $pair[0] -cnotmatch '^[mwx][A-Za-z0-9_.%-]+$' -or $pair[0] -match '%(?![0-9A-F]{2})'){throw 'Invalid archived campaign.'}
        if($campaigns.ContainsKey($pair[0])){throw 'Duplicate archived campaign.'}
        $campaigns[$pair[0]]=$true
        $seen=@{};$next=@()
        if($pair[1]){
            foreach($token in $pair[1].Split(',')){
                if($token -cnotmatch '^[nv][mwx][A-Za-z0-9_.%-]+$' -or $token -match '%(?![0-9A-F]{2})'){throw 'Invalid archived mod.'}
                $value=[Uri]::UnescapeDataString($token.Substring(2))
                $id=switch -CaseSensitive ($token.Substring(1,1)){'m'{'kpf:/mods/'+$value};'w'{if($value -notmatch '^\d+$'){throw 'Invalid Workshop ID'};'workshop:'+$value};'x'{$value}}
                if($Map -and $Map.ContainsKey($id)){
                    $id=$Map[$id]
                    if($id -notmatch '^workshop:(\d+)$'){throw 'Invalid Workshop ownership map.'}
                    $token=$token.Substring(0,1)+'w'+$Matches[1]
                }
                if($seen.ContainsKey($id)){throw 'Duplicate archived mod after alias conversion.'}
                $seen[$id]=$true;$next+=$token
            }
        }
        $parts[$i]=$pair[0]+'!'+($next -join ',')
    }
    return (Compress-VMMiPayload ($parts -join '@'))
}
function New-VMMiArchive([string]$Game,[string]$Config,[string]$Raw,$Map){
    $region=Get-VMMiRegion $Raw
    return [ordered]@{version=1;game=[IO.Path]::GetFullPath($Game).TrimEnd('\');config=[IO.Path]::GetFullPath($Config);payload=(Convert-VMMiArchivedPayload $region.payload $Map)}
}
function Get-VMMiRecoveryPlan([string]$Game,[string]$Config){
    $path=Get-VMMiArchivePath $Game $Config
    if(!(Test-Path -LiteralPath $path)){return $null}
    $archiveRaw=[IO.File]::ReadAllText($path)
    $j=$archiveRaw|ConvertFrom-Json
    if($j.version -ne 1 -or $j.game -ine [IO.Path]::GetFullPath($Game).TrimEnd('\') -or $j.config -ine [IO.Path]::GetFullPath($Config) -or !$j.PSObject.Properties['payload']){throw 'Invalid VMM profile archive.'}
    $payload=Convert-VMMiArchivedPayload ([string]$j.payload) @{}
    $raw=[IO.File]::ReadAllText($Config)
    $region=Get-VMMiRegion $raw
    if($region.payload){throw 'Current VMM profiles already exist; recovery will not overwrite them.'}
    $v=$region.group
    $next=$raw
    if($payload){
        $value=if($v.Value -eq '' -or $v.Value -ceq 'MCM1|'){'MCM1|vmm_profiles_v1='+$payload}else{$v.Value+';vmm_profiles_v1='+$payload}
        if([Text.Encoding]::UTF8.GetByteCount($value) -gt 960){throw 'Recovered profiles and current MCM settings exceed storage limit.'}
        $next=$raw.Substring(0,$v.Index)+$value+$raw.Substring($v.Index+$v.Length)
    }
    return @{path=$path;archiveRaw=$archiveRaw;payload=$payload;config=$Config;old=$raw;next=$next}
}
function Write-VMMiArchiveAtomic([string]$Path,[string]$Value,[string]$Backup,[switch]$PreserveBom){
    $dir=Split-Path $Path -Parent
    [void][IO.Directory]::CreateDirectory($dir)
    $tmp=$Path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    $bom=$false
    if($PreserveBom -and (Test-Path -LiteralPath $Path)){$bytes=[IO.File]::ReadAllBytes($Path);$bom=$bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191}
    try{
        [IO.File]::WriteAllText($tmp,$Value,[Text.UTF8Encoding]::new($bom))
        if(Test-Path -LiteralPath $Path){[IO.File]::Replace($tmp,$Path,$Backup)}else{[IO.File]::Move($tmp,$Path)}
        if([IO.File]::ReadAllText($Path) -cne $Value){throw 'Recovery file verification failed.'}
    }finally{if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}}
}