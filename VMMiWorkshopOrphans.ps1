# Integrated Workshop cleanup. Only remove exact, positively identified VMM-owned aliases.
function Get-VMMiOrphanProfileEdit([string]$Raw,$Ids){
    $rx=[regex]'(?m)^[ \t]*seta?[ \t]+g_region[ \t]+"(MCM1\|[^"\r\n]*)"[ \t]*\r?$'
    $matches=$rx.Matches($Raw)
    if($matches.Count -ne 1){throw 'Shared profile configuration unavailable; cleanup deferred.'}
    $group=$matches[0].Groups[1]
    $key=[regex]'(?:\||;)vmm_profiles_v1=(?<payload>[^;]+)'
    $ks=$key.Matches($group.Value)
    if($ks.Count -ne 1){throw 'Shared profiles unavailable; cleanup deferred.'}
    $g=$ks[0].Groups['payload'];$payload=$g.Value
    if($payload -cnotmatch '^V1(?:@[^@!]+![^@]*)+@END$'){throw 'Unsupported profile format; cleanup deferred.'}
    $parts=$payload.Split('@');$n=0
    for($i=1;$i -lt $parts.Count-1;$i++){
        $pair=$parts[$i].Split('!')
        if($pair.Count -ne 2 -or $pair[0] -cnotmatch '^[mwx][A-Za-z0-9_.%-]+$'){throw 'Invalid campaign profile.'}
        $keep=@()
        if($pair[1]){foreach($token in $pair[1].Split(',')){
            if($token -cnotmatch '^[nv][mwx][A-Za-z0-9_.%-]+$' -or $token -match '%(?![0-9A-Fa-f]{2})'){throw 'Invalid profile token.'}
            $v=[Uri]::UnescapeDataString($token.Substring(2))
            $id=switch -CaseSensitive ($token.Substring(1,1)){'w'{'workshop:'+$v};'m'{'kpf:/mods/'+$v};'x'{$v}}
            if($Ids.ContainsKey($id)){$n++}else{$keep+= $token}
        }}
        $parts[$i]=$pair[0]+'!'+($keep -join ',')
    }
    $next=$parts -join '@';$offset=$group.Index+$g.Index
    return @{text=$Raw.Substring(0,$offset)+$next+$Raw.Substring($offset+$payload.Length);removed=$n}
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
    $r=@{removed=0;profileRefs=0;iniRefs=0;warnings=@();ids=@()}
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
        $r.removed=$eligible.Count;$r.profileRefs=$ce.removed;$r.iniRefs=$ie.removed;$r.ids=@($eligible.Keys)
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