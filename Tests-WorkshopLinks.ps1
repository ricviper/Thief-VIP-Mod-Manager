$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'WorkshopLinks.ps1')
Add-Type -Path (Join-Path $PSScriptRoot 'LinkedFiles.cs')
$root=Join-Path ([IO.Path]::GetTempPath()) ('vmm-ws-test-'+[guid]::NewGuid().ToString('N'))
try{
 $game=Join-Path $root 'game'
 $srcdir=Join-Path $root 'source'
 [void][IO.Directory]::CreateDirectory($game)
 [void][IO.Directory]::CreateDirectory($srcdir)
 function New-Fixture($path,$title){
  $zip=[IO.Compression.ZipFile]::Open($path,[IO.Compression.ZipArchiveMode]::Create)
  try{$e=$zip.CreateEntry('modinfo.json');$w=[IO.StreamWriter]::new($e.Open());try{$w.Write((@{title=$title}|ConvertTo-Json))}finally{$w.Dispose()}}finally{$zip.Dispose()}
 }
 Add-Type -AssemblyName System.IO.Compression
 $source=Join-Path $srcdir 'fixture.kpf';New-Fixture $source 'Version 1'
 $m=[pscustomobject]@{id='workshop:12345';file='fixture.kpf';path=$source;hidden=$false;source='Workshop'}
 $inv=[pscustomobject]@{edition='Steam';mods=@($m)}
 $r=Sync-WorkshopLinks $inv $game
 if($r.created -ne 1 -or $r.warnings.Count){throw ($r.warnings -join '; ')}
 $dest=Join-Path $game 'mods\vmm_ws_12345.kpf'
 if([VmmUI.LinkedFiles]::Identity($source) -ne [VmmUI.LinkedFiles]::Identity($dest)){throw 'Not actual hardlink'}
 $r=Sync-WorkshopLinks $inv $game
 if($r.created -or $r.updated -or $r.map[$m.id] -ne 'vmm_ws_12345.kpf'){throw 'Not idempotent'}
 'PASS true hardlink and idempotence'
 $store=New-Store
 $store.default=@{states=@{'workshop:12345'='vip';'other.kpf'='vip'};order=@('other.kpf','workshop:12345');normalOrder=@()}
 $store.profiles.fm=@{states=@{'workshop:12345'='normal';'other.kpf'='normal'};order=@();normalOrder=@('workshop:12345','other.kpf')}
 [void](Convert-WorkshopStore $store $r.map)
 if($store.default.states['vmm_ws_12345.kpf'] -ne 'vip' -or ($store.default.order -join ',') -ne 'other.kpf,vmm_ws_12345.kpf' -or ($store.profiles.fm.normalOrder -join ',') -ne 'vmm_ws_12345.kpf,other.kpf' -or $store.profiles.fm.states['workshop:12345'] -ne 'off'){throw 'Migration failed'}
 'PASS normal/VIP migration and order'
 [IO.File]::Delete($source);New-Fixture $source 'Version 2'
 $r=Sync-WorkshopLinks $inv $game
 if($r.updated -ne 1 -or $r.warnings.Count -or (Read-Metadata $dest 'modinfo.json').title -ne 'Version 2'){throw ('Update failed: '+($r.warnings -join '; '))}
 if([VmmUI.LinkedFiles]::Identity($source) -ne [VmmUI.LinkedFiles]::Identity($dest)){throw 'Updated link mismatch'}
 'PASS replacement of Workshop source'
 [IO.File]::Delete($dest);New-Fixture $dest 'Unrelated'
 $r=Sync-WorkshopLinks $inv $game
 if(!$r.warnings.Count -or $r.map.Count -or (Read-Metadata $dest 'modinfo.json').title -ne 'Unrelated'){throw 'Collision not protected'}
 'PASS unrelated local archive protected'
 $inv.edition='GOG';$r=Sync-WorkshopLinks $inv $game
 if($r.map.Count -or $r.created -or $r.updated){throw 'GOG changed'}
 'PASS GOG isolation'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}