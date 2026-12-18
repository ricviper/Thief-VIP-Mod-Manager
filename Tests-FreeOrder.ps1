$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'Engine.ps1')
. (Join-Path $PSScriptRoot 'ContextEngine.ps1')
$root=Join-Path ([IO.Path]::GetTempPath()) ('vmm-free-order-'+[guid]::NewGuid().ToString('N'));$old=$env:LOCALAPPDATA
try {
 $env:LOCALAPPDATA=Join-Path $root 'appdata';$game=Join-Path $root 'game';[void][IO.Directory]::CreateDirectory($game)
 $cfg=Join-Path $root 'cam_mod.ini';$original='mod_path kpf:/mods/thiefee+kpf:/mods/t1fixed+*kpf:/mods/ttm_hd';[IO.File]::WriteAllText($cfg,$original)
 $mods=@(foreach($id in 'thiefee','t1fixed','ttm_hd','fixture','viptest'){[pscustomobject]@{id=($id+'.kpf');file=($id+'.kpf');title=$id;hidden=($id -in 'thiefee','t1fixed','ttm_hd')}})
 $inv=[pscustomobject]@{mods=$mods;campaigns=@([pscustomobject]@{id='local:test.kpf';source='Local';title='Test';path='test.kpf'});native=@('thiefee','t1fixed');priority=@();config=$cfg}
 $store=New-Store;$store.default=New-OfficialDefault $inv;Set-ModState $store.default 'fixture.kpf' 'normal'
 if(Test-ContextOrderWarning $store.default $inv){throw 'Default incorrectly warned'}
 $store.default.normalOrder=@('thiefee.kpf','fixture.kpf','t1fixed.kpf')
 if(!(Test-ContextOrderWarning $store.default $inv)){throw 'Missing advisory'}
 $p=Resolve-Profile $store $inv 'local:test.kpf';Set-ModState $p 'viptest.kpf' 'vip';$p.normalOrder=@('t1fixed.kpf','thiefee.kpf','fixture.kpf');Save-Profile $store $p 'local:test.kpf' $false
 $plan=Get-ContextPlan $store.default $inv
 if(($plan.active -join '+') -ne 'kpf:/mods/thiefee+kpf:/mods/fixture+kpf:/mods/t1fixed'){throw 'Default order changed'}
 $plan=Get-ContextPlan $p $inv
 if(($plan.active -join '+') -ne 'kpf:/mods/viptest+kpf:/mods/t1fixed+kpf:/mods/thiefee+kpf:/mods/fixture'){throw 'Individual order changed'}
 [void](Install-ContextTest $store $inv $game (Join-Path $PSScriptRoot 'ContextRuntime.lua'))
 $chain=(Read-RawChains $cfg).normal
 if(($chain -join '+') -ne 'kpf:/mods/thiefee+kpf:/mods/fixture+kpf:/mods/t1fixed+*kpf:/mods/viptest+*kpf:/mods/ttm_hd'){throw ('Unexpected initial order '+($chain -join '+'))}
 $plans=Read-AppliedContextPlans $game
 if(($plans['test.kpf'].active -join '+') -ne 'viptest.kpf+t1fixed.kpf+thiefee.kpf+fixture.kpf'){throw 'Individual runtime order lost'}
 $inv.native=@('thiefee','fixture','t1fixed')
 [void](Install-ContextTest $store $inv $game (Join-Path $PSScriptRoot 'ContextRuntime.lua'))
 'PASS default and individual interleaved order, VIP and disabled official preserved, reapply'
 $p.states['t1fixed.kpf']='off';$blocked=$false;try{[void](Get-ContextPlan $p $inv)}catch{$blocked=$true};if(!$blocked){throw 'Official state protection removed'}
 'PASS official state protection unchanged'
 Restore-ContextTest
 if((Read-RawChains $cfg).normal -join '+' -ne 'kpf:/mods/thiefee+kpf:/mods/t1fixed+*kpf:/mods/ttm_hd'){throw 'Restore failed'}
 'PASS original order restored'
}finally{$env:LOCALAPPDATA=$old;Remove-Item -LiteralPath $root -Recurse -Force}