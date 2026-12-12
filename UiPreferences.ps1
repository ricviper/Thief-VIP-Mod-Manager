function Read-UiPreferences([string]$path){
    $p=@{version=1;edition='';campaigns=@{}}
    if(Test-Path -LiteralPath $path){try{
        $j=Get-Content -LiteralPath $path -Raw|ConvertFrom-Json
        if($j.edition -in 'Steam','GOG'){$p.edition=[string]$j.edition}
        if($j.campaigns){foreach($e in 'Steam','GOG'){$prop=$j.campaigns.PSObject.Properties[$e];if($prop -and $prop.Value -is [string]){$p.campaigns[$e]=$prop.Value}}}
    }catch{}}
    return $p
}
function Get-UiCampaignIndex($campaigns,[string]$previous){
    if($previous -eq '__default__'){return 0}
    $base=0;$i=1
    foreach($c in $campaigns){if($c.id -eq $previous){return $i};if($c.id -eq 'base:thiefee.kpf'){$base=$i};$i++}
    if($base){return $base};if($i -gt 1){return 1};return 0
}
function Get-UiLinkedWorkshop($inventory){
    $links=@{}
    if(!$inventory -or $inventory.edition -ne 'Steam'){return $links}
    $local=@{}
    foreach($m in $inventory.mods){
        if($m.id -notmatch '^[^\\/:]+\.kpf$'){continue}
        $id=[VmmUI.LinkedFiles]::Identity($m.path)
        if($id -and !$local.ContainsKey($id)){$local[$id]=$m.id}
    }
    foreach($m in $inventory.mods){
        if($m.id -notmatch '^workshop:\d+$'){continue}
        $id=[VmmUI.LinkedFiles]::Identity($m.path)
        if($id -and $local.ContainsKey($id)){$links[$m.id]=$local[$id]}
    }
    return $links
}
function Test-UiHideLinkedWorkshop([string]$id,$links,$current,$store,$inventory){
    if(!$links -or !$links.ContainsKey($id)){return $false}
    if($id -in $inventory.native -or $id -in $inventory.rawPriority){return $false}
    if($current -and $current.states[$id] -in 'normal','vip'){return $false}
    if($store.default -and $store.default.states[$id] -in 'normal','vip'){return $false}
    foreach($profile in $store.profiles.Values){if($profile.states[$id] -in 'normal','vip'){return $false}}
    return $true
}