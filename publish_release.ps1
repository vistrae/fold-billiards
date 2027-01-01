param(
    [Parameter(Mandatory = $true)]
    [string]$Tag,
    [string]$Notes = "Release $Tag"
)

$ErrorActionPreference = "Stop"
$ProjectDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$Godot = "H:\Steel Harbor\tools\godot\Godot_v4.7.2-stable_win64_console.exe"
$ApkPath = Join-Path $ProjectDir "build\FoldBilliards.apk"

New-Item -ItemType Directory -Force -Path (Split-Path -Parent $ApkPath) | Out-Null

Write-Host "Exporting Fold Billiards APK..."
& $Godot --headless --path $ProjectDir --export-debug "Android" "build/FoldBilliards.apk"
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $ApkPath)) {
    throw "Godot APK export failed."
}

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    Write-Host "APK exported to $ApkPath"
    Write-Host "Install GitHub CLI (gh) or upload $ApkPath manually to GitHub Release $Tag."
    exit 0
}

Write-Host "Publishing GitHub Release $Tag..."
gh release create $Tag $ApkPath --title "Fold Billiards $Tag" --notes $Notes
