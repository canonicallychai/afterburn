param(
    [string]$Godot = 'godot',
    [string[]]$Group = @(),
    [int]$TimeoutSeconds = 30
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$logDirectory = Join-Path $projectRoot 'artifacts/logs/tests'
New-Item -ItemType Directory -Path $logDirectory,(Join-Path $projectRoot 'artifacts/captures') -Force | Out-Null
$engine = (Get-Command $Godot -ErrorAction Stop).Source
$suites = Get-ChildItem -LiteralPath (Join-Path $projectRoot 'tests') -Recurse -File -Filter '*_test.gd' | Sort-Object FullName
if ($Group.Count -gt 0) { $suites = @($suites | Where-Object { $_.Directory.Name -in $Group }) }
if (-not $suites) { throw 'No tests matched the requested groups.' }
$failed = @()
foreach ($suite in $suites) {
    $relative = $suite.FullName.Substring($projectRoot.Length + 1).Replace('\','/')
    $log = Join-Path $logDirectory ($suite.BaseName + '.log')
    $stdout = Join-Path $logDirectory ($suite.BaseName + '.stdout.txt')
    $stderr = Join-Path $logDirectory ($suite.BaseName + '.stderr.txt')
    $process = Start-Process -FilePath $engine -ArgumentList @('--headless','--path',('"' + $projectRoot + '"'),'--script',$relative,'--log-file',('"' + $log + '"')) -WindowStyle Hidden -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $processHandle = $process.Handle
    if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
        Stop-Process -Id $process.Id
        $failed += $relative
        Write-Output "FAIL $relative (timeout)"
        continue
    }
    $process.WaitForExit()
    $errors = @(Get-Content -LiteralPath $log | Where-Object { $_ -match 'SCRIPT ERROR:|^ERROR:' -and $_ -notmatch 'Failed to read the root certificate store' })
    if ($process.ExitCode -ne 0 -or $errors.Count -gt 0) {
        $failed += $relative
        Write-Output "FAIL $relative (see $log)"
    } else { Write-Output "PASS $relative" }
}
Write-Output "$($suites.Count - $failed.Count)/$($suites.Count) suites passed. Logs: $logDirectory"
if ($failed.Count -gt 0) { exit 1 }
