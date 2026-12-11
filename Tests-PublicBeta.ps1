$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'Engine.ps1')
. (Join-Path $PSScriptRoot 'ContextEngine.ps1')
$root=Join-Path ([IO.Path]::GetTempPath()) ('TVMM-test-'+[guid]::NewGuid().ToString('N'))
$old=$env:LOCALAPPDATA
try{
 $env:LOCALAPPDATA=Join-Path $root 'appdata'
 $game=Join-Path $root 'game'
 New-Item -ItemType Directory -Path $game -Force|Out-Null
 $cfg=Join-Path $root 'cam_mod.ini'
 $original="test_setting 1"+[Environment]::NewLine+"mod_path kpf:/mods/thiefee+kpf:/mods/t1fixed"+[Environment]::NewLine
 [IO.File]::WriteAllText($cfg,$original)
 $mods=@(foreach($id in 'thiefee','t1fixed','t1rsfx','ttm_hd','PT_Test','bonk'){
   [pscustomobject]@{id=($id.ToLowerInvariant()+'.kpf');file=($id+'.kpf');title=$id;hidden=($id -in 'thiefee','t1fixed','t1rsfx','ttm_hd')}
 })
 $inv=[pscustomobject]@{mods=$mods;campaigns=@([pscustomobject]@{id='workshop:123456';source='Workshop';title='Fixture';path='fixture.zip'});native=@('thiefee','t1fixed');priority=@();config=$cfg}
 $store=New-Store
 $store.default=New-OfficialDefault $inv
 $p=Resolve-Profile $store $inv 'workshop:123456'
 Set-ModState $p 'pt_test.kpf' 'vip'
 Set-ModState $p 'bonk.kpf' 'normal'
 Save-Profile $store $p 'workshop:123456' $false
 $template=Join-Path $PSScriptRoot 'ContextRuntime.lua'
 $state=Install-ContextTest $store $inv $game $template
 $lua=Join-Path $game 'local\menu\lua\modscript.lua'
 if(!(Test-Path $lua) -or !(Test-Path (Get-ContextStatePath))){throw 'Fresh install failed'}
 if((Get-Content $lua -Raw) -notmatch '\[VMM CONTEXT 07\]'){throw 'Context 07 absent'}
 if((Get-Content $cfg -Raw) -notmatch '\*kpf:/mods/PT_Test'){throw 'Missing contextual registration'}
 if((Get-Content $cfg -Raw) -notmatch 'uber_mod_path ./res\+kpf:/ubermod'){throw 'Missing baseline VIP'}
 [void](Install-ContextTest $store $inv $game $template)
 Add-Content -LiteralPath $cfg -Value 'unrelated_setting 2'
 Restore-ContextTest
 if((Test-Path $lua) -or (Test-Path (Get-ContextStatePath))){throw 'Restore failed'}
 $restored=[IO.File]::ReadAllText($cfg)
 if($restored -notmatch 'unrelated_setting 2' -or $restored -match 'PT_Test|uber_mod_path'){throw 'Restore declaration failure'}
 'PASS clean install, reapply, restore and unrelated setting preservation'
 [IO.File]::WriteAllText($lua,'-- external script fixture')
 $before=(Get-FileHash $lua).Hash;$cfgBefore=(Get-FileHash $cfg).Hash
 $blocked=$false
 try{[void](Install-ContextTest $store $inv $game $template)}catch{$blocked=$true}
 if(!$blocked -or (Get-FileHash $lua).Hash -ne $before -or (Get-FileHash $cfg).Hash -ne $cfgBefore){throw 'Foreign script protection failed'}
 'PASS external script protection'
}finally{$env:LOCALAPPDATA=$old;Remove-Item -LiteralPath $root -Recurse -Force}