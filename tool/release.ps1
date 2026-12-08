<#
.SYNOPSIS
  Builds the Android APK and the Windows app, and publishes them as a GitHub
  release of this repository.

.DESCRIPTION
  Run it from a PowerShell window, at the commit you want to release:

      $env:GITHUB_TOKEN = '<your token>'
      .\tool\release.ps1

  The token is read from the GITHUB_TOKEN environment variable and is never
  written to disk. It needs "Contents: Read and write" on this repository
  (a fine-grained personal access token).

  The release is tagged v<version> from pubspec.yaml, at the current commit.
  It refuses to run with uncommitted or unpushed changes, so the tag matches
  what was built, and without android/key.properties, so the APK is not
  signed with the debug key by accident.

.PARAMETER Draft
  Create the release as a draft, to check it on github.com before publishing.

.PARAMETER SkipBuild
  Upload the files already in build\ instead of building again.

.PARAMETER AllowDebugSigning
  Build the APK even without android/key.properties. It is then signed with
  the debug key and cannot update an install from the Play Store.
#>
[CmdletBinding()]
param(
  [switch]$Draft,
  [switch]$SkipBuild,
  [switch]$AllowDebugSigning
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Stop-Release([string]$Message) {
  Write-Host "release: $Message" -ForegroundColor Red
  exit 1
}

# Runs a program and stops the release if it fails.
function Invoke-Checked([string]$Program, [string[]]$Arguments) {
  & $Program @Arguments
  if ($LASTEXITCODE -ne 0) { Stop-Release "'$Program $Arguments' failed." }
}

$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root

$token = $env:GITHUB_TOKEN
if (-not $token) {
  Stop-Release 'Set $env:GITHUB_TOKEN to a token with "Contents: Read and write" on this repository.'
}

# owner/name, from an https or ssh remote (including ssh host aliases).
$remote = (git remote get-url origin).Trim()
if ($remote -notmatch '[:/]([^/:]+)/([^/]+?)(\.git)?$') {
  Stop-Release "Cannot read the repository from the remote '$remote'."
}
$repo = "$($Matches[1])/$($Matches[2])"

$versionLine = Select-String -Path pubspec.yaml -Pattern '^version:\s*([0-9]+\.[0-9]+\.[0-9]+)' |
  Select-Object -First 1
if (-not $versionLine) { Stop-Release 'No version in pubspec.yaml.' }
$version = $versionLine.Matches[0].Groups[1].Value
$tag = "v$version"

if (git status --porcelain) {
  Stop-Release 'There are uncommitted changes. Commit or stash them first.'
}
$commit = (git rev-parse HEAD).Trim()
git fetch --quiet origin
if (-not (git branch -r --contains $commit)) {
  Stop-Release "Commit $($commit.Substring(0, 7)) is not on GitHub yet. Push it first."
}

if (-not (Test-Path android\key.properties) -and -not $AllowDebugSigning) {
  Stop-Release ('android\key.properties is missing, so the APK would be signed with the debug key. ' +
    'Add it, or pass -AllowDebugSigning.')
}

$headers = @{
  Authorization          = "Bearer $token"
  Accept                 = 'application/vnd.github+json'
  'X-GitHub-Api-Version' = '2022-11-28'
  'User-Agent'           = 'release-script'
}
$api = "https://api.github.com/repos/$repo"

# Fail before the long builds if the token is wrong or the release exists.
try {
  Invoke-RestMethod -Uri $api -Headers $headers | Out-Null
} catch {
  Stop-Release "GitHub refused the token for $repo ($($_.Exception.Message))."
}
try {
  Invoke-RestMethod -Uri "$api/releases/tags/$tag" -Headers $headers | Out-Null
  Stop-Release "Release $tag already exists. Raise the version in pubspec.yaml, or delete that release."
} catch {
  if ($_.Exception.Response.StatusCode.value__ -ne 404) {
    Stop-Release "Could not look up release $tag ($($_.Exception.Message))."
  }
}

$apk = Join-Path $root 'build\app\outputs\flutter-apk\app-release.apk'
$windowsDir = Join-Path $root 'build\windows\x64\runner\Release'
if (-not $SkipBuild) {
  Write-Host "Building the APK..."
  Invoke-Checked flutter @('build', 'apk', '--release')
  Write-Host "Building the Windows app..."
  Invoke-Checked flutter @('build', 'windows', '--release')
}
if (-not (Test-Path $apk)) { Stop-Release "No APK at $apk." }
if (-not (Test-Path (Join-Path $windowsDir 'invoice_generator.exe'))) {
  Stop-Release "No Windows build in $windowsDir."
}

# Named for the release, in a folder of their own.
$out = Join-Path $root "build\release\$tag"
if (Test-Path $out) { Remove-Item -Recurse -Force $out }
New-Item -ItemType Directory -Force $out | Out-Null
$apkAsset = Join-Path $out "invoice-generator-$version-android.apk"
$zipAsset = Join-Path $out "invoice-generator-$version-windows-x64.zip"
Copy-Item $apk $apkAsset
# Only what the app needs to run: not the import libraries beside it.
$staging = Join-Path $out 'Invoice Generator'
New-Item -ItemType Directory -Force $staging | Out-Null
Get-ChildItem $windowsDir -Exclude *.lib, *.exp, *.pdb | Copy-Item -Destination $staging -Recurse
Compress-Archive -Path $staging -DestinationPath $zipAsset
Remove-Item -Recurse -Force $staging

Write-Host "Creating release $tag of $repo at $($commit.Substring(0, 7))..."
$body = @{
  tag_name               = $tag
  target_commitish       = $commit
  name                   = "Invoice Generator $version"
  draft                  = [bool]$Draft
  generate_release_notes = $true
} | ConvertTo-Json
$release = Invoke-RestMethod -Method Post -Uri "$api/releases" -Headers $headers `
  -Body $body -ContentType 'application/json'

$uploadUrl = $release.upload_url -replace '\{.*\}$', ''
foreach ($asset in @(
    @{ Path = $apkAsset; Type = 'application/vnd.android.package-archive' },
    @{ Path = $zipAsset; Type = 'application/zip' })) {
  $name = Split-Path -Leaf $asset.Path
  Write-Host "Uploading $name..."
  Invoke-RestMethod -Method Post -Uri "${uploadUrl}?name=$name" -Headers $headers `
    -InFile $asset.Path -ContentType $asset.Type | Out-Null
}

Write-Host "Done: $($release.html_url)" -ForegroundColor Green
