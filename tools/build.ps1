param(
    [string]$Godot = 'godot',
    [ValidateSet('All', 'Windows', 'macOS')][string]$Platform = 'All',
    [ValidateSet('Release', 'Debug')][string]$Configuration = 'Release',
    [switch]$Check
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$engine = (Get-Command $Godot -ErrorAction Stop).Source
$versionOutput = & $engine --version
if ($LASTEXITCODE -ne 0) { throw 'Could not read the Godot version.' }
$version = @($versionOutput)[0].Trim()
Write-Output "Godot $version"
$targets = @(
    @{ Name = 'Windows'; Preset = 'Windows Desktop'; Directory = 'windows'; File = 'Afterburn.exe'; Libraries = @('win64/libgodotsteam.windows.template_release.x86_64.dll', 'win64/libgodotsteam.windows.template_debug.x86_64.dll', 'win64/steam_api64.dll') },
    @{ Name = 'macOS'; Preset = 'macOS'; Directory = 'macos'; File = 'Afterburn.zip'; Libraries = @('osx/libgodotsteam.macos.template_release.universal.dylib', 'osx/libgodotsteam.macos.template_debug.universal.dylib', 'osx/libsteam_api.dylib') }
)
if ($Platform -ne 'All') { $targets = @($targets | Where-Object { $_.Name -eq $Platform }) }
if (-not (Test-Path -LiteralPath (Join-Path $projectRoot 'export_presets.cfg'))) { throw 'Missing export_presets.cfg.' }
foreach ($target in $targets) {
    foreach ($library in $target.Libraries) {
        $libraryPath = Join-Path $projectRoot ("addons/godotsteam/" + $library)
        if (-not (Test-Path -LiteralPath $libraryPath)) { throw "Missing $($target.Name) Steam library: $libraryPath" }
    }
    Write-Output "$($target.Name): Steam libraries and preset available."
}
if ($Check) {
    Write-Output 'Preflight passed. Install export templates matching this Godot version before building.'
    exit 0
}
$buildRoot = Join-Path $projectRoot 'builds'
New-Item -ItemType Directory -Path $buildRoot -Force | Out-Null
New-Item -ItemType File -Path (Join-Path $buildRoot '.gdignore') -Force | Out-Null
$exportFlag = if ($Configuration -eq 'Release') { '--export-release' } else { '--export-debug' }
foreach ($target in $targets) {
    $destination = Join-Path $buildRoot $target.Directory
    New-Item -ItemType Directory -Path $destination -Force | Out-Null
    $outputPath = Join-Path $destination $target.File
    Write-Output "Building $($target.Name) -> $outputPath"
    $previousPreference = $ErrorActionPreference
    try {
        # Windows PowerShell can treat native stderr warnings as terminating errors.
        $ErrorActionPreference = 'Continue'
        & $engine --headless --path $projectRoot $exportFlag $target.Preset $outputPath
        $exportExitCode = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $previousPreference
    }
    if ($exportExitCode -ne 0) {
        throw "Export failed for $($target.Name). See the Godot errors above. Missing templates can be installed under Editor > Manage Export Templates; other errors may require fixing the export or project settings."
    }
    $licenseDirectory = Join-Path $destination 'licenses'
    New-Item -ItemType Directory -Path $licenseDirectory -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $projectRoot 'addons/godotsteam/license.md') -Destination (Join-Path $licenseDirectory 'GodotSteam.md')
    Write-Output "Built $outputPath"
}
