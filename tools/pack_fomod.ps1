# Purpose: build a FOMOD zip that includes the GPL, exception, font, and source notices.
# Inputs:
#   -StagingDir  folder that already contains "00 Core" (built DLL and movies) and, when
#                the font module is part of this upload, "01 Horizon Font". fomod/ is
#                copied from the repo when the staging folder does not already have it.
#   -OutDir      a folder that does not exist yet. The zip is written inside it.
#   -Tag         annotated tag this binary was built from. Required for a release pack.
#   -TestOnly    skip the clean-tree and submodule-pin refusals and mark SOURCE.txt
#                "TESTONLY, not a release". Do not upload that zip.
# Outputs: HorizonUI-<file version>-FOMOD.zip, or the TESTONLY name, then the notice check.
# Dependencies: git, node, tools/license_pack_common.ps1, tools/check_fomod_notices.js.
# Does not change gameplay files, ModuleConfig.xml behavior, or the DLL.
# Author: Moragar. Last modified: 2026-12-28.
param(
    [Parameter(Mandatory = $true)][string]$StagingDir,
    [Parameter(Mandatory = $true)][string]$OutDir,
    [string]$Tag = "",
    [switch]$TestOnly
)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "license_pack_common.ps1")

try {
    if ($TestOnly -and $Tag) { throw "Pass -TestOnly or -Tag, not both." }
    if (-not $TestOnly -and [string]::IsNullOrWhiteSpace($Tag)) {
        throw "-Tag is required for a release pack. Pass -TestOnly for a pack that is not a release."
    }
    $repo = Get-HzRepoRoot
    $identity = Get-PackIdentity -Repo $repo -TestOnly:$TestOnly
    if (-not $TestOnly) {
        $tagged = Invoke-Git $repo "rev-parse" "$Tag^{commit}"
        if ($tagged -ne $identity.Commit) {
            throw "HEAD is not the commit of tag $Tag. Check out that tag before a release pack."
        }
    }
    Assert-NewOutDir $OutDir
    if (-not (Test-Path -LiteralPath $StagingDir)) { throw "StagingDir does not exist." }
    $stage = (Resolve-Path -LiteralPath $StagingDir).Path
    $dll = Join-Path $stage "00 Core/SFSE/Plugins/HorizonUI.dll"
    if (-not (Test-Path -LiteralPath $dll)) {
        throw "StagingDir has no 00 Core/SFSE/Plugins/HorizonUI.dll."
    }
    foreach ($movie in @("hudmenu.gfx", "hudmenu_lrg.gfx")) {
        $moviePath = Join-Path $stage "00 Core/Interface/$movie"
        if (-not (Test-Path -LiteralPath $moviePath)) { throw "StagingDir has no 00 Core/Interface/$movie." }
    }
    $pdbs = Get-ChildItem -LiteralPath $stage -Recurse -File -Filter "*.pdb"
    if ($pdbs) { throw "Staging contains a .pdb file. Remove it before packing." }

    $version = Get-HzFileVersion $repo
    $zipName = if ($TestOnly) { "HorizonUI-$version-TESTONLY-FOMOD.zip" } else { "HorizonUI-$version-FOMOD.zip" }
    New-Item -ItemType Directory -Path $OutDir | Out-Null
    $tree = Join-Path $OutDir "fomod-tree"
    New-Item -ItemType Directory -Path $tree | Out-Null
    Copy-Item -Path (Join-Path $stage "*") -Destination $tree -Recurse -Force

    $fomodXml = Join-Path $tree "fomod/ModuleConfig.xml"
    if (-not (Test-Path -LiteralPath $fomodXml)) {
        Copy-Item -Path (Join-Path $repo "fomod") -Destination (Join-Path $tree "fomod") -Recurse -Force
    }

    $plug = Join-Path $tree "00 Core/SFSE/Plugins/HorizonUI"
    New-Item -ItemType Directory -Force -Path $plug | Out-Null
    Copy-Item -LiteralPath (Join-Path $repo "LICENSE") -Destination (Join-Path $plug "LICENSE") -Force
    Copy-Item -LiteralPath (Join-Path $repo "EXCEPTIONS") -Destination (Join-Path $plug "EXCEPTIONS") -Force
    Copy-Item -LiteralPath (Join-Path $repo "packaging/notices/COMMONLIBSF-COPYING") -Destination (Join-Path $plug "COMMONLIBSF-COPYING") -Force
    Copy-Item -LiteralPath (Join-Path $repo "packaging/notices/COMMONLIBSF-EXCEPTIONS") -Destination (Join-Path $plug "COMMONLIBSF-EXCEPTIONS") -Force
    Copy-Item -LiteralPath (Join-Path $repo "packaging/notices/THIRD-PARTY-NOTICES.txt") -Destination (Join-Path $plug "THIRD-PARTY-NOTICES.txt") -Force

    $banner = ""
    $tagText = $Tag
    $releaseUrl = "$($identity.RepoUrl)/releases/tag/$Tag"
    if ($TestOnly) {
        $banner = "TESTONLY, not a release`n"
        $tagText = "none"
        $releaseUrl = "not a release"
    }
    $template = [System.IO.File]::ReadAllText((Join-Path $repo "packaging/notices/SOURCE.txt.in"))
    $source = $template.Replace("@BANNER@", $banner).Replace("@REPO_URL@", $identity.RepoUrl).Replace("@RELEASE_URL@", $releaseUrl).Replace("@TAG@", $tagText).Replace("@COMMIT@", $identity.Commit).Replace("@COMMONLIBSF@", $identity.CommonLibSf).Replace("@COMMONLIBSHARED@", $identity.CommonLibShared)
    Write-Utf8NoBom (Join-Path $plug "SOURCE.txt") $source

    $coreFonts = Join-Path $tree "00 Core/Interface/HorizonUI"
    New-Item -ItemType Directory -Force -Path $coreFonts | Out-Null
    $fontSrc = Join-Path $repo "Interface/HorizonUI/fonts"
    Copy-Item -LiteralPath (Join-Path $fontSrc "exo2/OFL.txt") -Destination (Join-Path $coreFonts "OFL-Exo2.txt") -Force
    Copy-Item -LiteralPath (Join-Path $repo "packaging/notices/OFL-Roboto.txt") -Destination (Join-Path $coreFonts "OFL-Roboto.txt") -Force
    Copy-Item -LiteralPath (Join-Path $fontSrc "saira/OFL.txt") -Destination (Join-Path $coreFonts "OFL-Saira.txt") -Force
    Copy-Item -LiteralPath (Join-Path $repo "packaging/notices/OFL-HorizonStellar.txt") -Destination (Join-Path $coreFonts "OFL-HorizonStellar.txt") -Force
    Copy-Item -LiteralPath (Join-Path $fontSrc "titilliumweb/OFL.txt") -Destination (Join-Path $coreFonts "OFL-TitilliumWeb.txt") -Force
    # Horizon Aerospace is CC0 1.0 Universal, not OFL. Same placement as the OFL notices.
    Copy-Item -LiteralPath (Join-Path $repo "packaging/notices/CC0-HorizonAerospace.txt") -Destination (Join-Path $coreFonts "CC0-HorizonAerospace.txt") -Force

    # Notices for the optional font module are added only when that module is
    # already in the staging folder. Creating an empty module would install
    # license files without the font library.
    # The font module carries every face in fonts_horizon.swf: six license
    # files, THIRD-PARTY-NOTICES.txt, and one attribution README per face.
    # Exo 2, Saira, Titillium Web, and Roboto have no upstream README in the
    # tree, so the pack writes the same short note the standalone builder uses.
    $fontModRoot = Join-Path $tree "01 Horizon Font"
    if (Test-Path -LiteralPath $fontModRoot) {
        $fontMod = Join-Path $fontModRoot "Interface/HorizonUI"
        New-Item -ItemType Directory -Force -Path $fontMod | Out-Null
        foreach ($name in @("OFL-Exo2.txt", "OFL-Roboto.txt", "OFL-Saira.txt", "OFL-HorizonStellar.txt", "OFL-TitilliumWeb.txt", "CC0-HorizonAerospace.txt")) {
            Copy-Item -LiteralPath (Join-Path $coreFonts $name) -Destination (Join-Path $fontMod $name) -Force
        }
        Copy-Item -LiteralPath (Join-Path $repo "packaging/notices/THIRD-PARTY-NOTICES.txt") -Destination (Join-Path $fontMod "THIRD-PARTY-NOTICES.txt") -Force
        Copy-Item -LiteralPath (Join-Path $fontSrc "horizon-stellar/README.md") -Destination (Join-Path $fontMod "README-HorizonStellar.md") -Force
        Copy-Item -LiteralPath (Join-Path $fontSrc "horizon-aerospace/README.md") -Destination (Join-Path $fontMod "README-HorizonAerospace.md") -Force
        Copy-Item -LiteralPath (Join-Path $fontSrc "nasal/README.md") -Destination (Join-Path $fontMod "README-Nasal.md") -Force
        Write-Utf8NoBom (Join-Path $fontMod "README-Exo2.md") "Exo 2`nCopyright 2013 The Exo 2 Project Authors (https://github.com/googlefonts/Exo-2.0)`nLicense: SIL Open Font License 1.1. See OFL-Exo2.txt.`nThis face is not under the GNU GPL.`n"
        Write-Utf8NoBom (Join-Path $fontMod "README-Saira.md") "Saira`nCopyright 2020 The Saira Project Authors (https://github.com/Omnibus-Type/Saira)`nLicense: SIL Open Font License 1.1. See OFL-Saira.txt.`nThis face is not under the GNU GPL.`n"
        Write-Utf8NoBom (Join-Path $fontMod "README-TitilliumWeb.md") "Titillium Web`nCopyright (c) 2009-2011 by Accademia di Belle Arti di Urbino and students of MA course of Visual design.`nLicense: SIL Open Font License 1.1. See OFL-TitilliumWeb.txt.`nThis face is not under the GNU GPL.`n"
        Write-Utf8NoBom (Join-Path $fontMod "README-Roboto.md") "Roboto`nCopyright 2011 The Roboto Project Authors (https://github.com/googlefonts/roboto-classic)`nLicense: SIL Open Font License 1.1. See OFL-Roboto.txt.`nThe 0.44.4 tree has no unmodified Roboto source directory. The notice is the attribution.`nThis face is not under the GNU GPL.`n"
    }

    $zipPath = Join-Path $OutDir $zipName
    New-ForwardSlashZip $tree $zipPath
    $PSNativeCommandUseErrorActionPreference = $false
    & node (Join-Path $PSScriptRoot "check_fomod_notices.js") $zipPath
    if ($LASTEXITCODE -ne 0) { throw "The notice check failed. The output folder was left in place; delete it before packing again." }
    Write-Host "pack_fomod: wrote $zipName"
} catch {
    Write-Host ("pack_fomod: " + $_.Exception.Message)
    exit 1
}
