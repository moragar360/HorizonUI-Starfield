# Purpose: shared checks for the FOMOD pack and the source archive.
# Inputs: none. Dot-source this file from tools/pack_fomod.ps1 or tools/pack_source.ps1.
# Outputs: functions only. Does not write a zip.
# Dependencies: git, and the repo layout (src/hz_version.h, packaging/notices).
# The expected submodule commits are the ones this release links. A later pin
# change has to update these two values and the byte copies under packaging/notices.
# Author: Moragar. Last modified: 2026-12-02.

$script:ExpectedCommonLibSf = "9d090c4c521f4f2c1aa00bb05923c380d47ae596"
$script:ExpectedCommonLibShared = "9fbb74d628134ab4ea3a3cf5c0ed3f7eeabbd01d"
$script:SpdlogVersion = "1.16.0"
$script:SpdlogSha256 = "3d25808d2fc4db86621a46855800c99ab5734999b61c4cbf9470edf631555397"
$script:SpdlogUrl = "https://github.com/gabime/spdlog/archive/refs/tags/v1.16.0.zip"

function Get-HzRepoRoot {
    return (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
}

function Invoke-Git {
    param([string]$Repo, [Parameter(ValueFromRemainingArguments = $true)][string[]]$GitArgs)
    $PSNativeCommandUseErrorActionPreference = $false
    $out = & git -C $Repo @GitArgs
    if ($LASTEXITCODE -ne 0) {
        throw ("git " + ($GitArgs -join " ") + " failed")
    }
    if ($null -eq $out) { return "" }
    return ($out | Out-String).Trim()
}

function Get-HzFileVersion {
    param([string]$Repo)
    $text = [System.IO.File]::ReadAllText((Join-Path $Repo "src/hz_version.h"))
    if ($text -match 'HZ_FILE_VERSION_STR\s+"([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+)"') {
        return $Matches[1]
    }
    throw "HZ_FILE_VERSION_STR was not found in src/hz_version.h"
}

function Get-GitlinkSha {
    param([string]$Repo, [string]$Path)
    $line = Invoke-Git $Repo "ls-tree" "HEAD" $Path
    $parts = $line -split '\s+'
    if ($parts.Length -lt 3 -or $parts[2] -notmatch '^[0-9a-f]{40}$') {
        throw "No gitlink for $Path"
    }
    return $parts[2]
}

function Get-OriginHttps {
    param([string]$Repo)
    $url = Invoke-Git $Repo "remote" "get-url" "origin"
    if ($url.StartsWith("git@")) {
        $url = $url -replace '^git@([^:]+):', 'https://$1/'
    }
    $url = $url -replace '\.git$', ''
    return $url.TrimEnd('/')
}

function Assert-SameBytes {
    param([string]$Left, [string]$Right, [string]$Label)
    $a = (Get-FileHash -Algorithm SHA256 -Path $Left).Hash
    $b = (Get-FileHash -Algorithm SHA256 -Path $Right).Hash
    if ($a -ne $b) { throw "$Label does not match the submodule copy" }
}

# Purpose: refuse a release pack from a dirty tree or from a submodule pin
# other than the commits named above. -TestOnly skips both refusals so a
# local check can still write a zip. The zip is then marked not a release.
# Inputs: repo root, and whether this run is -TestOnly.
# Outputs: a hashtable of the commit and the submodule commits that were present.
function Get-PackIdentity {
    param([string]$Repo, [switch]$TestOnly)
    $por = Invoke-Git $Repo "status" "--porcelain"
    $lines = @()
    if ($por) { $lines = @($por -split "`r?`n" | Where-Object { $_ -ne "" }) }
    # A submodule checkout that is not the pin shows up as a dirty path.
    # That case is reported as a submodule mismatch, not as a general dirty tree,
    # so the message names the pin the release has to use.
    $other = @($lines | Where-Object { $_ -notmatch 'lib/commonlibsf$' })
    if (-not $TestOnly -and $other.Count -gt 0) {
        throw "The work tree is dirty. Commit or stash first, or pass -TestOnly for a pack that is not a release."
    }
    $commit = Invoke-Git $Repo "rev-parse" "HEAD"
    $clibRecorded = Get-GitlinkSha $Repo "lib/commonlibsf"
    $clibDir = Join-Path $Repo "lib/commonlibsf"
    $clibChecked = Invoke-Git $clibDir "rev-parse" "HEAD"
    $sharedRecorded = Get-GitlinkSha $clibDir "lib/commonlib-shared"
    $sharedDir = Join-Path $clibDir "lib/commonlib-shared"
    $sharedChecked = Invoke-Git $sharedDir "rev-parse" "HEAD"
    $pinsMatch = ($clibRecorded -eq $script:ExpectedCommonLibSf -and $clibChecked -eq $script:ExpectedCommonLibSf -and $sharedRecorded -eq $script:ExpectedCommonLibShared -and $sharedChecked -eq $script:ExpectedCommonLibShared)
    if (-not $TestOnly -and -not $pinsMatch) {
        throw "Submodule commit mismatch. Expected CommonLibSF $($script:ExpectedCommonLibSf) and commonlib-shared $($script:ExpectedCommonLibShared). Pass -TestOnly for a pack that is not a release."
    }
    if ($pinsMatch) {
        Assert-SameBytes (Join-Path $Repo "packaging/notices/COMMONLIBSF-COPYING") (Join-Path $clibDir "COPYING") "COMMONLIBSF-COPYING"
        Assert-SameBytes (Join-Path $Repo "packaging/notices/COMMONLIBSF-EXCEPTIONS") (Join-Path $clibDir "EXCEPTIONS") "COMMONLIBSF-EXCEPTIONS"
    }
    return @{
        Commit = $commit
        CommonLibSf = $clibChecked
        CommonLibShared = $sharedChecked
        RepoUrl = (Get-OriginHttps $Repo)
    }
}

function Assert-NewOutDir {
    param([string]$OutDir)
    if ([string]::IsNullOrWhiteSpace($OutDir)) { throw "OutDir is required" }
    if (Test-Path -LiteralPath $OutDir) {
        throw "Refusing to overwrite an existing folder or zip. Choose a new OutDir."
    }
}

function New-ForwardSlashZip {
    param([string]$SourceDir, [string]$ZipPath)
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if (Test-Path -LiteralPath $ZipPath) { throw "Refusing to overwrite an existing zip." }
    $root = (Resolve-Path -LiteralPath $SourceDir).Path.TrimEnd('\', '/')
    $zip = [System.IO.Compression.ZipFile]::Open($ZipPath, [System.IO.Compression.ZipArchiveMode]::Create)
    try {
        Get-ChildItem -LiteralPath $root -Recurse -File | ForEach-Object {
            $rel = $_.FullName.Substring($root.Length).TrimStart('\', '/') -replace '\\', '/'
            if ($rel -match '(?i)\.pdb$') { throw "Refusing to pack a .pdb file ($rel)." }
            [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $zip, $_.FullName, $rel, [System.IO.Compression.CompressionLevel]::Optimal)
        }
    } finally {
        $zip.Dispose()
    }
}

function Write-Utf8NoBom {
    param([string]$Path, [string]$Text)
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Path, $Text, $utf8)
}
