. (Join-Path $PSScriptRoot 'VMMiProfileCodec.ps1')
# Integrated Workshop cleanup. Only remove exact, positively identified VMM-owned aliases.
function Get-VMMiOrphanProfileEdit([string]$Raw,$Ids){
    # A subscription is inventory, not the player's saved intent.
    # Keep the canonical alias (or raw Workshop ID), priority and order.
    $rx=[regex]'(?m)^[ \t]*seta?[ \t]+g_region[ \t]+"(MCM1\|[^"\r\n]*)"[ \t]*\r?$'
    $matches=$rx.Matches($Raw)
    if($matches.Count -ne 1){throw 'Shared profile configuration unavailable; cleanup deferred.'}
    $ks=[regex]::Matches($matches[0].Groups[1].Value,'(?:\||;)vmm_profiles_v1=(?<payload>[^;]+)')
    if($ks.Count -ne 1){throw 'Shared profiles unavailable; cleanup deferred.'}
    $payload=$ks[0].Groups['payload'].Value
    if($payload.Length -gt 960){throw 'Shared profile payload exceeds capacity; cleanup deferred.'}
    $expanded=Expand-VMMiPayload $payload
    $retained=0
    foreach($part in $expanded.Split('@')){
        if($part -notmatch '^[^!]+!(.*)$'){continue}
        $mods=$Matches[1]
        if(!$mods){continue}
        foreach($token in $mods.Split(',')){
            $value=[Uri]::UnescapeDataString($token.Substring(2))
            $id=switch -CaseSensitive ($token.Substring(1,1)){'w'{'workshop:'+$value};'m'{'kpf:/mods/'+$value};'x'{$value}}
            if($Ids.ContainsKey($id)){$retained++}
        }
    }
    return @{text=$Raw;removed=0;retained=$retained}
}
function Get-VMMiOrphanIniEdit([string]$Raw,$Ids){
    $rx=[regex]'(?m)^(?<prefix>[ \t]*(?:mod_path|uber_mod_path)[ \t]+)(?<chain>[^\r\n]*)(?<end>\r?)$'
    $n=0
    foreach($hit in @($rx.Matches($Raw)|Sort-Object Index -Descending)){
        $keep=@()
        foreach($part in $hit.Groups['chain'].Value.Split('+')){
            $id=$part.Trim().TrimStart('*')
            if($Ids.ContainsKey($id)){$n++}else{$keep+=$part}
        }
        $replacement=$hit.Groups['prefix'].Value+($keep -join '+')+$hit.Groups['end'].Value
        $Raw=$Raw.Substring(0,$hit.Index)+$replacement+$Raw.Substring($hit.Index+$hit.Length)
    }
    return @{text=$Raw;removed=$n}
}
function Remove-VMMiWorkshopOrphans($inventory,[string]$game,$orphans){
    $r=@{removed=0;profileRefs=0;retainedRefs=0;iniRefs=0;warnings=@();ids=@()}
    if(!$orphans.Count){return $r}
    $dir=Join-Path $game 'mods';$manifest=Join-Path $dir 'vmm-workshop-links.json';$ini=$inventory.config;$cfg=Join-Path (Split-Path $ini -Parent) 'kexengine.cfg'
    $backup=$null;$staged=@();$written=@();$temps=@();$committed=$false
    try{
        if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Thief running; cleanup deferred.'}
        $j=Get-Content -LiteralPath $manifest -Raw -Encoding UTF8|ConvertFrom-Json
        if($j.version -ne 1 -or !$j.PSObject.Properties['links']){throw 'Invalid ownership manifest.'}
        $records=@{}
        foreach($prop in $j.links.PSObject.Properties){
            if($prop.Name -notmatch '^workshop:\d+$' -or $prop.Value.identity -notmatch '^[0-9A-F]{8}:[0-9A-F]{16}$'){throw 'Invalid ownership record.'}
            $records[$prop.Name]=@{identity=[string]$prop.Value.identity}
        }
        $eligible=@{};$ids=@{}
        foreach($id in $orphans.Keys){
            $o=$orphans[$id]
            if($id -notmatch '^workshop:\d+$'){continue}
            $name='vmm_ws_'+$id.Substring(9)+'.kpf';$dest=Join-Path $dir $name
            if($o.name -ne $name -or !$records.ContainsKey($id) -or $records[$id].identity -ne $o.identity -or !(Test-WorkshopUnsubscribed $game $id)){$r.warnings+="Cleanup deferred: $id";continue}
            if((Test-Path -LiteralPath $dest) -and [VmmUI.LinkedFiles]::IdentityAny($dest) -ne $o.identity){$r.warnings+="Unowned file retained: $name";continue}
            $eligible[$id]=@{path=$dest;identity=$o.identity}
            $ids[$id]=$true;$ids[('kpf:/mods/'+[IO.Path]::GetFileNameWithoutExtension($name))]=$true
        }
        if(!$eligible.Count){return $r}
        $oldCfg=[IO.File]::ReadAllText($cfg);$oldIni=[IO.File]::ReadAllText($ini);$oldManifest=[IO.File]::ReadAllText($manifest)
        $ce=Get-VMMiOrphanProfileEdit $oldCfg $ids;$ie=Get-VMMiOrphanIniEdit $oldIni $ids
        foreach($id in $eligible.Keys){$records.Remove($id)}
        $nextManifest=(@{version=1;links=$records}|ConvertTo-Json -Depth 8)
        $backup=Join-Path $env:LOCALAPPDATA ('ThiefVIPPriorityManager\orphan-backups\'+(Get-Date -Format yyyyMMdd-HHmmssfff)+'-'+[guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory($backup)
        $changes=@(@{path=$cfg;old=$oldCfg;next=$ce.text},@{path=$ini;old=$oldIni;next=$ie.text},@{path=$manifest;old=$oldManifest;next=$nextManifest})
        $userCfg=Join-Path (Split-Path $ini -Parent) 'cam_user.cfg'
        $userRemoved=0
        if(Test-Path -LiteralPath $userCfg -PathType Leaf){
            $oldUser=[IO.File]::ReadAllText($userCfg)
            $ue=Get-VMMiOrphanIniEdit $oldUser $ids
            $changes+=@{path=$userCfg;old=$oldUser;next=$ue.text}
            $userRemoved=$ue.removed
        }
        foreach($c in $changes){$c.backup=Join-Path $backup ([IO.Path]::GetFileName($c.path));Copy-Item -LiteralPath $c.path -Destination $c.backup}
        if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Thief started; cleanup deferred.'}
        foreach($id in $eligible.Keys){
            $o=$eligible[$id]
            if(!(Test-WorkshopUnsubscribed $game $id)){throw 'Steam subscription state changed.'}
            if(Test-Path -LiteralPath $o.path){
                if([VmmUI.LinkedFiles]::IdentityAny($o.path) -ne $o.identity){throw 'Local file ownership changed.'}
                $stage=Join-Path $dir ('.vmm-orphan-'+[guid]::NewGuid().ToString('N')+'.tmp')
                [IO.File]::Move($o.path,$stage)
                $staged+=@{path=$o.path;stage=$stage;identity=$o.identity}
                if([VmmUI.LinkedFiles]::IdentityAny($stage) -ne $o.identity){throw 'Staged file identity changed.'}
            }
        }
        foreach($c in $changes){
            if($c.next -ceq $c.old){continue}
            if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Thief started during cleanup.'}
            if([IO.File]::ReadAllText($c.path) -cne $c.old){throw 'Configuration changed during cleanup.'}
            $tmp=$c.path+'.'+[guid]::NewGuid().ToString('N')+'.tmp';$temps+=$tmp
            $bytes=[IO.File]::ReadAllBytes($c.path);$bom=$bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191
            [IO.File]::WriteAllText($tmp,$c.next,[Text.UTF8Encoding]::new($bom))
            [IO.File]::Replace($tmp,$c.path,($c.backup+'.atomic'));$written+=$c
            if([IO.File]::ReadAllText($c.path) -cne $c.next){throw 'Configuration readback failed.'}
        }
        $committed=$true
        $r.removed=$eligible.Count;$r.profileRefs=$ce.removed;$r.retainedRefs=$ce.retained;$r.iniRefs=$ie.removed+$userRemoved;$r.ids=@($eligible.Keys)
        foreach($o in $staged){
            try{if([VmmUI.LinkedFiles]::IdentityAny($o.stage) -eq $o.identity){[IO.File]::Delete($o.stage)}else{throw 'Identity changed'}}catch{$r.warnings+="Quarantined link retained: $($o.stage)"}
        }
    }catch{
        $r.warnings+=('Orphan cleanup deferred: '+[string]$_)
        if(!$committed){
            foreach($c in @($written|Sort-Object { $_.path })){try{Copy-Item -LiteralPath $c.backup -Destination $c.path -Force}catch{$r.warnings+="Restore failed: $($c.backup)"}}
            foreach($o in $staged){try{if((Test-Path -LiteralPath $o.stage) -and !(Test-Path -LiteralPath $o.path)){[IO.File]::Move($o.stage,$o.path)}}catch{$r.warnings+="Restore failed: $($o.stage)"}}
        }
    }finally{foreach($tmp in $temps){if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}}}
    return $r
}