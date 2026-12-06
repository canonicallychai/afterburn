param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Affected', 'Timing', 'Groups', 'Full', 'Settings')]
    [string]$Stage,
    [string]$Godot = 'godot',
    [ValidateSet(0, 30, 60, 120)]
    [int]$FpsLimit = 0,
    [ValidateRange(1, 100)]
    [int]$Repeat = 5,
    [ValidateRange(1, 2147483)]
    [int]$TimeoutSeconds = 30,
    [switch]$NoSavedSettings
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'test_support.ps1')
$project = Split-Path -Parent $PSScriptRoot
$logs = Join-Path $project ('artifacts/regression/' + [guid]::NewGuid().ToString('N'))
$summary = Join-Path $logs 'results.txt'
$verifyExit = 1

$timingSuites = @('tests/ui/campaign_level_select_test.gd', 'tests/ui/popup_test.gd')
$selection = @{}
switch ($Stage) {
    'Affected' {
        $selection.Suite = @(
            'tests/integration/duel_map_select_test.gd',
            'tests/integration/steam_movement_test.gd',
            'tests/integration/steam_prediction_test.gd',
            'tests/integration/steam_setup_test.gd',
            'tests/integration/training_flow_test.gd'
        ) + $timingSuites
    }
    'Timing' {
        $selection.Suite = $timingSuites
        $selection.Repeat = $Repeat
    }
    'Groups' { $selection.Group = @('integration', 'ui') }
    'Settings' { $selection.Suite = @('tests/settings/options_view_test.gd') }
}

function Write-VerificationResult {
    param([string]$Message)
    Add-Content -LiteralPath $summary -Value $Message -Encoding UTF8
    Write-Output $Message
}

try {
    New-Item -ItemType Directory -Path $logs -Force | Out-Null
    Write-VerificationResult "Regression stage: $Stage. Logs: $logs"
    Invoke-WithGodotProfile -Directory (Join-Path $logs 'user-data') -Action {
        $settings = Join-Path $env:APPDATA 'Godot/app_userdata/Afterburn/graphics.cfg'
        $before = $null
        if (-not $NoSavedSettings) {
            New-Item -ItemType Directory -Path (Split-Path -Parent $settings) -Force | Out-Null
            Set-Content -LiteralPath $settings -Encoding Ascii -Value @('[graphics]', "fps_limit=$FpsLimit")
            $before = (Get-FileHash -LiteralPath $settings).Hash
        }
        & (Join-Path $PSScriptRoot 'run_tests.ps1') -Godot $Godot -TimeoutSeconds $TimeoutSeconds `
            -LogDirectory (Join-Path $logs 'test-logs') @selection | ForEach-Object { Write-VerificationResult $_ }
        $script:verifyExit = $LASTEXITCODE
        if ($Stage -eq 'Settings') {
            $after = $null
            if (Test-Path -LiteralPath $settings) { $after = (Get-FileHash -LiteralPath $settings).Hash }
            if ($before -ne $after) {
                Write-VerificationResult 'FAIL graphics.cfg changed.'
                $script:verifyExit = 1
            } else {
                Write-VerificationResult 'PASS graphics.cfg retained its original bytes or remained absent.'
            }
        }
    }
} catch {
    Write-VerificationResult "Verification failed: $($_.Exception.Message)"
    $verifyExit = 1
}
Write-VerificationResult "Verification exit: $verifyExit"
exit $verifyExit
