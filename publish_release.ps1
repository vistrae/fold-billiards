param(
    [Parameter(Mandatory = $true)]
    [string]$Tag,
    [string]$Notes = "Release $Tag",
    [switch]$PatchOnly
)

$ErrorActionPreference = "Stop"
$ProjectDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$Godot = "H:\Steel Harbor\tools\godot\Godot_v4.7.2-stable_win64_console.exe"
$BuildDir = Join-Path $ProjectDir "build"
$PckPath = Join-Path $BuildDir "FoldBilliards.pck"
$ApkPath = Join-Path $BuildDir "FoldBilliards.apk"

New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null

Write-Host "Exporting Fold Billiards PCK patch..."
& $Godot --headless --path $ProjectDir --export-pack "Android" "build/FoldBilliards.pck"
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $PckPath)) {
    throw "Godot PCK export failed."
}

$Assets = @($PckPath)
if (-not $PatchOnly) {
    Write-Host "Exporting Fold Billiards full APK..."
    & $Godot --headless --path $ProjectDir --export-debug "Android" "build/FoldBilliards.apk"
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $ApkPath)) {
        throw "Godot APK export failed."
    }
    $Assets += $ApkPath
}

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    Write-Host "Exported: $($Assets -join ', ')"
    exit 0
}

Write-Host "Publishing GitHub Release $Tag..."
gh release create $Tag @Assets --title "Fold Billiards $Tag" --notes $Notes
