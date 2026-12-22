. (Join-Path $PSScriptRoot 'VMMiProfileCodec.ps1')
# Convert only mod tokens backed by verified Workshop hardlinks.
function Convert-VMMiWorkshopProfileAliases([string]$Raw,$Aliases){
    $rx=[regex]'(?m)^[ \t]*seta?[ \t]+g_region[ \t]+"(MCM1\|[^"\r\n]*)"[ \t]*\r?$'
    $matches=$rx.Matches($Raw)
    if(!$matches.Count){return @{text=$Raw;converted=0}}
    if($matches.Count -ne 1){throw 'Ambiguous shared configuration.'}
    $group=$matches[0].Groups[1]
    $keys=[regex]::Matches($group.Value,'(?:\||;)vmm_profiles_v1=(?<payload>[^;]+)')
    if(!$keys.Count){return @{text=$Raw;converted=0}}
    if($keys.Count -ne 1){throw 'Ambiguous VMM profile key.'}
    $g=$keys[0].Groups['payload'];$payload=$g.Value
    if($payload.Length -gt 960){throw 'Shared profile payload exceeds capacity.'}
    $parts=(Expand-VMMiPayload $payload).Split('@');$count=0
    for($i=1;$i -lt $parts.Count-1;$i++){
        $pair=$parts[$i].Split('!')
        if($pair.Count -ne 2 -or $pair[0] -cnotmatch '^[mwx][A-Za-z0-9_.%-]+$'){throw 'Invalid campaign profile.'}
        $tokens=@();$seen=@{}
        if($pair[1]){foreach($token in $pair[1].Split(',')){
            if($token -cnotmatch '^[nv][mwx][A-Za-z0-9_.%-]+$' -or $token -match '%(?![0-9A-Fa-f]{2})'){throw 'Invalid profile token.'}
            $value=[Uri]::UnescapeDataString($token.Substring(2))
            $id=switch -CaseSensitive ($token.Substring(1,1)){'w'{'workshop:'+$value};'m'{'kpf:/mods/'+$value};'x'{$value}}
            $next=$token
            if($Aliases.ContainsKey($id)){
                $stem=$Aliases[$id]
                if($stem -notmatch '^vmm_ws_\d+$'){throw 'Invalid Workshop alias.'}
                $next=$token.Substring(0,1)+'m'+$stem
                $id='kpf:/mods/'+$stem
                $count++
            }
            if($seen.ContainsKey($id)){throw 'Duplicate alias in profile; no profile changes made.'}
            $seen[$id]=$true
            $tokens+=$next
        }}
        $parts[$i]=$pair[0]+'!'+($tokens -join ',')
    }
    $nextPayload=Compress-VMMiPayload ($parts -join '@')
    if(([Text.Encoding]::UTF8.GetByteCount($group.Value)-$payload.Length+$nextPayload.Length) -gt 960){throw 'Workshop alias conversion exceeds profile capacity.'}
    $offset=$group.Index+$g.Index
    return @{text=$Raw.Substring(0,$offset)+$nextPayload+$Raw.Substring($offset+$payload.Length);converted=$count}
}
function Update-VMMiWorkshopProfileAliases([string]$Config,$Aliases){
    if(!$Aliases.Count -or !(Test-Path -LiteralPath $Config -PathType Leaf)){return 0}
    if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Game is running.'}
    $raw=[IO.File]::ReadAllText($Config)
    $edit=Convert-VMMiWorkshopProfileAliases $raw $Aliases
    if(!$edit.converted){return 0}
    $root=Join-Path $env:LOCALAPPDATA ('ThiefVIPPriorityManager\alias-backups\'+(Get-Date -Format yyyyMMdd-HHmmssfff)+'-'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($root)
    $backup=Join-Path $root 'kexengine.cfg'
    $temp=$Config+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    $bytes=[IO.File]::ReadAllBytes($Config)
    $bom=$bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191
    try{
        [IO.File]::WriteAllText($temp,$edit.text,[Text.UTF8Encoding]::new($bom))
        if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Game started during alias migration.'}
        if([IO.File]::ReadAllText($Config) -cne $raw){throw 'Profile configuration changed.'}
        [IO.File]::Replace($temp,$Config,$backup)
        if([IO.File]::ReadAllText($Config) -cne $edit.text){Copy-Item -LiteralPath $backup -Destination $Config -Force;throw 'Alias migration readback failed.'}
        return $edit.converted
    }finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force}}
}