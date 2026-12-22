# Shared, reversible V1/V2 wire codec. All identifiers remain percent-encoded.
# V2@<sorted dictionary>@<campaign>!<flag><base62 ref>,...@END
# V1 stays supported; the shorter encoding wins (V1 on ties).
function Assert-VMMiPackedId([string]$Id){
    if($Id -cnotmatch '^[mwx][A-Za-z0-9_.%-]+$' -or $Id -match '%(?![0-9A-F]{2})' -or ($Id[0] -ceq 'w' -and $Id -cnotmatch '^w[0-9]+$')){throw 'Invalid packed profile identifier.'}
}
function ConvertTo-VMMiRef([int]$Index){
    $alphabet='0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz'
    if($Index -lt 0){throw 'Invalid dictionary index'}
    $s=''
    do{$s=[string]$alphabet[$Index%62]+$s;$Index=[int][Math]::Floor($Index/62)}while($Index -gt 0)
    return $s
}
function ConvertFrom-VMMiRef([string]$Ref){
    $alphabet='0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz'
    if($Ref -cnotmatch '^(?:0|[1-9A-Za-z][0-9A-Za-z]{0,2})$'){throw 'Invalid dictionary reference.'}
    $n=0
    foreach($ch in $Ref.ToCharArray()){$i=$alphabet.IndexOf($ch);if($i -lt 0){throw 'Invalid dictionary reference.'};$n=$n*62+$i}
    return $n
}
function Expand-VMMiPayload([string]$Payload){
    if(!$Payload -or $Payload.Length -gt 65536){throw 'Invalid profile payload length.'}
    $parts=$Payload.Split('@')
    if($parts.Count -lt 3 -or $parts[-1] -cne 'END' -or $parts[0] -cnotin 'V1','V2'){throw 'Unsupported profile format.'}
    $start=1;$dict=@()
    if($parts[0] -ceq 'V2'){
        if($Payload.Length -gt 960 -or $parts.Count -lt 4 -or !$parts[1]){throw 'Invalid V2 dictionary.'}
        $dict=$parts[1].Split(',');$start=2
        $last=$null
        foreach($id in $dict){Assert-VMMiPackedId $id;if($null -ne $last -and [StringComparer]::Ordinal.Compare($last,$id) -ge 0){throw 'Unsorted or duplicate dictionary entry.'};$last=$id}
    }
    $campaigns=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $used=[Collections.Generic.HashSet[int]]::new()
    $out=@('V1')
    for($i=$start;$i -lt $parts.Count-1;$i++){
        $pair=$parts[$i].Split('!')
        if($pair.Count -ne 2){throw 'Invalid profile entry.'}
        Assert-VMMiPackedId $pair[0]
        if(!$campaigns.Add($pair[0])){throw 'Duplicate campaign.'}
        $tokens=@();$seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        if($pair[1]){foreach($token in $pair[1].Split(',')){
            if($token -cnotmatch '^[nv].+$'){throw 'Invalid profile state.'}
            if($start -eq 2){
                $index=ConvertFrom-VMMiRef $token.Substring(1)
                if($index -ge $dict.Count){throw 'Dictionary reference out of range.'}
                $id=$dict[$index];[void]$used.Add($index)
            }else{$id=$token.Substring(1);Assert-VMMiPackedId $id}
            if(!$seen.Add($id)){throw 'Duplicate mod in profile.'}
            $tokens+=$token.Substring(0,1)+$id
        }}
        $out+=$pair[0]+'!'+($tokens -join ',')
    }
    if($start -eq 2 -and $used.Count -ne $dict.Count){throw 'Unused dictionary entry.'}
    return (($out+@('END')) -join '@')
}
function Compress-VMMiPayload([string]$Payload){
    $v1=Expand-VMMiPayload $Payload
    $parts=$v1.Split('@')
    $set=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    for($i=1;$i -lt $parts.Count-1;$i++){
        $pair=$parts[$i].Split('!')
        if($pair[1]){foreach($token in $pair[1].Split(',')){[void]$set.Add($token.Substring(1))}}
    }
    if(!$set.Count){return $v1}
    $dict=[string[]]@($set);[Array]::Sort($dict,[StringComparer]::Ordinal)
    $map=[Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
    for($i=0;$i -lt $dict.Count;$i++){$map.Add($dict[$i],(ConvertTo-VMMiRef $i))}
    $out=@('V2',($dict -join ','))
    for($i=1;$i -lt $parts.Count-1;$i++){
        $pair=$parts[$i].Split('!');$tokens=@()
        if($pair[1]){foreach($token in $pair[1].Split(',')){$tokens+=$token.Substring(0,1)+$map[$token.Substring(1)]}}
        $out+=$pair[0]+'!'+($tokens -join ',')
    }
    $v2=($out+@('END')) -join '@'
    if($v2.Length -lt $v1.Length){return $v2}
    return $v1
}