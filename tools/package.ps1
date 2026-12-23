param(
    [Parameter(Mandatory = $true)]
    [string]$Repository,
    [string]$BuildDir = "build/bin",
    [string]$OutputDir = "dist",
    [string]$ValidatorPath = ""
)

$ErrorActionPreference = "Stop"

$manifestPath = Join-Path $PSScriptRoot "..\manifest.json" | Resolve-Path
$manifest = Get-Content -Raw -Encoding UTF8 -LiteralPath $manifestPath | ConvertFrom-Json

$pluginId = [string]$manifest.id
$pluginName = [string]$manifest.name
$pluginDesc = [string]$manifest.description
$pluginAuthor = [string]$manifest.author
$pluginVersion = [string]$manifest.version
$pluginLicense = [string]$manifest.license

$dllPath = Join-Path $BuildDir "plugin.dll"
if (-not (Test-Path -LiteralPath $dllPath)) {
    throw "Built plugin DLL not found: $dllPath"
}

$stagingDir = Join-Path $OutputDir "stage"
if (Test-Path -LiteralPath $stagingDir) {
    Remove-Item -Recurse -Force -LiteralPath $stagingDir
}
New-Item -ItemType Directory -Force -Path $stagingDir | Out-Null

# Copy only runtime package files (exclude .lib, .exp, .pdb)
Copy-Item -LiteralPath $dllPath -Destination (Join-Path $stagingDir "plugin.dll")
Copy-Item -LiteralPath $manifestPath -Destination (Join-Path $stagingDir "manifest.json")

foreach ($folder in @("locales", "profile", "assets")) {
    $src = Join-Path (Split-Path $manifestPath -Parent) $folder
    if (Test-Path -LiteralPath $src) {
        Copy-Item -Recurse -LiteralPath $src -Destination (Join-Path $stagingDir $folder)
    }
}

if ($ValidatorPath -and (Test-Path -LiteralPath $ValidatorPath)) {
    Write-Host "Validating plugin package with $ValidatorPath ..."
    & $ValidatorPath validate $stagingDir
    if ($LASTEXITCODE -ne 0) {
        throw "cabbird-plugin validate failed with exit code $LASTEXITCODE"
    }
}

$zipName = "AppearanceTools-$pluginVersion.zip"
$zipPath = Join-Path $OutputDir $zipName
if (Test-Path -LiteralPath $zipPath) {
    Remove-Item -Force -LiteralPath $zipPath
}

Compress-Archive -Path (Join-Path $stagingDir "*") -DestinationPath $zipPath -CompressionLevel Optimal
$sha256 = (Get-FileHash -Algorithm SHA256 -LiteralPath $zipPath).Hash.ToLowerInvariant()
$downloadUrl = "https://github.com/$Repository/releases/download/v$pluginVersion/$zipName"

$entry = [ordered]@{
    Author       = $pluginAuthor
    Name         = $pluginName
    InternalName = $pluginId
    AssemblyVersion = $pluginVersion
    Description  = $pluginDesc
    RepoUrl      = "https://github.com/$Repository"
    DownloadLinkInstall = $downloadUrl
    DownloadLinkUpdate  = $downloadUrl
    DownloadLinkTesting = $downloadUrl
    ApplicableVersion   = "any"
    Tags         = @("ap", "appearance")
    License      = $pluginLicense
    Sha256       = $sha256
    manifest     = $manifest
}

$pluginMasterPath = Join-Path $OutputDir "pluginmaster.json"
@($entry) | ConvertTo-Json -Depth 10 | Set-Content -Encoding UTF8 -LiteralPath $pluginMasterPath

Write-Host "Created package: $zipPath"
Write-Host "SHA256: $sha256"
Write-Host "Created index:   $pluginMasterPath"
