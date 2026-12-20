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
function Get-VMMiMcmPlan([string]$Menu,[string]$Package){
    $other=Get-VMMiMcmOtherHashes
    $found=@($other.Keys|Where-Object{Test-Path -LiteralPath (Join-Path $Menu $_)})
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
function Read-VMMiMcmRecord([string]$Game,[string]$Package){
    $menu=Join-Path $Game 'local\menu'
    $path=Join-Path $menu 'vmm-mcm-ownership.json'
    if(!(Test-Path -LiteralPath $path)){
        if(Test-Path -LiteralPath (Join-Path $menu 'lua\mcm_store.lua')){throw 'MCM integration has no verified ownership record. No files changed.'}
        return $null
    }
    $j=Get-Content -LiteralPath $path -Raw|ConvertFrom-Json
    if($j.version -ne 1 -or $j.game -ine [IO.Path]::GetFullPath($Game) -or @($j.files.PSObject.Properties).Count -ne 3){throw 'Invalid MCM compatibility record.'}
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