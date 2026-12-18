$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'PreviewFeatures.ps1')
$root=Join-Path ([IO.Path]::GetTempPath()) ('VMM-preview-test-'+[guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $root)
try{
 $inv=[pscustomobject]@{mods=@(foreach($id in 'control.kpf','bonk.kpf','hd.kpf'){[pscustomobject]@{id=$id;file=$id;title=$id;hidden=$false}});native=@();priority=@()}
 $store=New-Store;$store.default=New-OfficialDefault $inv
 $a=Copy-Profile $store.default;Set-ModState $a 'bonk.kpf' 'vip';Save-Profile $store $a 'local:a.kpf' $false
 $b=Copy-Profile $store.default;Set-ModState $b 'hd.kpf' 'normal';Save-Profile $store $b 'local:b.kpf' $false
 $next=New-GlobalModStore $store $inv @('control.kpf') 'normal'
 if($next.profiles['local:a.kpf'].states['bonk.kpf'] -ne 'vip' -or $next.profiles['local:b.kpf'].states['hd.kpf'] -ne 'normal' -or $store.default.states['control.kpf'] -ne 'off'){throw 'Global profile isolation failed'}
 foreach($id in 'local:a.kpf','local:b.kpf','local:new.kpf'){if((Resolve-Profile $next $inv $id).states['control.kpf'] -ne 'normal'){throw 'Global inheritance failed'}}
 'PASS global change preserves other mods and future profiles'
 $folder=Join-Path $root 'fixture';$sub=Join-Path $folder 'snd';[void](New-Item -ItemType Directory -Path $sub -Force)
 [IO.File]::WriteAllText((Join-Path $sub 'test.wav'),'test')
 $stage=Join-Path $root 'stage';[void](New-Item -ItemType Directory -Path $stage)
 $kpf=@(New-ModInstallStage @($folder) $stage)[0]
 Assert-ModArchive $kpf
 $stage2=Join-Path $root 'stage2';[void](New-Item -ItemType Directory -Path $stage2)
 $copy=@(New-ModInstallStage @($kpf) $stage2)[0]
 if((Get-FileHash $copy).Hash -ne (Get-FileHash $kpf).Hash){throw 'KPF altered'}
 $outer=Join-Path $root 'outer';[void](New-Item -ItemType Directory -Path $outer);Copy-Item $kpf $outer
 $zip=Join-Path $root 'outer.zip';[IO.Compression.ZipFile]::CreateFromDirectory($outer,$zip)
 $stage3=Join-Path $root 'stage3';[void](New-Item -ItemType Directory -Path $stage3)
 $copy=@(New-ModInstallStage @($zip) $stage3)[0]
 if((Get-FileHash $copy).Hash -ne (Get-FileHash $kpf).Hash){throw 'ZIP KPF altered'}
 'PASS folder, direct KPF and ZIP with KPF'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
