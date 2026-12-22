param([switch]$SmokeTest,[switch]$ContextTest,[string]$Language='',[ValidateSet('Steam','GOG')][string]$SmokeEdition='Steam')
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'Engine.ps1')
. (Join-Path $PSScriptRoot 'ContextEngine.ps1')
. (Join-Path $PSScriptRoot 'PreviewFeatures.ps1')
Set-StrictMode -Off
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
Add-Type -Path @((Join-Path $PSScriptRoot 'RoundedButton.cs'),(Join-Path $PSScriptRoot 'ModernControls.cs')) -ReferencedAssemblies System.Windows.Forms,System.Drawing
[VmmUI.DarkTheme]::Initialize()
[Windows.Forms.Application]::EnableVisualStyles()
. (Join-Path $PSScriptRoot 'UI-Languages.ps1')
Initialize-Language $Language $SmokeTest
. (Join-Path $PSScriptRoot 'UiPreferences.ps1')
Add-Type -Path (Join-Path $PSScriptRoot 'LinkedFiles.cs')
. (Join-Path $PSScriptRoot 'WorkshopLinks.ps1')
. (Join-Path $PSScriptRoot 'SteamAutoSync.ps1')
$script:uiPrefsPath=Join-Path $env:LOCALAPPDATA 'ThiefVIPPriorityManager\ui-preferences.json'
$script:uiPrefs=Read-UiPreferences $script:uiPrefsPath
$script:linkedWorkshop=@{}
$script:workshopLocal=@{}
function Save-UiPreference([string]$edition,[string]$campaign=''){
    if($SmokeTest){return}
    $changed=$script:uiPrefs.edition -ne $edition
    $script:uiPrefs.edition=$edition
    if($campaign -and $script:uiPrefs.campaigns[$edition] -ne $campaign){$script:uiPrefs.campaigns[$edition]=$campaign;$changed=$true}
    if($changed -or !(Test-Path -LiteralPath $script:uiPrefsPath)){try{Write-Store $script:uiPrefs $script:uiPrefsPath}catch{Write-Warning ('UI preference not saved: '+$_)}}
}
function Choose-FirstEdition {
    $d=New-Object Windows.Forms.Form
    $d.Text=T 'Choose edition';$d.ClientSize=[Drawing.Size]::new(410,172);$d.FormBorderStyle='FixedDialog'
    $d.StartPosition='CenterScreen';$d.MaximizeBox=$false;$d.MinimizeBox=$false
    $d.BackColor=[Drawing.Color]::FromArgb(24,24,24);$d.ForeColor=[Drawing.Color]::Gainsboro;$d.Font=[Drawing.Font]::new('Segoe UI',10)
    $l=New-Object Windows.Forms.Label;$l.Text=T 'Choose edition prompt';$l.Location=[Drawing.Point]::new(20,16);$l.Size=[Drawing.Size]::new(370,44);$d.Controls.Add($l)
    $note=New-Object Windows.Forms.Label;$note.Text=T 'Remember edition';$note.Location=[Drawing.Point]::new(20,125);$note.Size=[Drawing.Size]::new(370,35);$d.Controls.Add($note)
    $i=0
    foreach($e in 'Steam','GOG'){
        $btn=New-Object Windows.Forms.Button;$btn.Text=$e;$btn.Tag=$e;$btn.FlatStyle='Flat';$btn.BackColor=[Drawing.Color]::FromArgb(41,41,41)
        $btn.Location=[Drawing.Point]::new((20+190*$i),65);$btn.Size=[Drawing.Size]::new(180,44)
        $btn.Add_Click({param($sender,$eventArgs);$owner=$sender.FindForm();$owner.Tag=[string]$sender.Tag;$owner.DialogResult='OK';$owner.Close()})
        $d.Controls.Add($btn);$i++
    }
    try{if($d.ShowDialog() -eq 'OK'){return [string]$d.Tag};return ''}finally{$d.Dispose()}
}
Add-Type -Path (Join-Path $PSScriptRoot 'ClassicFonts.cs') -ReferencedAssemblies System.Drawing
$fontRoots=@((Join-Path $PSScriptRoot 'fonts'))
foreach($fontFile in 'cinzel_regular.otf','carleton.ttf','JosefinSans-Regular.ttf','RobotoMono-Regular.ttf'){
    foreach($root in $fontRoots){if([VmmUI.ClassicFonts]::Load((Join-Path $root $fontFile))){break}}
}
$latinUI=$script:lang -in 'pt','en'
$uiFallback=if($script:lang -eq 'zh'){'Microsoft YaHei UI'}else{'Segoe UI'}
function Ui-Font([float]$size){return [Drawing.Font]::new($uiFallback,$size)}
function Section-Font([float]$size){return [Drawing.Font]::new($uiFallback,$size,[Drawing.FontStyle]::Bold)}
$logoFont=[VmmUI.ClassicFonts]::Get('Cinzel',27,'Georgia')
$logoSubFont=[VmmUI.ClassicFonts]::Get('Cinzel',16,'Georgia')
$monoFont=[VmmUI.ClassicFonts]::Get('Roboto Mono',9,'Consolas')
$script:edition=if($SmokeTest){$SmokeEdition}elseif($script:uiPrefs.edition){$script:uiPrefs.edition}else{Choose-FirstEdition}
if(!$script:edition){exit 0}
Save-UiPreference $script:edition
$script:configPath=''
$script:sortCol=[int]$script:uiPrefs.sortCol
$script:sortDesc=[bool]$script:uiPrefs.sortDesc
$script:game=Find-Game $script:edition
$script:template=Join-Path $PSScriptRoot 'Runtime.lua'
$script:storePath=Join-Path $env:LOCALAPPDATA $(if($script:edition -eq 'Steam'){'ThiefVIPPriorityManager\profiles-v1.json'}else{'ThiefVIPPriorityManager\profiles-gog-v1.json'})
if($ContextTest){$script:storePath=Join-Path $env:LOCALAPPDATA ('ThiefVIPPriorityManager\context-profiles-'+$script:edition+'.json')}
$script:store=New-Store
$script:dirty=$false
$script:busy=$false
$script:current=-1
$script:p=$null
$script:inventory=$null
$dark=[Drawing.Color]::FromArgb(24,24,24)
$panel=[Drawing.Color]::FromArgb(28,28,28)
$listSurface=[Drawing.Color]::FromArgb(34,34,34)
$buttonSurface=[Drawing.Color]::FromArgb(41,41,41)
$gold=[Drawing.Color]::FromArgb(201,167,88)
$cream=[Drawing.Color]::FromArgb(236,236,236)
$muted=[Drawing.Color]::FromArgb(161,161,161)
function Confirm-Action([string]$message){
    return [Windows.Forms.MessageBox]::Show($message,'VMM','YesNo','Warning') -eq 'Yes'
}
function Notify-Error($e,[switch]$Critical){
    if($Critical -or !$status){[void][Windows.Forms.MessageBox]::Show([string]$e,(T 'Erro'),'OK','Error')}
    else{Set-Status ((T 'Operation failed')+' '+[string]$e) 'error'}
    if(Get-Command Write-UiLog -ErrorAction SilentlyContinue){Write-UiLog ([string]$e)}
}
if(Test-Path -LiteralPath $script:storePath){
    try{$script:store=Read-Store $script:storePath}catch{
        if($SmokeTest){throw}
        Notify-Error (T 'Profile load error')
        exit 1
    }
}
$form=New-Object Windows.Forms.Form
$form.Text=if($ContextTest){'VIP Mod Manager | v0.4.0 RC2'}else{'VIP Mod Manager | v0.3.2 experimental'}
$form.ClientSize=New-Object Drawing.Size(1120,744)
$form.MinimumSize=New-Object Drawing.Size(1136,783)
$form.StartPosition='CenterScreen'
$form.BackColor=$dark;$form.ForeColor=$cream
$form.Font=Ui-Font 10
$form.Add_HandleCreated({[VmmUI.DarkTheme]::TitleBar($form.Handle)})
function Put($control,[int]$x,[int]$y,[int]$w,[int]$h,$parent=$form){
    $control.Location=New-Object Drawing.Point($x,$y)
    $control.Size=New-Object Drawing.Size($w,$h)
    $parent.Controls.Add($control)
    return $control
}
function Label([string]$txt,$x,$y,$w,$h,$color=$cream,$size=10){
    $l=New-Object Windows.Forms.Label
    $l.Text=$txt;$l.ForeColor=$color;$l.Font=Ui-Font $size
    return (Put $l $x $y $w $h)
}
function Btn([string]$txt,$x,$y,$w,$h,$action,[bool]$primary=$false){
    $b=New-Object VmmUI.RoundedButton;$b.Text=$txt;$b.FlatStyle='Flat'
    $b.OutlineColor=[Drawing.Color]::FromArgb(62,62,62);$b.BackColor=$buttonSurface;$b.ForeColor=$cream
    if($primary){$b.BackColor=$gold;$b.ForeColor=$dark;$b.OutlineColor=$gold}
    $b.Add_Click($action)
    return (Put $b $x $y $w $h)
}
$logo=Label 'THIEF VIP' 20 8 420 42 $gold 27;$logo.Font=$logoFont
$logoSub=Label 'MOD MANAGER' 22 47 450 25 $cream 16;$logoSub.Font=$logoSubFont
$slogan=Label 'One manager. Two interfaces. Your Thief.' 22 73 500 19 $muted 9;$slogan.Font=[VmmUI.ClassicFonts]::Get('Josefin Sans',10,$uiFallback)
[void](Label 'v0.4.0 | RC2' 875 30 137 25 $muted 9)
$editionBox=New-Object VmmUI.DarkCombo
$editionBox.DropDownStyle='DropDownList';$editionBox.BackColor=$listSurface;$editionBox.ForeColor=$cream
[void]$editionBox.Items.Add('Steam');[void]$editionBox.Items.Add('GOG');$editionBox.SelectedItem=$script:edition
$editionBox=Put $editionBox 22 102 92 32
$pathLabel=Label (T 'Pasta do jogo: procurando...') 122 109 976 25 $muted 9;$pathLabel.AutoEllipsis=$true
$pick=Btn (T 'Localizar jogo') 885 110 105 32 {Select-Game}
$scan=Btn (T 'Atualizar') 582 208 130 30 {Reload-Inventory}
[void](Label (T 'CAMPANHA') 22 144 112 25 $gold)
$combo=New-Object VmmUI.DarkCombo
$combo.DropDownStyle='DropDownList';$combo.BackColor=$listSurface;$combo.ForeColor=$cream
$combo=Put $combo 150 140 475 32

$installedTitle=Label (T 'MODS INSTALADOS') 22 181 465 25 $gold 12;$installedTitle.Font=Section-Font 10
$activeTitle=Label (T 'MODS ATIVOS - maior prioridade no topo') 735 181 365 25 $gold 12;$activeTitle.Font=Section-Font 10
$list=New-Object VmmUI.PriorityList;$list.FullGoldVip=$false;$list.ColumnFileFont=$monoFont;$list.WorkshopBadgeColumn=0
$list.View='Details';$list.FullRowSelect=$true;$list.HideSelection=$false;$list.MultiSelect=$true
$list.BackColor=$listSurface;$list.ForeColor=$cream;$list.BorderStyle='None';$list.HeaderStyle='None';$list.VipBackground=$gold;$list.VipForeground=$dark
[void]$list.Columns.Add((T 'Mod'),286);[void]$list.Columns.Add((T 'Estado'),72);[void]$list.Columns.Add((T 'Arquivo'),205);[void]$list.Columns.Add((T 'Date column'),102)
$search=New-Object Windows.Forms.TextBox
$search.BackColor=$buttonSurface;$search.ForeColor=$cream;$search.BorderStyle='None'
$searchPanel=New-Object Windows.Forms.Panel;$searchPanel.BackColor=$buttonSurface;[void](Put $searchPanel 22 208 550 30)
$searchIcon=New-Object VmmUI.SearchGlyph;$searchIcon.ForeColor=$muted;$searchIcon.BackColor=$buttonSurface;[void](Put $searchIcon 3 0 28 30 $searchPanel)
$search=Put $search 34 5 506 23 $searchPanel
$searchIcon.Add_Click({$search.Focus()});$searchPanel.Add_Click({$search.Focus()})
$tip=New-Object Windows.Forms.ToolTip;$tip.SetToolTip($search,(T 'Search cue'));$tip.SetToolTip($scan,(T 'Atualizar'));$scan.BringToFront()
$search.Add_HandleCreated({[VmmUI.DarkTheme]::Cue($search,(T 'Search cue'))})
[VmmUI.DarkTheme]::Cue($search,(T 'Search cue'))
$list=Put $list 22 272 690 255
$listHeader=New-Object VmmUI.DarkHeader;$listHeader.List=$list;[void](Put $listHeader 22 246 690 26)
$script:officialExpanded=$false

$official=New-Object VmmUI.PriorityList;$official.FullGoldVip=$false
$official.View='Details';$official.BorderStyle='None';$official.HeaderStyle='None';$official.VipBackground=$gold;$official.VipForeground=$dark;$official.FullRowSelect=$true;$official.MultiSelect=$false;$official.HideSelection=$false;$official.ShowItemToolTips=$true;$official.BackColor=$listSurface;$official.ForeColor=$cream
[void]$official.Columns.Add((T 'Mod'),280);[void]$official.Columns.Add((T 'Tipo'),235);[void]$official.Columns.Add((T 'Estado'),150)
$official=Put $official 22 434 690 136
$officialHeader=New-Object VmmUI.DarkHeader;$officialHeader.List=$official;[void](Put $officialHeader 22 408 690 26);$officialHeader.Visible=$false
$official.Visible=$false
$essentialToggle=Btn (T 'Mostrar recursos essenciais') 22 535 690 35 {
    $script:officialExpanded=!$script:officialExpanded
    $official.Visible=$script:officialExpanded
    $officialHeader.Visible=$script:officialExpanded
    Update-InstallLayout
    $essentialToggle.Top=if($script:officialExpanded){374}else{535}
    if(!$script:officialExpanded){foreach($row in @($official.SelectedItems)){$row.Selected=$false}};Update-DrawerCaption;Update-ContextButtons
}
$queue=New-Object VmmUI.PriorityList;$queue.WorkshopBadgeColumn=1
$queue.View='Details';$queue.FullRowSelect=$true;$queue.MultiSelect=$false;$queue.HideSelection=$false
$queue.BackColor=$listSurface;$queue.ForeColor=$cream;$queue.VipBackground=$gold;$queue.VipForeground=$dark;$queue.IndexFont=$monoFont;$queue.BorderStyle='None';$queue.HeaderStyle='None';$queue.AllowDrop=$true
[void]$queue.Columns.Add('#',42);[void]$queue.Columns.Add((T 'Mod ativo'),187);[void]$queue.Columns.Add((T 'Tipo'),115)
$queue=Put $queue 735 234 363 336
$queueHeader=New-Object VmmUI.DarkHeader;$queueHeader.List=$queue;[void](Put $queueHeader 735 208 363 26)
$off=Btn 'OFF' 22 580 210 35 {Change-State 'off'}
$normal=Btn 'ON' 242 580 210 35 {Change-State 'normal'}
$vip=Btn 'VIP' 462 580 205 35 {Toggle-Vip} $true;$vip.Enabled=$false
$reset=Btn (T 'Restaurar perfil') 852 140 160 32 {Reset-Current}
$up=Btn ([string][char]0x2191) 735 580 176 35 {Shift-Queue -1}
$down=Btn ([string][char]0x2193) 921 580 177 35 {Shift-Queue 1}
# Single contextual VIP button.
$save=Btn (T 'Salvar') 810 635 137 38 {Commit-Profile $false};$save.Visible=$false
$saveAll=Btn (T 'Global mod') 635 140 207 32 {$globalMenu.Show($saveAll,0,$saveAll.Height)}
$import=Btn (T 'Importar ModList') 22 635 220 38 {Import-ModListUI}
$export=Btn (T 'Exportar ModList') 252 635 220 38 {Export-ModListUI}
$help=Btn (T 'Diagnostico') 745 631 105 38 {Show-Diagnostics}
$install=Btn (T 'Apply save button') 810 635 288 38 {Install-Current} $true
$restore=Btn (T 'Restaurar') 966 631 132 38 {Restore-CurrentEngine}
$read=Btn (T 'Ler VIP atual') 770 148 132 32 {Read-CurrentVIP}
$cfgBtn=Btn (T 'Config. INI') 910 148 90 32 {Select-Config}
$script:capacity=$null
$status=Label (T 'Perfis locais. Nenhuma regra sera aplicada ao jogo.') 22 696 605 35 $muted
$status.AutoEllipsis=$true
# Restore the golden central toast from the original 0.3.3 UI.
$toast=New-Object Windows.Forms.Label
$toast.TextAlign='MiddleCenter';$toast.BackColor=$gold;$toast.ForeColor=$dark
$toast.Font=[Drawing.Font]::new('Segoe UI',13,[Drawing.FontStyle]::Bold)
$toast=Put $toast 465 322 190 100
$toast.Visible=$false
$toastTimer=New-Object Windows.Forms.Timer
$toastTimer.Interval=2500
$toastTimer.Add_Tick({$toastTimer.Stop();$toast.Hide()})
function Hide-Toast {$toastTimer.Stop();$toast.Hide()}
function Center-Toast {
    $toast.Left=[int](($form.ClientSize.Width-$toast.Width)/2)
    $toast.Top=[int](($form.ClientSize.Height-$toast.Height)/2)
}
$form.Add_Resize({Center-Toast})
$form.Add_Disposed({$toastTimer.Stop();$toastTimer.Dispose()})
function Show-Toast([string]$message){
    $toastTimer.Stop()
    $toast.Text=([string][char]0x2713)+[Environment]::NewLine+$message
    $width=[Windows.Forms.TextRenderer]::MeasureText($message,$toast.Font).Width+28
    $toast.Width=[Math]::Min([Math]::Max(180,$width),$form.ClientSize.Width-30)
    $toast.Height=100
    Center-Toast
    $toast.Show();$toast.BringToFront();$toastTimer.Start()
}
function Set-Status([string]$text,[string]$level='info'){
    if($level -ne 'success'){Hide-Toast}
    if($script:vmmiRead -and $script:vmmiRead.metadataBytes -ge 768 -and $level -ne 'error'){
        $text+=' | VMM/MCM: '+$script:vmmiRead.metadataBytes+'/960 B'
        $level='warning'
    }
    $status.Text=$text
    $status.ForeColor=switch($level){'success'{$gold} 'warning'{$gold} 'error'{[Drawing.Color]::FromArgb(219,133,133)} default{$muted}}
    $tip.SetToolTip($status,$text)
}
function Show-Installed {Set-Status (T 'Mods installed') 'success';Show-Toast (T 'Install success toast')}
function Show-Saved {Set-Status (T 'SALVO!') 'success';Show-Toast (T 'SALVO!')}
function Show-Applied {
    Set-Status (T 'Perfis contextuais aplicados. Abra o Thief.') 'success'
    Show-Toast (T 'Applied and saved')
}
function Write-UiLog([string]$message){
    if($SmokeTest){return}
    try{
        $dir=Join-Path $env:LOCALAPPDATA 'ThiefVIPPriorityManager\logs'
        New-Item -ItemType Directory -Path $dir -Force|Out-Null
        Add-Content -LiteralPath (Join-Path $dir 'ui-events.log') -Value ((Get-Date -Format o)+' '+$message) -Encoding UTF8
    }catch{}
}
function Can-Discard {
    if(!$script:dirty){return $true}
    return (Confirm-Action (T 'Descartar alteracoes ainda nao salvas?'))
}
function Update-DrawerCaption {
    $key=if($script:officialExpanded){'Hide official resources'}else{'Show official resources'}
    $essentialToggle.Text=([string][char]$(if($script:officialExpanded){0x25BE}else{0x25B8}))+'  '+(T $key)+' ('+$official.Items.Count+')'
}
function Update-ContextButtons {
    $id=Get-SelectedMod
    $ids=@(Get-SelectedMods)
    $isVip=[bool]($script:p -and $id -and $script:p.states[$id] -eq 'vip')
    $m=if($id -and $script:inventory){$script:inventory.mods|Where-Object id -eq $id|Select-Object -First 1}
    $vip.Text=if($isVip){T 'Remover VIP'}else{'VIP'}
    $editable=[bool]($script:p -and $id -and $m -and !(Test-Protected $m) -and !($ContextTest -and (Test-ConfigurableOfficial $m)))
    $missingActive=[bool]($script:p -and $id -and !$m -and $script:p.states[$id] -in 'normal','vip' -and $id -notin 'thiefee.kpf','ttm_hd.kpf','t1rsfx.kpf','t1fixed.kpf')
    $vip.Enabled=$editable
    $normal.Enabled=$editable -and [bool]$m
    $off.Enabled=$editable -or $missingActive
    if($ids.Count -gt 1){$editable=@($ids|Where-Object {Test-EditableSelection $_}).Count -eq $ids.Count;$vip.Text=if(@($ids|Where-Object {$script:p.states[$_] -ne 'vip'}).Count){'VIP'}else{T 'Remover VIP'};$vip.Enabled=$editable;$normal.Enabled=$editable;$off.Enabled=$editable}
    $saveAll.Enabled=[bool]($ids.Count -and @($ids|Where-Object {
        $candidateId=$_
        (Test-EditableSelection $candidateId) -or ($script:p.states[$candidateId] -in 'normal','vip' -and $candidateId -notin 'thiefee.kpf','ttm_hd.kpf','t1rsfx.kpf','t1fixed.kpf' -and !(@($script:inventory.mods|Where-Object id -eq $candidateId).Count))
    }).Count -eq $ids.Count)
    $vip.AccessibleName=$vip.Text
    $tip.SetToolTip($vip,$vip.Text)
    $vip.Text='VIP'
}
function Update-Capacity {
    $script:capacity=$null

    if(!$ContextTest -or !$script:p -or !$script:inventory -or !$script:inventory.config){return}
    try{
        $candidate=New-Store
        if($script:store.default){$candidate.default=Copy-Profile $script:store.default}
        foreach($id in $script:store.profiles.Keys){$candidate.profiles[$id]=Copy-Profile $script:store.profiles[$id]}
        $id=Get-CurrentCampaignId
        if($id -eq '__default__'){$candidate.default=Copy-Profile $script:p}elseif($id){Save-Profile $candidate $script:p $id $false}
        if(!$candidate.default){return}
        $inv=$script:inventory
        $profiles=@((Resolve-Profile $candidate $inv '__default__'))
        foreach($c in $inv.campaigns){if($candidate.profiles.ContainsKey($c.id)){$profiles+=Resolve-Profile $candidate $inv $c.id}}
        $all=@(Get-ContextManaged $inv);$lookup=@{};foreach($m in $inv.mods){$lookup[$m.id]=$m}
        $used=@{};$plans=@()
        foreach($profile in $profiles){
            $active=@();$vips=@()
            foreach($key in $profile.states.Keys){
                if($profile.states[$key] -notin 'normal','vip'){continue}
                if(!$lookup.ContainsKey($key)){continue}
                if((Test-Protected $lookup[$key]) -or (Test-ConfigurableOfficial $lookup[$key])){continue}
                if($key -notin $all){throw "Nome nao suportado: $key"}
                $used[$key]=$true;$active+=$key
                if($profile.states[$key] -eq 'vip'){$vips+=Get-ContextPath $lookup[$key]}
            }
            $plans+=@{active=$active;vip=$vips}
        }
        $registered=@($all|Where-Object {$used.ContainsKey($_)})
        $preserved=@(Get-ContextPreserved $inv $all)
        $n=0;$vmax=0;$paths=0
        foreach($plan in $plans){
            $chain=@(foreach($key in $registered){$path=Get-ContextPath $lookup[$key];if($key -in $plan.active){$path}else{'*'+$path}})+@($preserved)
            $vipPaths=@($plan.vip)+@('./res','kpf:/ubermod')
            $n=[Math]::Max($n,[Text.Encoding]::UTF8.GetByteCount(($chain -join '+')))
            $vmax=[Math]::Max($vmax,[Text.Encoding]::UTF8.GetByteCount(($vipPaths -join '+')))
            $paths=[Math]::Max($paths,($chain.Count+$vipPaths.Count))
        }
        $script:capacity=@{normal=$n;vip=$vmax;paths=$paths}
    }catch{$script:capacity=$null;Write-UiLog ([string]$_)}
}
function Paint-Profile {
    $list.BeginUpdate();$queue.BeginUpdate();$official.BeginUpdate()
    try{
        $selected=$null;$officialSelected=$null;if($official.SelectedItems.Count){$officialSelected=$official.SelectedItems[0].Tag};$queueSelected=$null;if($queue.SelectedItems.Count){$queueSelected=$queue.SelectedItems[0].Tag}
        $selected=@($list.SelectedItems|ForEach-Object {$_.Tag})
        $list.Items.Clear();$queue.Items.Clear();$official.Items.Clear();$list.WorkshopItems.Clear();$queue.WorkshopItems.Clear()
        if(!$script:p){return}
        $sorted=@($script:inventory.mods|Sort-Object -Property @{Expression={
            $mod=$_
            if($script:sortCol -eq 1){
                if(!$mod.id -or !$script:p.states.ContainsKey($mod.id)){return 3}
                $state=$script:p.states[$mod.id]
                if($state -eq 'off'){return 0}
                if($state -eq 'normal'){return 1}
                if($state -eq 'vip'){return 2}
                return 3
            }
            if($script:sortCol -eq 2){return [string]$mod.file}
            return [string]$mod.title
        };Descending=$script:sortDesc},title)
        if($script:sortCol -eq 3){$sorted=@(Sort-ModsByDate $script:inventory.mods $script:sortDesc)}
        foreach($m in $sorted){
            if($script:workshopLocal.ContainsKey($m.id)){continue}
            if(Test-UiHideLinkedWorkshop $m.id $script:linkedWorkshop $script:p $script:store $script:inventory){continue}
            if((Test-Protected $m) -or (Test-ConfigurableOfficial $m)){
                $protected=Test-Protected $m
                $kind=if($protected){T 'Essencial protegido'}elseif($ContextTest){T 'Official fixed test'}else{T 'Official configurable'}
                $state=if($protected){if($script:inventory.native -contains (Get-NativeModKey $m.id)){'normal'}else{'off'}}else{$script:p.states[$m.id]}
                $label=switch($state){'vip'{'VIP'} 'normal'{'ON'} default{'OFF'}}
                $o=New-Object Windows.Forms.ListViewItem($m.title);$o.Tag=$m.id;$o.ForeColor=$cream;$o.BackColor=$listSurface;$o.UseItemStyleForSubItems=$true
                $o.ToolTipText=$m.file
                [void]$o.SubItems.Add($kind);[void]$o.SubItems.Add($label)
                [void]$official.Items.Add($o)
                if($m.id -eq $officialSelected -and $script:officialExpanded){$o.Selected=$true}
                continue
            }
            if($search.Text -and $m.title.IndexOf($search.Text,[StringComparison]::OrdinalIgnoreCase) -lt 0 -and $m.file.IndexOf($search.Text,[StringComparison]::OrdinalIgnoreCase) -lt 0){continue}
            $state=$script:p.states[$m.id]
            $label=switch($state){'off'{'OFF'}'normal'{'ON'}'vip'{'VIP'}default{'?'}}
            $title=$m.title; if(Test-ConfigurableOfficial $m){$title+=' ['+(T 'Oficial')+']'}
            if(Test-Protected $m){$title+=' ['+(T 'Hidden suffix')+']'}
            $item=New-Object Windows.Forms.ListViewItem($title)
            $item.Tag=$m.id;$item.ForeColor=$cream
            $isWorkshop=$m.id -match '^workshop:\d+$' -or $m.id -in $script:workshopLocal.Values -or $m.id -in $script:linkedWorkshop.Values
            if($isWorkshop){[void]$list.WorkshopItems.Add($m.id)}
            [void]$item.SubItems.Add($label);[void]$item.SubItems.Add($m.file)
            $date=if($m.addedUtc){([datetime]$m.addedUtc).ToLocalTime().ToString('yyyy-MM-dd')}else{''}
            [void]$item.SubItems.Add($date)
            $item.ToolTipText=$m.file
            if($state -eq 'vip'){$item.ForeColor=$gold}
            elseif($state -eq 'off'){$item.ForeColor=$muted};if($latinUI){$item.UseItemStyleForSubItems=$false;foreach($sub in $item.SubItems){$sub.ForeColor=$item.ForeColor;$sub.BackColor=$listSurface};$item.SubItems[2].Font=$monoFont}
            [void]$list.Items.Add($item)
            if($selected -contains $m.id){$item.Selected=$true}
        }
        $idx=0
        Complete-NormalOrder $script:p $script:inventory
        foreach($id in @($script:p.order)+@($script:p.normalOrder)){
            $m=$script:inventory.mods|Where-Object id -eq $id|Select-Object -First 1
            if($m -and ((Test-Protected $m) -or (Test-ConfigurableOfficial $m))){continue}
            $idx++
            $title=if($m){$m.title}else{"["+(T 'Missing')+"] $id"}
            $item=New-Object Windows.Forms.ListViewItem(('{0:00}' -f $idx));$item.Tag=$id;$item.ForeColor=$cream
            [void]$item.SubItems.Add($title)
            $isVip=$script:p.states[$id] -eq 'vip'
            $type=if($isVip){if($m -and (Test-ConfigurableOfficial $m)){(T 'VIP / Oficial')}else{'VIP'}}elseif($m -and (Test-ConfigurableOfficial $m)){(T 'Oficial')}else{'ON'}
            [void]$item.SubItems.Add($type)
            if($isVip){$item.BackColor=$gold;$item.ForeColor=$dark}
            if($m -and ($id -match '^workshop:\d+$' -or $id -in $script:workshopLocal.Values -or $id -in $script:linkedWorkshop.Values)){[void]$queue.WorkshopItems.Add($id)}
            [void]$queue.Items.Add($item);if($id -eq $queueSelected){$item.Selected=$true}
        }
    }finally{$list.EndUpdate();$queue.EndUpdate();$official.EndUpdate();Update-DrawerCaption;Update-ContextButtons;Update-Capacity}
}
function Get-CurrentCampaignId {if($script:current -eq 0){return '__default__'};if($script:current -gt 0 -and $script:inventory){return $script:inventory.campaigns[$script:current-1].id};return ''}
function Load-Current {
    if($combo.SelectedIndex -lt 0){$script:p=$null;Paint-Profile;return}
    $script:current=$combo.SelectedIndex
    $id=(Get-CurrentCampaignId)
    $script:p=Resolve-Profile $script:store $script:inventory $id;$reset.Enabled=[bool]$script:p
    $script:dirty=$false;Paint-Profile
    Save-UiPreference $script:edition $id
    $state=Get-EngineState $script:edition
    $origin=if($ContextTest -and (Test-ContextInstalled $script:inventory $script:game)){T 'Integracao instalada - experimental.'}elseif($state){(T 'Integracao instalada - experimental.')}elseif($script:inventory.bridge.known){(T 'Bridge preservada. Aplicar INI = teste normal; VIP nao aplicado.')}else{(T 'Perfil local. Aplicar INI = teste normal; VIP nao aplicado.')}
    if($ContextTest -and (Test-VMMiOwner $script:game)){$origin="VMMi | Live profiles"};if($script:store.profiles.ContainsKey($id)){$origin=(T 'Perfil individual.')+' '+$origin}elseif($script:store.default){$origin=(T 'Perfil padrao.')+' '+$origin};Set-Status $origin
}
function Reload-Inventory {
    if(!(Can-Discard)){return}
    try{
        if(!$script:game){return}
        if($ContextTest){Initialize-LocalDirectory $script:game}
        $new=Get-Inventory $script:game $script:edition $script:configPath
        $engineState=Get-EngineState $script:edition
        if($engineState -and $engineState.game -eq $script:game){$snap=Read-LoadPaths (Join-Path $engineState.backup 'cam_mod.ini');$new.native=@($snap.native);$new.bridge.known=[bool]$engineState.bridgeKnown}
        if(!$script:store.default -and $new.config -and (Test-Path -LiteralPath $new.config)){
            $capture=$new
            $nativeTestPath=Get-NativeTestStatePath $script:edition
            $probePath=Join-Path $script:game 'local\menu\lua\modscript.lua'
            $experimental=(Test-Path -LiteralPath $probePath) -and ((Get-Content -LiteralPath $probePath -Raw) -match 'VMM NATIVE PROBE')
            if($experimental -or (Test-Path -LiteralPath $nativeTestPath)){
                # Never turn a temporary test into the player's default.
                $capture=$null
                if(Test-Path -LiteralPath $nativeTestPath){
                    $test=Get-Content -LiteralPath $nativeTestPath -Raw|ConvertFrom-Json
                    if($test.config -eq $new.config){
                        $capture=Get-Inventory $script:game $script:edition $new.config
                        $capture.native=@(foreach($part in $test.original.Split('+')){
                            if($part -match '(?i)^kpf:/mods/([^/\\:]+)$'){[IO.Path]::GetFileNameWithoutExtension($Matches[1]).ToLowerInvariant()}
                        })
                        $capture.priority=@()
                    }
                }
            }
            if($capture){
                if($ContextTest){$script:store=New-ObservedContextStore $capture $script:game}else{$script:store.default=New-NativeDefault $capture}

            }
        }
        $nativeMerge=@{count=0;skipped=0}
        $script:vmmiRead=$null
        if($ContextTest -and (Test-VMMiOwner $script:game)){
            $script:vmmiRead=Read-VMMiStore $new $script:game
            $script:store=$script:vmmiRead.store
            Write-UiLog ("VMMi live profiles read: "+$script:vmmiRead.count+"; missing mods: "+($script:vmmiRead.missing -join ',')+"; unmapped campaigns: "+($script:vmmiRead.unmapped -join ','))
        }elseif($ContextTest){$nativeMerge=Merge-NativeContextChanges $script:store $new $script:game}
        $script:workshopLocal=@{}
        $wsWarning=''
        if($ContextTest -and !$SmokeTest -and $script:edition -eq 'Steam' -and !(Test-VMMiOwner $script:game)){
            $ws=Sync-WorkshopLinks $new $script:game
            $script:workshopLocal=$ws.map
            if($ws.map.Count){
                $new=Get-Inventory $script:game $script:edition $new.config
                [void](Convert-WorkshopStore $script:store $ws.map)
            }
            if($ws.orphans.Count){
                [void](Clear-WorkshopOrphanStore $script:store $ws.orphans)
                $wsWarning=(T 'Workshop orphan pending') -f $ws.orphans.Count
                Write-UiLog ("Workshop orphans pending: "+($ws.orphans.Keys -join ', '))
            }
            if($ws.warnings.Count){$wsWarning=(@($wsWarning)+@($ws.warnings)|Where-Object {$_}) -join '; ';Write-UiLog $wsWarning}
            if($ws.created -or $ws.updated){Write-UiLog ("Workshop links created={0} updated={1}" -f $ws.created,$ws.updated)}
        }
        $previous=$null
        if($script:inventory -and $script:current -ge 0){$previous=(Get-CurrentCampaignId)}
        if(!$previous){$previous=$script:uiPrefs.campaigns[$script:edition]}
        $script:inventory=$new;$script:linkedWorkshop=Get-UiLinkedWorkshop $new;$script:busy=$true
        $combo.Items.Clear();[void]$combo.Items.Add((T 'Perfil padrao'))
        $target=Get-UiCampaignIndex $new.campaigns $previous
        foreach($c in $new.campaigns){[void]$combo.Items.Add("$($c.title) [$($c.source)]")}
        $script:current=-1
        if($combo.Items.Count){$combo.SelectedIndex=[Math]::Min($target,$combo.Items.Count-1)}
        $pathLabel.Text=$script:game
        $script:dirty=$false
        Load-Current
        if(!$combo.Items.Count){Set-Status (T 'Nenhuma campanha encontrada.')}
        elseif($nativeMerge.count -gt 0){Set-Status ((T 'Native changes imported') -f ($nativeMerge.changed.Count)) 'warning'}
        elseif($nativeMerge.skipped -gt 0){Set-Status (T 'Native context uncertain') 'warning'}
        if($wsWarning){Set-Status $wsWarning 'warning'}
    }catch{Notify-Error $_}finally{$script:busy=$false}
}
function Select-Game {
    if(!(Can-Discard)){return}
    $d=New-Object Windows.Forms.FolderBrowserDialog
    $d.Description=(T 'Selecione a pasta que contem Thief1Remastered.exe')
    if($d.ShowDialog() -eq 'OK'){
        if(!(Test-Path -LiteralPath (Join-Path $d.SelectedPath 'Thief1Remastered.exe'))){Set-Status (T 'Pasta invalida.') 'warning';return}
        $script:game=$d.SelectedPath;$script:dirty=$false;Reload-Inventory
    }
    $d.Dispose()
}
function Get-SelectedMod {
    if($queue.SelectedItems.Count){return $queue.SelectedItems[0].Tag}
    if($list.SelectedItems.Count){return $list.SelectedItems[0].Tag};if($script:officialExpanded -and $official.SelectedItems.Count){return $official.SelectedItems[0].Tag}
    return $null
}
function Get-SelectedMods {
    if($queue.SelectedItems.Count){return @($queue.SelectedItems|ForEach-Object {$_.Tag})}
    if($list.SelectedItems.Count){return @($list.SelectedItems|ForEach-Object {$_.Tag})}
    if($script:officialExpanded -and $official.SelectedItems.Count){return @($official.SelectedItems|ForEach-Object {$_.Tag})}
}
function Test-EditableSelection([string]$id){
    if(!$script:p -or !$script:inventory){return $false}
    $m=$script:inventory.mods|Where-Object id -eq $id|Select-Object -First 1
    return [bool]($m -and !(Test-Protected $m) -and !(Test-ConfigurableOfficial $m))
}
function Change-State([string]$state){
    if(!$script:p){return}
    $ids=@(Get-SelectedMods)
    if(!$ids.Count){return}
    foreach($id in $ids){
        if(!(Test-EditableSelection $id)){
            if($state -ne 'off' -or $script:p.states[$id] -notin 'normal','vip' -or $id -in 'thiefee.kpf','ttm_hd.kpf','t1rsfx.kpf','t1fixed.kpf' -or @($script:inventory.mods|Where-Object id -eq $id).Count){return}
        }
    }
    foreach($id in $ids){Set-ModState $script:p $id $state}
    Complete-NormalOrder $script:p $script:inventory
    $script:dirty=$true;Paint-Profile;Set-Status (T 'Alteracoes nao salvas.')
}
function Save-CurrentStore($next){
    if($ContextTest -and (Test-VMMiOwner $script:game)){
        if(!$script:vmmiRead){throw 'Refresh integrated profiles before saving.'}
        $script:vmmiRead=Write-VMMiStore $next $script:inventory $script:game $script:vmmiRead.payload
    }else{Write-Store $next $script:storePath}
}
function Set-GlobalSelection([string]$state){
    if($script:dirty){Set-Status (T 'Save before global') 'warning';return}
    $ids=@(Get-SelectedMods)
    if(!$ids.Count){return}
    if(!(Confirm-Action ((T 'Global confirmation') -f ($ids -join ', ')))){return}
    try{
        $next=New-GlobalModStore $script:store $script:inventory $ids $state
        if($ContextTest){[void](Compile-Context $next $script:inventory (Join-Path $PSScriptRoot 'ContextRuntime.lua'))}
        Save-CurrentStore $next;$script:store=$next;Load-Current;Set-Status (T 'Global saved') 'success'
    }catch{Notify-Error $_}
}
function Select-QueueId([string]$id){foreach($item in @($list.SelectedItems)){$item.Selected=$false}
    foreach($item in $queue.Items){if($item.Tag -eq $id){$item.Selected=$true;$item.EnsureVisible();break}}
}
function Show-OrderAdvisory {
    if($ContextTest -and (Test-ContextOrderWarning $script:p $script:inventory)){Set-Status (T 'Official order advisory') 'warning'}
    else{Set-Status (T 'Prioridade alterada - salve a campanha.')}
}
function Confirm-OrderAdvisory {
    if(!$ContextTest -or !(Test-ContextOrderWarning $script:p $script:inventory)){return $true}
    return (Confirm-Action ((T 'Official order advisory')+[Environment]::NewLine+[Environment]::NewLine+(T 'Official order confirm')))
}
# Reorder only community rows visible in the queue; leave official slots untouched.
function Move-VisibleQueue([string]$id,[string]$target){
    if(!$script:p -or $id -eq $target -or $script:p.states[$id] -ne $script:p.states[$target]){return $false}
    $key=if($script:p.states[$id] -eq 'vip'){'order'}else{'normalOrder'}
    $a=@($script:p[$key])
    $visible=@($queue.Items|ForEach-Object {$_.Tag})
    $slots=@(for($i=0;$i -lt $a.Count;$i++){if($a[$i] -in $visible){$i}})
    $ids=@($slots|ForEach-Object {$a[$_]})
    $from=[array]::IndexOf($ids,$id);$to=[array]::IndexOf($ids,$target)
    if($from -lt 0 -or $to -lt 0){return $false}
    $new=New-Object System.Collections.ArrayList
    $new.AddRange($ids);$new.RemoveAt($from);$new.Insert($to,$id)
    for($i=0;$i -lt $slots.Count;$i++){$a[$slots[$i]]=$new[$i]}
    $script:p[$key]=$a
    return $true
}
function Shift-Queue([int]$delta){
    if(!$script:p -or !$queue.SelectedItems.Count){return}
    $id=$queue.SelectedItems[0].Tag
    $rows=@($queue.Items|Where-Object {$script:p.states[$_.Tag] -eq $script:p.states[$id]}|ForEach-Object {$_.Tag})
    $i=[array]::IndexOf($rows,$id);$j=$i+$delta
    if($i -ge 0 -and $j -ge 0 -and $j -lt $rows.Count -and (Move-VisibleQueue $id $rows[$j])){$script:dirty=$true;Paint-Profile;Select-QueueId $id;Show-OrderAdvisory}
}
function Reset-Current {
    if(!$script:p -or !$script:store.default){Set-Status (T 'Perfil padrao ainda nao capturado.');return}
    $current=Get-CurrentCampaignId
    if(!$current){return}
    $global=$current -eq '__default__'
    $message=if($global){T 'Reset default profile clean'}else{T 'Remover a personalizacao desta campanha e voltar ao perfil padrao salvo?'}
    if(!(Confirm-Action $message)){return}
    try{
        $next=New-Store
        $next.default=if($global){New-OfficialDefault $script:inventory}else{Copy-Profile $script:store.default}
        foreach($id in $script:store.profiles.Keys){if($id -ne $current){$next.profiles[$id]=Copy-Profile $script:store.profiles[$id]}}
        Save-CurrentStore $next
        $script:store=$next;Load-Current;Show-Saved
        if($global){Set-Status (T 'Default reset not applied') 'success'}else{Set-Status (T 'Perfil individual removido. Campanha usa o padrao.') 'success'}
    }catch{Notify-Error $_}
}
function Commit-Profile([bool]$all,[switch]$SilentToast){
    if(!$script:p){return}
    if(!$SilentToast -and !(Confirm-OrderAdvisory)){return}
    if($all -and !(Confirm-Action (T 'Substituir TODOS os perfis individuais pelo atual? Ele sera o padrao tambem para novas campanhas.'))){return}
    try{
        $next=New-Store
        if($script:store.default){$next.default=Copy-Profile $script:store.default}
        foreach($id in $script:store.profiles.Keys){$next.profiles[$id]=Copy-Profile $script:store.profiles[$id]}
        if((Get-CurrentCampaignId) -eq '__default__' -and !$all){$next.default=Copy-Profile $script:p}else{Save-Profile $next $script:p (Get-CurrentCampaignId) $all}
        $engineState=Get-EngineState $script:edition
        
        Save-CurrentStore $next
        $script:store=$next;$script:dirty=$false
        Update-Capacity
        if(!$SilentToast){Show-Saved}
        if($all){Set-Status (T 'Perfil global salvo para todas as campanhas.') 'success'}elseif((Get-CurrentCampaignId) -eq '__default__'){Set-Status (T 'Perfil padrao salvo.') 'success'}else{Set-Status (T 'Perfil individual salvo.') 'success'}
    }catch{Notify-Error $_}
}
function Export-Profiles {
    if($script:dirty){Set-Status (T 'Salve as alteracoes antes de exportar.');return}
    $d=New-Object Windows.Forms.SaveFileDialog
    $d.Filter='Perfil JSON (*.json)|*.json';$d.FileName='thief-vip-profiles.json'
    if($d.ShowDialog() -eq 'OK'){try{
        if([IO.Path]::GetExtension($d.FileName) -ine '.json'){throw (T 'Use JSON')}
        if($script:game -and $d.FileName.StartsWith(($script:game.TrimEnd('\')+'\'),[StringComparison]::OrdinalIgnoreCase)){throw (T 'Export outside')}
        Write-Store $script:store $d.FileName;Set-Status (T 'Perfis exportados.') 'success'
    }catch{Notify-Error $_}}
    $d.Dispose()
}
function Import-Profiles {
    if(!(Can-Discard)){return}
    $d=New-Object Windows.Forms.OpenFileDialog;$d.Filter='Perfil JSON (*.json)|*.json'
    if($d.ShowDialog() -eq 'OK'){try{
        if((Get-Item -LiteralPath $d.FileName).Length -gt 2097152){throw (T 'File too large')}
        $next=Read-Store $d.FileName
        if(Confirm-Action (T 'Substituir os perfis salvos pelos perfis importados?')){
            
            Save-CurrentStore $next;$script:store=$next;Load-Current;Show-Saved;Set-Status (T 'Perfis importados.') 'success'
        }
    }catch{Notify-Error $_}}
    $d.Dispose()
}
function Export-ModListUI {
    if(!$script:p){return}
    $dialog=New-Object Windows.Forms.SaveFileDialog
    $dialog.Filter='VMM ModList (*.vmm)|*.vmm';$dialog.FileName='Minha-ModList.vmm';$dialog.AddExtension=$true
    if($dialog.ShowDialog() -eq 'OK'){
        try{
            if([IO.Path]::GetExtension($dialog.FileName) -ine '.vmm'){throw (T 'Use VMM')}
            if($dialog.FileName.StartsWith(($script:game.TrimEnd('\')+'\'),[StringComparison]::OrdinalIgnoreCase)){throw (T 'Export outside')}
            $data=New-ModList $script:p $script:inventory ([IO.Path]::GetFileNameWithoutExtension($dialog.FileName))
            Write-AtomicText $dialog.FileName ($data|ConvertTo-Json -Depth 12)
            Set-Status (T 'ModList exportada; nenhum arquivo de mod foi copiado.') 'success'
        }catch{Notify-Error $_}
    }
    $dialog.Dispose()
}
function Import-ModListUI {
    if(!$script:p){return}
    if(!(Can-Discard)){return}
    $dialog=New-Object Windows.Forms.OpenFileDialog;$dialog.Filter='VMM ModList (*.vmm)|*.vmm'
    if($dialog.ShowDialog() -eq 'OK'){
        try{
            $data=Read-ModList $dialog.FileName
            $result=Apply-ModList $data $script:inventory
            $msg=(T 'Import ModList prompt') -f $data.name
            if($result.missing.Count){$msg+=[Environment]::NewLine+[Environment]::NewLine+(T 'Missing mods')+[Environment]::NewLine+($result.missing -join [Environment]::NewLine)}
            $script:p=$result.profile;$script:dirty=$true;Paint-Profile
            $note=(T 'ModList loaded') -f $result.missing.Count
            if($result.missing.Count){$note+=' '+($result.missing -join ', ');Set-Status $note 'warning';Write-UiLog $note}else{Set-Status $note 'success'}
        }catch{Notify-Error $_}
    }
    $dialog.Dispose()
}
function Show-Diagnostics {
    if(!$script:inventory){return}
    $integrated=if($ContextTest){(Test-Path -LiteralPath (Get-ContextStatePath $script:edition))}else{[bool](Get-EngineState $script:edition)}
    $lines=@((T 'Edition')+": "+$script:edition,(T 'Game')+": "+$script:game,(T 'Config label')+": "+$script:inventory.config,(T 'Profiles')+": "+$script:storePath,(T 'Reference mods')+": "+($script:inventory.native -join ', '),(T 'INI VIP')+": "+($script:inventory.rawPriority -join ' + '),(T 'Integration')+": "+$integrated,(T 'Runtime warning'))
    $lines+=@($script:inventory.warnings)
    [void][Windows.Forms.MessageBox]::Show(($lines -join [Environment]::NewLine),(T 'Diagnostico'))
}
function Toggle-Vip {if(!$vip.Enabled){return};$ids=@(Get-SelectedMods);if(!$ids.Count){return};if(@($ids|Where-Object {$script:p.states[$_] -ne 'vip'}).Count){Change-State 'vip'}else{Change-State 'normal'}}
function Remove-Vip {
    if(!$script:p){return}
    $id=Get-SelectedMod
    if(!$id){return}
    if($script:p.states[$id] -ne 'vip' -or !(@($script:inventory.mods|Where-Object id -eq $id).Count)){return}
    Set-ModState $script:p $id 'normal'
    Complete-NormalOrder $script:p $script:inventory
    $script:dirty=$true;Paint-Profile;Set-Status (T 'VIP removido. Mod continua ligado.')
}
function Select-Config {
    if(!(Can-Discard)){return}
    $d=New-Object Windows.Forms.OpenFileDialog
    $d.Filter='cam_mod.ini|cam_mod.ini'
    if($d.ShowDialog() -eq 'OK'){
        $script:configPath=$d.FileName;$script:dirty=$false;Reload-Inventory
    }
    $d.Dispose()
}
function Read-CurrentVIP {
    if(!$script:p -or !$script:inventory.config){return}
    if(!(Can-Discard)){return}
    $snap=Read-LoadPaths $script:inventory.config
    $script:inventory.priority=@($snap.priority)
    $missing=@(Import-CurrentPriority $script:p $script:inventory)
    $script:dirty=$true;Paint-Profile
    Set-Status ((T 'VIP read') -f ($missing -join ', '))
}
function Install-Current([switch]$AllCampaigns) {
    if($ContextTest -and (Test-VMMiOwner $script:game)){
        if(!$script:p -or !$script:inventory){return}
        if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){Set-Status (T 'Close game before apply') 'warning';return}
        if(($script:dirty -or $AllCampaigns) -and !(Confirm-OrderAdvisory)){return}
        if($AllCampaigns -and !(Confirm-Action (T 'Substituir TODOS os perfis individuais pelo atual? Ele sera o padrao tambem para novas campanhas.'))){return}
        try{
            $candidate=New-Store
            $candidate.default=Copy-Profile $script:store.default
            foreach($id in $script:store.profiles.Keys){$candidate.profiles[$id]=Copy-Profile $script:store.profiles[$id]}
            $id=Get-CurrentCampaignId
            if($AllCampaigns){$candidate.default=Copy-Profile $script:p;$candidate.profiles=@{}}
            elseif($script:dirty){if($id -eq '__default__'){$candidate.default=Copy-Profile $script:p}else{Save-Profile $candidate $script:p $id $false}}
            Save-CurrentStore $candidate
            $script:store=$script:vmmiRead.store;$script:dirty=$false
            Load-Current;Show-Applied
            Set-Status "VMMi | Shared profiles saved. Applied on next game launch." 'success'
        }catch{Notify-Error $_}
        return
    }
    if($ContextTest){

        if(!$script:inventory -or !$script:p){return}
        try{Assert-ContextEditionConfig $script:edition $script:game $script:inventory.config}catch{Notify-Error $_;return}
        if(Get-Process -Name Thief1Remastered -ErrorAction SilentlyContinue){Set-Status (T 'Close game before apply') 'warning';return}
        if($script:edition -eq 'Steam' -and !$SmokeTest){
            try{
                $fresh=Get-Inventory $script:game $script:edition $script:inventory.config
                $ws=Sync-WorkshopLinks $fresh $script:game
                if($ws.warnings.Count){Write-UiLog ($ws.warnings -join '; ')}
                $script:workshopLocal=$ws.map
                if($ws.map.Count){
                    $script:inventory=Get-Inventory $script:game $script:edition $fresh.config
                    $script:linkedWorkshop=Get-UiLinkedWorkshop $script:inventory
                    [void](Convert-WorkshopStore $script:store $ws.map)
                    if((Convert-WorkshopProfile $script:p $ws.map) -gt 0){$script:dirty=$true}
                    Complete-NormalOrder $script:p $script:inventory
                }
                if($ws.orphans.Count){
                    [void](Clear-WorkshopOrphanStore $script:store $ws.orphans)
                    if((Clear-WorkshopOrphanProfile $script:p $ws.orphans) -gt 0){$script:dirty=$true}
                }
                # Never silently apply a direct Workshop path when its local mirror failed.
                $candidateProfiles=@($script:p,$script:store.default)+@($script:store.profiles.Values)
                foreach($profile in $candidateProfiles){
                    if(!$profile){continue}
                    foreach($id in $profile.states.Keys){
                        if($id -match '^workshop:\d+$' -and $profile.states[$id] -ne 'off' -and !$ws.map.ContainsKey($id)){throw ("Workshop local link unavailable: $id. "+($ws.warnings -join '; '))}
                    }
                }
            }catch{Notify-Error $_;return}
        }
        Update-Capacity
        if($script:capacity -and ($script:capacity.vip -gt 255 -or $script:capacity.paths -gt 63)){$detail=(T 'Capacity detail') -f $script:capacity.normal,$script:capacity.vip,$script:capacity.paths
            Set-Status ((T 'Capacity exceeded')+' '+$detail) 'error'
            Write-UiLog $detail
            [void][Windows.Forms.MessageBox]::Show(((T 'Capacity exceeded')+[Environment]::NewLine+[Environment]::NewLine+$detail),(T 'Diagnostico'),'OK','Warning')
            return}
        if(Get-Process -Name Thief1Remastered -ErrorAction SilentlyContinue){Set-Status (T 'Close game before apply') 'warning';return}
        if(($script:dirty -or $AllCampaigns) -and !(Confirm-OrderAdvisory)){return}
        if($AllCampaigns -and !(Confirm-Action (T 'Substituir TODOS os perfis individuais pelo atual? Ele sera o padrao tambem para novas campanhas.'))){return}
        if($AllCampaigns){
            try{
                $candidate=New-Store;$candidate.default=Copy-Profile $script:p
                [void](Compile-Context $candidate $script:inventory (Join-Path $PSScriptRoot 'ContextRuntime.lua'))
                # Keep the previous store intact until game configuration has been installed.
                [void](Install-ContextTest $candidate $script:inventory $script:game (Join-Path $PSScriptRoot 'ContextRuntime.lua'))
                Write-Store $candidate $script:storePath
                $script:store=$candidate;$script:dirty=$false
                if($script:edition -eq 'Steam' -and !$SmokeTest -and $ws -and $ws.orphans.Count){
                    $cleanup=Remove-WorkshopOrphans $script:inventory $script:game $ws.orphans $script:store
                    if($cleanup.removed){Write-UiLog ("Workshop orphan links removed="+$cleanup.removed);Reload-Inventory}
                    if($cleanup.warnings.Count){Write-UiLog ($cleanup.warnings -join '; ')}
                }
                Load-Current
                Show-Applied
                if($cleanup -and $cleanup.warnings.Count){Set-Status ($cleanup.warnings -join '; ') 'warning'}
                Write-UiLog 'Global profile applied and saved'
            }catch{Notify-Error $_}
            return
        }
        if($script:dirty){
            try{
                $candidate=New-Store
                if($script:store.default){$candidate.default=Copy-Profile $script:store.default}
                foreach($key in $script:store.profiles.Keys){$candidate.profiles[$key]=Copy-Profile $script:store.profiles[$key]}
                if((Get-CurrentCampaignId) -eq '__default__'){$candidate.default=Copy-Profile $script:p}else{Save-Profile $candidate $script:p (Get-CurrentCampaignId) $false}
                [void](Compile-Context $candidate $script:inventory (Join-Path $PSScriptRoot 'ContextRuntime.lua'))
            }catch{Notify-Error $_;return}
            Commit-Profile $false -SilentToast
            if($script:dirty){return}
        }
        # Apply was explicitly requested; no extra confirmation.
        try{
            [void](Install-ContextTest $script:store $script:inventory $script:game (Join-Path $PSScriptRoot 'ContextRuntime.lua'))
            Write-Store $script:store $script:storePath
            $cleanup=$null
            if($script:edition -eq 'Steam' -and !$SmokeTest -and $ws -and $ws.orphans.Count){
                $cleanup=Remove-WorkshopOrphans $script:inventory $script:game $ws.orphans $script:store
                if($cleanup.removed){
                    Write-UiLog ("Workshop orphan links removed="+$cleanup.removed)
                    Reload-Inventory
                }
                if($cleanup.warnings.Count){Write-UiLog ($cleanup.warnings -join '; ')}
            }
            Show-Applied
            if($cleanup -and $cleanup.removed){Set-Status ((T 'Workshop orphan removed') -f $cleanup.removed) 'success'}
            if($cleanup -and $cleanup.warnings.Count){Set-Status ($cleanup.warnings -join '; ') 'warning'}
        }catch{Notify-Error $_}
        return
    }
    if(Test-Path -LiteralPath (Get-ContextStatePath $script:edition)){Set-Status 'Restaure primeiro o teste contextual.';return}
    if(!$script:inventory -or !$script:p){return}
    if($script:dirty){Set-Status 'Salve o perfil antes de aplicar o INI.';return}
    try{
        $chain=Get-NormalTestChain $script:p $script:inventory (Read-RawChains $script:inventory.config)
        $msg="Teste nativo da campanha selecionada (somente NORMAL, sem VIP do VMM). Feche o jogo. A ordem vale globalmente ate nova aplicacao; a Bridge original permanece intacta."+[Environment]::NewLine+[Environment]::NewLine+($chain.Split('+') -join [Environment]::NewLine)
        if(!(Confirm-Action $msg)){return}
        [void](Apply-NativeTest $script:p $script:inventory $script:edition)
        Set-Status 'INI aplicado externamente. Abra o jogo; teste normal global, sem runtime VMM.'
    }catch{Notify-Error $_}
}
function Restore-CurrentEngine {
    if($ContextTest -and (Test-VMMiOwner $script:game)){Set-Status "VMMi | Integrated runtime protected." 'warning';return}
    if(!(Test-Path -LiteralPath (Get-ContextStatePath $script:edition)) -and !(Test-Path -LiteralPath (Get-EngineStatePath $script:edition)) -and !(Test-Path -LiteralPath (Get-NativeTestStatePath $script:edition))){
        Set-Status (T 'Already restored') 'success'
        return
    }
    if(!(Confirm-Action (T 'Restaurar a ordem nativa anterior? KPFs, Bridge e perfis preservados.'))){return}
    try{
        if($ContextTest -and (Test-Path -LiteralPath (Get-ContextStatePath $script:edition))){Restore-ContextTest $script:edition}elseif(Get-EngineState $script:edition){Restore-Engine $script:edition}else{Restore-NativeTest $script:edition}
        Reload-Inventory;Set-Status (T 'Ordem nativa restaurada.') 'success'
    }catch{Notify-Error $_}
}
function Update-ColumnHeaders {
    $headers=@((T 'Mod'),(T 'Estado'),(T 'Arquivo'),(T 'Date column'))
    for($i=0;$i -lt 4;$i++){
        $list.Columns[$i].Text=$headers[$i]
        if($i -eq $script:sortCol){$list.Columns[$i].Text+=' '+[char]$(if($script:sortDesc){0x25BC}else{0x25B2})}
    }
    $listHeader.Invalidate()
}
function Set-ColumnOrder([int]$column){
    if($column -lt 0 -or $column -gt 3){return}
    if($script:sortCol -eq $column){$script:sortDesc=!$script:sortDesc}else{$script:sortCol=$column;$script:sortDesc=$column -eq 3}
    if(!$SmokeTest){
        $script:uiPrefs.sortCol=$script:sortCol;$script:uiPrefs.sortDesc=$script:sortDesc
        $script:uiPrefs.dateSort=if($script:sortCol -eq 3){if($script:sortDesc){1}else{2}}else{0}
        try{Write-Store $script:uiPrefs $script:uiPrefsPath}catch{Write-UiLog ('Sort preference not saved: '+$_)}
    }
    Update-ColumnHeaders
    if($script:p){Paint-Profile}
}
Update-ColumnHeaders
$tip.SetToolTip($listHeader,(T 'Sort date tip'))
$search.Add_TextChanged({if($script:p){Paint-Profile}})
$queue.Add_ItemDrag({param($sender,$e);if($e.Item.Tag){[void]$queue.DoDragDrop([string]$e.Item.Tag,[Windows.Forms.DragDropEffects]::Move)}})
$queue.Add_DragOver({param($sender,$e)
    $e.Effect=[Windows.Forms.DragDropEffects]::None
    if(!$script:p -or !$e.Data.GetDataPresent([string])){return}
    $id=[string]$e.Data.GetData([string]);$pt=$queue.PointToClient([Drawing.Point]::new($e.X,$e.Y));$target=$queue.GetItemAt($pt.X,$pt.Y)
    if($target -and $script:p.states[$id] -eq $script:p.states[$target.Tag]){$e.Effect=[Windows.Forms.DragDropEffects]::Move}
})
$queue.Add_DragDrop({param($sender,$e)
    if(!$script:p -or !$e.Data.GetDataPresent([string])){return}
    $id=[string]$e.Data.GetData([string]);$pt=$queue.PointToClient([Drawing.Point]::new($e.X,$e.Y));$target=$queue.GetItemAt($pt.X,$pt.Y)
    if(!$target -or $script:p.states[$id] -ne $script:p.states[$target.Tag]){return}
    if(Move-VisibleQueue $id ([string]$target.Tag)){$script:dirty=$true;Paint-Profile;Select-QueueId $id;Show-OrderAdvisory}
})
$list.Add_SelectedIndexChanged({if($list.Focused -and $list.SelectedItems.Count){foreach($item in @($queue.SelectedItems)+@($official.SelectedItems)){$item.Selected=$false}};Update-ContextButtons})
$queue.Add_SelectedIndexChanged({if($queue.Focused -and $queue.SelectedItems.Count){foreach($item in @($list.SelectedItems)+@($official.SelectedItems)){$item.Selected=$false}};Update-ContextButtons})
$official.Add_SelectedIndexChanged({if($official.Focused -and $official.SelectedItems.Count){foreach($item in @($queue.SelectedItems)+@($list.SelectedItems)){$item.Selected=$false}};Update-ContextButtons})
$list.Add_KeyDown({param($sender,$e);if($e.Control -and $e.KeyCode -eq 'A'){foreach($row in $list.Items){$row.Selected=$true};$e.SuppressKeyPress=$true}})
$list.Add_ColumnClick({param($sender,$e) Set-ColumnOrder $e.Column;$listHeader.Invalidate()})
$listHeader.Add_ColumnChosen({param($sender,$e) Set-ColumnOrder $e.Column;$listHeader.Invalidate()})
$editionBox.Add_SelectedIndexChanged({
    if($script:busy){return}
    if(!(Can-Discard)){
        $script:busy=$true;$editionBox.SelectedItem=$script:edition;$script:busy=$false;return
    }
    $script:edition=[string]$editionBox.SelectedItem
    Save-UiPreference $script:edition
    $script:linkedWorkshop=@{}
$script:workshopLocal=@{}
    $script:configPath=''
    $script:game=Find-Game $script:edition
    $script:storePath=Join-Path $env:LOCALAPPDATA $(if($script:edition -eq 'Steam'){'ThiefVIPPriorityManager\profiles-v1.json'}else{'ThiefVIPPriorityManager\profiles-gog-v1.json'})
    if($ContextTest){$script:storePath=Join-Path $env:LOCALAPPDATA ('ThiefVIPPriorityManager\context-profiles-'+$script:edition+'.json')};$script:store=New-Store;$script:dirty=$false
    if(Test-Path -LiteralPath $script:storePath){try{$script:store=Read-Store $script:storePath}catch{Notify-Error $_;return}}
    $script:inventory=$null;$script:p=$null;$script:current=-1
    $script:busy=$true;$combo.Items.Clear();$script:busy=$false
    $list.Items.Clear();$queue.Items.Clear();$official.Items.Clear();$list.WorkshopItems.Clear();$queue.WorkshopItems.Clear();Update-DrawerCaption;Update-ContextButtons
    if($script:game){Reload-Inventory}else{$pathLabel.Text=(T 'Locate edition') -f $script:edition;Set-Status (T 'Nenhuma instalacao detectada automaticamente.')}
})
$combo.Add_SelectedIndexChanged({
    if($script:busy){return}
    if(!(Can-Discard)){
        $script:busy=$true;$combo.SelectedIndex=$script:current;$script:busy=$false;return
    }
    Load-Current
})
if($ContextTest){$install.Text=(T 'Apply save button'); $form.Text='VIP Mod Manager | v0.4.0 RC2'}
function Show-VipHelp {
    $h=New-Object Windows.Forms.Form
    $h.Text=T 'O que e VIP?';$h.ClientSize=[Drawing.Size]::new(700,345);$h.FormBorderStyle='FixedDialog';$h.MaximizeBox=$false;$h.MinimizeBox=$false;$h.StartPosition='CenterParent';$h.BackColor=$dark;$h.ForeColor=$cream;$h.Font=$form.Font
    $intro=New-Object Windows.Forms.Label;$intro.Text=T 'VIP intro';[void](Put $intro 22 20 656 62 $h)
    $chart=New-Object Windows.Forms.Panel;$chart.BackColor=$panel;[void](Put $chart 22 87 656 119 $h)
    $chart.Add_Paint({
        param($sender,$e)
        $g=$e.Graphics;$g.SmoothingMode='AntiAlias'
        $font=[Drawing.Font]::new('Segoe UI',11,[Drawing.FontStyle]::Bold);$small=[Drawing.Font]::new('Segoe UI',9)
        $fmt=[Drawing.StringFormat]::new();$fmt.Alignment='Center';$fmt.LineAlignment='Center'
        $pen=[Drawing.Pen]::new($muted,2);$pen.EndCap='ArrowAnchor'
        $brush=[Drawing.SolidBrush]::new($cream);$goldBrush=[Drawing.SolidBrush]::new($gold);$darkBrush=[Drawing.SolidBrush]::new($dark);$grayBrush=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(45,45,45))
        try{
            $g.DrawString((T 'Maior prioridade'),$small,$goldBrush,[Drawing.RectangleF]::new(4,5,200,24),$fmt)
            $g.DrawString((T 'Menor prioridade'),$small,$brush,[Drawing.RectangleF]::new(452,5,200,24),$fmt)
            $labels=@((T 'Mods VIP'),(T 'Campanha / FM'),(T 'Mods normais'))
            for($i=0;$i -lt 3;$i++){
                $x=8+222*$i;$rect=[Drawing.RectangleF]::new($x,36,196,65)
                $g.FillRectangle($(if($i -eq 0){$goldBrush}else{$grayBrush}),$rect)
                $g.DrawString($labels[$i],$font,$(if($i -eq 0){$darkBrush}else{$brush}),$rect,$fmt)
                if($i -lt 2){$g.DrawLine($pen,$x+198,68,$x+219,68)}
            }
        }finally{foreach($r in @($font,$small,$fmt,$pen,$brush,$goldBrush,$darkBrush,$grayBrush)){$r.Dispose()}}
    })
    $when=New-Object Windows.Forms.Label;$when.Text=T 'VIP when';[void](Put $when 22 219 656 62 $h)
    $motto=New-Object Windows.Forms.Label;$motto.Text=T 'VIP motto';$motto.ForeColor=$gold;$motto.Font=Ui-Font 12;[void](Put $motto 22 289 510 44 $h)
    $close=New-Object VmmUI.RoundedButton;$close.Text=T 'Fechar';$close.DialogResult='OK';$close.FlatStyle='Flat';$close.BackColor=$buttonSurface;$close.ForeColor=$cream;[void](Put $close 558 289 120 35 $h);$h.AcceptButton=$close
    if($SmokeTest){$h.CreateControl();$bitmap=[Drawing.Bitmap]::new(656,119);try{$chart.DrawToBitmap($bitmap,[Drawing.Rectangle]::new(0,0,656,119))}finally{$bitmap.Dispose()}}else{[void]$h.ShowDialog($form)}
    $h.Dispose()
}
foreach($ctl in @($pick,$help,$restore,$read,$cfgBtn)){$ctl.Visible=$false}
function Manage-Integrated {
    try{
        if($script:edition -ne 'Steam' -or !$script:game){throw (T 'VMMi Steam only')}
        if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw (T 'Close game before apply')}
        if($script:dirty){throw (T 'Save before global')}
        $installed=Test-VMMiOwner $script:game
        $legacy=Test-Path -LiteralPath (Get-ContextStatePath $script:edition)
        $mode=if($installed){'Uninstall-Integrated.ps1'}elseif($legacy){'Migrate-Desktop.ps1'}else{'Install-Integrated.ps1'}
        $helper=Join-Path $PSScriptRoot $mode
        $check=& $helper -Game $script:game -CheckOnly
        if($check.Status -ne 'Ready'){throw 'Integrated preflight failed.'}
        $message=if($installed){T 'VMMi remove confirm'}elseif($legacy){T 'VMMi migrate confirm'}else{T 'VMMi install confirm'}
        if($installed -and $check.AutoSync){$message+=[Environment]::NewLine+[Environment]::NewLine+(T 'VMMi exit Steam')}
        if(!(Confirm-Action $message)){return}
        $result=& $helper -Game $script:game
        $expected=if($installed){'Uninstalled'}elseif($legacy){'Migrated'}else{'Installed'}
        if($result.Status -ne $expected){throw 'Unexpected integrated operation result.'}
        Write-UiLog ("VMMi lifecycle: "+$result.Status+"; "+($result|ConvertTo-Json -Compress -Depth 4))
        $message=if($installed){T 'VMMi removed'}else{T 'VMMi installed'}
        [void][Windows.Forms.MessageBox]::Show($message,'VMM','OK','Information')
        # Do not refresh using a stale store after changing runtime ownership.
        $script:dirty=$false
        $form.Close()
    }catch{Notify-Error $_}
}
function Configure-IntegratedWorkshop {
    try{
        if($script:edition -ne 'Steam' -or !(Test-VMMiOwner $script:game)){throw 'Steam + VMM Integrated required.'}
        $cfg=Get-VMMSteamConfig
        $launcher=Join-Path $PSScriptRoot 'Start-VMMi.ps1'
        $preview=Get-VMMSteamLaunchEdit ([IO.File]::ReadAllText($cfg)) $launcher
        $disable=!$preview.changed
        $action=if($disable){'Disable Workshop AutoSync?'}else{'Enable Workshop AutoSync?'}
        $message=$action+[Environment]::NewLine+[Environment]::NewLine+'Exit Steam completely using Steam > Exit, then click Yes. Your existing game arguments are preserved. VMM will not change any other Steam settings.'
        if(!(Confirm-Action $message)){return}
        $result=Set-VMMSteamAutoSync $cfg $launcher -Disable:$disable
        $message=if($disable){'Workshop AutoSync disabled. Restart Steam.'}else{'Workshop AutoSync enabled. Restart Steam and click Play normally.'}
        Set-Status $message 'success'
        [void][Windows.Forms.MessageBox]::Show($message,'VMM','OK','Information')
    }catch{Notify-Error $_}
}
function Optimize-LoadPaths {
    try{
        if(!$script:game -or !$script:inventory -or !$script:store.default){throw (T 'Cleanup unavailable')}
        if($script:dirty){throw (T 'Save before global')}
        if(Get-Process Thief1Remastered -ErrorAction SilentlyContinue){throw (T 'Close game before apply')}
        if(!(Confirm-Action (T 'Cleanup confirm'))){return}
        $fresh=Get-Inventory $script:game $script:edition $script:inventory.config
        if(Test-VMMiOwner $script:game){
            $live=Read-VMMiStore $fresh $script:game
            if(!$live){throw (T 'Cleanup unavailable')}
            if(!$script:vmmiRead -or $live.payload -cne $script:vmmiRead.payload){throw 'Profiles changed. Refresh the Desktop first.'}
            $keep=Get-VMMiGlobalKeep $live.payload
        }else{
            $keep=Get-DesktopGlobalKeep $script:store $fresh
            foreach($id in @(Get-ContextPreviousOwned $fresh)){$keep[$id]=$true}
        }
        $result=Invoke-GlobalPathCleanup $fresh $keep
        Write-UiLog ("Global path optimization: "+($result|ConvertTo-Json -Compress))
        $script:inventory=Get-Inventory $script:game $script:edition $fresh.config
        Load-Current
        $message=(T 'Cleanup result') -f $result.removed
        Set-Status $message 'success'
        [void][Windows.Forms.MessageBox]::Show($message,'VMM','OK','Information')
    }catch{Notify-Error $_}
}
$gear=Btn '' 1063 22 35 35 {$settingsMenu.Show($gear,0,$gear.Height)};$gear.IconKind='gear';$gear.AccessibleName=T 'Configuracoes';$tip.SetToolTip($gear,(T 'Configuracoes'))
$settingsMenu=New-Object Windows.Forms.ContextMenuStrip
$settingsMenu.Font=$form.Font;$settingsMenu.BackColor=$panel;$settingsMenu.ForeColor=$cream
$settingsMenu.Renderer=[VmmUI.SettingsMenuRenderer]::new()
$commands=@(
    @{key='Localizar jogo';action={Select-Game}},
    @{key='Config. INI';action={Select-Config}},
    @{key='Ler VIP atual';action={Read-CurrentVIP}},
    @{key='Importar perfis';action={Import-Profiles}},
    @{key='Exportar perfis';action={Export-Profiles}},
    @{key='Diagnostico';action={Show-Diagnostics}},
    @{key='VMMi manage';action={Manage-Integrated}},
    @{key='Workshop AutoSync';action={Configure-IntegratedWorkshop}},
    @{key='Optimize load paths';action={Optimize-LoadPaths}},
    @{key='Restaurar';action={Restore-CurrentEngine}},
    @{key='O que e VIP?';action={Show-VipHelp}},
    @{key='GitHub Repository';action={Start-Process 'https://github.com/ricviper/Thief-VIP-Mod-Manager'}},
    @{key='Apply save all';action={if($ContextTest){Install-Current -AllCampaigns}else{Commit-Profile $true}}}
)
foreach($cmd in $commands){
    $item=$settingsMenu.Items.Add((T $cmd.key));$item.Tag=$cmd.key;$item.Add_Click($cmd.action)
}
$settingsMenu.Add_Opening({
    $available=$script:edition -eq 'Steam' -and [bool]$script:game
    $owned=$available -and (Test-VMMiOwner $script:game)
    foreach($item in $settingsMenu.Items){
        if($item.Tag -eq 'VMMi manage'){
            $item.Enabled=$available
            $item.Text=if($owned){T 'VMMi remove'}else{T 'VMMi install'}
        }
        if($item.Tag -eq 'Workshop AutoSync'){$item.Enabled=$owned}
        if($item.Tag -eq 'Optimize load paths'){$item.Enabled=[bool]($script:game -and $script:inventory -and $script:store.default)}
    }
})
$vipInfo=Btn '?' 677 580 35 35 {Show-VipHelp}
$tip.SetToolTip($search,(T 'Search cue'));$tip.SetToolTip($vipInfo,(T 'O que e VIP?'));$tip.SetToolTip($up,(T 'Subir'));$tip.SetToolTip($down,(T 'Descer'))
$up.Font=[Drawing.Font]::new('Segoe UI',16,[Drawing.FontStyle]::Bold);$down.Font=$up.Font
$normal.BackColor=$buttonSurface;$off.BackColor=$buttonSurface;$vipInfo.CornerRadius=18;$vipInfo.Font=[Drawing.Font]::new('Segoe UI',14,[Drawing.FontStyle]::Bold);$vipInfo.AccessibleName=T 'O que e VIP?'
$languageButton=Btn '' 1020 22 35 35 {$languageMenu.Show($languageButton,0,$languageButton.Height)}
$languageButton.IconKind='globe'
$languageButton.AccessibleName=T 'Language label'
$tip.SetToolTip($languageButton,(T 'Language label'))
$languageMenu=New-Object Windows.Forms.ContextMenuStrip
$languageMenu.Font=$form.Font;$languageMenu.BackColor=$panel;$languageMenu.ForeColor=$cream
$langNames=@('Português (Brasil)','English','Русский','简体中文');$langCodes=@('pt','en','ru','zh')
$script:uiScript=Join-Path $PSScriptRoot 'Launch-VMM-V034.ps1'
foreach($i in 0..3){
    $item=$languageMenu.Items.Add($langNames[$i]);$item.Tag=$langCodes[$i];$item.Checked=($item.Tag -eq $script:lang)
    $item.Add_Click({
        param($sender,$e)
        $newLang=[string]$sender.Tag
        if(!$newLang -or $newLang -eq $script:lang){return}
        if(!(Can-Discard)){return}
        try{
            [IO.File]::WriteAllText($script:langFile,$newLang)
            $args='-NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File "'+$script:uiScript+'" -Language '+$newLang
            Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -ArgumentList $args -WindowStyle Hidden
            $script:dirty=$false;$form.Close()
        }catch{Notify-Error $_}
    })
}
foreach($spec in @(@(22,95,1076),@(22,174,1076),@(22,624,690),@(735,624,363),@(22,685,1076))){
    $line=New-Object Windows.Forms.Panel;$line.BackColor=[Drawing.Color]::FromArgb(62,62,62);[void](Put $line $spec[0] $spec[1] $spec[2] 1)
}


$globalMenu=New-Object Windows.Forms.ContextMenuStrip
foreach($pair in @(@('Global normal','normal'),@('Global VIP','vip'),@('Global off','off'))){
    $mi=$globalMenu.Items.Add((T $pair[0]));$mi.Tag=$pair[1]
    $mi.Add_Click({param($sender,$e);Set-GlobalSelection ([string]$sender.Tag)})
}
$list.ContextMenuStrip=$globalMenu
$script:installExpanded=$false
$installToggle=Btn (T 'Install Mod') 500 178 212 27 {if($script:officialExpanded){$essentialToggle.PerformClick()};$script:installExpanded=!$script:installExpanded;Update-InstallLayout}
$installToggle.BringToFront()
$installDrawer=New-Object Windows.Forms.Panel;$installDrawer.BackColor=$buttonSurface;[void](Put $installDrawer 22 246 690 70)
$installDrawer.Visible=$false;$installDrawer.AllowDrop=$true
$dropLabel=New-Object Windows.Forms.Label;$dropLabel.Text=T 'Drop mods';$dropLabel.ForeColor=$cream;$dropLabel.AllowDrop=$true;[void](Put $dropLabel 10 7 320 55 $installDrawer)
$filesButton=Btn (T 'Select files') 348 260 164 38 {Select-ModFiles}
$folderButton=Btn (T 'Select folder') 522 260 180 38 {Select-ModFolder}
$filesButton.Visible=$false;$folderButton.Visible=$false
function Update-InstallLayout {
    $open=$script:installExpanded -and !$script:officialExpanded
    $installDrawer.Visible=$open;$filesButton.Visible=$open;$folderButton.Visible=$open
    $listHeader.Top=if($open){316}else{246}
    $list.Top=if($open){342}else{272}
    $list.Height=if($script:officialExpanded){98}elseif($open){185}else{255}
    if($open){$installDrawer.BringToFront();$filesButton.BringToFront();$folderButton.BringToFront()}
}
function Select-ModFiles {
    $d=New-Object Windows.Forms.OpenFileDialog;$d.Multiselect=$true;$d.Filter='KPF / ZIP (*.kpf;*.zip)|*.kpf;*.zip'
    try{if($d.ShowDialog() -eq 'OK'){Install-ModPaths $d.FileNames}}finally{$d.Dispose()}
}
function Select-ModFolder {
    $d=New-Object Windows.Forms.FolderBrowserDialog
    try{if($d.ShowDialog() -eq 'OK'){Install-ModPaths @($d.SelectedPath)}}finally{$d.Dispose()}
}
function Install-ModPaths([string[]]$paths){
    if(!$script:game -or !$script:inventory -or !$script:p){return}
    if($script:dirty){Set-Status (T 'Save before global') 'warning';return}
    if(Get-Process -Name Thief1Remastered -ErrorAction SilentlyContinue){Set-Status (T 'Close game before apply') 'warning';return}
    $stage=Join-Path ([IO.Path]::GetTempPath()) ('VMM-install-'+[guid]::NewGuid().ToString('N'))
    [void](New-Item -ItemType Directory -Path $stage)
    try{
        $items=@(New-ModInstallStage $paths $stage)
        $dest=Join-Path $script:game 'mods'
        if(!(Test-Path -LiteralPath $dest -PathType Container)){throw 'Mods directory not found'}
        $next=New-Store;$next.default=Resolve-Profile $script:store $script:inventory '__default__'
        foreach($key in $script:store.profiles.Keys){$next.profiles[$key]=Copy-Profile $script:store.profiles[$key]}
        foreach($file in $items){
            $name=[IO.Path]::GetFileName($file);$target=Join-Path $dest $name
            if(Test-Path -LiteralPath $target){throw ((T 'Duplicate mod') -f $name)}
            foreach($p in @($next.default)+@($next.profiles.Values)){Set-ModState $p $name.ToLowerInvariant() 'off'}
        }
        $copied=@()
        try{
            foreach($file in $items){$target=Join-Path $dest ([IO.Path]::GetFileName($file));[IO.File]::Copy($file,$target,$false);$copied+=$target}
            Save-CurrentStore $next
        }catch{foreach($target in $copied){Remove-Item -LiteralPath $target -ErrorAction SilentlyContinue};throw}
        $script:store=$next;Reload-Inventory
        $script:installExpanded=$false;Update-InstallLayout
        Show-Installed
    }catch{Notify-Error $_}finally{Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue}
}
foreach($drop in @($installDrawer,$dropLabel,$list)){
    $drop.AllowDrop=$true
    $drop.Add_DragEnter({param($sender,$e);if($e.Data.GetDataPresent([Windows.Forms.DataFormats]::FileDrop)){$e.Effect=[Windows.Forms.DragDropEffects]::Copy}else{$e.Effect=[Windows.Forms.DragDropEffects]::None}})
    $drop.Add_DragDrop({param($sender,$e);if($e.Data.GetDataPresent([Windows.Forms.DataFormats]::FileDrop)){Install-ModPaths ([string[]]$e.Data.GetData([Windows.Forms.DataFormats]::FileDrop))}})
}

$form.Add_FormClosing({param($sender,$e);if(!(Can-Discard)){$e.Cancel=$true}})
Update-DrawerCaption;if($script:game){Reload-Inventory}else{Set-Status (T 'Localize a instalacao do jogo.')}
if($SmokeTest){
    [void]$form.Handle
    $form.ShowInTaskbar=$false;$form.Opacity=0;$form.Show();[Windows.Forms.Application]::DoEvents()
    if($list.Columns.Count -ne 4 -or $list.Columns[3].Text -notlike ((T 'Date column')+'*')){throw 'Date column invalid'}
    $script:sortCol=0;Set-ColumnOrder 3
    if(!$script:sortDesc -or $script:sortCol -ne 3){throw 'Newest first invalid'}
    Set-ColumnOrder 3
    if($script:sortDesc){throw 'Oldest first invalid'}
    Set-ColumnOrder 0
    if($list.WorkshopBadgeColumn -ne 0 -or $queue.WorkshopBadgeColumn -ne 1){throw 'Workshop badge configuration invalid'}
    if($off.Text -ne 'OFF' -or $normal.Text -ne 'ON' -or $vip.Text -ne 'VIP'){throw 'Compact state labels invalid'}
    if(!$scan.Visible -or !$scan.Enabled -or $scan.Bounds.IntersectsWith($searchPanel.Bounds)){throw 'Refresh control invalid'}
    if([string]$editionBox.SelectedItem -ne $SmokeEdition){throw 'Wrong initial edition'}
    if($toast.Visible){throw 'Premature confirmation'}
    Show-Saved
    if(!$toast.Visible -or $toast.Text -notlike ('*'+(T 'SALVO!'))){throw 'Save toast missing'}
    Show-Applied
    if(!$toast.Visible -or $toast.Text -notlike ('*'+(T 'Applied and saved'))){throw 'Apply toast missing'}
    Show-Installed
    if(!$toast.Visible -or $toast.Text -notlike ('*'+(T 'Install success toast')) -or $status.Text -ne (T 'Mods installed')){throw 'Install toast missing'}
    if($toast.BackColor -ne $gold -or $toastTimer.Interval -ne 2500 -or !$toastTimer.Enabled){throw 'Toast style/timer invalid'}
    if([Math]::Abs($toast.Left+($toast.Width/2)-($form.ClientSize.Width/2)) -gt 1 -or [Math]::Abs($toast.Top+($toast.Height/2)-($form.ClientSize.Height/2)) -gt 1){throw 'Toast not centered'}
    Set-Status 'Smoke reset'
    if($toast.Visible -or $toastTimer.Enabled){throw 'Stale confirmation'}
    if($script:inventory -and $script:p){
        foreach($row in $queue.Items){
            $m=$script:inventory.mods|Where-Object id -eq $row.Tag|Select-Object -First 1
            if($m -and (Test-ConfigurableOfficial $m)){throw 'Official visible in community queue'}
        }
        if($script:officialExpanded -or $official.Visible){throw 'Official drawer open by default'}
        $testId='missing-vmm-test.kpf'
        Set-ModState $script:p $testId 'vip'
        Paint-Profile
        Select-QueueId $testId;Update-ContextButtons
        if(!$off.Enabled -or $normal.Enabled -or $vip.Enabled){throw 'Missing mod controls invalid'}
        $off.PerformClick()
        if($script:p.states[$testId] -ne 'off'){throw 'Missing mod could not be disabled'}
    }
    $script:dirty=$false;$form.Dispose();'PASS UI';exit 0
}
[void]$form.ShowDialog()
$form.Dispose()