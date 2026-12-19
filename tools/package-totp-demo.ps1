[CmdletBinding()]
param(
    [string]$TotpDir = (Join-Path $env:USERPROFILE 'totp-tool'),

    [string]$OutDir,

    [switch]$VerifyOnly
)

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
if (-not $OutDir) {
    $OutDir = Join-Path $root 'demo-apps\totp-manager'
}

$allowed = @('TOTP.exe', 'README.txt')
$zipName = 'TOTP-Manager-demo.zip'
$zipPath = Join-Path $OutDir $zipName
$hashPath = $zipPath + '.sha256'

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-ZipEntries {
    param([string]$Path)

    $archive = [System.IO.Compression.ZipFile]::OpenRead($Path)
    try {
        return @($archive.Entries | ForEach-Object { $_.FullName })
    }
    finally {
        $archive.Dispose()
    }
}

function Assert-Entries {
    param([string]$Path)

    $entries = @(Get-ZipEntries -Path $Path)
    $unknown = @($entries | Where-Object { $allowed -notcontains $_ })
    if ($unknown.Count -gt 0) {
        throw "Zip contains unexpected entries: $($unknown -join ', ')"
    }

    foreach ($name in $allowed) {
        if ($entries -notcontains $name) {
            throw "Zip is missing expected entry: $name"
        }
    }

    if ($entries.Count -ne $allowed.Count) {
        throw "Zip entry count is $($entries.Count); expected $($allowed.Count)."
    }

    return $entries
}

function Assert-ZipIntegrity {
    param([string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Zip not found: $Path"
    }

    $entries = @(Assert-Entries -Path $Path)
    foreach ($name in $entries) {
        if ($name -match 'accounts|totp\.ini|\.bak$|\.log$') {
            throw "Forbidden entry in zip: $name"
        }
    }

    $verifyDir = Join-Path ([System.IO.Path]::GetTempPath()) ('mini-apps-demo-verify-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $verifyDir | Out-Null
    try {
        [System.IO.Compression.ZipFile]::ExtractToDirectory($Path, $verifyDir)

        $extractedExe = Join-Path $verifyDir 'TOTP.exe'
        $sourceExe = Join-Path $TotpDir 'dist\TOTP.exe'
        if (Test-Path -LiteralPath $sourceExe -PathType Leaf) {
            $zipHash = (Get-FileHash -LiteralPath $extractedExe -Algorithm SHA256).Hash
            $sourceHash = (Get-FileHash -LiteralPath $sourceExe -Algorithm SHA256).Hash
            if ($zipHash -ne $sourceHash) {
                throw 'TOTP.exe inside the zip does not match the local TOTP build.'
            }
        }

        if ((Get-Item -LiteralPath $extractedExe).Length -lt 1000000) {
            throw 'TOTP.exe looks too small to be the real build.'
        }
    }
    finally {
        Remove-Item -LiteralPath $verifyDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    return $entries
}

if ($VerifyOnly) {
    if (-not (Test-Path -LiteralPath $hashPath -PathType Leaf)) {
        throw "Checksum file not found: $hashPath"
    }

    $entries = @(Assert-ZipIntegrity -Path $zipPath)
    $actual = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $expected = ((Get-Content -LiteralPath $hashPath -TotalCount 1).Trim() -split '\s+')[0].ToLowerInvariant()
    if ($actual -ne $expected) {
        throw "Checksum mismatch for $zipPath"
    }

    Write-Host ("Verified: {0}" -f $zipPath)
    Write-Host ("Entries:  {0}" -f ($entries -join ', '))
    Write-Host ("SHA-256:  {0}" -f $actual)
    return
}

$sourceExe = Join-Path $TotpDir 'dist\TOTP.exe'
$sourceReadme = Join-Path $TotpDir 'README.txt'
foreach ($required in @($sourceExe, $sourceReadme)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Missing required source file: $required"
    }
}

$staging = Join-Path ([System.IO.Path]::GetTempPath()) ('mini-apps-demo-stage-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $staging | Out-Null
try {
    # Allowlist only: never copy dist\* (which contains accounts.json) or any other user data.
    Copy-Item -LiteralPath $sourceExe -Destination (Join-Path $staging 'TOTP.exe') -Force
    Copy-Item -LiteralPath $sourceReadme -Destination (Join-Path $staging 'README.txt') -Force

    $staged = @(Get-ChildItem -LiteralPath $staging -File | ForEach-Object { $_.Name })
    $stagedUnknown = @($staged | Where-Object { $allowed -notcontains $_ })
    if ($staged.Count -ne $allowed.Count -or $stagedUnknown.Count -gt 0) {
        throw "Staging folder does not match the allowlist: $($staged -join ', ')"
    }
    foreach ($name in $allowed) {
        if ($staged -notcontains $name) {
            throw "Staging folder is missing $name"
        }
    }

    New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
    if (Test-Path -LiteralPath $zipPath -PathType Leaf) {
        Remove-Item -LiteralPath $zipPath -Force
    }

    [System.IO.Compression.ZipFile]::CreateFromDirectory(
        $staging,
        $zipPath,
        [System.IO.Compression.CompressionLevel]::Optimal,
        $false)
}
finally {
    Remove-Item -LiteralPath $staging -Recurse -Force -ErrorAction SilentlyContinue
}

$entries = @(Assert-ZipIntegrity -Path $zipPath)
$hash = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
$fileName = [System.IO.Path]::GetFileName($zipPath)
Set-Content -LiteralPath $hashPath -Value ("{0}  {1}" -f $hash, $fileName) -Encoding ASCII

$size = (Get-Item -LiteralPath $zipPath).Length
Write-Host ("Packaged: {0}" -f $zipPath)
Write-Host ("Size:     {0:N0} bytes ({1:N1} MB)" -f $size, ($size / 1MB))
Write-Host ("Entries:  {0}" -f ($entries -join ', '))
Write-Host ("SHA-256:  {0}" -f $hash)
