Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
# Isolated preview helpers. No runtime or INI writes here.
function New-GlobalModStore($store,$inventory,[string[]]$ids,[string]$state){
    $next=New-Store
    $next.default=Resolve-Profile $store $inventory '__default__'
    foreach($key in $store.profiles.Keys){$next.profiles[$key]=Copy-Profile $store.profiles[$key]}
    foreach($id in $ids){
        $m=$inventory.mods|Where-Object id -eq $id|Select-Object -First 1
        if(($m -and ((Test-Protected $m) -or (Test-ConfigurableOfficial $m))) -or (!$m -and ($state -ne 'off' -or $id -in 'thiefee.kpf','ttm_hd.kpf','t1rsfx.kpf','t1fixed.kpf'))){throw "Mod not editable: $id"}
        foreach($p in @($next.default)+@($next.profiles.Values)){Set-ModState $p $id $state;Complete-NormalOrder $p $inventory}
    }
    return $next
}
function Test-ModResourcePath([string]$name){
    return $name -match '^(?i)(fam|obj|mesh|tex|bitmap|books|strings|subtitles|snd|sound|gfx|materials|sq_scripts|scripts|fonts|loc|intrface|interface|movies|pal|schema|motions|motion|res|maps|cubemaps)/.+' -or $name -match '^(?i)[^/]+\.(dml|str|osm|nut|cfg)$'
}
function Assert-SafeEntry([string]$name){
    if(!$name -or $name -match '(^/|\\|:|(^|/)\.\.?(/|$)|[\x00-\x1f])'){throw "Unsafe archive path: $name"}
}
function Assert-ModArchive([string]$path){
    $z=[IO.Compression.ZipFile]::OpenRead($path)
    try{
        $seen=@{};$valid=$false;$files=0
        foreach($e in $z.Entries){
            Assert-SafeEntry $e.FullName
            if(!$e.Name){continue}
            if($seen.ContainsKey($e.FullName)){throw "Duplicate archive path: $($e.FullName)"}
            $seen[$e.FullName]=$true;$files++
            if($e.FullName -ieq 'campaigninfo.json'){throw 'Campaign archive is not a mod'}
            if(Test-ModResourcePath $e.FullName){$valid=$true}
        }
        if(!$files -or !$valid){throw 'Unrecognized mod resource layout'}
        if($seen.ContainsKey('modinfo.json') -and !(Read-Metadata $path 'modinfo.json')){throw 'Invalid modinfo.json'}
    }finally{$z.Dispose()}
}
function Assert-ModName([string]$name){
    if($name -notmatch '^[^\\/:*?"<>|+\x00-\x1f]+\.kpf$' -or $name -match '^(?i)(thiefee|ttm_hd|t1rsfx|t1fixed)\.kpf$' -or $name.StartsWith('*')){throw "Unsupported or protected mod name: $name"}
}
function New-ModInstallStage([string[]]$paths,[string]$stage){
    $result=@()
    foreach($path in $paths){
        $item=Get-Item -LiteralPath $path -ErrorAction Stop
        $out=Join-Path $stage ([guid]::NewGuid().ToString('N'));[void](New-Item -ItemType Directory -Path $out)
        if($item.PSIsContainer){
            $root=$item.FullName
            if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked folder is not supported'}
            $files=@(Get-ChildItem -LiteralPath $root -Recurse -Force)
            if(@($files|Where-Object {$_.Attributes -band [IO.FileAttributes]::ReparsePoint}).Count){throw 'Linked resources are not supported'}
            $kpf=Join-Path $out ($item.Name+'.kpf')
            $archive=[IO.Compression.ZipFile]::Open($kpf,[IO.Compression.ZipArchiveMode]::Create)
            try{
                foreach($resource in @($files|Where-Object {!$_.PSIsContainer})){
                    $relative=$resource.FullName.Substring($root.TrimEnd('\').Length+1).Replace('\','/')
                    Assert-SafeEntry $relative
                    [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,$resource.FullName,$relative,[IO.Compression.CompressionLevel]::Optimal)
                }
            }finally{$archive.Dispose()}
            Assert-ModArchive $kpf;$result+=$kpf
        }elseif($item.Extension -ieq '.kpf'){
            $kpf=Join-Path $out $item.Name;Copy-Item -LiteralPath $item.FullName -Destination $kpf;Assert-ModArchive $kpf;$result+=$kpf
        }elseif($item.Extension -ieq '.zip'){
            $z=[IO.Compression.ZipFile]::OpenRead($item.FullName)
            try{
                foreach($e in $z.Entries){Assert-SafeEntry ($e.FullName.Replace('\','/'))}
                $nested=@($z.Entries|Where-Object {$_.Name -like '*.kpf'})
                if($nested.Count){
                    foreach($e in $nested){
                        Assert-ModName $e.Name;$kpf=Join-Path $out $e.Name
                        [IO.Compression.ZipFileExtensions]::ExtractToFile($e,$kpf,$false);Assert-ModArchive $kpf;$result+=$kpf
                    }
                }else{
                    $kpf=Join-Path $out ($item.BaseName+'.kpf');Copy-Item -LiteralPath $item.FullName -Destination $kpf;Assert-ModArchive $kpf;$result+=$kpf
                }
            }finally{$z.Dispose()}
        }else{throw "Unsupported mod format: $($item.Name)"}
    }
    $seen=@{}
    foreach($p in $result){$name=[IO.Path]::GetFileName($p);Assert-ModName $name;if($seen.ContainsKey($name)){throw "Duplicate mod in selection: $name"};$seen[$name]=$true}
    return $result
}