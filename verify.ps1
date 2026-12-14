param([ValidateSet('Both','Lean','TLC')][string]$Tool = 'Both')
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false # TLC returns nonzero for expected violations.
Push-Location $PSScriptRoot
$oldLeanPath = $env:LEAN_PATH
try {
    if ($Tool -ne 'TLC') {
        $lean = './.tools/lean-4.19.0-windows/bin/lean.exe'
        $env:LEAN_PATH = (Resolve-Path .tools).Path
        foreach ($module in 'CTR','Filing','Lifecycle') {
            $log = if ($module -eq 'CTR') { '.tools/lean.log' } else { ".tools/$($module.ToLowerInvariant())-lean.log" }
            $proofs = & $lean -DwarningAsError=true -o ".tools/$module.olean" "$module.lean"
            $status = $LASTEXITCODE
            $proofs | Set-Content $log -Encoding utf8
            if ($status -ne 0 -or $proofs -match 'sorryAx') { throw ($proofs -join [Environment]::NewLine) }
            Write-Output "PASS Lean $module ($log)"
        }
    }
    if ($Tool -eq 'Lean') { return }
    $java = (Get-ChildItem .tools/java -Filter java.exe -Recurse | Select-Object -First 1).FullName
    foreach ($mode in 'correct','inclusive','single','branch') {
        $cfg = ".tools/$mode.cfg"
        (Get-Content CTR.cfg) -replace '"correct"', ('"' + $mode + '"') | Set-Content $cfg -Encoding ascii
        $log = ".tools/$mode.log"
        & $java -XX:+UseParallelGC -cp .tools/tla2tools.jar tlc2.TLC -metadir ".tools/states-$mode" -workers 1 -config $cfg CTR.tla > $log
        $status = $LASTEXITCODE
        $result = Get-Content $log -Raw
        if ($mode -eq 'correct') {
            $ok = $status -eq 0 -and $result.Contains('No error has been found') -and $result.Contains('9313 distinct states')
        } else {
            $ok = $status -ne 0 -and $result.Contains('Invariant Decision is violated')
        }
        if (!$ok) { throw $result }
        Write-Output "PASS $mode ($log)"
    }
    function Test-FilingScenario($name, $start, $failures, $retry, $check, $expected) {
        $cfg = ".tools/filing-$name.cfg"
        $log = ".tools/filing-$name.log"
        $config = (Get-Content Filing.cfg -Raw).Replace('Start = 1',"Start = $start").
            Replace('MaxFailures = 14',"MaxFailures = $failures").Replace('Retry = TRUE',"Retry = $retry").
            Replace('Schedule Timely',"Schedule $check")
        $config | Set-Content $cfg -Encoding ascii
        & $java -XX:+UseParallelGC -cp .tools/tla2tools.jar tlc2.TLC -metadir ".tools/states-filing-$name" -workers 1 -config $cfg Filing.tla > $log
        $status = $LASTEXITCODE
        $result = Get-Content $log -Raw
        $success = $expected -eq 'No error has been found'
        if (($status -eq 0) -ne $success -or !$result.Contains($expected)) { throw $result }
        Write-Output "PASS filing-$name ($expected)"
    }
    Test-FilingScenario daily 1 14 TRUE Timely 'No error has been found'
    Test-FilingScenario outage 1 15 TRUE Timely 'Invariant Timely is violated'
    Test-FilingScenario delayed 2 14 TRUE Timely 'Invariant Timely is violated'
    Test-FilingScenario stopped 1 1 FALSE Timely 'Invariant Timely is violated'
    Test-FilingScenario late 1 15 TRUE NoLateSuccess 'Invariant NoLateSuccess is violated'
    Test-FilingScenario recovery 1 15 TRUE '' 'No error has been found'
    Test-FilingScenario abandoned 1 1 FALSE '' 'Temporal properties were violated'
    foreach ($fault in 'normal','early','lost','outage') {
        $expected = @{
            normal = 'No error has been found'
            early = 'Invariant Retained is violated'
            lost = 'Invariant Reconciled is violated'
            outage = 'Invariant Deadline is violated'
        }[$fault]
        $cfg = ".tools/lifecycle-$fault.cfg"
        $log = ".tools/lifecycle-$fault.log"
        (Get-Content Lifecycle.cfg -Raw).Replace('normal',$fault) | Set-Content $cfg -Encoding ascii
        & $java -XX:+UseParallelGC -cp .tools/tla2tools.jar tlc2.TLC -metadir ".tools/states-lifecycle-$fault" -workers 1 -config $cfg Lifecycle.tla > $log
        $status = $LASTEXITCODE
        $result = Get-Content $log -Raw
        if (($status -eq 0) -ne ($fault -eq 'normal') -or !$result.Contains($expected)) { throw $result }
        Write-Output "PASS lifecycle-$fault ($expected)"
    }
} finally {
    $env:LEAN_PATH = $oldLeanPath
    Pop-Location
}
