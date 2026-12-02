# Purpose: write a source archive for one tag, with submodules and spdlog included.
# git archive of the Horizon UI commit does not contain submodule files. This script
# archives CommonLibSF and commonlib-shared at the commits recorded by that tag, and
# adds spdlog 1.16.0 after checking its SHA256. fmt is not added: the plugin build
# sets SPDLOG_USE_STD_FORMAT and does not compile fmt. xmake and the compiler are
# general-purpose tools and are not part of the work (GPL section 1).
# Inputs: -OutDir (must not exist), -Tag for a release, or -TestOnly.
# Outputs: HorizonUI-<file version>-source.zip inside OutDir, then the archive check.
# Dependencies: git, tar, node, network access to the spdlog tag archive.
# Author: Moragar. Last modified: 2026-12-02.
param(
    [Parameter(Mandatory = $true)][string]$OutDir,
    [string]$Tag = "",
    [switch]$TestOnly
)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "license_pack_common.ps1")

function Expand-GitArchive {
    param([string]$Repo, [string]$Commit, [string]$Dest, [string]$Prefix)
    $tar = Join-Path $Dest ".archive.tar"
    $args = @("-C", $Repo, "archive", "--format=tar", "-o", $tar)
    if ($Prefix) { $args += @("--prefix", $Prefix) }
    $args += $Commit
    $PSNativeCommandUseErrorActionPreference = $false
    & git @args
    if ($LASTEXITCODE -ne 0) { throw "git archive failed for $Commit" }
    & tar -xf $tar -C $Dest
    if ($LASTEXITCODE -ne 0) { throw "tar extract failed for $Commit" }
    Remove-Item -LiteralPath $tar -Force
}

try {
    if ($TestOnly -and $Tag) { throw "Pass -TestOnly or -Tag, not both." }
    if (-not $TestOnly -and [string]::IsNullOrWhiteSpace($Tag)) {
        throw "-Tag is required for a release archive. Pass -TestOnly for an archive that is not a release."
    }
    $repo = Get-HzRepoRoot
    $identity = Get-PackIdentity -Repo $repo -TestOnly:$TestOnly
    $commit = $identity.Commit
    $tagText = "none"
    if (-not $TestOnly) {
        $tagged = Invoke-Git $repo "rev-parse" "$Tag^{commit}"
        if ($tagged -ne $commit) { throw "HEAD is not the commit of tag $Tag." }
        $tagText = $Tag
    }
    Assert-NewOutDir $OutDir
    $version = Get-HzFileVersion $repo
    $zipName = if ($TestOnly) { "HorizonUI-$version-TESTONLY-source.zip" } else { "HorizonUI-$version-source.zip" }
    New-Item -ItemType Directory -Path $OutDir | Out-Null
    $work = Join-Path $OutDir "source-tree"
    New-Item -ItemType Directory -Path $work | Out-Null

    Expand-GitArchive $repo $commit $work ""
    Expand-GitArchive (Join-Path $repo "lib/commonlibsf") $identity.CommonLibSf $work "lib/commonlibsf/"
    Expand-GitArchive (Join-Path $repo "lib/commonlibsf/lib/commonlib-shared") $identity.CommonLibShared $work "lib/commonlibsf/lib/commonlib-shared/"

    $download = Join-Path $OutDir "download"
    New-Item -ItemType Directory -Path $download | Out-Null
    $spdZip = Join-Path $download "spdlog.zip"
    Invoke-WebRequest -Uri $script:SpdlogUrl -OutFile $spdZip -UseBasicParsing
    $got = (Get-FileHash -Algorithm SHA256 -Path $spdZip).Hash.ToLower()
    if ($got -ne $script:SpdlogSha256) { throw "spdlog archive hash mismatch." }
    $spdExtract = Join-Path $download "spdlog"
    New-Item -ItemType Directory -Path $spdExtract | Out-Null
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::ExtractToDirectory($spdZip, $spdExtract)
    $unpacked = Join-Path $spdExtract "spdlog-$($script:SpdlogVersion)"
    if (-not (Test-Path -LiteralPath $unpacked)) { throw "spdlog archive layout was not the expected tag folder." }
    $third = Join-Path $work "third-party"
    New-Item -ItemType Directory -Path $third | Out-Null
    Move-Item -LiteralPath $unpacked -Destination (Join-Path $third "spdlog-$($script:SpdlogVersion)")

    $banner = ""
    if ($TestOnly) {
        $banner = "TESTONLY, not a release`nThis archive is the committed tree at the commit below. Uncommitted edits are not included.`n"
    }
    $note = @(
        $banner
        "Horizon UI source archive"
        "Commit: $($identity.Commit)"
        "Tag: $tagText"
        "CommonLibSF: $($identity.CommonLibSf)"
        "commonlib-shared: $($identity.CommonLibShared)"
        "spdlog: $($script:SpdlogVersion)"
        "spdlog-sha256: $($script:SpdlogSha256)"
        "fmt is not included. The plugin build sets SPDLOG_USE_STD_FORMAT and does not compile fmt."
        "xmake and the compiler are general-purpose tools and are not part of this archive."
    ) -join "`n"
    Write-Utf8NoBom (Join-Path $work "SOURCE-REVISION.txt") ($note.TrimStart() + "`n")

    $zipPath = Join-Path $OutDir $zipName
    New-ForwardSlashZip $work $zipPath
    & node (Join-Path $PSScriptRoot "check_source_archive.js") $zipPath
    if ($LASTEXITCODE -ne 0) { throw "The source archive check failed. The output folder was left in place." }
    Remove-Item -LiteralPath $work -Recurse -Force
    Remove-Item -LiteralPath $download -Recurse -Force
    Write-Host "pack_source: wrote $zipName"
} catch {
    Write-Host ("pack_source: " + $_.Exception.Message)
    exit 1
}
