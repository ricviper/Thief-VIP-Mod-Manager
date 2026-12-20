# One-time, opt-in Steam launch configuration for the existing VMM launcher.
# Only the exact Thief app record is edited; Steam must be completely closed.
function Get-VMMSteamConfig {
    $steam=(Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath
    $account=(Get-ItemProperty 'HKCU:\Software\Valve\Steam\ActiveProcess' -ErrorAction SilentlyContinue).ActiveUser
    if(!$steam){throw 'Steam installation not found.'}
    if($account){
        $cfg=Join-Path $steam "userdata\$account\config\localconfig.vdf"
        if(Test-Path -LiteralPath $cfg -PathType Leaf){return $cfg}
        throw 'Active Steam user configuration not found.'
    }
    # Steam clears ActiveUser on exit. Only fall back when the account is unambiguous.
    $candidates=@(Get-ChildItem -LiteralPath (Join-Path $steam 'userdata') -Directory | Where-Object {$_.Name -match '^\d+$'} | ForEach-Object {Join-Path $_.FullName 'config\localconfig.vdf'} | Where-Object {Test-Path -LiteralPath $_ -PathType Leaf})
    if($candidates.Count -eq 1){return $candidates[0]}
    throw 'Multiple or no Steam profiles found. Open Steam and sign in, select Workshop AutoSync, then exit Steam before confirming.'
}
function Get-VMMSteamLaunchEdit([string]$Raw,[string]$Launcher,[switch]$Disable){
    $prefix='"'+(Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe')+'" -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "'+$Launcher+'" %command%'
    $stack=@();$pending='';$appPath='UserLocalConfigStore/Software/Valve/Steam/apps/4200960'
    $blocks=0;$option=$null;$closing=$null
    $lines=[regex]::Matches($Raw,'[^\r\n]*(?:\r\n|\n|\r|$)')
    foreach($line in $lines){
        $s=$line.Value.Trim()
        if($s -match '^"([^"]+)"$'){$pending=$Matches[1];continue}
        if($s -eq '{'){$stack+=@($pending);$pending='';if(($stack -join '/') -ieq $appPath){$blocks++};continue}
        if($s -eq '}'){
            if(($stack -join '/') -ieq $appPath){$closing=$line}
            if($stack.Count -gt 1){$stack=@($stack[0..($stack.Count-2)])}else{$stack=@()}
            $pending='';continue
        }
        if(($stack -join '/') -ieq $appPath -and $s -match '^"LaunchOptions"\s+'){
            if($option){throw 'Duplicate launch options; no change made.'}
            $option=$line
        }
    }
    if($blocks -ne 1 -or !$closing){throw 'Unable to uniquely identify the Thief Steam app record.'}
    $old='';$oldEncoded=''
    if($option){
        $mt=[regex]::Match($option.Value,'^([ \t]*"LaunchOptions"[ \t]+)"((?:\\.|[^"\\])*)"([ \t]*(?:\r\n|\n|\r|$))$')
        if(!$mt.Success){throw 'Unrecognized launch option format.'}
        $oldEncoded=$mt.Groups[2].Value
        $old=[regex]::Replace($oldEncoded,'\\(["\\])','$1')
    }
    $ours=$old.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -and ($old.Length -eq $prefix.Length -or $old[$prefix.Length] -eq ' ')
    if($Disable){
        if(!$ours){throw 'AutoSync is not configured by this VMM installation.'}
        $next=if($old.Length -eq $prefix.Length){''}else{$old.Substring($prefix.Length+1)}
    }elseif($ours){$next=$old}
    else{
        if($old -match '(?i)%command%|Start-VMMi\.ps1|Launch-VMM-V034\.ps1'){throw 'A custom launcher is already configured. VMM will not overwrite it.'}
        # Add only the VMM wrapper, never add, normalize or remove player arguments.
        $next=if($old.Length){$prefix+' '+$old}else{$prefix}
    }
    if($next -ceq $old){return @{text=$Raw;old=$old;new=$next;changed=$false;enabled=(!$Disable)}}
    $encoded=$next.Replace('\','\\').Replace('"','\"')
    if($option){
        $replacement=$mt.Groups[1].Value+'"'+$encoded+'"'+$mt.Groups[3].Value
        $text=$Raw.Substring(0,$option.Index)+$replacement+$Raw.Substring($option.Index+$option.Length)
    }else{
        $newline=if($Raw.Contains([string][char]13+[char]10)){[string][char]13+[char]10}else{[string][char]10}
        $indent=[regex]::Match($closing.Value,'^[ \t]*').Value+[char]9
        $replacement=$indent+'"LaunchOptions"'+[char]9+[char]9+'"'+$encoded+'"'+$newline
        $text=$Raw.Insert($closing.Index,$replacement)
    }
    return @{text=$text;old=$old;new=$next;changed=$true;enabled=(!$Disable)}
}
function Set-VMMSteamAutoSync([string]$Config,[string]$Launcher,[switch]$Disable){
    if(Get-Process steam,Thief1Remastered -ErrorAction SilentlyContinue){throw 'Exit Steam completely (Steam > Exit) and close Thief before applying.'}
    if(!(Test-Path -LiteralPath $Launcher -PathType Leaf)){throw 'VMM launcher missing.'}
    $bytes=[IO.File]::ReadAllBytes($Config)
    $bom=($bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191)
    $enc=[Text.UTF8Encoding]::new($bom,$true)
    $offset=if($bom){3}else{0}
    $raw=$enc.GetString($bytes,$offset,$bytes.Length-$offset)
    $edit=Get-VMMSteamLaunchEdit $raw $Launcher -Disable:$Disable
    if(!$edit.changed){return $edit}
    $tmp=$Config+'.vmm-'+[guid]::NewGuid().ToString('N')+'.tmp'
    $backup=$Config+'.vmm-autosync-'+(Get-Date -Format yyyyMMdd-HHmmssfff)+'.bak'
    try{
        [IO.File]::WriteAllText($tmp,$edit.text,$enc)
        if(Get-Process steam,Thief1Remastered -ErrorAction SilentlyContinue){throw 'Steam or Thief restarted; no change made.'}
        if([IO.File]::ReadAllText($Config) -cne $raw){throw 'Steam configuration changed; no change made.'}
        [IO.File]::Replace($tmp,$Config,$backup)
        if([IO.File]::ReadAllText($Config) -cne $edit.text){Copy-Item -LiteralPath $backup -Destination $Config -Force;throw 'Steam launch option verification failed.'}
        $edit.backup=$backup
        return $edit
    }finally{if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}}
}