$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'Engine.ps1')
. (Join-Path $PSScriptRoot 'ContextEngine.ps1')
$root=Join-Path ([IO.Path]::GetTempPath()) ('VMM-longpath-'+[guid]::NewGuid().ToString('N'))
$old=$env:LOCALAPPDATA
try{
 $env:LOCALAPPDATA=Join-Path $root 'appdata'
 $game=Join-Path $root 'game'; [void](New-Item -ItemType Directory -Path $game -Force)
 $cfg=Join-Path $root 'cam_mod.ini'
 [IO.File]::WriteAllText($cfg,"mod_path kpf:/mods/thiefee"+[Environment]::NewLine)
 $mods=@([pscustomobject]@{id='thiefee.kpf';file='thiefee.kpf';title='Official';hidden=$true})
 $mods+=@(1..10|ForEach-Object {$id=('community_long_mod_fixture_{0:00}.kpf' -f $_);[pscustomobject]@{id=$id;file=$id;title=$id;hidden=$false}})
 $inv=[pscustomobject]@{mods=$mods;campaigns=@([pscustomobject]@{id='local:fixture.kpf';source='Local';title='Fixture';path='fixture.kpf'});native=@('thiefee');priority=@();config=$cfg}
 $store=New-Store;$store.default=New-OfficialDefault $inv
 $profile=Resolve-Profile $store $inv 'local:fixture.kpf'
 foreach($m in $mods|Where-Object {!$_.hidden}){Set-ModState $profile $m.id 'normal'}
 Save-Profile $store $profile 'local:fixture.kpf' $false
 [void](Install-ContextTest $store $inv $game (Join-Path $PSScriptRoot 'ContextRuntime.lua'))
 $raw=[IO.File]::ReadAllText($cfg)
 $chain=([regex]::Match($raw,'(?m)^mod_path\s+([^\r\n]+)')).Groups[1].Value
 $bytes=[Text.Encoding]::UTF8.GetByteCount($chain)
 if($bytes -le 255){throw 'Test failed to produce long chain'}
 foreach($m in $mods|Where-Object {!$_.hidden}){if($chain -notlike ('*'+[IO.Path]::GetFileNameWithoutExtension($m.file)+'*')){throw 'Registration missing'}}
 "PASS mod_path $bytes bytes; all mods registered"
 Restore-ContextTest
 if([IO.File]::ReadAllText($cfg) -match 'community_long_mod'){throw 'Restore failed'}
 'PASS restore long path'
 foreach($m in $mods|Where-Object {!$_.hidden}){Set-ModState $profile $m.id 'vip'}
 $blocked=$false
 try{[void](Get-ContextPlan $profile $inv)}catch{if([string]$_ -match 'uber_mod_path.*255'){$blocked=$true}else{throw}}
 if(!$blocked){throw 'VIP guard lost'}
 'PASS 255-byte VIP guard'
 $extra=@(11..70|ForEach-Object {$id=('m{0:00}.kpf' -f $_);[pscustomobject]@{id=$id;file=$id;title=$id;hidden=$false}})
 $inv.mods+= $extra
 $p=New-OfficialDefault $inv
 foreach($m in $extra){Set-ModState $p $m.id 'normal'}
 foreach($m in $mods|Where-Object {!$_.hidden}){Set-ModState $p $m.id 'normal'}
 $blocked=$false
 try{[void](Get-ContextPlan $p $inv)}catch{if([string]$_ -match '63'){$blocked=$true}else{throw}}
 if(!$blocked){throw 'Combined path guard lost'}
 'PASS 63-path guard'
}finally{$env:LOCALAPPDATA=$old;Remove-Item -LiteralPath $root -Recurse -Force}