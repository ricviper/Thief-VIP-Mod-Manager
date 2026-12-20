# Compatibility entry point for earlier development launch options.
$forward=@($args)
$test=$false
if($forward.Count -gt 0 -and $forward[0] -ceq '--vmm-test'){
    $test=$true
    $forward=@($forward|Select-Object -Skip 1)
}
if(!$forward.Count){throw 'Missing game command'}
$exe=$forward[0]
$rest=@($forward|Select-Object -Skip 1)
& (Join-Path $PSScriptRoot 'Launch-VMM-V034.ps1') -Integrated -WorkshopTest:$test -GameExe $exe -GameArguments $rest
exit $LASTEXITCODE