$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'Engine.ps1')
. (Join-Path $PSScriptRoot 'ContextEngine.ps1')
. (Join-Path $PSScriptRoot 'WorkshopLinks.ps1')
Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
Add-Type -Path (Join-Path $PSScriptRoot 'LinkedFiles.cs')
$root=Join-Path ([IO.Path]::GetTempPath()) ('vmm-ws-orphan-'+[guid]::NewGuid().ToString('N'));$old=$env:LOCALAPPDATA
try{
 $env:LOCALAPPDATA=Join-Path $root 'appdata'
 $game=Join-Path $root 'steamapps\common\game';$ws=Join-Path $root 'steamapps\workshop';$content=Join-Path $ws 'content\4200960'
 $dir=Join-Path $content '12345';[void][IO.Directory]::CreateDirectory($dir);[void][IO.Directory]::CreateDirectory($game)
 $source=Join-Path $dir 'fixture.kpf'
 function Make-Archive($path,$title){
  $z=[IO.Compression.ZipFile]::Open($path,[IO.Compression.ZipArchiveMode]::Create)
  try{$e=$z.CreateEntry('modinfo.json');$w=[IO.StreamWriter]::new($e.Open());try{$w.Write((@{title=$title}|ConvertTo-Json))}finally{$w.Dispose()}}finally{$z.Dispose()}
 }
 Make-Archive $source 'Fixture'
 $acf=Join-Path $ws 'appworkshop_4200960.acf'
 $empty='"AppWorkshop" { "appid" "4200960" "NeedsUpdate" "0" "NeedsDownload" "0" "WorkshopItemsInstalled" { } "WorkshopItemDetails" { } }'
 [IO.File]::WriteAllText($acf,$empty.Replace('"WorkshopItemsInstalled" { }','"WorkshopItemsInstalled" { "12345" { } }'))
 $cfg=Join-Path $root 'cam_mod.ini';[IO.File]::WriteAllText($cfg,'mod_path kpf:/mods/thiefee')
 $inv=[pscustomobject]@{edition='Steam';mods=@([pscustomobject]@{id='workshop:12345';file='fixture.kpf';path=$source;hidden=$false;source='Workshop'});campaigns=@([pscustomobject]@{id='local:test.kpf';source='Local';title='Test';path='test.kpf'});native=@('thiefee');priority=@();config=$cfg}
 $r=Sync-WorkshopLinks $inv $game;if($r.created -ne 1){throw 'Fixture link creation failed'}
 $dest=Join-Path $game 'mods\vmm_ws_12345.kpf'
 $manual=Join-Path $game 'mods\manual.kpf';[VmmUI.LinkedFiles]::CreateLink($manual,$source)
 $inv.mods=@([pscustomobject]@{id='vmm_ws_12345.kpf';file='vmm_ws_12345.kpf';path=$dest;hidden=$false},[pscustomobject]@{id='manual.kpf';file='manual.kpf';path=$manual;hidden=$false},[pscustomobject]@{id='thiefee.kpf';file='thiefee.kpf';hidden=$true})
 $store=New-Store;$store.default=New-OfficialDefault $inv;Set-ModState $store.default 'vmm_ws_12345.kpf' 'vip';Set-ModState $store.default 'manual.kpf' 'normal'
 $other=Copy-Profile $store.default;Set-ModState $other 'vmm_ws_12345.kpf' 'normal';Save-Profile $store $other 'local:test.kpf' $false
 [void](Install-ContextTest $store $inv $game (Join-Path $PSScriptRoot 'ContextRuntime.lua'))
 [IO.File]::Delete($source);[IO.Directory]::Delete($dir)
 $r=Sync-WorkshopLinks $inv $game;if($r.orphans.Count){throw 'Still subscribed classified as orphan'}
 [IO.File]::WriteAllText($acf,$empty.Replace('"NeedsDownload" "0"','"NeedsDownload" "1"'))
 $r=Sync-WorkshopLinks $inv $game;if($r.orphans.Count){throw 'Pending download classified as orphan'}
 [IO.File]::WriteAllText($acf,$empty)
 $r=Sync-WorkshopLinks $inv $game;if($r.orphans.Count -ne 1){throw 'Unsubscription not recognized'}
 $orphan=$r.orphans
 $removed=Remove-WorkshopOrphans $inv $game $orphan $store
 if($removed.removed -or !(Test-Path -LiteralPath $dest)){throw 'Active link removed prematurely'}
 [void](Clear-WorkshopOrphanStore $store $orphan)
 foreach($p in @($store.default)+@($store.profiles.Values)){if($p.states['vmm_ws_12345.kpf'] -ne 'off' -or 'vmm_ws_12345.kpf' -in $p.order -or 'vmm_ws_12345.kpf' -in $p.normalOrder -or $p.states['manual.kpf'] -ne 'normal'){throw 'Profile cleanup corrupted other mods'}}
 [void](Install-ContextTest $store $inv $game (Join-Path $PSScriptRoot 'ContextRuntime.lua'))
 $removed=Remove-WorkshopOrphans $inv $game $orphan $store
 if($removed.removed -ne 1 -or $removed.warnings.Count -or (Test-Path -LiteralPath $dest) -or !(Test-Path -LiteralPath $manual)){throw ('Cleanup failed: '+($removed.warnings -join '; '))}
 if((Get-Content -LiteralPath (Join-Path $game 'mods\vmm-workshop-links.json') -Raw|ConvertFrom-Json).links.PSObject.Properties['workshop:12345']){throw 'Manifest record retained'}
 if((Read-RawChains $cfg).normal -match 'vmm_ws_12345'){throw 'Runtime registration retained'}
 'PASS confirmed unsubscribe, active runtime guard, all profiles, actual NTFS unlink, manual link preserved'
 $r=Sync-WorkshopLinks $inv $game;if($r.orphans.Count){throw 'Cleanup not idempotent'}
 'PASS cleanup idempotence'
}finally{$env:LOCALAPPDATA=$old;Remove-Item -LiteralPath $root -Recurse -Force}