# Dynamic contextual integration; Steam development validation only.
function Get-ContextStatePath {Join-Path $env:LOCALAPPDATA 'ThiefVIPPriorityManager\context-test-Steam.json'}
function Get-ContextPath($m){
    if(!$m -or $m.file -notmatch '^[A-Za-z0-9_.-]+\.kpf$' -or $m.file -match '^\.' -or $m.id -ne $m.file.ToLowerInvariant()){throw "Nome de KPF ainda nao suportado: $($m.file)"}
    return ('kpf:/mods/'+[IO.Path]::GetFileNameWithoutExtension($m.file))
}
function Get-ContextManaged($inventory){
    foreach($m in $inventory.mods){
        if((Test-Protected $m) -or (Test-ConfigurableOfficial $m)){continue}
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
function Get-ContextPlan($p,$inventory){
    Complete-NormalOrder $p $inventory
    $managed=@(Get-ContextManaged $inventory)
    $fixed=@(Get-ContextFixed $inventory)
    $byId=@{};foreach($m in $inventory.mods){if($byId.ContainsKey($m.id)){throw "KPF duplicado: $($m.id)"};$byId[$m.id]=$m}
    foreach($id in $p.states.Keys){
        if($p.states[$id] -notin 'off','normal','vip'){throw "Estado invalido: $id"}
        if($p.states[$id] -eq 'off'){continue}
        if(!$byId.ContainsKey($id)){throw "Mod ativo ausente: $id"}
        if(Test-Protected $byId[$id]){continue}
        if($id -notin $managed -and $id -notin $fixed){throw "Recurso protegido, oficial desativado ou nome nao suportado: $id"}
    }
    foreach($m in $inventory.mods){
        if(Test-ConfigurableOfficial $m){
            $expected=if($m.id -in $fixed){'normal'}else{'off'}
            if($p.states[$m.id] -ne $expected){throw "Mantenha o estado oficial de $($m.file): $expected"}
        }
    }
    $seenOfficial=$false
    foreach($id in $p.normalOrder){
        if($id -in $fixed){$seenOfficial=$true}
        elseif($id -in $managed -and $seenOfficial){throw 'Os oficiais devem permanecer abaixo dos mods comunitarios nesta etapa.'}
    }
    if((@($p.normalOrder|Where-Object {$_ -in $fixed}) -join '|') -ne ($fixed -join '|')){throw 'Ordem oficial fixa nesta etapa.'}
    $vipIds=@($p.order|Where-Object {$_ -in $managed})
    $activeIds=@($vipIds)+@($p.normalOrder|Where-Object {$_ -in $managed})
    if(@($activeIds|Select-Object -Unique).Count -ne $activeIds.Count){throw 'Ordem ativa duplicada.'}
    foreach($id in $managed){
        if($p.states[$id] -in 'normal','vip' -and $id -notin $activeIds){throw "Mod ativo sem ordem: $id"}
        if($p.states[$id] -eq 'vip' -and $id -notin $vipIds){throw "VIP sem ordem: $id"}
    }
    $active=@($activeIds|ForEach-Object {(Get-ContextPath $byId[$_]).ToLowerInvariant()})
    $vip=@($vipIds|ForEach-Object {(Get-ContextPath $byId[$_]).ToLowerInvariant()})
    # Registration + VIP promotion + base resources; conservative combined path limit.
    if(($active.Count+$fixed.Count+$vip.Count+2) -gt 63){throw 'Limite combinado de 63 caminhos excedido.'}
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
    $lines=@('-- Generated VMM TVMM 0.3.5-beta Context 07',('local vmm_managed = '+(Lua-Array @($managed|ForEach-Object {'kpf:/mods/'+[IO.Path]::GetFileNameWithoutExtension($_)}))),'local vmm_set = {}','for _, id in ipairs(vmm_managed) do vmm_set[id] = true end',('local vmm_default = '+(Context-PlanText $def)),'local vmm_plans = {')
    $keys=@{}
    foreach($c in $inventory.campaigns){
        if(!$store.profiles.ContainsKey($c.id)){continue}
        $plan=Get-ContextPlan (Resolve-Profile $store $inventory $c.id) $inventory
        $aliases=if($c.source -eq 'Workshop'){@($c.id)}elseif($c.source -eq 'Base'){@($c.title)}else{$f=[IO.Path]::GetFileName($c.path);@($f,('fms/'+$f))}
        foreach($alias in $aliases){$key=$alias.ToLowerInvariant();if($keys.ContainsKey($key)){throw "Alias duplicado $key"};$keys[$key]=$true;$lines+=('['+(Lua-String $key)+'] = '+(Context-PlanText $plan)+',')}
    }
    $lines+='}'
    return (($lines -join [char]10)+[char]10+(Get-Content -LiteralPath $template -Raw))
}
function Get-ContextPreviousOwned($inventory){
    $sp=Get-ContextStatePath
    if(!(Test-Path -LiteralPath $sp)){return}
    $state=Get-Content -LiteralPath $sp -Raw|ConvertFrom-Json
    if($state.config -ne $inventory.config -or !$state.standalone){return}
    $path=Join-Path $state.game 'local\menu\lua\modscript.lua'
    if(!(Test-Path -LiteralPath $path) -or (Get-FileHash -LiteralPath $path).Hash -ne $state.runtimeHash){return}
    $m=[regex]::Match([IO.File]::ReadAllText($path),'(?m)^local vmm_managed = \{((?:"kpf:/mods/[A-Za-z0-9_.-]+"(?:,"kpf:/mods/[A-Za-z0-9_.-]+")*)?)\}\r?$')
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
            if($path -notmatch '^\*?kpf:/mods/[A-Za-z0-9_.-]+$' -or $seen.ContainsKey($id)){throw "Caminho nao seguro ou duplicado: $path"}
            $seen[$id]=$true
            $path
        }
    }
}
function Install-ContextTest($store,$inventory,[string]$game,[string]$template){
    if(Get-Process -Name Thief1Remastered -ErrorAction SilentlyContinue){throw 'Feche o jogo.'}
    if(Get-EngineState Steam){throw 'Runtime antigo instalado.'}
    $compiled=Compile-Context $store $inventory $template
    $sp=Get-ContextStatePath
    $lua=Join-Path $game 'local\menu\lua\modscript.lua'
    $shim=Join-Path $game 'local\menu\lua\cdg_bridge.lua'
    $cfg=$inventory.config
    $hadLua=Test-Path -LiteralPath $lua
    $hadShim=Test-Path -LiteralPath $shim
    $current=if($hadLua){[IO.File]::ReadAllText($lua)}else{''}
    $fresh=$false
    if(Test-Path -LiteralPath $sp){
        $state=Get-Content -LiteralPath $sp -Raw|ConvertFrom-Json
        if($state.game -ne $game -or $state.config -ne $cfg -or !$state.standalone){throw 'Installation mismatch.'}
        if(!$hadLua -or (Get-FileHash -LiteralPath $lua).Hash -ne $state.runtimeHash){throw 'External runtime changed.'}
        if($state.shimHash){if(!$hadShim -or (Get-FileHash -LiteralPath $shim).Hash -ne $state.shimHash){throw 'External helper changed.'}}
        elseif($hadShim){throw 'External helper detected.'}
        $backup=$state.backup
    }else{
        if($hadShim -or ($hadLua -and $current.Trim() -ne '-- Mods can override this file')){throw 'Existing local mod runtime detected. Restore original menu scripts before applying TVMM.'}
        $menu=Join-Path $game 'local\menu'
        if(Test-Path -LiteralPath $menu){
            foreach($f in Get-ChildItem -LiteralPath $menu -Recurse -File){
                if($f.FullName -ieq $lua){continue}
                if($f.Extension -in '.lua','.rml','.zip'){throw 'Custom local menu detected. Use a clean installation for this beta.'}
            }
        }
        $fresh=$true
        $backup=Join-Path (Split-Path $sp -Parent) ('backup-context-Steam-'+[guid]::NewGuid().ToString('N'))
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
        if($path -notin './res','kpf:/ubermod'){throw "Prioridade externa ainda ativa; feche o jogo e revise: $path"}
    }
    # Final registered path count is checked after reducing the union.
    # Register only the union of mods active in at least one saved profile.
    $managed=@(Get-ContextRegistered $store $inventory)
    $ids=@($def.active)+@($managed|ForEach-Object {(Get-ContextPath $byId[$_]).ToLowerInvariant()}|Where-Object {$_ -notin $def.active})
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
        Assert-ContextLength $normalWorst 'mod_path'
        Assert-ContextLength (@($plan.vip)+@('./res','kpf:/ubermod')) 'uber_mod_path'
    }
    Assert-ContextLength $chain 'mod_path'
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
    }
    $oldState=if(Test-Path -LiteralPath $sp){[IO.File]::ReadAllText($sp)}else{''}
    try{
        New-Item -ItemType Directory -Path (Split-Path $lua -Parent) -Force|Out-Null
        Write-AtomicText $lua ($prefix+$compiled)
        Write-AtomicText $cfg $next
        $shimHash=if($hadShim){(Get-FileHash -LiteralPath $shim).Hash}else{''}
        $state=@{game=$game;config=$cfg;backup=$backup;standalone=$true;runtimeHash=(Get-FileHash -LiteralPath $lua).Hash;shimHash=$shimHash}
        Write-AtomicText $sp ($state|ConvertTo-Json -Depth 4)
    }catch{
        if($hadLua){Write-AtomicText $lua $current}elseif(Test-Path -LiteralPath $lua){Remove-Item -LiteralPath $lua -Force}
        Write-AtomicText $cfg $raw
        if($oldState){Write-AtomicText $sp $oldState}elseif(Test-Path -LiteralPath $sp){Remove-Item -LiteralPath $sp -Force}
        throw
    }
    return $state
}
function Restore-ContextTest {
    if(Get-Process -Name Thief1Remastered -ErrorAction SilentlyContinue){throw 'Feche o jogo.'}
    $sp=Get-ContextStatePath
    if(!(Test-Path -LiteralPath $sp)){throw 'Teste contextual nao instalado.'}
    $state=Get-Content -LiteralPath $sp -Raw|ConvertFrom-Json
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