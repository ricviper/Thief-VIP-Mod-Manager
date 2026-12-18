# Thief VIP Priority Manager - prototype core (Windows PowerShell 5.1)
Set-StrictMode -Version 2
Add-Type -AssemblyName System.IO.Compression.FileSystem
function Find-Game([ValidateSet('Steam','GOG')][string]$Edition='Steam'){
    if($Edition -eq 'GOG'){
        foreach($root in @('HKLM:\SOFTWARE\GOG.com\Games','HKLM:\SOFTWARE\WOW6432Node\GOG.com\Games','HKCU:\SOFTWARE\GOG.com\Games')){
            $v=Get-ItemProperty -LiteralPath (Join-Path $root '1477689565') -ErrorAction SilentlyContinue
            $g=Meta-Value $v 'path' (Meta-Value $v 'InstallLocation' '')
            if($g -and (Test-Path -LiteralPath (Join-Path $g 'Thief1Remastered.exe') -PathType Leaf)){return $g}
        }
        $roots=@('HKLM:\SOFTWARE\GOG.com\Games','HKLM:\SOFTWARE\WOW6432Node\GOG.com\Games','HKCU:\SOFTWARE\GOG.com\Games','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall','HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall')
        foreach($root in $roots){
            foreach($key in @(Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue)){
                $v=Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction SilentlyContinue
                if(!$v){continue}
                $name=Meta-Value $v 'gameName' (Meta-Value $v 'DisplayName' '')
                if($name -notmatch '(?i)thief.*remaster'){continue}
                if($root -match 'Uninstall' -and $key.PSChildName -notmatch '(?i)_is1$' -and (Meta-Value $v 'Publisher' '') -notmatch 'GOG'){continue}
                foreach($prop in 'path','InstallLocation'){
                    $g=Meta-Value $v $prop ''
                    if($g -and (Test-Path -LiteralPath (Join-Path $g 'Thief1Remastered.exe')) -and (!(Test-Path -LiteralPath (Join-Path $g 'steam_api64.dll')) -or @(Get-ChildItem -LiteralPath $g -Filter 'goggame-*.info' -File -ErrorAction SilentlyContinue).Count)){return $g}
                }
            }
        }
        return ''
    }
    $steam = @()
    foreach($key in 'HKCU:\Software\Valve\Steam','HKLM:\SOFTWARE\WOW6432Node\Valve\Steam'){
        $v=Get-ItemProperty $key -ErrorAction SilentlyContinue
        if($v){foreach($p in 'SteamPath','InstallPath'){if($v.PSObject.Properties[$p]){$steam+= $v.$p}}}
    }
    $steam+= (Join-Path ([Environment]::GetEnvironmentVariable('ProgramFiles(x86)')) 'Steam')
    foreach($s in @($steam | Where-Object {$_} | Select-Object -Unique)){
        $libs=@($s)
        $vdf=Join-Path $s 'steamapps\libraryfolders.vdf'
        if(Test-Path -LiteralPath $vdf){
            $libs+= @([regex]::Matches((Get-Content -LiteralPath $vdf -Raw),'"path"\s+"([^"]+)"') | ForEach-Object {$_.Groups[1].Value.Replace('\\','\')})
        }
        foreach($l in $libs){
            $g=Join-Path $l 'steamapps\common\Thief The Dark Project Remastered'
            if(Test-Path -LiteralPath (Join-Path $g 'Thief1Remastered.exe')){return $g}
        }
    }
    return ''
}
function Read-Metadata([string]$Path,[string]$Name){
    $zip=$null; $reader=$null
    try{
        $zip=[IO.Compression.ZipFile]::OpenRead($Path)
        $e=$zip.Entries | Where-Object {$_.FullName -ieq $Name} | Select-Object -First 1
        if(!$e -or $e.Length -gt 1048576){return $null}
        $reader=New-Object IO.StreamReader($e.Open())
        return ($reader.ReadToEnd() | ConvertFrom-Json -ErrorAction Stop)
    }catch{return $null}finally{if($reader){$reader.Dispose()};if($zip){$zip.Dispose()}}
}
function Meta-Value($meta,[string]$key,$fallback){
    if($meta -and $meta.PSObject.Properties[$key] -and $null -ne $meta.$key){return $meta.$key}
    return $fallback
}
function Get-Inventory([string]$Game,[ValidateSet('Steam','GOG')][string]$Edition='Steam',[string]$ConfigPath=''){
    $mods=@();$campaigns=@();$warnings=@()
    if(!(Test-Path -LiteralPath (Join-Path $Game 'Thief1Remastered.exe'))){throw 'Pasta do jogo invalida.'}
    $modDir=Join-Path $Game 'mods'
    foreach($f in @(Get-ChildItem -LiteralPath $modDir -File -Filter '*.kpf' -ErrorAction SilentlyContinue)){
        $m=Read-Metadata $f.FullName 'modinfo.json'
        $hidden=[bool](Meta-Value $m 'hidden' $false)
        $title=Meta-Value $m 'title' (Meta-Value $m 'name' $f.BaseName)
        if($title -isnot [string]){$title=$f.BaseName}
        $mods+= [pscustomobject]@{id=$f.Name.ToLowerInvariant(); title=$title; file=$f.Name; path=$f.FullName; addedUtc=$f.CreationTimeUtc; hidden=$hidden}
        if(!$m){$warnings+="Sem modinfo legivel: $($f.Name)"}
    }
    $candidates=@()
    foreach($f in @(Get-ChildItem -LiteralPath $Game -File -Filter '*.kpf')){
        $candidates+= [pscustomobject]@{file=$f;id=('base:'+$f.Name.ToLowerInvariant());source='Base'}
    }
    foreach($f in @(Get-ChildItem -LiteralPath (Join-Path $Game 'fms') -File -ErrorAction SilentlyContinue | Where-Object {$_.Extension -in '.zip','.kpf'})){
        $candidates+= [pscustomobject]@{file=$f;id=('local:'+$f.Name.ToLowerInvariant());source='Local'}
    }
    if($Edition -eq 'Steam'){
    $apps=Split-Path (Split-Path $Game -Parent) -Parent
    $workshop=Join-Path $apps 'workshop\content\4200960'
    foreach($folder in @(Get-ChildItem -LiteralPath $workshop -Directory -ErrorAction SilentlyContinue)){
        foreach($f in @(Get-ChildItem -LiteralPath $folder.FullName -Recurse -File | Where-Object {$_.Extension -in '.zip','.kpf'})){
            $candidates+= [pscustomobject]@{file=$f;id=('workshop:'+$folder.Name);source='Workshop'}
        }
    }
    }
    # A Workshop subscription can be either a campaign or a mod.
    foreach($group in @($candidates|Where-Object {$_.source -eq 'Workshop' -and $_.id -match '^workshop:\d+$'}|Group-Object id)){
        $archives=@($group.Group)
        if($archives.Count -ne 1){$warnings+="Item Workshop ambiguo: $($group.Name)";continue}
        $c=$archives[0]
        if(Read-Metadata $c.file.FullName 'campaigninfo.json'){continue}
        $meta=Read-Metadata $c.file.FullName 'modinfo.json'
        if(!$meta){continue}
        $title=Meta-Value $meta 'title' (Meta-Value $meta 'name' $c.file.BaseName)
        if($title -isnot [string]){$title=$c.file.BaseName}
        $mods+=[pscustomobject]@{id=$c.id;title=$title;file=$c.file.Name;path=$c.file.FullName;addedUtc=$c.file.CreationTimeUtc;hidden=[bool](Meta-Value $meta 'hidden' $false);source='Workshop'}
    }
    foreach($c in $candidates){
        $m=Read-Metadata $c.file.FullName 'campaigninfo.json'
        if(!$m){continue}
        $title=Meta-Value $m 'title' $c.file.BaseName
        if($title -isnot [string]){$title=$c.file.BaseName}
        if(@($campaigns|ForEach-Object {$_.id}) -contains $c.id){$warnings+="Campanha duplicada: $($c.id)";continue}
        $campaigns+= [pscustomobject]@{id=$c.id;title=$title;source=$c.source;path=$c.file.FullName}
    }
    $cfg=$ConfigPath
    if(!$cfg -and $Edition -eq 'Steam'){
        $cfg=Join-Path $env:USERPROFILE 'Saved Games\Nightdive Studios\Thief Remastered\cam_mod.ini'
        if(!(Test-Path -LiteralPath $cfg)){$cfg=Join-Path $Game 'cam_mod.ini'}
    }
    if(!$cfg -and $Edition -eq 'GOG'){
        $shared=Join-Path $env:USERPROFILE 'Saved Games\Nightdive Studios\Thief Remastered\cam_mod.ini'
        if(Test-Path -LiteralPath $shared -PathType Leaf){$cfg=$shared}
        $candidate=Join-Path $Game 'cam_mod.ini'
        if(!$cfg -and (Test-Path -LiteralPath $candidate)){$cfg=$candidate}
    }
    $native=@();$priority=@();$rawPriority=@();$nativeDisabled=@();$nativeRegistered=@()
    if($cfg -and (Test-Path -LiteralPath $cfg)){
        $snapshot=Read-LoadPaths $cfg
        $native=@($snapshot.native);$priority=@($snapshot.priority);$rawPriority=@($snapshot.rawPriority);$nativeDisabled=@($snapshot.disabled);$nativeRegistered=@($snapshot.registered)
    }else{$warnings+='Configuracao nativa nao encontrada; escolha o cam_mod.ini correto.'}
    $bridge=Get-BridgeInfo $Game
    return [pscustomobject]@{edition=$Edition;mods=@($mods|Sort-Object title);campaigns=@($campaigns|Sort-Object source,title);native=$native;disabled=$nativeDisabled;registered=$nativeRegistered;priority=$priority;rawPriority=$rawPriority;bridge=$bridge;config=$cfg;warnings=$warnings}
}
function Read-LoadPaths([string]$Path){
    $native=@();$disabled=@();$registered=@();$priority=@();$raw=@()
    foreach($line in Get-Content -LiteralPath $Path){
        if($line -match '^\s*(mod_path|uber_mod_path)\s+(.+?)\s*$'){
            $key=$Matches[1];$value=$Matches[2]
            $parts=@($value.Split('+')|ForEach-Object {$_.Trim()}|Where-Object {$_})
            if($key -eq 'mod_path'){
                $native=@();$disabled=@();$registered=@()
                foreach($part in $parts){
                    if($part -match '^\*?(workshop:\d+)$'){
                        $id=$Matches[1].ToLowerInvariant()
                        if($registered -contains $id){throw "Mod nativo duplicado: $id"}
                        $registered+=$id
                        if($part.StartsWith('*')){$disabled+=$id}else{$native+=$id}
                    }elseif($part -match '(?i)^(\*)?kpf:/mods/([^/\\:]+)$'){
                        $off=$part.StartsWith('*')
                        $id=$Matches[2].ToLowerInvariant()
                        if($id.EndsWith('.kpf')){$id=$id.Substring(0,$id.Length-4)}
                        if($registered -contains $id){throw "Mod nativo duplicado: $id"}
                        $registered+=$id
                        if($off){$disabled+=$id}else{$native+=$id}
                    }
                }
            }else{
                $raw=$parts;$priority=@(@(foreach($part in $parts){
                    if($part -match '^workshop:\d+$'){
                        $part.ToLowerInvariant()
                    }elseif($part -match '(?i)^kpf:/mods/([^/\\:]+)$'){
                        $id=$Matches[1].ToLowerInvariant()
                        if(!$id.EndsWith('.kpf')){$id+='.kpf'}
                        $id
                    }
                })|Select-Object -Unique)
            }
        }
    }
    return [pscustomobject]@{native=$native;disabled=$disabled;registered=$registered;priority=$priority;rawPriority=$raw}
}
function Get-BridgeInfo([string]$Game){
    $lua=Join-Path $Game 'local\menu\lua'
    $files=@('cdg_bridge.lua','modscript.lua')
    $found=@();$known=0
    foreach($name in $files){
        $p=Join-Path $lua $name
        if(Test-Path -LiteralPath $p){
            $content=Get-Content -LiteralPath $p -Raw
            if($content -match 'CDG VIP|VIP014C|cdg_bridge|cdg_rank'){$found+=$name}
            if($content -match 'VIP014C' -and $content -match 'PTBR-CDG_' -and $content -match 'CDG_PTBR_' -and $content -match 'uber_mod_path'){$known++}
        }
    }
    return [pscustomobject]@{detected=($found.Count -gt 0);known=($known -eq 2);files=$found}
}
function Get-BridgePriority($inventory,[string]$Campaign){
    if(!$inventory.PSObject.Properties['bridge'] -or !$inventory.bridge.known){return}
    $suffix=''
    if($Campaign -match '^workshop:(\d+)$'){$suffix=$Matches[1]}
    elseif($Campaign -match '^local:([a-zA-Z0-9_.-]+)\.(zip|kpf)$'){$suffix=$Matches[1].Replace('.','_')}
    if(!$suffix){return}
    foreach($prefix in 'PTBR-CDG_','CDG_PTBR_'){
        $stem=($prefix+$suffix).ToLowerInvariant()
        if($inventory.native -contains $stem -and @($inventory.mods|Where-Object id -eq ($stem+'.kpf')).Count){return ($stem+'.kpf')}
    }
}
function New-Profile($inventory,[string]$Campaign=''){
    $states=@{}
    foreach($m in $inventory.mods){$states[$m.id]= $(if($inventory.native -contains (Get-NativeModKey $m.id)){'normal'}else{'off'})}
    $p=@{states=$states;order=@();normalOrder=@()}; Complete-NormalOrder $p $inventory

    return $p
}
function Import-CurrentPriority($profile,$inventory){
    $missing=@()
    foreach($id in @($inventory.priority)){
        if($profile.states.ContainsKey($id)){Set-ModState $profile $id 'vip'}
        else{$missing+=$id}
    }
    $first=@($inventory.priority|Where-Object {$profile.states.ContainsKey($_)})
    $profile.order=@($first)+@($profile.order|Where-Object {$first -notcontains $_})
    return $missing
}
function New-Store {return @{version=1;default=$null;profiles=@{}}}
function Convert-Profile($p){
    if(!$p -or !$p.PSObject.Properties['states'] -or !$p.PSObject.Properties['order']){throw 'Perfil invalido.'}
    $states=@{}; $order=@()
    foreach($prop in $p.states.PSObject.Properties){
        if($prop.Value -notin 'off','normal','vip'){throw 'Estado invalido.'}
        if($prop.Name -notmatch '^(?:[^\\/:]+\.kpf|workshop:\d+)$'){throw 'ID de mod invalido.'}
        $states[$prop.Name.ToLowerInvariant()]=[string]$prop.Value
    }
    foreach($id in @($p.order)){
        if($id -isnot [string] -or !$states.ContainsKey($id) -or $states[$id] -ne 'vip' -or $order -contains $id){throw 'Ordem VIP invalida.'}
        $order+= $id.ToLowerInvariant()
    }
    foreach($id in $states.Keys){if($states[$id] -eq 'vip' -and $order -notcontains $id){throw 'VIP sem prioridade.'}}
    $normalOrder=@()
    if($p.PSObject.Properties['normalOrder']){
        foreach($id in @($p.normalOrder)){
            if($id -isnot [string] -or !$states.ContainsKey($id) -or $states[$id] -ne 'normal' -or $normalOrder -contains $id){throw 'Ordem normal invalida.'}
            $normalOrder+= $id.ToLowerInvariant()
        }
    }
    return @{states=$states;order=$order;normalOrder=$normalOrder}
}
function Read-Store([string]$Path){
    $raw=Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
    if($raw.version -ne 1 -or !$raw.PSObject.Properties['profiles']){throw 'Formato de perfil incompativel.'}
    $store=New-Store
    if($raw.PSObject.Properties['default'] -and $raw.default){$store.default=Convert-Profile $raw.default}
    foreach($p in $raw.profiles.PSObject.Properties){$store.profiles[$p.Name]=Convert-Profile $p.Value}
    return $store
}
function Copy-Profile($p){
    $states=@{};foreach($id in $p.states.Keys){$states[$id]=$p.states[$id]}
    return @{states=$states;order=@($p.order);normalOrder=@($p.normalOrder)}
}
function New-NativeDefault($inventory){
    $p=New-Profile $inventory
    # Preserve existing order, not the policy for newly activated mods.
    $p.normalOrder=@(foreach($stem in $inventory.native){
        $id=Convert-NativeModId $stem
        if($p.states.ContainsKey($id) -and $p.states[$id] -eq 'normal'){
            $m=$inventory.mods|Where-Object id -eq $id|Select-Object -First 1
            if(!(Test-Protected $m)){$id}
        }
    })
    if($inventory.PSObject.Properties['priority']){[void](Import-CurrentPriority $p $inventory)}
    Complete-NormalOrder $p $inventory
    return $p
}
# Initial global profile is intentionally clean: no community mods or imported VIPs.
# Preserve official settings already enabled by the game; hidden infrastructure is protected.
function New-OfficialDefault($inventory){
    $p=New-Profile $inventory
    foreach($m in $inventory.mods){
        if(!(Test-ConfigurableOfficial $m) -and !(Test-Protected $m)){Set-ModState $p $m.id 'off'}
    }
    $p.order=@()
    Complete-NormalOrder $p $inventory
    return $p
}
function Resolve-Profile($store,$inventory,[string]$campaign){
    $source=$null
    if($store.profiles.ContainsKey($campaign)){$source=$store.profiles[$campaign]}elseif($store.default){$source=$store.default}
    if(!$source){return (New-NativeDefault $inventory)}
    # No inheritance from the currently mounted campaign, even for newly discovered mods.
    $p=New-Profile $inventory
    foreach($id in @($p.states.Keys)){
        $m=$inventory.mods|Where-Object id -eq $id|Select-Object -First 1
        if(!(Test-Protected $m)){$p.states[$id]='off'}
    }
    foreach($id in $source.states.Keys){$p.states[$id]=$source.states[$id]}
    $p.order=@($source.order);$p.normalOrder=@($source.normalOrder)
    Complete-NormalOrder $p $inventory
    return $p
}
function Set-ModState($p,[string]$id,[string]$state){
    if($state -notin 'off','normal','vip'){throw 'Estado invalido.'}
    $p.states[$id]=$state
    if($state -eq 'normal'){
        if($p.normalOrder -notcontains $id){
            $a=@($p.normalOrder)
            $idx=-1
            if($id -notin 'thiefee.kpf','ttm_hd.kpf','t1rsfx.kpf','t1fixed.kpf'){
                for($i=0;$i -lt $a.Count;$i++){if($a[$i] -in 'thiefee.kpf','ttm_hd.kpf','t1rsfx.kpf','t1fixed.kpf'){$idx=$i;break}}
            }
            if($idx -ge 0){$l=New-Object System.Collections.ArrayList;$l.AddRange($a);$l.Insert($idx,$id);$p.normalOrder=@($l)}
            else{$p.normalOrder=@($a)+@($id)}
        }
    }else{$p.normalOrder=@($p.normalOrder|Where-Object {$_ -ne $id})}
    if($state -eq 'vip'){if($p.order -notcontains $id){$p.order=@($p.order)+@($id)}}else{$p.order=@($p.order|Where-Object {$_ -ne $id})}
}
function Move-Vip($p,[int]$index,[int]$delta){
    $target=$index+$delta
    if($index -lt 0 -or $index -ge $p.order.Count -or $target -lt 0 -or $target -ge $p.order.Count){return $false}
    $tmp=$p.order[$target];$p.order[$target]=$p.order[$index];$p.order[$index]=$tmp;return $true
}
function Save-Profile($store,$p,[string]$campaign,[bool]$all){
    if($all){$store.default=Copy-Profile $p;$store.profiles=@{}}
    else{$store.profiles[$campaign]=Copy-Profile $p}
}
function Write-Store($store,[string]$Path){
    $dir=Split-Path $Path -Parent
    if($dir){New-Item -ItemType Directory -Path $dir -Force | Out-Null}
    $temp=$Path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    try{
        [IO.File]::WriteAllText($temp,($store|ConvertTo-Json -Depth 12),(New-Object Text.UTF8Encoding($false)))
        if(Test-Path -LiteralPath $Path){[IO.File]::Replace($temp,$Path,($Path+'.bak'))}else{[IO.File]::Move($temp,$Path)}
    }finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force}}
}

# VMM 0.3 - separate configurable official assets from infrastructure.
function Test-ConfigurableOfficial($m){return $m.id -in 'thiefee.kpf','ttm_hd.kpf','t1rsfx.kpf','t1fixed.kpf'}
function Test-Protected($m){
    if(Test-ConfigurableOfficial $m){return $false}
    return ($m.PSObject.Properties['hidden'] -and $m.hidden)
}
function Complete-NormalOrder($p,$inventory){
    $active=@($p.states.Keys|Where-Object {$p.states[$_] -eq 'normal'})
    $result=@()
    foreach($id in @($p.normalOrder)){if($active -contains $id -and $result -notcontains $id){$result+= $id}}
    $protected=@($inventory.mods|Where-Object {Test-Protected $_}|ForEach-Object {$_.id})
    $official=@($inventory.mods|Where-Object {Test-ConfigurableOfficial $_}|ForEach-Object {$_.id})
    $native=@($inventory.native|ForEach-Object {Convert-NativeModId $_})
    foreach($id in @($native)+@($active|Sort-Object)){
        if($active -contains $id -and $result -notcontains $id -and $official -notcontains $id -and $protected -notcontains $id){$result+= $id}
    }
    foreach($id in @($native)+@($active|Sort-Object)){if($active -contains $id -and $result -notcontains $id){$result+= $id}}
    $p.normalOrder=@($result|Where-Object {$protected -notcontains $_})
}
function Move-Active($p,[string]$id,[int]$delta){
    $key=if($p.states[$id] -eq 'vip'){'order'}else{'normalOrder'}
    $a=@($p[$key]);$i=[array]::IndexOf($a,$id);$j=$i+$delta
    if($i -lt 0 -or $j -lt 0 -or $j -ge $a.Count){return $false}
    $tmp=$a[$j];$a[$j]=$a[$i];$a[$i]=$tmp;$p[$key]=$a;return $true
}

function New-ModList($profile,$inventory,[string]$name){
    $copy=Copy-Profile $profile
    foreach($m in $inventory.mods){
        if(Test-Protected $m){$copy.states.Remove($m.id);$copy.order=@($copy.order|Where-Object {$_ -ne $m.id});$copy.normalOrder=@($copy.normalOrder|Where-Object {$_ -ne $m.id})}
    }
    return @{format='VMM-ModList';version=1;name=$name;profile=$copy}
}
function Read-ModList([string]$path){
    if((Get-Item -LiteralPath $path).Length -gt 2097152){throw 'ModList muito grande.'}
    $raw=Get-Content -LiteralPath $path -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
    if($raw.format -ne 'VMM-ModList' -or $raw.version -ne 1 -or $raw.name -isnot [string]){throw 'Formato ModList invalido.'}
    return @{name=$raw.name;profile=(Convert-Profile $raw.profile)}
}
function Apply-ModList($data,$inventory){
    $p=New-Profile $inventory
    $known=@{}
    foreach($m in $inventory.mods){$known[$m.id]=$m;if(!(Test-Protected $m)){Set-ModState $p $m.id 'off'}}
    $missing=@()
    foreach($id in $data.profile.states.Keys){
        if($known.ContainsKey($id) -and (Test-Protected $known[$id])){continue}
        Set-ModState $p $id $data.profile.states[$id]
        if(!$known.ContainsKey($id) -and $data.profile.states[$id] -ne 'off'){$missing+=$id}
    }
    $p.order=@($data.profile.order|Where-Object {$p.states[$_] -eq 'vip' -and (!$known.ContainsKey($_) -or !(Test-Protected $known[$_]))})
    $p.normalOrder=@($data.profile.normalOrder|Where-Object {$p.states[$_] -eq 'normal' -and (!$known.ContainsKey($_) -or !(Test-Protected $known[$_]))})
    Complete-NormalOrder $p $inventory
    return @{profile=$p;missing=$missing}
}

# An empty local directory is sufficient for the game's -local startup option.
# Do not install runtime files, create menu subdirectories or change the INI.
function Initialize-LocalDirectory([string]$game){
    if(!(Test-Path -LiteralPath (Join-Path $game 'Thief1Remastered.exe') -PathType Leaf)){throw 'Pasta do jogo invalida.'}
    $path=Join-Path $game 'local'
    if(Test-Path -LiteralPath $path -PathType Container){return}
    if(Test-Path -LiteralPath $path){throw 'Cannot create local directory: a file with that name already exists.'}
    [void][IO.Directory]::CreateDirectory($path)
}

function Convert-NativeModId([string]$stem){
    if($stem -match '^workshop:\d+$'){return $stem}
    return ($stem+'.kpf')
}
function Get-NativeModKey([string]$id){
    if($id -match '^workshop:\d+$'){return $id}
    return [IO.Path]::GetFileNameWithoutExtension($id)
}

# Display-only chronological ordering. Creation time is the local file arrival
# timestamp; an NTFS hard link shares the timestamp of its source.
function Sort-ModsByDate($mods,[bool]$newest){
    $mods|Sort-Object -Property @{Expression={if($_.addedUtc){[datetime]$_.addedUtc}else{[datetime]::MinValue}};Descending=$newest},@{Expression={[string]$_.title};Descending=$false},@{Expression={[string]$_.id};Descending=$false}
}