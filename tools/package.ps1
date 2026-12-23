[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Repository,
    [string]$BuildDir = "build/bin",
    [string]$OutputDir = "dist",
    [string]$ValidatorPath = "",
    [string]$Tag = ""
)

$ErrorActionPreference = "Stop"

if ($Repository -notmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$') {
    throw "Invalid repository name: $Repository"
}

$root = Split-Path $PSScriptRoot -Parent
$manifestPath = Join-Path $root "manifest.json"
$manifest = Get-Content -Raw -Encoding UTF8 -LiteralPath $manifestPath | ConvertFrom-Json

$pluginId = [string]$manifest.id
$pluginName = [string]$manifest.name
$pluginDesc = [string]$manifest.description
$pluginAuthor = [string]$manifest.author
$pluginVersion = [string]$manifest.version
$apiMajor = [int]$manifest.api.major
$games = @($manifest.games)

if (-not $Tag) { $Tag = "v$pluginVersion" }
if ($Tag -cne "v$pluginVersion") {
    throw "Tag $Tag must match manifest version v$pluginVersion"
}

$dllPath = Join-Path (Join-Path $root $BuildDir) "plugin.dll"
if (-not (Test-Path -LiteralPath $dllPath)) {
    throw "Built plugin DLL not found: $dllPath"
}

$outputPath = Join-Path $root $OutputDir
$stagingDir = Join-Path $outputPath "stage"
if (Test-Path -LiteralPath $stagingDir) {
    Remove-Item -Recurse -Force -LiteralPath $stagingDir
}
New-Item -ItemType Directory -Force -Path $stagingDir | Out-Null

# Copy only runtime package files (exclude .lib, .exp, .pdb)
Copy-Item -LiteralPath $dllPath -Destination (Join-Path $stagingDir "plugin.dll")
Copy-Item -LiteralPath $manifestPath -Destination (Join-Path $stagingDir "manifest.json")

foreach ($folder in @("locales", "profile", "assets")) {
    $src = Join-Path $root $folder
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

$zipName = "$pluginId-$pluginVersion.zip"
$zipPath = Join-Path $outputPath $zipName
if (Test-Path -LiteralPath $zipPath) {
    Remove-Item -Force -LiteralPath $zipPath
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($stagingDir, $zipPath)

$downloadUrl = "https://github.com/$Repository/releases/download/$Tag/$zipName"

$entry = [ordered]@{
    Name                = $pluginName
    InternalName        = $pluginId
    Version             = $pluginVersion
    Author              = $pluginAuthor
    Punchline           = $pluginDesc
    Description         = $pluginDesc
    Games               = $games
    ApiMajor            = $apiMajor
    Tags                = @("ap", "appearance")
    RepoUrl             = "https://github.com/$Repository"
    IconUrl             = ""
    DownloadLinkInstall = $downloadUrl
    DownloadLinkUpdate  = $downloadUrl
    AcceptsFeedback     = $true
}

$pluginMasterPath = Join-Path $outputPath "pluginmaster.json"
ConvertTo-Json -InputObject @($entry) -Depth 8 | Set-Content -LiteralPath $pluginMasterPath -Encoding utf8NoBOM

Write-Host "Packaged: $zipPath"
Write-Host "Index:    $pluginMasterPath"
