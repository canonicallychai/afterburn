param([string]$Godot = 'godot')

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'coverage/report.ps1')
$root = Split-Path -Parent $PSScriptRoot
$run = Join-Path $root ('artifacts/coverage-validation/' + [guid]::NewGuid().ToString('N'))
$fixture = Join-Path $run 'fixture'
New-Item -ItemType Directory -Path $run -Force | Out-Null
New-Item -ItemType File -Path (Join-Path $run '.gdignore') | Out-Null
$summary = Join-Path $run 'results.txt'
$coverage = Join-Path $PSScriptRoot 'run_function_coverage.ps1'
$runner = Join-Path $PSScriptRoot 'run_tests.ps1'

function Assert-Validation {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw $Message }
    "PASS $Message" | Tee-Object -FilePath $summary -Append
}

function Invoke-CoverageFixture {
    param([string]$Group, [int]$ExpectedExit, [string]$ExpectedSummary)

    $output = @(& $coverage -Godot $Godot -ProjectRoot $fixture -Group $Group)
    $code = $LASTEXITCODE
    $output | Add-Content -LiteralPath $summary -Encoding Unicode
    Assert-Validation ($code -eq $ExpectedExit) "$Group coverage exit is $ExpectedExit"
    $reports = ($output | Where-Object { $_ -like 'Coverage reports: *' }).Substring('Coverage reports: '.Length)
    $execution = Get-Content -LiteralPath (Join-Path $reports 'results.txt') -Raw -Encoding UTF8
    Assert-Validation ($execution.Contains($ExpectedSummary)) "$Group result records $ExpectedSummary"
    Assert-Validation ($execution.Contains('Project copy has no .godot cache before import.') -and
        $execution.Contains('Godot clean import exit: 0.') -and $execution.Contains('Godot reflection matched 13 named declarations') -and
        $execution.Contains('Excluded 1 compiler-generated methods.')) `
        "$Group clean import and compiler audit"
    Assert-Validation ((-not (Test-Path -LiteralPath (Join-Path $reports 'project'))) -and
        (Test-Path -LiteralPath (Join-Path $fixture '.godot/source-cache-marker.txt'))) "$Group removes only its temporary project"
    $script:fixtureReports = $reports
    $null = $output
}

function Assert-InvalidProbe {
    param([string[]]$Lines, [string]$ExpectedError)
    Set-Content -LiteralPath (Join-Path $probeLogs 'suite.log') -Value $Lines -Encoding Ascii
    $reason = $null
    try {
        $null = Export-FunctionCoverage -Functions $probeFunctions -RunId 'fixture' -LogDirectory $probeLogs -ReportDirectory $run
    } catch {
        $reason = $_.Exception.Message
    }
    Assert-Validation ($reason -like "$ExpectedError*") "$ExpectedError is rejected"
}

$originalAppData = [Environment]::GetEnvironmentVariable('APPDATA', 'Process')
$originalLocalAppData = [Environment]::GetEnvironmentVariable('LOCALAPPDATA', 'Process')
$validationExit = 1
try {
    Set-Content -LiteralPath $summary -Value "Coverage validation logs: $run" -Encoding Unicode
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coverage/fixtures') -Destination $fixture -Recurse
    New-Item -ItemType Directory -Path (Join-Path $fixture '.godot') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $fixture '.godot/source-cache-marker.txt') -Value 'source cache' -Encoding Ascii
    $env:APPDATA = Join-Path $run 'caller-appdata'
    $expectedAppData = $env:APPDATA
    [Environment]::SetEnvironmentVariable('LOCALAPPDATA', [NullString]::Value, 'Process')

    Invoke-CoverageFixture -Group exercise -ExpectedExit 0 -ExpectedSummary '8/11 (72.73%), 3 uncovered, 2 files.'
    Assert-Validation ($env:APPDATA -eq $expectedAppData -and -not (Test-Path Env:LOCALAPPDATA)) 'Coverage restores set and unset profile variables after success'
    $expectedUnicode = -join ([char[]]@(0x672A, 0x5B9F, 0x884C))
    $expected = @(
        '0|scripts/declarations.gd|15|signature|True'
        '1|scripts/declarations.gd|22|inline_body|True'
        '2|scripts/declarations.gd|23|multiline_inline|True'
        '3|scripts/declarations.gd|42|count|True'
        '4|scripts/declarations.gd|43|also_abstract|True'
        '5|scripts/declarations.gd|46|count|False'
        "6|scripts/declarations.gd|49|$expectedUnicode|False"
        '7|scripts/tabbed.gd|3|top_inline|True'
        '8|scripts/tabbed.gd|7|nested|True'
        '9|scripts/tabbed.gd|8|uncovered|False'
        '10|scripts/tabbed.gd|11|_static_init|True'
    )
    $actual = @(Import-Csv -LiteralPath (Join-Path $fixtureReports 'functions.csv') -Encoding UTF8 | ForEach-Object {
        "$($_.Id)|$($_.Path)|$($_.Line)|$($_.Function)|$($_.Covered)"
    })
    Assert-Validation (($actual -join "`n") -ceq ($expected -join "`n")) 'CSV IDs, original source lines, named declarations and hit flags match the known fixture'
    $files = @(Import-Csv -LiteralPath (Join-Path $fixtureReports 'files.csv') -Encoding UTF8)
    Assert-Validation ($files.Count -eq 2 -and $files[0].Path -eq 'scripts/declarations.gd' -and $files[0].Covered -eq 5 -and
        $files[0].Total -eq 7 -and $files[1].Path -eq 'scripts/tabbed.gd' -and $files[1].Covered -eq 3 -and $files[1].Total -eq 4) `
        'File totals are 5/7 and 3/4 with repeat calls and multiple suites'

    Invoke-CoverageFixture -Group zero -ExpectedExit 0 -ExpectedSummary '0/11 (0%), 11 uncovered, 2 files.'
    Invoke-CoverageFixture -Group failure -ExpectedExit 1 -ExpectedSummary '0/2 suites passed.'
    $failureLog = Get-Content -LiteralPath (Join-Path $fixtureReports 'results.txt') -Raw -Encoding UTF8
    Assert-Validation ($failureLog.Contains('exit 0, 1 logged errors') -and $failureLog.Contains('exit 7, 0 logged errors') -and
        $failureLog.Contains('Coverage is partial')) 'Logged errors and nonzero Godot exits both fail the runner and mark coverage partial'
    Assert-Validation ($env:APPDATA -eq $expectedAppData -and -not (Test-Path Env:LOCALAPPDATA)) 'Coverage restores set and unset profile variables after a failing suite'

    $timeoutLogs = Join-Path $run 'timeout-logs'
    $null = & $runner -Godot $Godot -ProjectRoot $fixture -Group timeout -TimeoutSeconds 1 -LogDirectory $timeoutLogs
    $timeoutExit = $LASTEXITCODE
    $timeoutResult = Get-Content -LiteralPath (Join-Path $timeoutLogs 'results.txt') -Raw -Encoding UTF8
    Assert-Validation ($timeoutExit -eq 1 -and $timeoutResult.Contains('(timeout;')) 'Runner reports a timeout and exits 1'

    $probeLogs = Join-Path $run 'probe-logs'
    New-Item -ItemType Directory -Path $probeLogs | Out-Null
    $probeFunctions = @([pscustomobject]@{ Id = 0; Path = 'scripts/any.gd'; Line = 1; Function = 'any'; Covered = $false })
    Assert-InvalidProbe -Lines 'AFTERBURN_FUNCTION_HIT:fixture:1' -ExpectedError 'Invalid coverage probe'
    Assert-InvalidProbe -Lines 'AFTERBURN_FUNCTION_HIT:fixture:01' -ExpectedError 'Invalid coverage probe'
    Assert-InvalidProbe -Lines @('AFTERBURN_FUNCTION_HIT:fixture:0', 'AFTERBURN_FUNCTION_HIT:fixture:0') -ExpectedError 'Duplicate coverage probe'
    $validationExit = 0
} catch {
    "FAIL $($_.Exception.Message)" | Tee-Object -FilePath $summary -Append
} finally {
    if ($null -eq $originalAppData) { $originalAppData = [NullString]::Value }
    if ($null -eq $originalLocalAppData) { $originalLocalAppData = [NullString]::Value }
    [Environment]::SetEnvironmentVariable('APPDATA', $originalAppData, 'Process')
    [Environment]::SetEnvironmentVariable('LOCALAPPDATA', $originalLocalAppData, 'Process')
}
"Coverage validation exit: $validationExit. Logs: $run" | Tee-Object -FilePath $summary -Append
exit $validationExit
