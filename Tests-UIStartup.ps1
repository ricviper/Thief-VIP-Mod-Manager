$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'Engine.ps1')
. (Join-Path $PSScriptRoot 'ContextEngine.ps1')
. (Join-Path $PSScriptRoot 'UiPreferences.ps1')
Set-StrictMode -Off
Add-Type -Path (Join-Path $PSScriptRoot 'LinkedFiles.cs')
$root=Join-Path $env:TEMP ('VMM-ui-test-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root -Force|Out-Null
try {
 $prefs=Join-Path $root 'ui-preferences.json'
 $p=Read-UiPreferences $prefs
 if($p.edition){throw 'First launch must not assume edition'}
 $p.dateSort=2;$p.edition='GOG';$p.campaigns.Steam='workshop:123';$p.campaigns.GOG='local:fm.kpf'
 Write-Store $p $prefs
 $p=Read-UiPreferences $prefs
 if($p.dateSort -ne 2 -or $p.edition -ne 'GOG' -or $p.campaigns.Steam -ne 'workshop:123' -or $p.campaigns.GOG -ne 'local:fm.kpf'){throw 'Preference roundtrip'}
 $c=@([pscustomobject]@{id='local:fm.kpf'},[pscustomobject]@{id='base:thiefee.kpf'})
 if((Get-UiCampaignIndex $c 'local:fm.kpf') -ne 1 -or (Get-UiCampaignIndex $c 'missing') -ne 2 -or (Get-UiCampaignIndex $c '__default__') -ne 0){throw 'Campaign selection'}
 'PASS first run, preferences, separate campaign IDs and missing fallback'
 $src=Join-Path $root 'local.kpf';$link=Join-Path $root 'workshop.kpf';$copy=Join-Path $root 'copy.kpf'
 [IO.File]::WriteAllText($src,'fixture')
 New-Item -ItemType HardLink -Path $link -Target $src|Out-Null
 Copy-Item -LiteralPath $src -Destination $copy
 $inventory=[pscustomobject]@{edition='Steam';mods=@([pscustomobject]@{id='local.kpf';path=$src},[pscustomobject]@{id='workshop:123';path=$link},[pscustomobject]@{id='workshop:456';path=$copy});native=@();rawPriority=@()}
 $links=Get-UiLinkedWorkshop $inventory
 if($links.Count -ne 1 -or $links['workshop:123'] -ne 'local.kpf'){throw 'Hard link identity incorrect'}
 $store=New-Store;$store.default=@{states=@{'workshop:123'='off'}}
 if(!(Test-UiHideLinkedWorkshop 'workshop:123' $links $store.default $store $inventory)){throw 'Inactive duplicate visible'}
 $store.profiles.fm=@{states=@{'workshop:123'='vip'}}
 if(Test-UiHideLinkedWorkshop 'workshop:123' $links $store.default $store $inventory){throw 'Active duplicate hidden'}
 $store.profiles.Clear();$inventory.native=@('workshop:123')
 if(Test-UiHideLinkedWorkshop 'workshop:123' $links $store.default $store $inventory){throw 'Native duplicate hidden'}
 'PASS real NTFS hardlink identity, distinct copy, active entries preserved'
 $game=Join-Path $root 'game';$luaDir=Join-Path $game 'local\menu\lua';New-Item -ItemType Directory -Path $luaDir -Force|Out-Null
 $cfg=Join-Path $root 'cam_mod.ini';[IO.File]::WriteAllText($cfg,'mod_path kpf:/mods/thiefee')
 $mods=@(foreach($id in 'thiefee','t1fixed','t1rsfx','ttm_hd','bonk'){
   [pscustomobject]@{id=($id+'.kpf');file=($id+'.kpf');title=$id;hidden=($id -ne 'bonk')}
 })
 $inventory=[pscustomobject]@{edition='GOG';mods=$mods;campaigns=@([pscustomobject]@{id='base:thiefee.kpf';source='Base';title='The Dark Project';path='thiefee.kpf'},[pscustomobject]@{id='local:fm.kpf';source='Local';title='Fixture';path='fm.kpf'});native=@('thiefee');priority=@();config=$cfg}
 $store=New-Store;$store.default=New-OfficialDefault $inventory
 $profile=Resolve-Profile $store $inventory 'local:fm.kpf';Set-ModState $profile 'bonk.kpf' 'vip';Save-Profile $store $profile 'local:fm.kpf' $false
 $compiled=Compile-Context $store $inventory (Join-Path $PSScriptRoot 'ContextRuntime.lua')
 if($compiled -notmatch 'local vmm_known_campaigns' -or $compiled -notmatch '\["the dark project"\] = true' -or $compiled -notmatch '\["fm.kpf"\] = true' -or $compiled -notmatch 'main.on_show = function'){throw 'Startup code missing'}
 $lua=Join-Path $luaDir 'modscript.lua';[IO.File]::WriteAllText($lua,$compiled)
 $plans=Read-AppliedContextPlans $game
 if($plans['fm.kpf'].vip -notcontains 'bonk.kpf' -or !$plans.ContainsKey('__default__') -or $plans.ContainsKey('the dark project')){throw 'Native plan parser regression'}
 $log=Join-Path $root 'kexengine.log'
 @('[VMM CONTEXT 07] installed','[VMM CONTEXT 07] startup campaign=fm.kpf','[VMM CONTEXT 07] campaign=fm.kpf profile=individual','[VMM CONTEXT 07] VIP fm.kpf kpf:/mods/bonk+./res+kpf:/ubermod','[VMM CONTEXT 07] startup complete fm.kpf')|Set-Content -LiteralPath $log
 $session=Get-LastAppliedContext $inventory $game
 if(!$session.valid -or $session.alias -ne 'fm.kpf'){throw 'Startup log not recognized'}
 Add-Content -LiteralPath $log '[VMM CONTEXT 07] STARTUP ERROR fixture'
 if((Get-LastAppliedContext $inventory $game).valid){throw 'Startup error not rejected'}
 'PASS generated startup aliases, prior plan reader, startup log and failure guard'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}