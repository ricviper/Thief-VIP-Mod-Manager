# Workshop local mounting for the v0.3.8 preview.
# Only valid standalone mod archives; never campaigns. Never overwrite unrelated files.
# A reserved alias may be a manual copy rather than an NTFS hardlink.
# Reuse only exact content, without claiming ownership or overwriting it.
function Test-VMMWorkshopMountMatch([string]$Source,[string]$Local){
    try{
        if(!(Test-Path -LiteralPath $Source -PathType Leaf) -or !(Test-Path -LiteralPath $Local -PathType Leaf)){return $false}
        $a=[VmmUI.LinkedFiles]::IdentityAny($Source)
        $b=[VmmUI.LinkedFiles]::IdentityAny($Local)
        if(!$a -or !$b){return $false}
        if($a -eq $b){return $true}
        if((Get-Item -LiteralPath $Source).Length -ne (Get-Item -LiteralPath $Local).Length){return $false}
        return ((Get-FileHash -LiteralPath $Source).Hash -eq (Get-FileHash -LiteralPath $Local).Hash)
    }catch{return $false}
}
function Sync-WorkshopLinks($inventory,[string]$game){
    $result=@{map=@{};created=0;updated=0;warnings=@();orphans=@{}}
    if($inventory.edition -ne 'Steam'){return $result}
    if(Get-Process -Name Thief1Remastered -ErrorAction SilentlyContinue){$result.warnings+= 'Close Thief before synchronizing Workshop links.';return $result}
    $dir=Join-Path $game 'mods'
    $manifest=Join-Path $dir 'vmm-workshop-links.json'
    $records=@{}
    if(Test-Path -LiteralPath $manifest){
        try{
            $j=Get-Content -LiteralPath $manifest -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
            if($j.version -ne 1 -or !$j.PSObject.Properties['links']){throw 'Unknown manifest format'}
            foreach($p in $j.links.PSObject.Properties){
                if($p.Name -notmatch '^workshop:\d+$' -or $p.Value.identity -notmatch '^[0-9A-F]{8}:[0-9A-F]{16}$'){throw 'Invalid link record'}
                $records[$p.Name]=@{identity=[string]$p.Value.identity}
            }
        }catch{$result.warnings+='Workshop link manifest invalid; no files changed.';return $result}
    }
    $locals=@($inventory.mods|Where-Object {$_.id -match '^[A-Za-z0-9_-][A-Za-z0-9_.-]*\.kpf$'})
    $subscriptions=@($inventory.mods|Where-Object {$_.id -match '^workshop:\d+$' -and (Meta-Value $_ 'source' '') -eq 'Workshop'})
    foreach($m in $subscriptions){
        $id=$m.id;$number=$id.Substring(9);$name='vmm_ws_'+$number+'.kpf';$dest=Join-Path $dir $name
        $stage=$null;$old=$null;$made=$false;$moved=$false;$recorded=$false;$prior=$records[$id];$src=$null
        try{
            if($m.hidden -or (Read-Metadata $m.path 'campaigninfo.json') -or !(Read-Metadata $m.path 'modinfo.json')){continue}
            if([IO.Path]::GetExtension($m.path) -notin '.kpf','.zip'){continue}
            $src=[VmmUI.LinkedFiles]::IdentityAny($m.path)
            if(!$src){throw 'Source identity unavailable'}
            if(Test-Path -LiteralPath $dest){
                $existing=[VmmUI.LinkedFiles]::IdentityAny($dest)
                if($existing -eq $src){$result.map[$id]=$name;continue}
                if(!$records.ContainsKey($id) -and (Test-VMMWorkshopMountMatch $m.path $dest)){
                    $result.map[$id]=$name
                    continue
                }
                if(!$records.ContainsKey($id) -or $existing -ne $records[$id].identity){throw 'Destination already exists and is not owned by VMM'}
            }else{
                # Reuse an existing verified manual hard link, without taking ownership.
                $same=@($locals|Where-Object {[VmmUI.LinkedFiles]::IdentityAny($_.path) -eq $src})
                if($same.Count -eq 1){$result.map[$id]=$same[0].id;continue}
                if($same.Count -gt 1){throw 'Multiple local hard links; remove ambiguity manually'}
            }
            [void][IO.Directory]::CreateDirectory($dir)
            $stage=Join-Path $dir ('.vmm-link-'+[guid]::NewGuid().ToString('N')+'.tmp')
            [VmmUI.LinkedFiles]::CreateLink($stage,$m.path)
            if([VmmUI.LinkedFiles]::IdentityAny($stage) -ne $src -or [VmmUI.LinkedFiles]::IdentityAny($m.path) -ne $src){throw 'Workshop source changed during synchronization'}
            if(Test-Path -LiteralPath $dest){
                if([VmmUI.LinkedFiles]::IdentityAny($dest) -ne $records[$id].identity){throw 'Destination changed during synchronization'}
                $old=Join-Path $dir ('.vmm-old-'+[guid]::NewGuid().ToString('N')+'.tmp')
                [IO.File]::Move($dest,$old);$moved=$true
            }
            [IO.File]::Move($stage,$dest);$made=$true
            $records[$id]=@{identity=$src}
            Write-Store @{version=1;links=$records} $manifest
            $recorded=$true
            $result.map[$id]=$name
            if($moved){$result.updated++}else{$result.created++}
            if($old){try{[IO.File]::Delete($old)}catch{$result.warnings+="Old link backup retained: $old"}}
        }catch{
            if(!$recorded){
                if($made -and (Test-Path -LiteralPath $dest) -and [VmmUI.LinkedFiles]::IdentityAny($dest) -eq $src){[IO.File]::Delete($dest)}
                if($moved -and !(Test-Path -LiteralPath $dest)){[IO.File]::Move($old,$dest)}
                if($made){if($prior){$records[$id]=$prior}else{$records.Remove($id)}}
            }
            $result.warnings+=("$id : "+[string]$_)
        }finally{if($stage -and (Test-Path -LiteralPath $stage)){[IO.File]::Delete($stage)}}
    }
    foreach($id in @($records.Keys)){
        if($id -notin @($subscriptions|ForEach-Object {$_.id})){
            if(Test-WorkshopUnsubscribed $game $id){
                $name='vmm_ws_'+$id.Substring(9)+'.kpf'
                $dest=Join-Path $dir $name
                if(!(Test-Path -LiteralPath $dest) -or [VmmUI.LinkedFiles]::IdentityAny($dest) -eq $records[$id].identity){
                    $result.orphans[$id]=@{name=$name;identity=$records[$id].identity}
                    continue
                }
            }
            $result.warnings+="Workshop item unavailable: $id. Existing local link retained."
        }
    }
    return $result
}
function Convert-WorkshopProfile($p,$map){
    if(!$p){return 0}
    $count=0
    foreach($id in $map.Keys){
        if(!$p.states.ContainsKey($id)){continue}
        $local=$map[$id];$state=$p.states[$id]
        if($state -ne 'off'){
            # Preserve an already active local choice; otherwise transfer state and position.
            if($p.states[$local] -notin 'normal','vip'){
                $p.states[$local]=$state
                $p.order=@($p.order|ForEach-Object {if($_ -eq $id){$local}else{$_}}|Select-Object -Unique)
                $p.normalOrder=@($p.normalOrder|ForEach-Object {if($_ -eq $id){$local}else{$_}}|Select-Object -Unique)
            }
            $count++
        }
        $p.states[$id]='off'
        $p.order=@($p.order|Where-Object {$_ -ne $id})
        $p.normalOrder=@($p.normalOrder|Where-Object {$_ -ne $id})
    }
    return $count
}
function Convert-WorkshopStore($store,$map){
    $n=Convert-WorkshopProfile $store.default $map
    foreach($p in $store.profiles.Values){$n+=Convert-WorkshopProfile $p $map}
    return $n
}
# An absent inventory entry alone is insufficient: Steam can be updating.
# Require a settled Steam manifest, both sections present, the exact ID
# absent from the manifest, and the source directory itself absent.
function Test-WorkshopUnsubscribed([string]$game,[string]$id){
    if($id -notmatch '^workshop:(\d+)$'){return $false}
    $number=$Matches[1]
    $apps=Split-Path (Split-Path $game -Parent) -Parent
    $workshop=Join-Path $apps 'workshop'
    $root=Join-Path $workshop 'content\4200960'
    $acf=Join-Path $workshop 'appworkshop_4200960.acf'
    try{
        if(!(Test-Path -LiteralPath $root -PathType Container) -or !(Test-Path -LiteralPath $acf -PathType Leaf)){return $false}
        if(Test-Path -LiteralPath (Join-Path $root $number)){return $false}
        $raw=[IO.File]::ReadAllText($acf)
        if($raw -notmatch '"appid"\s+"4200960"' -or $raw -notmatch '"NeedsUpdate"\s+"0"' -or $raw -notmatch '"NeedsDownload"\s+"0"'){return $false}
        if($raw -notmatch '"WorkshopItemsInstalled"\s*\{' -or $raw -notmatch '"WorkshopItemDetails"\s*\{'){return $false}
        if(([regex]::Matches($raw,'\{').Count -ne [regex]::Matches($raw,'\}').Count) -or $raw.TrimEnd() -notmatch '\}$'){return $false}
        return ($raw -notmatch ('"'+[regex]::Escape($number)+'"'))
    }catch{return $false}
}
function Clear-WorkshopOrphanProfile($p,$orphans){
    if(!$p){return 0}
    $n=0
    foreach($id in $orphans.Keys){
        foreach($key in @($id,$orphans[$id].name)){
            if($p.states.ContainsKey($key) -and $p.states[$key] -ne 'off'){$n++}
            if($p.states.ContainsKey($key)){$p.states[$key]='off'}
            $p.order=@($p.order|Where-Object {$_ -ne $key})
            $p.normalOrder=@($p.normalOrder|Where-Object {$_ -ne $key})
        }
    }
    return $n
}
function Clear-WorkshopOrphanStore($store,$orphans){
    $n=Clear-WorkshopOrphanProfile $store.default $orphans
    foreach($p in $store.profiles.Values){$n+=Clear-WorkshopOrphanProfile $p $orphans}
    return $n
}
# Invoke only after the cleaned profile, INI and runtime have been saved.
# A verified ownership record is required even if the alias is missing.
function Remove-WorkshopOrphans($inventory,[string]$game,$orphans,$store){
    $result=@{removed=0;warnings=@()}
    if($inventory.edition -ne 'Steam' -or !$orphans.Count -or (Get-Process -Name Thief1Remastered -ErrorAction SilentlyContinue)){return $result}
    $dir=Join-Path $game 'mods';$manifest=Join-Path $dir 'vmm-workshop-links.json'
    try{
        if(!(Test-ContextInstalled $inventory $game)){throw 'Runtime not verified; orphan cleanup deferred.'}
        $registered=@(Get-ContextPreviousOwned $inventory)
        $chains=Read-RawChains $inventory.config
        $paths=@($chains.normal)+@($chains.vip)
        $j=Get-Content -LiteralPath $manifest -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
        if($j.version -ne 1 -or !$j.PSObject.Properties['links']){throw 'Invalid link manifest'}
        $records=@{}
        foreach($prop in $j.links.PSObject.Properties){
            if($prop.Name -notmatch '^workshop:\d+$' -or $prop.Value.identity -notmatch '^[0-9A-F]{8}:[0-9A-F]{16}$'){throw 'Invalid link record'}
            $records[$prop.Name]=@{identity=[string]$prop.Value.identity}
        }
        foreach($id in @($orphans.Keys)){
            $name='vmm_ws_'+$id.Substring(9)+'.kpf'
            $record=$orphans[$id];$dest=Join-Path $dir $name
            $temp=$null
            try{
                if($id -notmatch '^workshop:\d+$' -or $record.name -ne $name -or !$records.ContainsKey($id) -or $records[$id].identity -ne $record.identity){throw 'Ownership changed'}
                if(!(Test-WorkshopUnsubscribed $game $id)){throw 'Steam state changed; cleanup deferred'}
                if($id -in $registered -or $name -in $registered -or @($paths|Where-Object {(Path-ModId $_) -in @($id,$name)}).Count){throw 'Still registered in game'}
                foreach($profile in @($store.default)+@($store.profiles.Values)){
                    if(!$profile){continue}
                    foreach($key in @($id,$name)){
                        if($profile.states[$key] -in 'normal','vip' -or $key -in $profile.order -or $key -in $profile.normalOrder){throw 'Still referenced in profile'}
                    }
                }
                if(Test-Path -LiteralPath $dest){
                    if([VmmUI.LinkedFiles]::IdentityAny($dest) -ne $record.identity){throw 'Local file no longer owned by VMM'}
                    $temp=Join-Path $dir ('.vmm-orphan-'+[guid]::NewGuid().ToString('N')+'.tmp')
                    [IO.File]::Move($dest,$temp)
                    if([VmmUI.LinkedFiles]::IdentityAny($temp) -ne $record.identity){throw 'Identity changed during cleanup'}
                }
                $records.Remove($id)
                try{Write-Store @{version=1;links=$records} $manifest}catch{$records[$id]=@{identity=$record.identity};throw}
                if($temp){try{[IO.File]::Delete($temp)}catch{$result.warnings+="Orphan backup retained: $temp"}}
                $result.removed++
            }catch{
                if($temp -and (Test-Path -LiteralPath $temp) -and !(Test-Path -LiteralPath $dest)){[IO.File]::Move($temp,$dest)}
                $result.warnings+=("$id : "+[string]$_)
            }
        }
    }catch{$result.warnings+=[string]$_}
    return $result
}