function Export-FunctionCoverage {
    param($Functions, [string]$RunId, [string]$LogDirectory, [string]$ReportDirectory)

    $prefix = "AFTERBURN_FUNCTION_HIT:${RunId}:"
    $logs = @(Get-ChildItem -LiteralPath $LogDirectory -Recurse -File -Filter '*.log')
    foreach ($log in $logs) {
        $seen = [System.Collections.Generic.HashSet[int]]::new()
        foreach ($hit in Select-String -LiteralPath $log.FullName -Encoding UTF8 -SimpleMatch $prefix) {
            $id = 0
            if ($hit.Line -cnotmatch ('^' + [regex]::Escape($prefix) + '(0|[1-9][0-9]*)$') -or
                -not [int]::TryParse($Matches[1], [ref]$id) -or $id -ge $Functions.Count -or $Functions[$id].Id -ne $id) {
                throw "Invalid coverage probe in $($log.FullName): $($hit.Line)"
            }
            if (-not $seen.Add($id)) { throw "Duplicate coverage probe $id in $($log.FullName)." }
            $Functions[$id].Covered = $true
        }
    }

    $Functions | Export-Csv (Join-Path $ReportDirectory 'functions.csv') -NoTypeInformation -Encoding UTF8
    $files = @($Functions | Group-Object Path | ForEach-Object {
        $covered = @($_.Group | Where-Object Covered).Count
        [pscustomobject]@{
            Path = $_.Name
            Covered = $covered
            Total = $_.Count
            Percent = [math]::Round(100.0 * $covered / $_.Count, 2)
        }
    })
    $files | Export-Csv (Join-Path $ReportDirectory 'files.csv') -NoTypeInformation -Encoding UTF8
    [pscustomobject]@{
        Covered = @($Functions | Where-Object Covered).Count
        Total = $Functions.Count
        Files = $files.Count
    }
}

function Compare-GodotDeclarations {
    param($Declarations, [string]$Inventory)

    $expected = [Collections.Generic.Dictionary[string,int]]::new([StringComparer]::Ordinal)
    foreach ($function in $Declarations) {
        $key = "$($function.Path):$($function.Name)"
        if (-not $expected.ContainsKey($key)) { $expected[$key] = 0 }
        $expected[$key]++
    }
    $actual = Get-Content -LiteralPath $Inventory -Raw -Encoding UTF8 | ConvertFrom-Json
    $generated = 0
    foreach ($row in $actual) {
        # The compiler exposes property accessors as methods named @property_getter/setter.
        if ($row.name.StartsWith('@')) {
            $generated += $row.count
            continue
        }
        $key = "$($row.path):$($row.name)"
        if (-not $expected.ContainsKey($key) -or $expected[$key] -ne $row.count) {
            throw "Declaration inventory mismatch for $key (Godot found $($row.count))."
        }
        $null = $expected.Remove($key)
    }
    if ($expected.Count -gt 0) {
        throw "Declaration inventory missing from Godot: $($expected.Keys -join ', ')."
    }
    $generated
}
