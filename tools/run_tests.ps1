param(
    [string]$Godot = 'godot',
    [string[]]$Group = @(),
    [string[]]$Suite = @(),
    [ValidateRange(1, 2147483)]
    [int]$TimeoutSeconds = 30,
    [ValidateRange(1, 100)]
    [int]$Repeat = 1,
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$LogDirectory
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'test_support.ps1')

function Write-RunResult {
    param([string]$Message)
    Add-Content -LiteralPath $summary -Value $Message -Encoding UTF8
    Write-Output $Message
}

$summary = $null
try {
    $project = (Resolve-Path -LiteralPath $ProjectRoot).Path
    if (-not $LogDirectory) {
        $LogDirectory = Join-Path $project ('artifacts/logs/tests/' + [guid]::NewGuid().ToString('N'))
    }
    $logs = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($LogDirectory)
    if ((Test-Path -LiteralPath $logs) -and @(Get-ChildItem -LiteralPath $logs -Force).Count -gt 0) {
        throw "Test log directory is not empty: $logs"
    }
    New-Item -ItemType Directory -Path $logs,(Join-Path $project 'artifacts/captures') -Force | Out-Null
    $summary = Join-Path $logs 'results.txt'
    $engine = Get-GodotExecutable $Godot
    $allSuites = @(Get-ChildItem -LiteralPath (Join-Path $project 'tests') -Recurse -File -Filter '*_test.gd' |
        Sort-Object FullName | ForEach-Object {
            [pscustomobject]@{
                Path = $_.FullName.Substring($project.Length + 1).Replace('\', '/')
                Group = $_.Directory.Name
            }
        })
    $paths = @($Suite | ForEach-Object { $_.Replace('\', '/') })
    foreach ($name in $Group) {
        if ($name -notin $allSuites.Group) { throw "Unknown test group: $name" }
    }
    foreach ($path in $paths) {
        if ($path -notin $allSuites.Path) { throw "Unknown test suite: $path" }
    }
    $suites = @($allSuites | Where-Object {
        ($Group.Count -eq 0 -or $_.Group -in $Group) -and ($paths.Count -eq 0 -or $_.Path -in $paths)
    })
    if ($suites.Count -eq 0) { throw 'No tests matched the requested groups and suites.' }

    $failed = 0
    foreach ($iteration in 1..$Repeat) {
        $runLogs = $logs
        $label = ''
        if ($Repeat -gt 1) {
            $runLogs = Join-Path $logs "run-$iteration"
            $label = " (run $iteration)"
        }
        foreach ($entry in $suites) {
            $engineLog = Join-Path $runLogs ([IO.Path]::ChangeExtension($entry.Path, '.log'))
            $process = Invoke-GodotProcess -Engine $engine -Project $project -Arguments @('--script', ('"' + $entry.Path + '"')) `
                -Log $engineLog -TimeoutSeconds $TimeoutSeconds
            if ($process.Problem) {
                $failed++
                Write-RunResult "FAIL $($entry.Path)$label ($($process.Problem); see $engineLog)"
            } else {
                Write-RunResult "PASS $($entry.Path)$label"
            }
        }
    }
    $total = $suites.Count * $Repeat
    Write-RunResult "$($total - $failed)/$total suites passed. Logs: $logs"
    exit [int]($failed -gt 0)
} catch {
    $message = "Test runner failed: $($_.Exception.Message)"
    if ($summary) { Write-RunResult $message } else { Write-Output $message }
    exit 1
}
