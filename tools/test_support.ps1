function Get-GodotExecutable {
    param([string]$Godot)
    (Get-Command $Godot -CommandType Application -ErrorAction Stop).Source
}

function Invoke-WithGodotProfile {
    param([string]$Directory, [scriptblock]$Action)

    $profileValues = @{
        APPDATA = Join-Path $Directory 'roaming'
        LOCALAPPDATA = Join-Path $Directory 'local'
    }
    $previous = @{}
    foreach ($name in $profileValues.Keys) {
        $previous[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
    }
    try {
        foreach ($name in $profileValues.Keys) {
            New-Item -ItemType Directory -Path $profileValues[$name] -Force | Out-Null
            [Environment]::SetEnvironmentVariable($name, $profileValues[$name], 'Process')
        }
        & $Action
    } finally {
        foreach ($name in $previous.Keys) {
            if ($null -eq $previous[$name]) {
                [Environment]::SetEnvironmentVariable($name, [NullString]::Value, 'Process')
            } else {
                [Environment]::SetEnvironmentVariable($name, $previous[$name], 'Process')
            }
        }
    }
}

function Invoke-GodotProcess {
    param(
        [string]$Engine,
        [string]$Project,
        [string[]]$Arguments,
        [string]$Log,
        [int]$TimeoutSeconds
    )

    New-Item -ItemType Directory -Path (Split-Path -Parent $Log) -Force | Out-Null
    $prefix = Join-Path (Split-Path -Parent $Log) ([IO.Path]::GetFileNameWithoutExtension($Log))
    $stdout = "$prefix.stdout.txt"
    $stderr = "$prefix.stderr.txt"
    $process = Start-Process -FilePath $Engine -WorkingDirectory $Project -WindowStyle Hidden -PassThru `
        -ArgumentList (@('--headless', '--path', ('"' + $Project + '"')) + $Arguments + @('--log-file', ('"' + $Log + '"'))) `
        -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    try {
        $null = $process.Handle
        $timedOut = -not $process.WaitForExit($TimeoutSeconds * 1000)
        if ($timedOut -and -not $process.HasExited) {
            Stop-Process -Id $process.Id -ErrorAction SilentlyContinue
        }
        $process.WaitForExit()
        $exitCode = $process.ExitCode
    } finally {
        $process.Dispose()
    }

    $problem = $null
    $errors = @()
    if ($timedOut) {
        $problem = 'timeout'
    } elseif (-not (Test-Path -LiteralPath $Log -PathType Leaf) -or (Get-Item -LiteralPath $Log).Length -eq 0) {
        $problem = "missing or empty engine log, exit $exitCode"
    } else {
        $pattern = 'SCRIPT ERROR:|^ERROR:'
        $engineErrors = Select-String -LiteralPath $Log -Encoding UTF8 -Pattern $pattern
        # Godot can emit this resource teardown diagnostic after it closes its own log.
        # Keep the original engine-log verdict and retain the diagnostic in stderr.
        $stderrErrors = Select-String -LiteralPath $stderr -Encoding UTF8 -Pattern $pattern |
            Where-Object { $_.Line -notmatch '^ERROR: \d+ resources still in use at exit \(run with --verbose for details\)\.$' }
        $errors = @((@($engineErrors) + @($stderrErrors)) |
            Where-Object { $_.Line -notmatch 'Failed to read the root certificate store' } |
            ForEach-Object Line | Where-Object { $_ } | Select-Object -Unique)
        if ($exitCode -ne 0 -or $errors.Count -gt 0) {
            $problem = "exit $exitCode, $($errors.Count) logged errors"
        }
    }
    [pscustomobject]@{ ExitCode = $exitCode; TimedOut = $timedOut; Problem = $problem; Errors = $errors }
}
