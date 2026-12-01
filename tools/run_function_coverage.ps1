param(
    [string]$Godot = 'godot',
    [string[]]$Group = @(),
    [int]$TimeoutSeconds = 30
)

$ErrorActionPreference = 'Stop'
$engine = (Get-Command $Godot -CommandType Application -ErrorAction Stop).Source
$root = Split-Path -Parent $PSScriptRoot
$run = Join-Path $root ('artifacts/coverage/' + [guid]::NewGuid().ToString('N'))
$copy = Join-Path $run 'project'
New-Item -ItemType Directory -Path $copy -Force | Out-Null
New-Item -ItemType File -Path (Join-Path $run '.gdignore') | Out-Null

$previousAppData = $env:APPDATA
$previousLocalAppData = $env:LOCALAPPDATA
try {
    $env:APPDATA = Join-Path $copy 'user-data/roaming'
    $env:LOCALAPPDATA = Join-Path $copy 'user-data/local'

    # Robocopy uses exit codes 0–7 for successful copies.
    $PSNativeCommandUseErrorActionPreference = $false
    & robocopy.exe $root $copy /E /XD .git .godot artifacts /XJ /NFL /NDL /NJH /NJS /NP
    if ($LASTEXITCODE -ge 8) { throw "Could not copy project (robocopy exit $LASTEXITCODE)." }

    New-Item -ItemType Directory -Path (Join-Path $copy 'user-data'),$env:APPDATA,$env:LOCALAPPDATA -Force | Out-Null
    New-Item -ItemType File -Path (Join-Path $copy 'user-data/.gdignore') | Out-Null

    $functions = [System.Collections.Generic.List[object]]::new()
    $utf8 = [System.Text.UTF8Encoding]::new($false)
    # Match named functions, including named methods of inner classes.
    $signature = '^(?<indent>[\t ]*)(?:static\s+)?func\s+(?<name>\w+)\s*\(.*?\)\s*(?:->\s*[\w.\[\], ]+)?\s*:(?<body>.*)$'
    foreach ($file in Get-ChildItem (Join-Path $copy 'scripts') -Recurse -File -Filter '*.gd') {
        $path = $file.FullName.Substring($copy.Length + 1).Replace('\', '/')
        $lines = [IO.File]::ReadAllLines($file.FullName)
        $output = [System.Collections.Generic.List[string]]::new()
        $inMultilineString = $false
        $inMultilineLiteral = $false
        for ($i = 0; $i -lt $lines.Length; $i++) {
            $line = $lines[$i]
            $output.Add($line)
            if ($line -notmatch '^\s*#') {
                if (([regex]::Matches($line, '"""').Count % 2) -eq 1) { $inMultilineString = -not $inMultilineString }
                if (([regex]::Matches($line, "'''").Count % 2) -eq 1) { $inMultilineLiteral = -not $inMultilineLiteral }
            }
            if ($inMultilineString -or $inMultilineLiteral -or $line -notmatch '^\s*(?:static\s+)?func\s+\w+\s*\(') { continue }
            # Preserve the original declaration line number.
            $declarationStart = $i
            $signatureText = $line

            # Support both single-line and multiline function declarations.
            while ($true) {
                if ($signatureText -match $signature) {
                    break
                }

                if ($i + 1 -ge $lines.Length -or
                    $lines[$i + 1] -match '^\s*(?:static\s+)?func\s+\w+\s*\(') {
                    throw "Unsupported function declaration in ${path}:$($declarationStart + 1)."
                }

                $i++
                $line = $lines[$i]
                $output.Add($line)
                $signatureText += ' ' + $line.Trim()
            }
            $name = $Matches.name
            $body = $Matches.body.TrimStart()
            $baseIndent = $Matches.indent
            $indent = $baseIndent + '    '
            if ($baseIndent.Contains("`t")) { $indent = $baseIndent + "`t" }
            if (-not $body -or $body.StartsWith('#')) {
                $next = $i + 1
                while ($next -lt $lines.Length -and $lines[$next] -match '^\s*(#.*)?$') { $next++ }
                if ($next -eq $lines.Length -or $lines[$next] -notmatch '^(\s+)\S' -or $Matches[1].Length -le $baseIndent.Length) {
                    throw "Could not locate function body in ${path}:$($i + 1)."
                }
                $indent = $Matches[1]
            } else {
                $output[$output.Count - 1] = $line.Substring(0, $line.Length - $Matches.body.Length)
            }

            $id = $functions.Count
            $functions.Add([pscustomobject]@{ Path = $path; Line = $declarationStart + 1; Function = $name; Covered = $false })
            $key = "_afterburn_cov_$id"
            $step = '    '
            if ($indent.Contains("`t")) { $step = "`t" }
            $output.Add($indent + ('if not Engine.has_meta("{0}"):' -f $key))
            $output.Add($indent + $step + ('Engine.set_meta("{0}", true)' -f $key))
            $output.Add($indent + $step + ('print("AFTERBURN_FUNCTION_HIT:{0}")' -f $id))
            if ($body -and -not $body.StartsWith('#')) { $output.Add($indent + $body) }
        }
        [IO.File]::WriteAllLines($file.FullName, $output, $utf8)
    }
    if ($functions.Count -eq 0) { throw 'No functions found under scripts/.' }

    $importLog = Join-Path $run 'import.log'
    $import = Start-Process -FilePath $engine -ArgumentList @('--headless', '--editor', '--import', '--quit', '--log-file', ('"' + $importLog + '"')) -WorkingDirectory $copy -WindowStyle Hidden -PassThru
    $importHandle = $import.Handle
    if (-not $import.WaitForExit(120000)) {
        Stop-Process -Id $import.Id
        throw "Godot import timed out. See $importLog."
    }
    if ($import.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $importLog) -or
        (Select-String -LiteralPath $importLog -Pattern 'SCRIPT ERROR:|Parse Error' -Quiet)) {
        throw "Godot could not import the instrumented project. See $importLog."
    }

    $runner = Join-Path $copy 'tools/run_tests.ps1'
    # The existing runner only sets an exit code when a suite fails.
    $LASTEXITCODE = 0
    & $runner -Godot $engine -Group $Group -TimeoutSeconds $TimeoutSeconds
    $testExit = $LASTEXITCODE
    $logs = Join-Path $copy 'artifacts/logs/tests'
    Copy-Item -LiteralPath $logs -Destination (Join-Path $run 'test-logs') -Recurse
    $hits = Select-String -Path (Join-Path $logs '*.log') -Pattern '^AFTERBURN_FUNCTION_HIT:(\d+)$'
    foreach ($hit in $hits) {
        $id = [int]$hit.Matches[0].Groups[1].Value
        if ($id -ge $functions.Count) { throw "Invalid coverage probe ID $id." }
        $functions[$id].Covered = $true
    }
    if (-not $hits) { throw "No function probes fired. See $run." }

    $functions | Export-Csv (Join-Path $run 'functions.csv') -NoTypeInformation
    $summary = $functions | Group-Object Path | ForEach-Object {
        $covered = @($_.Group | Where-Object Covered).Count
        [pscustomobject]@{
            Path = $_.Name
            Covered = $covered
            Total = $_.Count
            Percent = [math]::Round(100.0 * $covered / $_.Count, 2)
        }
    }
    $summary | Export-Csv (Join-Path $run 'files.csv') -NoTypeInformation
    $totalCovered = @($functions | Where-Object Covered).Count
    $percent = [math]::Round(100.0 * $totalCovered / $functions.Count, 2)
    Write-Output "Function coverage under scripts/: $totalCovered/$($functions.Count) ($percent%). Reports: $run"
    if ($testExit -ne 0) {
        Write-Output 'Coverage is partial because one or more suites failed.'
        exit $testExit
    }
} finally {
    $env:APPDATA = $previousAppData
    $env:LOCALAPPDATA = $previousLocalAppData
    $resolvedCopy = (Resolve-Path -LiteralPath $copy).Path
    if ($resolvedCopy -eq (Join-Path (Resolve-Path -LiteralPath $run).Path 'project')) {
        Remove-Item -LiteralPath $resolvedCopy -Recurse -Force
    }
}
