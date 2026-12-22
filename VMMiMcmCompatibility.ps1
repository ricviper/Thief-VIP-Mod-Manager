# Exact, previously tested MCM revision. No third-party assets distributed.
function Get-VMMiMcmOriginalHashes {
    return @{
        'main.rml'='D876AA1E1FCD2D421DE96873FF3154FEC4EEA06B2E6F74DD663B2D26353E7840'
        'lua\campaign.lua'='6210DEB87581F5318BB9846863C7DEF4EFCF1581D9EDE7EE46B12AC36CDAB61A'
        'lua\mcm_store.lua'='F308B56F94DC12EA2864DDE2A6BF0FFC84CFE94EA7F8845C1FB80C6857D22E47'
    }
}
function Get-VMMiMcmOtherHashes {
    return @{
        'dialog_mcm_confirm.rml'='542F739365355B02783113C6C4DDF5F4CC6FFED5AA0140FAD3F263FACAEAB12D'
        'main_extras.rml'='71AB67EA24C66DCCC991C4562FF95780A80353F91D90DB9B054DCEA1DBB71138'
        'mcm.rml'='30BB9B39C7F38CD1C9E072C345997EA5A99063AA04340A955869391BDEB7356B'
        'lua\mcm.lua'='C96B0984C8B9AF91096281FB116E82B0617BC1DB4D682BEB9A37DF138A9402E3'
        'lua\mcm_registry.lua'='D68F84B7ADFD806FB33E4BF30365E355363DBE99A8FD973329F76A45E97F4C51'
        'rcss\mcm.rcss'='006801273557F11F221746660CFD3C43D46255324D05D24E4B3118055EEE727E'
    }
}
function Get-VMMiBytesHash([byte[]]$Bytes){
    $sha=[Security.Cryptography.SHA256]::Create()
    try{return ([BitConverter]::ToString($sha.ComputeHash($Bytes))).Replace('-','')}finally{$sha.Dispose()}
}
function Get-VMMiMcmPatchedBytes([string]$Relative,[byte[]]$Original,[string]$Package){
    $enc=[Text.UTF8Encoding]::new($false,$true)
    $raw=$enc.GetString($Original)
    $nl=if($raw.Contains([Environment]::NewLine)){[Environment]::NewLine}else{[string][char]10}
    switch($Relative){
        'main.rml'{$anchor='        <script src="lua/mcm_store.lua"></script>';$addition='        <script src="lua/vmm_core.lua"></script>'}
        'lua\mcm_store.lua'{$anchor='mcm_store.NON_CFG_VARS.mcm_show_cfg_details = true';$addition='mcm_store.NON_CFG_VARS.vmm_profiles_v1 = true'}
        'lua\campaign.lua'{return ,([IO.File]::ReadAllBytes((Join-Path $Package 'Integrated\lua\campaign.lua')))}
        default{throw 'Unknown MCM compatibility path.'}
    }
    if([regex]::Matches($raw,[regex]::Escape($anchor)).Count -ne 1 -or $raw.Contains($addition)){throw 'Unexpected MCM integration anchor.'}
    return ,($enc.GetBytes($raw.Replace($anchor,$anchor+$nl+$addition)))
}
function Get-VMMiMcmPlanLegacy([string]$Menu,[string]$Package){
    $other=Get-VMMiMcmOtherHashes
    $found=@($other.Keys|Where-Object{$_ -ne 'main_extras.rml' -and (Test-Path -LiteralPath (Join-Path $Menu $_))})
    if(!$found.Count -and !(Test-Path -LiteralPath (Join-Path $Menu 'lua\mcm_store.lua'))){return $null}
    foreach($k in $other.Keys){
        $p=Join-Path $Menu $k
        if(!(Test-Path -LiteralPath $p -PathType Leaf) -or (Get-FileHash -LiteralPath $p).Hash -ne $other[$k]){throw "Unsupported or incomplete MCM installation: $k. No files changed."}
    }
    $originals=Get-VMMiMcmOriginalHashes
    $plan=@{}
    foreach($k in $originals.Keys){
        $p=Join-Path $Menu $k
        if(!(Test-Path -LiteralPath $p -PathType Leaf) -or (Get-FileHash -LiteralPath $p).Hash -ne $originals[$k]){throw "Unsupported MCM override: $k. No files changed."}
        $bytes=[IO.File]::ReadAllBytes($p)
        $patched=Get-VMMiMcmPatchedBytes $k $bytes $Package
        $plan[$k]=@{original=$bytes;patched=$patched;originalHash=$originals[$k];mergedHash=(Get-VMMiBytesHash $patched)}
    }
    return $plan
}
function New-VMMiMcmRecord([string]$Game,$Plan){
    $entries=[ordered]@{}
    foreach($k in @($Plan.Keys|Sort-Object)){
        $v=$Plan[$k]
        $entries[$k]=@{original=[Convert]::ToBase64String([byte[]]$v.original);originalHash=$v.originalHash;mergedHash=$v.mergedHash}
    }
    return [ordered]@{version=1;game=[IO.Path]::GetFullPath($Game);files=$entries}
}
function Read-VMMiMcmRecordLegacy([string]$Game,[string]$Package){
    $menu=Join-Path $Game 'local\menu'
    $path=Join-Path $menu 'vmm-mcm-ownership.json'
    if(!(Test-Path -LiteralPath $path)){
        if(Test-Path -LiteralPath (Join-Path $menu 'lua\mcm_store.lua')){throw 'MCM integration has no verified ownership record. No files changed.'}
        return $null
    }
    $j=Get-Content -LiteralPath $path -Raw|ConvertFrom-Json
    if($j.version -ne 1 -or $j.game -ine [IO.Path]::GetFullPath($Game) -or @($j.files.PSObject.Properties).Count -notin 3,4){throw 'Invalid MCM compatibility record.'}
    $originals=Get-VMMiMcmOriginalHashes
    $previous=@{'main.rml'='F14E72A1CA1A3BE25B24CD4E83D21BAB0372672E907094096DD3FA292F015C7D';'lua\campaign.lua'='86B66CD2082A110D39C08B39234331DC94D919E1A5DC51E3619A063B33165989';'lua\mcm_store.lua'='255C41F5FBCA5F5162201557CEF0961F00C43E3313D1DF251B92561D9532C8DE'}
    $out=@{}
    foreach($k in $originals.Keys){
        $entry=$j.files.PSObject.Properties[$k]
        if(!$entry){throw "Missing MCM ownership entry: $k"}
        $v=$entry.Value
        $bytes=[Convert]::FromBase64String($v.original)
        if($v.originalHash -ne $originals[$k] -or (Get-VMMiBytesHash $bytes) -ne $originals[$k]){throw "Unverified MCM original: $k"}
        $expected=Get-VMMiBytesHash (Get-VMMiMcmPatchedBytes $k $bytes $Package)
        if($v.mergedHash -ne $expected -and $v.mergedHash -ne $previous[$k]){throw "Unrecognized merged MCM file: $k"}
        $p=Join-Path $menu $k
        if(!(Test-Path -LiteralPath $p -PathType Leaf) -or (Get-FileHash -LiteralPath $p).Hash -ne $v.mergedHash){throw "MCM override changed: $k. No files changed."}
        $out[$k]=@{original=$bytes;originalHash=$v.originalHash;mergedHash=$v.mergedHash}
    }
    return $out
}
# MCM 1.5.3 contains native VMM campaign hooks and protects VMM metadata.
# Do not replace either Lua file with an older VMM template.
function Get-VMMiMcm153Hashes {
    return @{
        'main.rml'='D876AA1E1FCD2D421DE96873FF3154FEC4EEA06B2E6F74DD663B2D26353E7840'
        'lua\campaign.lua'='DB5CC2A3CA75326A00AA00CD95781C44D998B0F9B07DC2B994B6B74F4DDA6410'
        'lua\mcm_store.lua'='41C5C49F9A688A9348545095810F25FF92CE8C5C7566D41F7D3603B00C890A70'
        'dialog_mcm_confirm.rml'='542F739365355B02783113C6C4DDF5F4CC6FFED5AA0140FAD3F263FACAEAB12D'
        'main_extras.rml'='71AB67EA24C66DCCC991C4562FF95780A80353F91D90DB9B054DCEA1DBB71138'
        'mcm.rml'='30BB9B39C7F38CD1C9E072C345997EA5A99063AA04340A955869391BDEB7356B'
        'lua\mcm.lua'='05AA495A3F1E6C8C3AB1B98D6E45D648CC34A2C14F9EFA6876A7F622385B9C90'
        'lua\mcm_registry.lua'='64015309431D89BD4AA3B54948EC26FEA7102688EC8D5259DE0805AE3B582030'
        'rcss\mcm.rcss'='006801273557F11F221746660CFD3C43D46255324D05D24E4B3118055EEE727E'
    }
}
function Get-VMMiMcm153Plan([string]$Menu,[string]$Package,[switch]$Installed){
    $hashes=Get-VMMiMcm153Hashes
    $mergedMain='44357AE1440F46D5513A6B54304250F1E2DAF168DB0997D1D19FD972D50A56A1'
    foreach($k in $hashes.Keys){
        $p=Join-Path $Menu $k
        if(!(Test-Path -LiteralPath $p -PathType Leaf)){return $null}
        $h=(Get-FileHash -LiteralPath $p).Hash
        if($h -ne $hashes[$k] -and !($Installed -and $k -eq 'main.rml' -and $h -eq $mergedMain)){
            if(!($Installed -and $k -eq 'main_extras.rml' -and (Get-VMMiExtrasPlan $Menu -Installed))){return $null}
        }
    }
    $out=@{}
    foreach($k in 'main.rml','lua\campaign.lua','lua\mcm_store.lua'){
        $bytes=[IO.File]::ReadAllBytes((Join-Path $Menu $k))
        $current=Get-VMMiBytesHash $bytes
        $original=$bytes
        if($k -eq 'main.rml' -and $current -eq $mergedMain){
            $utf=[Text.UTF8Encoding]::new($false,$true)
            $raw=$utf.GetString($bytes)
            $nl=if($raw.Contains([Environment]::NewLine)){[Environment]::NewLine}else{[string][char]10}
            $line=$nl+'        <script src="lua/vmm_core.lua"></script>'
            if([regex]::Matches($raw,[regex]::Escape($line)).Count -ne 1){throw 'Unexpected MCM 1.5.3 main integration.'}
            $original=$utf.GetBytes($raw.Replace($line,''))
        }
        if((Get-VMMiBytesHash $original) -ne $hashes[$k]){throw "MCM 1.5.3 original verification failed: $k"}
        $patched=if($k -eq 'main.rml'){Get-VMMiMcmPatchedBytes $k $original $Package}else{,$original}
        if($k -eq 'main.rml' -and (Get-VMMiBytesHash $patched) -ne $mergedMain){throw 'MCM 1.5.3 main patch mismatch.'}
        $out[$k]=@{original=$original;patched=$patched;originalHash=$hashes[$k];mergedHash=if($Installed){$current}else{Get-VMMiBytesHash $patched}}
    }
    return $out
}
function Get-VMMiMcmPlanBase([string]$Menu,[string]$Package){
    $plan=Get-VMMiMcm153Plan $Menu $Package
    if($plan){return $plan}
    return Get-VMMiMcmPlanLegacy $Menu $Package
}
function Read-VMMiMcmRecordBase([string]$Game,[string]$Package){
    $menu=Join-Path $Game 'local\menu'
    $path=Join-Path $menu 'vmm-mcm-ownership.json'
    $new=Get-VMMiMcm153Plan $menu $Package -Installed
    if(!$new){return Read-VMMiMcmRecordLegacy $Game $Package}
    if(!(Test-Path -LiteralPath $path -PathType Leaf)){throw 'MCM integration has no verified ownership record. No files changed.'}
    $j=Get-Content -LiteralPath $path -Raw|ConvertFrom-Json
    if($j.version -ne 1 -or $j.game -ine [IO.Path]::GetFullPath($Game) -or @($j.files.PSObject.Properties).Count -notin 3,4){throw 'Invalid MCM compatibility record.'}
    $old=Get-VMMiMcmOriginalHashes
    $oldMerged=@{'main.rml'=@('44357AE1440F46D5513A6B54304250F1E2DAF168DB0997D1D19FD972D50A56A1','F14E72A1CA1A3BE25B24CD4E83D21BAB0372672E907094096DD3FA292F015C7D');'lua\campaign.lua'=@('86B66CD2082A110D39C08B39234331DC94D919E1A5DC51E3619A063B33165989');'lua\mcm_store.lua'=@('0A252636345965CCD710D9E944353F71F1C25D4AEB91FD5ED26BF0F5FB7C9C','255C41F5FBCA5F5162201557CEF0961F00C43E3313D1DF251B92561D9532C8DE')}
    # Use exact known hashes, not the stale record's restoration bytes.
    $oldOk=$true;$newOk=$true
    foreach($k in $new.Keys){
        $prop=$j.files.PSObject.Properties[$k]
        if(!$prop){throw "Missing MCM ownership entry: $k"}
        $v=$prop.Value
        $h=Get-VMMiBytesHash ([Convert]::FromBase64String($v.original))
        if($v.originalHash -ne $h){throw "Unverified MCM original: $k"}
        if($h -ne $old[$k]){$oldOk=$false}
        else{
            $oldExpected=Get-VMMiBytesHash (Get-VMMiMcmPatchedBytes $k ([Convert]::FromBase64String($v.original)) $Package)
            if($v.mergedHash -ne $oldExpected -and $v.mergedHash -notin $oldMerged[$k]){$oldOk=$false}
        }
        if($h -ne $new[$k].originalHash -or $v.mergedHash -ne (Get-VMMiBytesHash $new[$k].patched)){$newOk=$false}
    }
    if(!$oldOk -and !$newOk){throw 'Unrecognized MCM record; no files changed.'}
    # Both complete MCM 1.5.3 and VMM ownership were verified. Uninstall
    # restores the NEW MCM original main, never the previous MCM revision.
    return $new
}

# Exact inverse of the single label change. MCM originals remain recoverable.
function Get-VMMiExtrasPlan([string]$Menu,[switch]$Installed){
    $p=Join-Path $Menu 'main_extras.rml'
    if(!(Test-Path -LiteralPath $p -PathType Leaf)){return $null}
    $enc=[Text.UTF8Encoding]::new($false,$true)
    $bytes=[IO.File]::ReadAllBytes($p)
    $raw=$enc.GetString($bytes)
    $plain='<span>$main:mods</span>'
    $brand='<span>Mods (VMM)</span>'
    $original=$bytes
    if($Installed -and [regex]::Matches($raw,[regex]::Escape($brand)).Count -eq 1){
        $original=$enc.GetBytes($raw.Replace($brand,$plain))
    }
    $hash=Get-VMMiBytesHash $original
    if($hash -ne '71AB67EA24C66DCCC991C4562FF95780A80353F91D90DB9B054DCEA1DBB71138'){return $null}
    $text=$enc.GetString($original)
    if([regex]::Matches($text,[regex]::Escape($plain)).Count -ne 1){return $null}
    $patched=$enc.GetBytes($text.Replace($plain,$brand))
    return @{original=$original;patched=$patched;originalHash=$hash;mergedHash=if($Installed){Get-VMMiBytesHash $bytes}else{Get-VMMiBytesHash $patched}}
}
function Get-VMMiMcmPlan([string]$Menu,[string]$Package){
    $p=Get-VMMiMcmPlanBase $Menu $Package
    if($p){
        $extra=Get-VMMiExtrasPlan $Menu
        if(!$extra){throw 'MCM Extras menu not recognized.'}
        $p['main_extras.rml']=$extra
    }
    return $p
}
function Read-VMMiMcmRecord([string]$Game,[string]$Package){
    $p=Read-VMMiMcmRecordBase $Game $Package
    if($p){
        $extra=Get-VMMiExtrasPlan (Join-Path $Game 'local\menu') -Installed
        if($extra){$p['main_extras.rml']=$extra}
        # Unknown third-party Extras overrides are not VMM property.
    }
    return $p
}

# Repair only exact, validated MCM files when an external installation
# has replaced VMM's reversible hooks. Unknown revisions are never patched.
function Repair-VMMiMcmIntegration([string]$Game,[string]$Package,[switch]$CheckOnly){
    $menu=Join-Path $Game 'local\menu'
    $record=Join-Path $menu 'vmm-mcm-ownership.json'
    if(!(Test-Path -LiteralPath $record -PathType Leaf)){return @{status='NotApplicable';repaired=0}}
    if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Game running; MCM repair deferred.'}
    $manifest=Get-Content -LiteralPath (Join-Path $Package 'integrated-manifest.json') -Raw|ConvertFrom-Json
    foreach($name in 'lua\vmm_core.lua','lua\modscript.lua'){
        $expected=@($manifest.files|Where-Object path -eq $name)
        $path=Join-Path $menu $name
        if($expected.Count -ne 1 -or !(Test-Path -LiteralPath $path -PathType Leaf) -or (Get-FileHash -LiteralPath $path).Hash -ne $expected[0].sha256){throw "VMM runtime not verified: $name"}
    }
    $plan=Get-VMMiMcm153Plan $menu $Package -Installed
    if(!$plan){return @{status='UnknownMcmRevision';repaired=0}}
    # Validate the existing ownership record before using current originals.
    $owned=Read-VMMiMcmRecordBase $Game $Package
    if(!$owned){throw 'MCM ownership not verified.'}
    $extra=Get-VMMiExtrasPlan $menu -Installed
    if(!$extra){return @{status='UnknownMcmRevision';repaired=0}}
    $plan['main_extras.rml']=$extra
    $changes=@()
    foreach($name in 'main.rml','main_extras.rml'){
        $path=Join-Path $menu $name
        $entry=$plan[$name]
        $current=(Get-FileHash -LiteralPath $path).Hash
        $desired=Get-VMMiBytesHash $entry.patched
        if($current -eq $desired){continue}
        if($current -ne $entry.originalHash){throw "Unrecognized MCM override: $name"}
        $changes+=@{path=$path;name=$name;before=$current;after=$desired;bytes=$entry.patched}
    }
    if(!$changes.Count){return @{status='Healthy';repaired=0}}
    if($CheckOnly){return @{status='Repairable';repaired=$changes.Count}}
    $backup=Join-Path $env:LOCALAPPDATA ('ThiefVIPPriorityManager\mcm-repair-backups\'+(Get-Date -Format yyyyMMdd-HHmmssfff)+'-'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($backup)
    Copy-Item -LiteralPath $record -Destination (Join-Path $backup 'vmm-mcm-ownership.json')
    $recordHash=(Get-FileHash -LiteralPath $record).Hash
    foreach($ch in $changes){Copy-Item -LiteralPath $ch.path -Destination (Join-Path $backup $ch.name)}
    $done=@()
    try{
        foreach($ch in $changes){
            if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Game started during MCM repair.'}
            if((Get-FileHash -LiteralPath $record).Hash -ne $recordHash -or (Get-FileHash -LiteralPath $ch.path).Hash -ne $ch.before){throw 'MCM override changed during repair.'}
            $tmp=$ch.path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
            try{[IO.File]::WriteAllBytes($tmp,[byte[]]$ch.bytes);[IO.File]::Replace($tmp,$ch.path,(Join-Path $backup ($ch.name+'.atomic')));$done+=$ch}finally{if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}}
            if((Get-FileHash -LiteralPath $ch.path).Hash -ne $ch.after){throw 'MCM repair readback failed.'}
        }
        $verified=Read-VMMiMcmRecord $Game $Package
        if(!$verified -or $verified.Count -ne 4){throw 'MCM repair ownership verification failed.'}
    }catch{foreach($ch in $done){Copy-Item -LiteralPath (Join-Path $backup $ch.name) -Destination $ch.path -Force};throw}
    return @{status='Repaired';repaired=$changes.Count;backup=$backup}
}