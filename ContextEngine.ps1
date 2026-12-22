. (Join-Path $PSScriptRoot 'VMMiProfileCodec.ps1')
# Exact SHA-256 of both Lua files from the published Brazilian VIP Bridge v1.0 ZIP.
function Test-PublishedBridge([string]$game){
    $lua=Join-Path $game 'local\menu\lua\modscript.lua'
    $shim=Join-Path $game 'local\menu\lua\cdg_bridge.lua'
    return ((Test-Path -LiteralPath $lua -PathType Leaf) -and (Test-Path -LiteralPath $shim -PathType Leaf) -and
        (Get-FileHash -LiteralPath $lua -Algorithm SHA256).Hash -eq 'EA2B33AEAF9387FABF72368FD7940BDE4D38E80FFD0DA4AF526DCE0921F6CE0A' -and
        (Get-FileHash -LiteralPath $shim -Algorithm SHA256).Hash -eq '75108C452A85E3E8A1BB2822C43990DF1BCC22283FA54ED9089C1607E5581C84')
}
# Exact manifest of the MCM menu revision validated alongside VMM in live tests.
# Only these unchanged files are exempted from the foreign-menu guard.
function Test-ValidatedMcmMenuFile([string]$menu,$file){
    $known=@{
        'dialog_mcm_confirm.rml'='542F739365355B02783113C6C4DDF5F4CC6FFED5AA0140FAD3F263FACAEAB12D'
        'main.rml'='D876AA1E1FCD2D421DE96873FF3154FEC4EEA06B2E6F74DD663B2D26353E7840'
        'main_extras.rml'='71AB67EA24C66DCCC991C4562FF95780A80353F91D90DB9B054DCEA1DBB71138'
        'mcm.rml'='30BB9B39C7F38CD1C9E072C345997EA5A99063AA04340A955869391BDEB7356B'
        'lua\campaign.lua'='6210DEB87581F5318BB9846863C7DEF4EFCF1581D9EDE7EE46B12AC36CDAB61A'
        'lua\mcm.lua'='C96B0984C8B9AF91096281FB116E82B0617BC1DB4D682BEB9A37DF138A9402E3'
        'lua\mcm_registry.lua'='D68F84B7ADFD806FB33E4BF30365E355363DBE99A8FD973329F76A45E97F4C51'
        'lua\mcm_store.lua'='F308B56F94DC12EA2864DDE2A6BF0FFC84CFE94EA7F8845C1FB80C6857D22E47'
        'rcss\mcm.rcss'='006801273557F11F221746660CFD3C43D46255324D05D24E4B3118055EEE727E'
    }
    $root=$menu.TrimEnd('\')+'\'
    if(!$file.FullName.StartsWith($root,[StringComparison]::OrdinalIgnoreCase)){return $false}
    $rel=$file.FullName.Substring($root.Length)
    return ($known.ContainsKey($rel) -and (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash -eq $known[$rel])
}
function Test-ContextInstalled($inventory,[string]$game){
    try{
        $sp=Get-ContextStatePath (Get-ContextEdition $inventory)
        if(!(Test-Path -LiteralPath $sp)){return $false}
        $state=Get-Content -LiteralPath $sp -Raw|ConvertFrom-Json
        $lua=Join-Path $game 'local\menu\lua\modscript.lua'
        return ($state.game -eq $game -and $state.config -eq $inventory.config -and $state.standalone -and
            (Test-Path -LiteralPath $lua) -and (Get-FileHash -LiteralPath $lua).Hash -eq $state.runtimeHash)
    }catch{return $false}
}
# Dynamic contextual integration; Steam development validation only.
function Get-ContextEdition($inventory){
    $edition=Meta-Value $inventory 'edition' 'Steam'
    if($edition -notin 'Steam','GOG'){throw 'Invalid edition.'}
    return $edition
}
function Get-ContextStatePath([ValidateSet('Steam','GOG')][string]$Edition='Steam'){
    Join-Path $env:LOCALAPPDATA ('ThiefVIPPriorityManager\context-test-'+$Edition+'.json')
}
function Assert-ContextEditionConfig([string]$Edition,[string]$game,[string]$cfg){
    if(!$cfg -or !(Test-Path -LiteralPath $cfg -PathType Leaf)){throw 'Select the correct cam_mod.ini after launching the game once.'}
    $other=if($Edition -eq 'Steam'){'GOG'}else{'Steam'}
    $otherState=Get-ContextStatePath $other
    if(Test-Path -LiteralPath $otherState){
        $o=Get-Content -LiteralPath $otherState -Raw|ConvertFrom-Json
        if($o.config -ieq $cfg -and (Test-Path -LiteralPath (Join-Path $o.game 'Thief1Remastered.exe'))){
            throw "Shared cam_mod.ini is owned by an active $other VMM installation. Restore that edition first."
        }
    }
    if($Edition -eq 'GOG'){
        if(!(Test-Path -LiteralPath (Join-Path $game 'Thief1Remastered.exe')) -or !@(Get-ChildItem -LiteralPath $game -Filter 'goggame-*.info' -File -ErrorAction SilentlyContinue).Count){throw 'GOG installation not verified. Select the actual GOG game folder.'}
        $shared=Join-Path $env:USERPROFILE 'Saved Games\Nightdive Studios\Thief Remastered\cam_mod.ini'
        if($cfg -ieq $shared){
            $log=Join-Path (Split-Path $cfg -Parent) 'kexengine.log'
            if(!(Test-Path -LiteralPath $log)){throw 'Launch GOG once and close it before applying to the shared config.'}
            $needle=$game.TrimEnd('\')+'\'
            $baseLine=Get-Content -LiteralPath $log -TotalCount 80|Where-Object {$_ -match 'LoadZipFile.*base\.kpf'}|Select-Object -First 1
            if(!$baseLine -or $baseLine.IndexOf($needle,[StringComparison]::OrdinalIgnoreCase) -lt 0){throw 'Shared config was not verified against the last GOG session. Launch GOG and close it.'}
        }
    }
}
function Get-ContextPath($m){
    if($m -and $m.id -match '^workshop:\d+$' -and (Meta-Value $m 'source' '') -eq 'Workshop'){return $m.id}
    if(!$m -or $m.file -notmatch '^[A-Za-z0-9_.-]+\.kpf$' -or $m.file -match '^\.' -or $m.id -ne $m.file.ToLowerInvariant()){throw "Nome de KPF ainda nao suportado: $($m.file)"}
    return ('kpf:/mods/'+[IO.Path]::GetFileNameWithoutExtension($m.file))
}
function Get-ContextManaged($inventory){
    foreach($m in $inventory.mods){
        if((Test-Protected $m) -or (Test-ConfigurableOfficial $m)){continue}
        if($m.id -match '^workshop:\d+$' -and (Meta-Value $m 'source' '') -eq 'Workshop'){$m.id;continue}
        # Reject unsafe filenames when activated; do not register them just for being installed.
        if($m.file -match '^[A-Za-z0-9_.-]+\.kpf$' -and $m.file -notmatch '^\.' -and $m.id -eq $m.file.ToLowerInvariant()){$m.id}
    }
}
function Get-ContextFixed($inventory){
    # Preserve the real enabled official order and the disabled state of optional officials.
    foreach($stem in @($inventory.native)){
        $id=$stem+'.kpf'
        $m=$inventory.mods|Where-Object id -eq $id|Select-Object -First 1
        if($m -and (Test-ConfigurableOfficial $m)){$id}
    }
}
# Advisory only; explicit player order remains authoritative.
function Test-ContextOrderWarning($p,$inventory){
    $official=@(Get-ContextFixed $inventory)
    $seen=$false
    foreach($id in @($p.normalOrder)){
        if($id -in $official){$seen=$true;continue}
        if($seen -and $p.states[$id] -eq 'normal'){return $true}
    }
    return ((@($p.normalOrder|Where-Object {$_ -in $official}) -join '|') -ne ($official -join '|'))
}
function Get-ContextPlan($p,$inventory){
    Complete-NormalOrder $p $inventory
    $managed=@(Get-ContextManaged $inventory)
    $fixed=@(Get-ContextFixed $inventory)
    $byId=@{};foreach($m in $inventory.mods){if($byId.ContainsKey($m.id)){throw "KPF duplicado: $($m.id)"};$byId[$m.id]=$m}
    foreach($id in $p.states.Keys){
        if($p.states[$id] -notin 'off','normal','vip'){throw "Estado invalido: $id"}
        if($p.states[$id] -eq 'off'){continue}

        if(!$byId.ContainsKey($id)){continue} # Saved intent stays; load available mods only.
        if(Test-Protected $byId[$id]){continue}
        if($id -notin $managed -and $id -notin $fixed){throw "Recurso protegido, oficial desativado ou nome nao suportado: $id"}
    }
    foreach($m in $inventory.mods){
        if(Test-ConfigurableOfficial $m){
            $expected=if($m.id -in $fixed){'normal'}else{'off'}
            if($p.states[$m.id] -ne $expected){throw "Mantenha o estado oficial de $($m.file): $expected"}
        }
    }
    $vipIds=@($p.order|Where-Object {$_ -in $managed})
    $activeIds=@($vipIds)+@($p.normalOrder|Where-Object {$_ -in $managed -or $_ -in $fixed})
    if(@($activeIds|Select-Object -Unique).Count -ne $activeIds.Count){throw 'Ordem ativa duplicada.'}
    foreach($id in $managed){
        if($p.states[$id] -in 'normal','vip' -and $id -notin $activeIds){throw "Mod ativo sem ordem: $id"}
        if($p.states[$id] -eq 'vip' -and $id -notin $vipIds){throw "VIP sem ordem: $id"}
    }
    $active=@($activeIds|ForEach-Object {(Get-ContextPath $byId[$_]).ToLowerInvariant()})
    $vip=@($vipIds|ForEach-Object {(Get-ContextPath $byId[$_]).ToLowerInvariant()})
    # Registration + VIP promotion + base resources; conservative combined path limit.
    if(($active.Count+$vip.Count+2) -gt 63){throw 'Limite combinado de 63 caminhos excedido.'}
    Assert-ContextLength (@($vip)+@('./res','kpf:/ubermod')) 'uber_mod_path'
    return @{active=$active;vip=$vip}
}
function Assert-ContextLength($paths,[string]$name){
    $length=[Text.Encoding]::UTF8.GetByteCount((@($paths) -join '+'))
    if($length -gt 255){throw "$name excede 255 bytes ($length). Reduza os mods ativos nos perfis."}
}
function Get-ContextEffectivePlans($store,$inventory){
    if(!$store.default){throw 'Perfil padrao obrigatorio.'}
    Get-ContextPlan (Resolve-Profile $store $inventory '__default__') $inventory
    foreach($c in $inventory.campaigns){
        if($store.profiles.ContainsKey($c.id)){Get-ContextPlan (Resolve-Profile $store $inventory $c.id) $inventory}
    }
}
function Get-ContextRegistered($store,$inventory){
    $used=@{}
    foreach($plan in @(Get-ContextEffectivePlans $store $inventory)){
        foreach($path in $plan.active){$used[(Path-ModId $path)]=$true}
    }
    foreach($id in @(Get-ContextManaged $inventory)){if($used.ContainsKey($id)){$id}}
}
function Lua-Array($items){'{'+(@($items|ForEach-Object {Lua-String $_}) -join ',')+'}'}
function Context-PlanText($p){'{active='+(Lua-Array $p.active)+',vip='+(Lua-Array $p.vip)+'}'}
function Compile-Context($store,$inventory,[string]$template){
    if(!$store.default){throw 'Perfil padrao obrigatorio.'}
    $managed=@(Get-ContextRegistered $store $inventory)
    if(@($managed|Select-Object -Unique).Count -ne $managed.Count){throw 'Inventario duplicado.'}
    $def=Get-ContextPlan (Resolve-Profile $store $inventory '__default__') $inventory
    $lookup=@{};foreach($m in $inventory.mods){$lookup[$m.id]=$m}
    $lines=@('-- Generated VMM 0.3.7B-startup-test Context 07',('local vmm_managed = '+(Lua-Array @($managed|ForEach-Object {(Get-ContextPath $lookup[$_]).ToLowerInvariant()}))),('local vmm_fixed = '+(Lua-Array @((Get-ContextFixed $inventory)|ForEach-Object {(Get-ContextPath $lookup[$_]).ToLowerInvariant()}))),'local vmm_set = {}','for _, id in ipairs(vmm_managed) do vmm_set[id] = true end',('local vmm_default = '+(Context-PlanText $def)),'local vmm_plans = {')
    $keys=@{}
    if((Get-ContextEdition $inventory) -eq 'GOG'){
        $allAliases=@{}
        foreach($c in $inventory.campaigns){
            $a=if($c.source -eq 'Base'){@($c.title)}else{$f=[IO.Path]::GetFileName($c.path);$stem=[IO.Path]::GetFileNameWithoutExtension($f);@($f,('fms/'+$f),$stem,('fms/'+$stem))}
            foreach($alias in $a){if($allAliases.ContainsKey($alias)){throw "Ambiguous GOG campaign alias: $alias"};$allAliases[$alias]=$true}
        }
    }
    foreach($c in $inventory.campaigns){
        if(!$store.profiles.ContainsKey($c.id)){continue}
        $plan=Get-ContextPlan (Resolve-Profile $store $inventory $c.id) $inventory
        $aliases=if($c.source -eq 'Workshop'){@($c.id)}elseif($c.source -eq 'Base'){@($c.title)}else{$f=[IO.Path]::GetFileName($c.path);$a=@($f,('fms/'+$f));if((Get-ContextEdition $inventory) -eq 'GOG'){$stem=[IO.Path]::GetFileNameWithoutExtension($f);$a+=@($stem,('fms/'+$stem))};$a}
        foreach($alias in $aliases){$key=$alias.ToLowerInvariant();if($keys.ContainsKey($key)){throw "Alias duplicado $key"};$keys[$key]=$true;$lines+=('['+(Lua-String $key)+'] = '+(Context-PlanText $plan)+',')}
    }
    $lines+='}'
    # Startup accepts only exact native aliases for discovered campaigns,
    # including campaigns using the default profile.
    $known=@{}
    foreach($c in $inventory.campaigns){
        $aliases=if($c.source -eq 'Workshop'){@($c.id)}elseif($c.source -eq 'Base'){@($c.title)}else{$f=[IO.Path]::GetFileName($c.path);$a=@($f,('fms/'+$f));if((Get-ContextEdition $inventory) -eq 'GOG'){$stem=[IO.Path]::GetFileNameWithoutExtension($f);$a+=@($stem,('fms/'+$stem))};$a}
        foreach($alias in $aliases){$key=$alias.ToLowerInvariant();if($known.ContainsKey($key) -and $known[$key] -ne $c.id){throw "Ambiguous startup campaign alias: $key"};$known[$key]=$c.id}
    }
    $lines+='-- VMM context integration: native operations only, one apply per transition.'
    $lines+='local vmm_known_campaigns = {'
    foreach($key in @($known.Keys|Sort-Object)){$lines+=('['+(Lua-String $key)+'] = true,')}
    $lines+='}'
    return (($lines -join [char]10)+[char]10+(Get-Content -LiteralPath $template -Raw))
}
function Get-ContextPreviousOwned($inventory){
    $sp=Get-ContextStatePath (Get-ContextEdition $inventory)
    if(!(Test-Path -LiteralPath $sp)){return}
    $state=Get-Content -LiteralPath $sp -Raw|ConvertFrom-Json
    if($state.config -ne $inventory.config -or !$state.standalone){return}
    $path=Join-Path $state.game 'local\menu\lua\modscript.lua'
    if(!(Test-Path -LiteralPath $path) -or (Get-FileHash -LiteralPath $path).Hash -ne $state.runtimeHash){return}
    $m=[regex]::Match([IO.File]::ReadAllText($path),'(?m)^local vmm_managed = \{((?:"(?:kpf:/mods/[A-Za-z0-9_.-]+|workshop:\d+)"(?:,"(?:kpf:/mods/[A-Za-z0-9_.-]+|workshop:\d+)")*)?)\}\r?$')
    if(!$m.Success){return}
    foreach($entry in [regex]::Matches($m.Groups[1].Value,'"([^"]+)"')){Path-ModId $entry.Groups[1].Value}
}
function Get-ContextPreserved($inventory,$managed){
    $owned=@(Get-ContextPreviousOwned $inventory)
    $byId=@{};foreach($m in $inventory.mods){$byId[$m.id]=$m}
    $seen=@{}
    foreach($path in (Read-RawChains $inventory.config).normal){
        $id=Path-ModId $path
        if(!$id){throw "Caminho externo: $path"}
        if(!$byId.ContainsKey($id)){
            if($id -in $owned){continue}
            throw "Caminho externo ou KPF ausente: $path"
        }
        if($id -notin $managed){
            if(!(Test-Protected $byId[$id]) -and !(Test-ConfigurableOfficial $byId[$id])){throw "Caminho nao suportado: $path"}
            if($path -notmatch '^\*?(?:kpf:/mods/[A-Za-z0-9_.-]+|workshop:\d+)$' -or $seen.ContainsKey($id)){throw "Caminho nao seguro ou duplicado: $path"}
            $seen[$id]=$true
            $path
        }
    }
}
function Install-ContextTest($store,$inventory,[string]$game,[string]$template){
    if(Get-Process -Name Thief1Remastered -ErrorAction SilentlyContinue){throw 'Feche o jogo.'}
    $edition=Get-ContextEdition $inventory
    Assert-ContextEditionConfig $edition $game $inventory.config
    if(Get-EngineState $edition){throw 'Runtime antigo instalado.'}
    $compiled=Compile-Context $store $inventory $template
    $sp=Get-ContextStatePath $edition
    $lua=Join-Path $game 'local\menu\lua\modscript.lua'
    $shim=Join-Path $game 'local\menu\lua\cdg_bridge.lua'
    $cfg=$inventory.config
    $hadLua=Test-Path -LiteralPath $lua
    $hadShim=Test-Path -LiteralPath $shim
    $current=if($hadLua){[IO.File]::ReadAllText($lua)}else{''}
    $fresh=$false
    $replaceBridge=$false
    if(Test-Path -LiteralPath $sp){
        $state=Get-Content -LiteralPath $sp -Raw|ConvertFrom-Json
        if($state.game -ne $game -or $state.config -ne $cfg -or !$state.standalone){throw 'Installation mismatch.'}
        if(!$hadLua -or (Get-FileHash -LiteralPath $lua).Hash -ne $state.runtimeHash){throw 'External runtime changed.'}
        if($state.shimHash){if(!$hadShim -or (Get-FileHash -LiteralPath $shim).Hash -ne $state.shimHash){throw 'External helper changed.'}}
        elseif($hadShim){throw 'External helper detected.'}
        $backup=$state.backup
    }else{
        $replaceBridge=Test-PublishedBridge $game
        if(!$replaceBridge -and ($hadShim -or ($hadLua -and $current.Trim() -ne '-- Mods can override this file'))){throw 'Existing local mod runtime detected. Unknown runtime will not be overwritten by VMM.'}
        $menu=Join-Path $game 'local\menu'
        if(Test-Path -LiteralPath $menu){
            foreach($f in Get-ChildItem -LiteralPath $menu -Recurse -File){
                if($f.FullName -ieq $lua -or ($replaceBridge -and $f.FullName -ieq $shim)){continue}
                if($f.Extension -in '.lua','.rml','.zip'){
                    if(Test-ValidatedMcmMenuFile $menu $f){continue}
                    throw ('Custom local menu detected: '+$f.FullName.Substring($menu.TrimEnd('\').Length+1)+'. Unknown menu files will not be overwritten by VMM.')
                }
            }
        }
        $fresh=$true
        $backup=Join-Path (Split-Path $sp -Parent) ('backup-context-'+$edition+'-'+[guid]::NewGuid().ToString('N'))
    }
    $prefix=''
    $raw=[IO.File]::ReadAllText($cfg)
    $def=Get-ContextPlan (Resolve-Profile $store $inventory '__default__') $inventory
    $managed=@(Get-ContextManaged $inventory)
    $byId=@{};foreach($m in $inventory.mods){$byId[$m.id]=$m}
    $baseline=Read-RawChains $cfg
    # Never discard an unknown registered path, external VIP resource or protected entry.
    $unmanaged=@(Get-ContextPreserved $inventory $managed)
    foreach($path in $baseline.vip){
        if($path -notin './res','kpf:/ubermod' -and (Path-ModId $path) -notin $managed){throw "Prioridade externa ainda ativa; feche o jogo e revise: $path"}
    }
    # Final registered path count is checked after reducing the union.
    # Register only the union of mods active in at least one saved profile.
    $managed=@(Get-ContextRegistered $store $inventory)
    $ids=@($def.active)+@($managed|ForEach-Object {(Get-ContextPath $byId[$_]).ToLowerInvariant()}|Where-Object {$_ -notin $def.active})
    $fixedIds=@(Get-ContextFixed $inventory)
    $unmanaged=@($unmanaged|Where-Object {(Path-ModId $_) -notin $fixedIds})
    $chain=@(foreach($id in $ids){
        $file=Path-ModId $id
        $native=Get-ContextPath $byId[$file]
        if($id -in $def.active){$native}else{'*'+$native}
    })+@($unmanaged)
    # Check every effective plan against the actual preserved registration count.
    $plans=@($def)
    foreach($c in $inventory.campaigns){if($store.profiles.ContainsKey($c.id)){$plans+=Get-ContextPlan (Resolve-Profile $store $inventory $c.id) $inventory}}
    foreach($plan in $plans){
        if(($chain.Count+$plan.vip.Count+2) -gt 63){throw 'Limite combinado de 63 caminhos excedido.'}
        $normalWorst=@(foreach($id in $managed){
            $path=Get-ContextPath $byId[$id]
            if($path.ToLowerInvariant() -in $plan.active){$path}else{'*'+$path}
        })+@($unmanaged)
        # Old mod_path byte cap removed for game hotfix 1.1.2.
        Assert-ContextLength (@($plan.vip)+@('./res','kpf:/ubermod')) 'uber_mod_path'
    }
        # Old mod_path byte cap removed for game hotfix 1.1.2.
    $next=Set-NormalDeclaration $raw ($chain -join '+')
    $rx=[regex]'(?m)^[ \t]*uber_mod_path[ \t]+[^\r\n]*'
    if($rx.Matches($next).Count -gt 1){throw 'Ambiguous uber_mod_path.'}
    if($rx.Matches($next).Count -eq 1){$next=$rx.Replace($next,'uber_mod_path ./res+kpf:/ubermod',1)}
    else{$next=$next.TrimEnd()+[Environment]::NewLine+'uber_mod_path ./res+kpf:/ubermod'+[Environment]::NewLine}
    if(Get-Process -Name Thief1Remastered -ErrorAction SilentlyContinue){throw 'Jogo aberto.'}
    if($fresh){
        New-Item -ItemType Directory -Path $backup -Force|Out-Null
        Copy-Item -LiteralPath $cfg -Destination (Join-Path $backup 'cam_mod.ini')
        if($hadLua){Copy-Item -LiteralPath $lua -Destination $backup}
        if($replaceBridge){Copy-Item -LiteralPath $shim -Destination $backup}
    }
    $oldState=if(Test-Path -LiteralPath $sp){[IO.File]::ReadAllText($sp)}else{''}
    try{
        New-Item -ItemType Directory -Path (Split-Path $lua -Parent) -Force|Out-Null
        Write-AtomicText $lua ($prefix+$compiled)
        if($replaceBridge){Remove-Item -LiteralPath $shim -Force}
        Write-AtomicText $cfg $next
        $shimHash=if(Test-Path -LiteralPath $shim){(Get-FileHash -LiteralPath $shim).Hash}else{''}
        $state=@{game=$game;config=$cfg;backup=$backup;standalone=$true;runtimeHash=(Get-FileHash -LiteralPath $lua).Hash;shimHash=$shimHash}
        Write-AtomicText $sp ($state|ConvertTo-Json -Depth 4)
    }catch{
        if($hadLua){Write-AtomicText $lua $current}elseif(Test-Path -LiteralPath $lua){Remove-Item -LiteralPath $lua -Force}
        if($replaceBridge -and !(Test-Path -LiteralPath $shim)){Copy-Item -LiteralPath (Join-Path $backup 'cdg_bridge.lua') -Destination $shim}
        Write-AtomicText $cfg $raw
        if($oldState){Write-AtomicText $sp $oldState}elseif(Test-Path -LiteralPath $sp){Remove-Item -LiteralPath $sp -Force}
        throw
    }
    return $state
}
function Restore-ContextTest([ValidateSet('Steam','GOG')][string]$Edition='Steam') {
    if(Get-Process -Name Thief1Remastered -ErrorAction SilentlyContinue){throw 'Feche o jogo.'}
    $sp=Get-ContextStatePath $Edition
    if(!(Test-Path -LiteralPath $sp)){throw 'Teste contextual nao instalado.'}
    $state=Get-Content -LiteralPath $sp -Raw|ConvertFrom-Json
    Assert-ContextEditionConfig $Edition $state.game $state.config
    $lua=Join-Path $state.game 'local\menu\lua\modscript.lua';$shim=Join-Path $state.game 'local\menu\lua\cdg_bridge.lua'
    if(!(Test-Path -LiteralPath $lua) -or (Get-FileHash -LiteralPath $lua).Hash -ne $state.runtimeHash){throw 'External runtime changed; no restore performed.'}
    if($state.shimHash){
        if(!(Test-Path -LiteralPath $shim) -or (Get-FileHash -LiteralPath $shim).Hash -ne $state.shimHash){throw 'External helper changed; no restore performed.'}
    }elseif(Test-Path -LiteralPath $shim){throw 'External helper detected; no restore performed.'}
    $original=Join-Path $state.backup 'cam_mod.ini'
    if(!(Test-Path -LiteralPath $original)){throw 'Original backup unavailable.'}
    $cfg=[IO.File]::ReadAllText($state.config)
    $orig=[IO.File]::ReadAllText($original)
    $rx=[regex]'(?m)^[ \t]*(?:mod_path|uber_mod_path)[ \t]+[^\r\n]*(?:\r?\n|$)'
    $next=$rx.Replace($cfg,'').TrimEnd()+[Environment]::NewLine
    foreach($m in $rx.Matches($orig)){$next+=$m.Value.TrimEnd()+[Environment]::NewLine}
    foreach($pair in @(@($lua,'modscript.lua'),@($shim,'cdg_bridge.lua'))){
        $src=Join-Path $state.backup $pair[1]
        if(Test-Path -LiteralPath $src){Copy-Item -LiteralPath $src -Destination $pair[0] -Force}
        elseif(Test-Path -LiteralPath $pair[0]){Remove-Item -LiteralPath $pair[0] -Force}
    }
    Write-AtomicText $state.config $next
    Move-Item -LiteralPath $sp -Destination ($sp+'.restored-'+[guid]::NewGuid().ToString('N'))
}
# Read the exact published bridge once to seed editable profiles. No writes.
function New-ObservedContextStore($inventory,[string]$game){
    $store=New-Store
    $store.default=New-NativeDefault $inventory
    if(!(Test-PublishedBridge $game)){return $store}
    $associations=@{}
    foreach($c in $inventory.campaigns){
        $suffix=''
        if($c.id -match '^workshop:(\d+)$'){$suffix=$Matches[1]}
        elseif($c.id -match '^local:([A-Za-z0-9_.-]+)\.(zip|kpf)$'){$suffix=$Matches[1].Replace('.','_')}
        if(!$suffix){continue}
        $ids=@(foreach($prefix in 'PTBR-CDG_','CDG_PTBR_'){
            $stem=($prefix+$suffix).ToLowerInvariant()
            if($stem -in $inventory.native -and @($inventory.mods|Where-Object id -eq ($stem+'.kpf')).Count){$stem+'.kpf'}
        })
        if($ids.Count){$associations[$c.id]=$ids}
    }
    # Scope recognized translation associations to the matching campaigns.
    # Other native mods and their order remain as observed.
    foreach($ids in $associations.Values){
        foreach($id in $ids){Set-ModState $store.default $id 'off'}
    }
    Complete-NormalOrder $store.default $inventory
    foreach($campaign in $associations.Keys){
        $ids=@($associations[$campaign])
        $profile=Copy-Profile $store.default
        Set-ModState $profile $ids[0] 'vip'
        # The old bridge promotes the first matching prefix; a legacy duplicate
        # is not promoted. Preserve its native enabled state only in this FM.
        foreach($id in @($ids|Select-Object -Skip 1)){Set-ModState $profile $id 'normal'}
        Complete-NormalOrder $profile $inventory
        $store.profiles[$campaign]=$profile
    }
    return $store
}

# Recover only generated, hash-verified applied plans. Never interpret arbitrary Lua.
function Read-AppliedContextPlans([string]$game){
    $path=Join-Path $game 'local\menu\lua\modscript.lua'
    $lines=Get-Content -LiteralPath $path -Encoding UTF8
    $plans=@{}
    $pattern='^\{active=\{(?<active>(?:"(?:kpf:/mods/[A-Za-z0-9_.-]+|workshop:\d+)"(?:,"(?:kpf:/mods/[A-Za-z0-9_.-]+|workshop:\d+)")*)?)\},vip=\{(?<vip>(?:"(?:kpf:/mods/[A-Za-z0-9_.-]+|workshop:\d+)"(?:,"(?:kpf:/mods/[A-Za-z0-9_.-]+|workshop:\d+)")*)?)\}\}$'
    foreach($line in $lines){
        if($line -eq '-- VMM context integration: native operations only, one apply per transition.'){break}
        $key='';$value=''
        if($line -match '^local vmm_default = (.+)$'){$key='__default__';$value=$Matches[1]}
        elseif($line -match '^\["([^"\\]+)"\] = (.+),$'){$key=$Matches[1];$value=$Matches[2]}
        elseif($line -match '^\['){throw 'Unsupported applied profile alias.'}
        if(!$key){continue}
        if($value -notmatch $pattern -or $plans.ContainsKey($key)){throw 'Invalid applied profile declaration.'}
        $activeText=$Matches['active'];$vipText=$Matches['vip']
        $active=@([regex]::Matches($activeText,'"([^"]+)"')|ForEach-Object {Path-ModId $_.Groups[1].Value})
        $vip=@([regex]::Matches($vipText,'"([^"]+)"')|ForEach-Object {Path-ModId $_.Groups[1].Value})
        $plans[$key]=@{active=$active;vip=$vip}
    }
    if(!$plans.ContainsKey('__default__')){throw 'Applied default profile missing.'}
    return $plans
}
function Get-AppliedModState($plan,[string]$id){
    if($id -in $plan.vip){return 'vip'}
    if($id -in $plan.active){return 'normal'}
    return 'off'
}
function Get-AppliedCampaignAlias($campaign,$plans){
    if($campaign.source -eq 'Workshop'){$aliases=@($campaign.id)}
    elseif($campaign.source -eq 'Base'){$aliases=@($campaign.title)}
    else{$f=[IO.Path]::GetFileName($campaign.path);$stem=[IO.Path]::GetFileNameWithoutExtension($f);$aliases=@($f,('fms/'+$f),$stem,('fms/'+$stem))}
    foreach($a in $aliases){if($plans.ContainsKey($a)){return $a}}
    return '__default__'
}
function Get-LastAppliedContext($inventory,[string]$game){
    # Logs are session-local; reject logs older than the installed runtime or
    # a failed/incomplete transition. A startup alone cannot identify a campaign.
    $log=Join-Path (Split-Path $inventory.config -Parent) 'kexengine.log'
    $lua=Join-Path $game 'local\menu\lua\modscript.lua'
    if(!(Test-Path -LiteralPath $log)){return @{valid=$false;alias=''}}
    if((Get-Item -LiteralPath $log).LastWriteTimeUtc -lt (Get-Item -LiteralPath $lua).LastWriteTimeUtc){return @{valid=$false;alias=''}}
    $installed=$false;$attempt='';$confirmed=''
    foreach($line in Get-Content -LiteralPath $log){
        if($line -match '\[VMM CONTEXT 07\] installed\s*$'){$installed=$true;$attempt='';$confirmed='';continue}
        if(!$installed){continue}
        if($line -match '\[VMM CONTEXT 07\] campaign=(.+) profile=(?:individual|default)\s*$'){$attempt=$Matches[1];$confirmed='';continue}
        if($line -match '\[VMM CONTEXT 07\] VIP (.+?) (?:(?:kpf:/mods/[A-Za-z0-9_.-]+|workshop:\d+)\+)*\./res\+kpf:/ubermod\s*$'){
            if($Matches[1] -eq $attempt){$confirmed=$attempt}
            continue
        }
        if($line -match '\[VMM CONTEXT 07\] (?:ERROR|VIP ERROR|STARTUP ERROR) '){$confirmed='';return @{valid=$false;alias=''}}
    }
    return @{valid=$installed;alias=$confirmed}
}
function Merge-NativeContextChanges($store,$inventory,[string]$game){
    $result=@{count=0;skipped=0;changed=@()}
    if(!$store.default -or !(Test-ContextInstalled $inventory $game)){return $result}
    if(Get-Process -Name Thief1Remastered -ErrorAction SilentlyContinue){return $result}
    $session=Get-LastAppliedContext $inventory $game
    if(!$session.valid){return $result}
    $plans=Read-AppliedContextPlans $game
    $active=@($inventory.native|ForEach-Object {Convert-NativeModId $_})
    $byId=@{};foreach($m in $inventory.mods){$byId[$m.id]=$m}
    $targets=@(@{id='__default__';profile=$store.default;alias='__default__'})
    foreach($c in $inventory.campaigns){
        if($store.profiles.ContainsKey($c.id)){$targets+=@{id=$c.id;profile=$store.profiles[$c.id];alias=(Get-AppliedCampaignAlias $c $plans)}}
    }
    foreach($id in @(Get-ContextManaged $inventory)){
        $actual=if($id -in $active){'normal'}else{'off'}
        $states=@($plans.Values|ForEach-Object {Get-AppliedModState $_ $id}|Select-Object -Unique)
        $activeStates=@($states|ForEach-Object {$_ -ne 'off'}|Select-Object -Unique)
        # Common ON/OFF across all applied campaigns: a native toggle is global.
        if($activeStates.Count -eq 1){
            if(($actual -ne 'off') -eq [bool]$activeStates[0]){continue}
            foreach($target in $targets){
                $expected=Get-AppliedModState $plans[$target.alias] $id
                $saved=if($target.profile.states.ContainsKey($id)){$target.profile.states[$id]}else{'off'}
                # Three-way merge: never clobber a separate edit in the VMM.
                if($saved -ne $expected){continue}
                Set-ModState $target.profile $id $actual
                Complete-NormalOrder $target.profile $inventory
                $result.count++
                if($id -notin $result.changed){$result.changed+= $id}
            }
            continue
        }
        # Context-dependent mod: only import into a proven last selected campaign.
        if(!$session.alias){$result.skipped++;continue}
        $context=@($inventory.campaigns|Where-Object {
            if($_.source -eq 'Workshop'){$_.id -eq $session.alias}
            elseif($_.source -eq 'Base'){$_.title -eq $session.alias}
            else{$f=[IO.Path]::GetFileName($_.path);$session.alias -in $f,('fms/'+$f)}
        })
        if($context.Count -ne 1){$result.skipped++;continue}
        $c=$context[0];$alias=Get-AppliedCampaignAlias $c $plans
        $expected=Get-AppliedModState $plans[$alias] $id
        if(($actual -ne 'off') -eq ($expected -ne 'off')){continue}
        $profile=Resolve-Profile $store $inventory $c.id
        if($profile.states[$id] -ne $expected){continue}
        Set-ModState $profile $id $actual
        Complete-NormalOrder $profile $inventory
        $store.profiles[$c.id]=$profile
        $result.count++
        if($id -notin $result.changed){$result.changed+=$id}
    }
    return $result
}

# VMMi is authoritative while its integrated runtime owns campaign loading.
function Test-VMMiOwner([string]$game){
    $path=Join-Path $game 'local\menu\lua\modscript.lua'
    $core=Join-Path $game 'local\menu\lua\vmm_core.lua'
    return ((Test-Path -LiteralPath $core -PathType Leaf) -and (Test-Path -LiteralPath $path -PathType Leaf) -and ([IO.File]::ReadAllText($path) -match '^-- VMMi: desktop runtime migrated; VMMi owns campaign loading\.'))
}
function Convert-VMMiToken([string]$token){
    if($token -cnotmatch '^[mwx][A-Za-z0-9_.%-]+$' -or $token -match '%(?![0-9A-F]{2})'){throw 'Invalid VMMi identifier.'}
    $tag=$token.Substring(0,1)
    $value=[Uri]::UnescapeDataString($token.Substring(1))
    if(!$value -or $value -match '[\x00-\x1f\x7f]'){throw 'Invalid VMMi identifier.'}
    switch -CaseSensitive ($tag){
        'm' {return 'kpf:/mods/'+$value}
        'w' {if($value -notmatch '^\d+$'){throw 'Invalid Workshop identifier.'};return 'workshop:'+$value}
        'x' {return $value}
    }
}
function Read-VMMiStore($inventory,[string]$game){
    if(!(Test-VMMiOwner $game)){return $null}
    if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Close Thief before reading integrated profiles.'}
    $cfg=Join-Path (Split-Path $inventory.config -Parent) 'kexengine.cfg'
    $raw=[IO.File]::ReadAllText($cfg)
    $match=[regex]::Matches($raw,'(?m)^[ \t]*seta?[ \t]+g_region[ \t]+"(MCM1\|[^"\r\n]*)"[ \t]*\r?$')
    if($match.Count -ne 1){throw 'VMMi archived configuration unavailable.'}
    $values=[regex]::Matches($match[0].Groups[1].Value,'(?:\||;)vmm_profiles_v1=([^;]+)')
    if($values.Count -ne 1){throw 'VMMi profile data unavailable.'}
    $payload=$values[0].Groups[1].Value
    if($payload.Length -gt 960){throw 'Shared profile payload exceeds capacity.'};$expanded=Expand-VMMiPayload $payload
    $candidate=New-Store
    $base=New-OfficialDefault $inventory
    $known=@{};foreach($m in $inventory.mods){$known[$m.id]=$m}
    $seen=@{};$missing=@();$unmapped=@()
    $parts=$expanded.Split('@')
    for($i=1;$i -lt $parts.Count-1;$i++){
        $pair=$parts[$i].Split('!')
        if($pair.Count -ne 2){throw 'Invalid VMMi profile.'}
        $alias=Convert-VMMiToken $pair[0]
        $key=$alias
        if($alias -ne '__default__'){
            $matches=@($inventory.campaigns|Where-Object{
                if($_.source -eq 'Workshop'){$_.id -eq $alias}
                elseif($_.source -eq 'Base'){$_.title -eq $alias}
                else{[IO.Path]::GetFileName($_.path) -eq ($alias -replace '^fms/','')}
            })
            if($matches.Count -gt 1){throw "Ambiguous VMMi campaign: $alias"}
            if($matches.Count -eq 1){$key=$matches[0].id}else{$unmapped+=$alias;continue}
        }
        if($seen.ContainsKey($key)){throw "Duplicate VMMi campaign: $key"}
        $seen[$key]=$true
        $profile=Copy-Profile $base
        $vip=@();$normal=@();$used=@{}
        if($pair[1]){
            foreach($token in $pair[1].Split(',')){
                if($token -cnotmatch '^[nv][mwx].+$'){throw 'Invalid VMMi mod state.'}
                $id=Path-ModId (Convert-VMMiToken $token.Substring(1))
                if(!$id -or $used.ContainsKey($id)){throw 'Invalid or duplicate VMMi mod.'}
                $used[$id]=$true
                if(!$known.ContainsKey($id)){$missing+=$id}
                elseif((Test-Protected $known[$id]) -or (Test-ConfigurableOfficial $known[$id])){continue}
                if($token[0] -ceq 'v'){$profile.states[$id]='vip';$vip+=$id}
                else{$profile.states[$id]='normal';$normal+=$id}
            }
        }
        $profile.order=$vip
        $profile.normalOrder=@($normal)+@($base.normalOrder|Where-Object {$_ -notin $normal -and $_ -notin $vip})
        Complete-NormalOrder $profile $inventory
        if($key -eq '__default__'){$candidate.default=$profile}else{$candidate.profiles[$key]=$profile}
    }
    if(!$candidate.default){$candidate.default=Copy-Profile $base}
    return @{store=$candidate;missing=@($missing|Select-Object -Unique);unmapped=@($unmapped|Select-Object -Unique);count=$seen.Count;payload=$payload;metadataBytes=[Text.Encoding]::UTF8.GetByteCount($match[0].Groups[1].Value)}
}

function Pack-VMMiId([string]$id){
    $tag='x';$value=$id
    if($id -cmatch '^kpf:/mods/(.+)$'){$tag='m';$value=$Matches[1]}
    elseif($id -cmatch '^workshop:(\d+)$'){$tag='w';$value=$Matches[1]}
    if(!$value -or $value -match '[\x00-\x1f\x7f]' -or [Text.Encoding]::UTF8.GetByteCount($id) -gt 512){throw 'Invalid VMMi identifier.'}
    $encoded=-join @([Text.Encoding]::UTF8.GetBytes($value)|ForEach-Object{if([string][char]$_ -cmatch '^[A-Za-z0-9_.-]$'){[string][char]$_}else{'%{0:X2}' -f $_}})
    return $tag+$encoded
}
function Get-VMMiAlias($inventory,[string]$key){
    if($key -eq '__default__'){return $key}
    $c=@($inventory.campaigns|Where-Object id -eq $key)
    if($c.Count -ne 1){throw "Unknown campaign: $key"}
    if($c[0].source -eq 'Workshop'){return $c[0].id}
    if($c[0].source -eq 'Base'){return $c[0].title}
    return [IO.Path]::GetFileName($c[0].path)
}
function Get-VMMiPlanTokens($profile,$inventory){
    # Validate the effective loadable subset; serialize the original intent.
    [void](Get-ContextPlan (Copy-Profile $profile) $inventory)
    $p=Copy-Profile $profile
    Complete-NormalOrder $p $inventory
    $byId=@{};foreach($m in $inventory.mods){$byId[$m.id]=$m}
    $official=@('thiefee.kpf','t1rsfx.kpf','t1fixed.kpf','ttm_hd.kpf')
    foreach($id in @($p.order)+@($p.normalOrder)){
        if($id -in $official -or $p.states[$id] -notin 'normal','vip'){continue}
        if($byId.ContainsKey($id)){
            if(Test-Protected $byId[$id]){continue}
            $path=(Get-ContextPath $byId[$id]).ToLowerInvariant()
        }elseif($id -match '^workshop:\d+$'){$path=$id.ToLowerInvariant()}
        elseif($id -match '^[^\\/:*?"<>|+\x00-\x1f]+\.kpf$'){$path='kpf:/mods/'+[IO.Path]::GetFileNameWithoutExtension($id).ToLowerInvariant()}
        else{throw "Invalid saved mod ID: $id"}
        $flag=if($p.states[$id] -eq 'vip'){'v'}else{'n'}
        $flag+(Pack-VMMiId $path)
    }
}
# Filter only known installed community mods. Unknown external paths and
# protected/official resources retain their exact spelling and state.
function Get-VMMiGlobalKeep([string]$payload){
    $keep=@{}
    foreach($part in (Expand-VMMiPayload $payload).Split('@')){
        if($part -notmatch '^([^!]+)!(.*)$'){continue}
        $tokens=$Matches[2]
        if($tokens){foreach($token in $tokens.Split(',')){
            if($token -cnotmatch '^[nv][mwx].+$'){throw 'Invalid global profile token.'}
            $id=Path-ModId (Convert-VMMiToken $token.Substring(1))
            if(!$id){throw 'Invalid global profile identifier.'}
            $keep[$id]=$true
        }}
    }
    return $keep
}
function Remove-VMMiInactivePaths([string]$raw,$managed,$keep){
    $rx=[regex]'(?m)^(?<prefix>[ \t]*(?:mod_path|uber_mod_path)[ \t]+)(?<chain>[^\r\n]*)(?<end>\r?)$'
    $seen=@{}
    foreach($m in $rx.Matches($raw)){
        $name=$m.Groups['prefix'].Value.Trim().ToLowerInvariant()
        if($seen.ContainsKey($name)){throw "Ambiguous $name; no cleanup performed."}
        $seen[$name]=$true
    }
    $next=$rx.Replace($raw,[Text.RegularExpressions.MatchEvaluator]{
        param($m)
        $parts=@(foreach($part in $m.Groups['chain'].Value.Split('+')){
            $id=Path-ModId $part.Trim()
            if($id -and $managed.ContainsKey($id) -and !$keep.ContainsKey($id)){continue}
            $part
        })
        if(!$parts.Count){return $m.Groups['end'].Value}
        return $m.Groups['prefix'].Value+($parts -join '+')+$m.Groups['end'].Value
    })
    return $next
}
function Get-VMMiGlobalCleanup($inventory,[string]$payload){
    Get-GlobalPathCleanup $inventory (Get-VMMiGlobalKeep $payload)
}
function Get-GlobalPathCleanup($inventory,$keep){
    $managed=@{}
    foreach($id in @(Get-ContextManaged $inventory)){$managed[$id]=$true}
    $known=@{};foreach($m in $inventory.mods){$known[$m.id]=$true}
    $effective=@{};foreach($id in $keep.Keys){if($known.ContainsKey($id)){$effective[$id]=$true}}
    foreach($path in @($inventory.config,(Join-Path (Split-Path $inventory.config -Parent) 'cam_user.cfg'))|Select-Object -Unique){
        if(!(Test-Path -LiteralPath $path -PathType Leaf)){continue}
        $raw=[IO.File]::ReadAllText($path)
        # Recognizable missing local mod paths cannot load; preserve official IDs.
        $eligible=@{};foreach($id in $managed.Keys){$eligible[$id]=$true}
        foreach($line in [regex]::Matches($raw,'(?m)^[ \t]*(?:mod_path|uber_mod_path)[ \t]+([^\r\n]*)')){
            foreach($part in $line.Groups[1].Value.Split('+')){
                $id=Path-ModId $part.Trim()
                if($id -match '\.kpf$' -and !$known.ContainsKey($id) -and $id -notin 'thiefee.kpf','ttm_hd.kpf','t1rsfx.kpf','t1fixed.kpf'){$eligible[$id]=$true}
            }
        }
        $next=Remove-VMMiInactivePaths $raw $eligible $effective
        if($next -cne $raw){@{path=$path;old=$raw;next=$next}}
    }
}
# Manual maintenance and legacy-mode cleanup use exactly the same filter.
function Invoke-GlobalPathCleanup($inventory,$keep){
    if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Close Thief before optimizing load paths.'}
    $changes=@(Get-GlobalPathCleanup $inventory $keep)
    if(!$changes.Count){return @{files=0;removed=0}}
    $root=Join-Path $env:LOCALAPPDATA ('ThiefVIPPriorityManager\path-cleanup-backups\'+(Get-Date -Format yyyyMMdd-HHmmssfff)+'-'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($root)
    $done=@();$removed=0
    foreach($entry in $changes){
        $entry.backup=Join-Path $root ([IO.Path]::GetFileName($entry.path))
        Copy-Item -LiteralPath $entry.path -Destination $entry.backup
        if((Get-FileHash -LiteralPath $entry.path).Hash -ne (Get-FileHash -LiteralPath $entry.backup).Hash){throw 'Path cleanup backup verification failed.'}
    }
    try{
        foreach($entry in $changes){
            if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Thief started during cleanup.'}
            if([IO.File]::ReadAllText($entry.path) -cne $entry.old){throw 'Configuration changed during cleanup.'}
            $done+=$entry
            Write-AtomicText $entry.path $entry.next
            if([IO.File]::ReadAllText($entry.path) -cne $entry.next){throw 'Path cleanup verification failed.'}
            $rx='(?m)^[ \t]*(?:mod_path|uber_mod_path)[ \t]+([^\r\n]*)'
            foreach($match in [regex]::Matches($entry.old,$rx)){$removed+=$match.Groups[1].Value.Split('+').Count}
            foreach($match in [regex]::Matches($entry.next,$rx)){$removed-=$match.Groups[1].Value.Split('+').Count}
        }
    }catch{foreach($entry in $done){Copy-Item -LiteralPath $entry.backup -Destination $entry.path -Force};throw}
    return @{files=$changes.Count;removed=$removed;backup=$root}
}
function Get-DesktopGlobalKeep($store,$inventory){
    $keep=@{}
    foreach($id in @(Get-ContextRegistered $store $inventory)){$keep[$id]=$true}
    return $keep
}
function Write-VMMiStore($store,$inventory,[string]$game,[string]$expectedPayload){
    if(!(Test-VMMiOwner $game)){throw 'Integrated runtime ownership changed.'}
    if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Close Thief before applying shared profiles.'}
    $cfg=Join-Path (Split-Path $inventory.config -Parent) 'kexengine.cfg'
    $raw=[IO.File]::ReadAllText($cfg)
    $live=Read-VMMiStore $inventory $game
    if(!$live -or $live.payload -cne $expectedPayload){throw 'VMMi profiles changed. Refresh the Desktop before applying.'}
    # Missing inventory entries do not invalidate the saved profile.
    $oldParts=@{}
    foreach($part in (Expand-VMMiPayload $live.payload).Split('@')){if($part -match '^([^!]+)!(.*)$'){$oldParts[(Convert-VMMiToken $Matches[1])]=@{packed=$Matches[1];mods=$Matches[2]}}}
    $entries=@{}
    foreach($alias in @($live.unmapped)){
        $part=$oldParts[$alias]
        if($part){$entries[$alias]=$part.packed+'!'+$part.mods}
    }
    $profiles=@{'__default__'=$store.default}
    foreach($key in $store.profiles.Keys){$profiles[$key]=$store.profiles[$key]}
    foreach($key in $profiles.Keys){
        $alias=Get-VMMiAlias $inventory $key
        $tokens=@(Get-VMMiPlanTokens $profiles[$key] $inventory)
        $previous=if($key -eq '__default__'){$live.store.default}else{$live.store.profiles[$key]}
        # Preserve exact mixed normal/VIP ordering for untouched profiles.
        $part=$null
        if($oldParts.ContainsKey($alias)){$part=$oldParts[$alias]}
        elseif($alias -ne '__default__' -and $oldParts.ContainsKey('fms/'+$alias)){$part=$oldParts['fms/'+$alias]}
        if($part -and $previous){
            $before=@(Get-VMMiPlanTokens $previous $inventory)
            if(($before -join ',') -ceq ($tokens -join ',')){
                $originalAlias=Convert-VMMiToken $part.packed
                $entries[$originalAlias]=$part.packed+'!'+$part.mods
                continue
            }
        }
        $entries[$alias]=(Pack-VMMiId $alias)+'!'+($tokens -join ',')
    }
    $keys=[string[]]@($entries.Keys);[Array]::Sort($keys,[StringComparer]::Ordinal)
    $payload=Compress-VMMiPayload ((@('V1')+@(foreach($key in $keys){$entries[$key]})+@('END')) -join '@')
    $rx=[regex]'(?m)^[ \t]*seta?[ \t]+g_region[ \t]+"(MCM1\|[^"\r\n]*)"[ \t]*\r?$'
    $matches=$rx.Matches($raw)
    if($matches.Count -ne 1){throw 'Ambiguous archived VMMi configuration.'}
    $old=$matches[0].Groups[1].Value
    $keyRx=[regex]'(?<prefix>\||;)vmm_profiles_v1=[^;]+'
    if($keyRx.Matches($old).Count -ne 1){throw 'Ambiguous VMMi metadata.'}
    $new=$keyRx.Replace($old,[Text.RegularExpressions.MatchEvaluator]{param($m)$m.Groups['prefix'].Value+'vmm_profiles_v1='+$payload},1)
    if([Text.Encoding]::UTF8.GetByteCount($new) -gt 960){throw 'Shared profile storage exceeds 960 bytes. No data changed.'}
    $next=$raw.Substring(0,$matches[0].Groups[1].Index)+$new+$raw.Substring($matches[0].Groups[1].Index+$old.Length)
    $cleanup=@(Get-VMMiGlobalCleanup $inventory $payload)
    if($next -ceq $raw -and !$cleanup.Count){return $live}
    if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Thief is running.'}
    if([IO.File]::ReadAllText($cfg) -cne $raw){throw 'Configuration changed during write. Refresh first.'}
    $backup=$cfg+'.vmmi-desktop-'+(Get-Date -Format yyyyMMdd-HHmmssfff)+'.bak'
    Copy-Item -LiteralPath $cfg -Destination $backup
    $touched=@()
    foreach($entry in $cleanup){
        $entry.backup=$entry.path+'.vmmi-cleanup-'+[guid]::NewGuid().ToString('N')+'.bak'
        Copy-Item -LiteralPath $entry.path -Destination $entry.backup
    }
    try{
        if($next -cne $raw){Write-AtomicText $cfg $next}
        foreach($entry in $cleanup){
            if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw 'Thief started during global cleanup.'}
            if([IO.File]::ReadAllText($entry.path) -cne $entry.old){throw 'Mod paths changed during global cleanup.'}
            $touched+=$entry
            Write-AtomicText $entry.path $entry.next
            if([IO.File]::ReadAllText($entry.path) -cne $entry.next){throw 'Global cleanup readback failed.'}
        }
        $verified=Read-VMMiStore $inventory $game
        if($verified.payload -cne $payload -or [IO.File]::ReadAllText($cfg) -cne $next){throw 'Shared profile readback failed.'}
        return $verified
    }catch{
        foreach($entry in $touched){Copy-Item -LiteralPath $entry.backup -Destination $entry.path -Force}
        Copy-Item -LiteralPath $backup -Destination $cfg -Force
        throw
    }
}
