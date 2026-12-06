param(
    [string]$Godot = 'godot',
    [string[]]$Group = @(),
    [string[]]$Suite = @(),
    [ValidateRange(1, 2147483)]
    [int]$TimeoutSeconds = 30,
    [ValidateRange(1, 2147483)]
    [int]$ImportTimeoutSeconds = 300,
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'test_support.ps1')
. (Join-Path $PSScriptRoot 'coverage/report.ps1')

function Write-CoverageResult {
    param([string]$Message)
    Add-Content -LiteralPath $summary -Value $Message -Encoding UTF8
    Write-Output $Message
}

$coverageExit = 1
$summary = $null
$copy = $null
try {
    $root = (Resolve-Path -LiteralPath $ProjectRoot).Path
    $engine = Get-GodotExecutable $Godot
    $runId = [guid]::NewGuid().ToString('N')
    $run = Join-Path $root "artifacts/coverage/$runId"
    $copy = Join-Path $run 'project'
    New-Item -ItemType Directory -Path $copy -Force | Out-Null
    New-Item -ItemType File -Path (Join-Path $run '.gdignore') | Out-Null
    $summary = Join-Path $run 'results.txt'
    Write-CoverageResult "Coverage reports: $run"
    Write-CoverageResult "Godot executable: $engine"

    $PSNativeCommandUseErrorActionPreference = $false
    $copyLog = Join-Path $run 'copy.log'
    & robocopy.exe $root $copy /E /XD .git .godot artifacts .agents .codex .aws /XJ /R:1 /W:1 /NFL /NDL /NP "/UNILOG:$copyLog"
    $copyExit = $LASTEXITCODE
    if ($copyExit -ge 8) { throw "Could not copy project (robocopy exit $copyExit). See $copyLog." }
    Write-CoverageResult "Robocopy exit: $copyExit (0-7 indicate a successful copy)"
    if (Test-Path -LiteralPath (Join-Path $copy '.godot')) { throw 'The project copy unexpectedly contains .godot.' }
    Write-CoverageResult 'Project copy has no .godot cache before import.'

    if (-not ('GDScriptCoverage' -as [type])) {
        Add-Type -Path (Join-Path $PSScriptRoot 'coverage/GDScriptCoverage.cs')
    }
    $functions = [Collections.Generic.List[object]]::new()
    $declarations = [Collections.Generic.List[object]]::new()
    $utf8 = [Text.UTF8Encoding]::new($false, $true)
    [string[]]$paths = @(Get-ChildItem -LiteralPath (Join-Path $copy 'scripts') -Recurse -File -Filter '*.gd' |
        ForEach-Object { $_.FullName.Substring($copy.Length + 1).Replace('\', '/') })
    [Array]::Sort($paths, [StringComparer]::Ordinal)
    foreach ($path in $paths) {
        $file = Join-Path $copy $path
        $source = [IO.File]::ReadAllText($file, $utf8)
        $instrumented = [GDScriptCoverage]::Instrument($source, $path, $runId, $functions.Count)
        foreach ($declaration in $instrumented.Declarations) {
            $declarations.Add([pscustomobject]@{ Path = $path; Name = $declaration.Name; HasBody = $declaration.HasBody })
            if ($declaration.HasBody) {
                $functions.Add([pscustomobject]@{
                    Id = $functions.Count
                    Path = $path
                    Line = $declaration.Line
                    Function = $declaration.Name
                    Covered = $false
                })
            }
        }
        if ($source -cne $instrumented.Source) { [IO.File]::WriteAllText($file, $instrumented.Source, $utf8) }
    }
    if ($functions.Count -eq 0) { throw 'No named functions with a body found under scripts/.' }
    $excluded = $declarations.Count - $functions.Count
    Write-CoverageResult "Instrumented $($functions.Count) named functions. Excluded $excluded bodyless abstract declarations."

    Invoke-WithGodotProfile -Directory (Join-Path $run 'user-data') -Action {
        $importLog = Join-Path $run 'import.log'
        $import = Invoke-GodotProcess -Engine $engine -Project $copy -Arguments @('--editor', '--import') `
            -Log $importLog -TimeoutSeconds $ImportTimeoutSeconds
        if ($import.Problem) { throw "Godot clean import failed ($($import.Problem)). See $importLog." }
        if (-not (Test-Path -LiteralPath (Join-Path $copy '.godot') -PathType Container)) {
            throw "Godot did not create a project cache. See $importLog."
        }
        Write-CoverageResult "Godot clean import exit: $($import.ExitCode). Logs: $importLog"

        $auditDirectory = Join-Path $copy 'artifacts'
        New-Item -ItemType Directory -Path $auditDirectory -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coverage/audit_methods.gd') -Destination (Join-Path $auditDirectory 'coverage-audit.gd')
        $auditLog = Join-Path $run 'audit.log'
        $audit = Invoke-GodotProcess -Engine $engine -Project $copy -Arguments @('--script', 'res://artifacts/coverage-audit.gd') `
            -Log $auditLog -TimeoutSeconds $ImportTimeoutSeconds
        if ($audit.Problem) { throw "Godot declaration audit failed ($($audit.Problem)). See $auditLog." }
        $inventory = Join-Path $run 'godot-methods.json'
        Copy-Item -LiteralPath (Join-Path $auditDirectory 'coverage-methods.json') -Destination $inventory
        $generated = Compare-GodotDeclarations -Declarations $declarations -Inventory $inventory
        Write-CoverageResult "Godot reflection matched $($declarations.Count) named declarations by file and name. Excluded $generated compiler-generated methods."

        $logs = Join-Path $run 'test-logs'
        & (Join-Path $PSScriptRoot 'run_tests.ps1') -Godot $engine -ProjectRoot $copy -Group $Group -Suite $Suite `
            -TimeoutSeconds $TimeoutSeconds -LogDirectory $logs | ForEach-Object { Write-CoverageResult $_ }
        $script:coverageExit = $LASTEXITCODE

        $result = Export-FunctionCoverage -Functions $functions -RunId $runId -LogDirectory $logs -ReportDirectory $run
        $percent = [math]::Round(100.0 * $result.Covered / $result.Total, 2)
        $uncovered = $result.Total - $result.Covered
        Write-CoverageResult "Function coverage under scripts/: $($result.Covered)/$($result.Total) ($percent%), $uncovered uncovered, $($result.Files) files."
        if ($script:coverageExit -ne 0) { Write-CoverageResult 'Coverage is partial because the regression runner failed.' }
    }
} catch {
    $coverageExit = 1
    $message = "Coverage failed: $($_.Exception.Message)"
    if ($summary) { Write-CoverageResult $message } else { Write-Output $message }
} finally {
    if ($copy -and (Test-Path -LiteralPath $copy)) {
        try {
            $resolvedCopy = Get-Item -LiteralPath (Resolve-Path -LiteralPath $copy).Path
            $expected = Join-Path (Resolve-Path -LiteralPath $run).Path 'project'
            if ($resolvedCopy.FullName -ne $expected -or ($resolvedCopy.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                throw "Unexpected temporary project path: $($resolvedCopy.FullName)"
            }
            Remove-Item -LiteralPath $resolvedCopy.FullName -Recurse -Force
        } catch {
            $coverageExit = 1
            if ($summary) { Write-CoverageResult "Coverage cleanup failed: $($_.Exception.Message)" }
        }
    }
}
if ($summary) { Write-CoverageResult "Coverage exit: $coverageExit" }
exit $coverageExit
