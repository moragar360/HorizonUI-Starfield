# Purpose: build fonts_horizon.swf with Horizon Stellar Regular/SemiBold/Bold
# replaced from the OFL derivative (FontLib ids 10-12) and the one-weight CC0
# Horizon Aerospace face added as id 16, then regenerate or check the
# coverage table from that SWF. The pack fails when the committed table or
# either derivative font is stale.
# Exo 2 Regular/SemiBold/Bold (ids 1-3) are never replaced: they stay exactly
# as the base SWF has them. Horizon Stellar Bold (id 12) is imported with its
# bold flag cleared, because FFDec adds synthetic bold to a font flagged bold;
# the flag is restored to 0x85 afterwards.
# Inputs: base FontLib SWF (-BaseSwf or HORIZON_FONT_BASE, else the repo SWF),
# OFL TTFs, ffdec (HORIZON_FFDEC). Outputs: the SWF, and with -Update the
# coverage snapshot plus the ActionScript bitmasks.
# Does not zip a FOMOD, install the game, or embed CJK.
# Author: Moragar. Last modified: 2026-12-16.
param(
    [string]$BaseSwf = "",
    [string]$OutSwf = "",
    [string]$Python = "",
    [string]$Ffdec = "",
    [switch]$Update
)
$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $false
$repo = Split-Path $PSScriptRoot -Parent
if (-not $OutSwf) { $OutSwf = Join-Path $repo "Interface\HorizonUI\fonts\fonts_horizon.swf" }
if (-not $BaseSwf) { $BaseSwf = $env:HORIZON_FONT_BASE }
if (-not $BaseSwf -and (Test-Path -LiteralPath $OutSwf)) { $BaseSwf = $OutSwf }
if (-not $BaseSwf -or -not (Test-Path -LiteralPath $BaseSwf)) {
    throw "Base FontLib SWF missing. Pass -BaseSwf or set HORIZON_FONT_BASE."
}
if (-not $Python) { $Python = $env:HORIZON_PYTHON }
if (-not $Python) {
    $cmd = Get-Command py -ErrorAction SilentlyContinue
    if ($cmd) { $Python = $cmd.Source }
}
if (-not $Python) {
    $cmd = Get-Command python -ErrorAction SilentlyContinue
    if ($cmd) { $Python = $cmd.Source }
}
if (-not $Python) { throw "Python with fontTools is required. Pass -Python or set HORIZON_PYTHON." }
if (-not $Ffdec) { $Ffdec = $env:HORIZON_FFDEC }
if (-not $Ffdec) { $Ffdec = "C:\HorizonUI\tools\ffdec_26.3.0\ffdec-cli.exe" }
if (-not (Test-Path -LiteralPath $Ffdec)) { throw "ffdec not found. Set HORIZON_FFDEC." }
$jre = "C:\Program Files\Java\jre1.8.0_503"
if (Test-Path -LiteralPath $jre) {
    $env:JAVA_HOME = $jre
    $env:Path = (Join-Path $jre "bin") + ";" + $env:Path
}

$work = Join-Path $env:TEMP ("horizon-font-" + [Guid]::NewGuid().ToString("N"))
$ttfDir = Join-Path $work "ttf"
New-Item -ItemType Directory -Force -Path $ttfDir | Out-Null
$before = (Get-Item -LiteralPath $BaseSwf).Length
Write-Output ("base swf bytes " + $before)

function Run-Native([string]$exe, [string[]]$argList) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    & $exe @argList
    $code = $LASTEXITCODE
    $ErrorActionPreference = $prev
    if ($code -ne 0) { throw ("command failed (" + $code + "): " + $exe) }
}

function Find-FontFlags([byte[]]$bytes, [int]$fontId) {
    # Returns the offset of the flags byte of the DefineFont3 tag with this id
    # in an uncompressed (FWS) SWF. Fails when the SWF is compressed or the
    # font is missing.
    if ($bytes.Length -lt 12 -or $bytes[0] -ne 0x46 -or $bytes[1] -ne 0x57 -or $bytes[2] -ne 0x53) {
        throw "expected an uncompressed FWS FontLib SWF"
    }
    $nbits = $bytes[8] -shr 3
    $i = 8 + [int][Math]::Ceiling((5 + 4 * $nbits) / 8) + 4
    while ($i + 2 -le $bytes.Length) {
        $codeAndLen = [int]$bytes[$i] -bor ([int]$bytes[$i + 1] -shl 8)
        $code = $codeAndLen -shr 6
        $len = $codeAndLen -band 0x3F
        $h = 2
        if ($len -eq 0x3F) {
            $len = [int]$bytes[$i + 2] -bor ([int]$bytes[$i + 3] -shl 8) -bor ([int]$bytes[$i + 4] -shl 16) -bor ([int]$bytes[$i + 5] -shl 24)
            $h = 6
        }
        if ($code -eq 75 -and $len -ge 3) {
            $id = [int]$bytes[$i + $h] -bor ([int]$bytes[$i + $h + 1] -shl 8)
            if ($id -eq $fontId) { return $i + $h + 2 }
        }
        $i += $h + $len
        if ($code -eq 0) { break }
    }
    throw ("DefineFont3 id " + $fontId + " not found")
}

try {
    Write-Output "check the derivative fonts against their build scripts"
    Run-Native $Python @((Join-Path $PSScriptRoot "build_horizon_aerospace.py"), "--check")
    Run-Native $Python @((Join-Path $PSScriptRoot "build_horizon_stellar.py"), "--check")
    Write-Output "instantiate OFL static faces"
    Run-Native $Python @((Join-Path $PSScriptRoot "instantiate_ofl_fonts.py"), $ttfDir)
    # Exo 2 is no longer embedded from this subset; the step stays as a check
    # that the subset tool and the Exo 2 sources still work.
    Write-Output "subset Exo 2 to Latin-1, Latin Extended-A, punctuation, and Latin JSON glyphs"
    Run-Native $Python @((Join-Path $PSScriptRoot "subset_exo2.py"), $ttfDir)
    $cloned = Join-Path $work "base.swf"
    Copy-Item -LiteralPath $BaseSwf -Destination $cloned -Force
    # Adds the empty Horizon Aerospace slot (id 16) to the work copy only.
    Run-Native "node" @((Join-Path $PSScriptRoot "add_font_slot.js"), $cloned)
    # Clear the bold bit of Horizon Stellar Bold (DefineFont3 id 12) in the work
    # copy, so FFDec imports the weight 700 face without synthetic bold.
    $boldId = 12
    $boldFlags = 0x85
    $clonedBytes = [System.IO.File]::ReadAllBytes($cloned)
    $boldAt = Find-FontFlags $clonedBytes $boldId
    if ($clonedBytes[$boldAt] -ne $boldFlags) {
        throw ("FontLib id " + $boldId + " flags are 0x" + $clonedBytes[$boldAt].ToString("x2") + ", expected 0x85")
    }
    $clonedBytes[$boldAt] = $boldFlags -band 0xFE
    [System.IO.File]::WriteAllBytes($cloned, $clonedBytes)
    $replaced = Join-Path $work "fonts_horizon.swf"
    $ffArgs = @(
        "-replace", $cloned, $replaced,
        "10", (Join-Path $ttfDir "HorizonStellar-Regular.ttf"),
        "11", (Join-Path $ttfDir "HorizonStellar-SemiBold.ttf"),
        "12", (Join-Path $ttfDir "HorizonStellar-Bold.ttf"),
        "16", (Join-Path $ttfDir "HorizonAerospace-Regular.ttf")
    )
    Write-Output "ffdec replace FontLib ids 10 11 12 16 (Exo 2 ids 1 2 3 kept)"
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $ffOut = & $Ffdec @ffArgs 2>&1 | Out-String
    $ffCode = $LASTEXITCODE
    $ErrorActionPreference = $prev
    if ($ffCode -ne 0 -or $ffOut -match "SEVERE") {
        throw ("ffdec -replace failed`n" + $ffOut.Substring(0, [Math]::Min(2000, $ffOut.Length)))
    }
    if (-not (Test-Path -LiteralPath $replaced)) { throw "ffdec did not write the SWF" }
    # Restore the bold flag of Horizon Stellar Bold.
    $replacedBytes = [System.IO.File]::ReadAllBytes($replaced)
    $boldAt = Find-FontFlags $replacedBytes $boldId
    if ($replacedBytes[$boldAt] -ne ($boldFlags -band 0xFE)) {
        throw ("FontLib id " + $boldId + " flags are 0x" + $replacedBytes[$boldAt].ToString("x2") + " after the import, expected 0x84")
    }
    $replacedBytes[$boldAt] = $boldFlags
    [System.IO.File]::WriteAllBytes($replaced, $replacedBytes)
    # The FFDec replace updates Horizon Stellar and Horizon Aerospace.
    # This pass renames any face still called Orbitron (an older base SWF) to
    # Horizon Stellar and corrects the Saira, Horizon Stellar, and Titillium
    # copyright lines. Glyph bytes are not rewritten. With a current base it
    # finds nothing to rename.
    Run-Native "node" @((Join-Path $PSScriptRoot "rename_horizon_stellar.js"), $replaced)
    $after = (Get-Item -LiteralPath $replaced).Length
    Write-Output ("built swf bytes " + $after + " (base " + $before + ", delta " + ($after - $before) + ")")

    $coverArgs = @((Join-Path $PSScriptRoot "build_font_coverage.js"), "--swf", $replaced)
    if (-not $Update) { $coverArgs += "--check" }
    Run-Native "node" $coverArgs
    if ($Update) {
        $outDir = Split-Path $OutSwf -Parent
        New-Item -ItemType Directory -Force -Path $outDir | Out-Null
        Copy-Item -LiteralPath $replaced -Destination $OutSwf -Force
        Write-Output ("wrote " + $OutSwf)
    }
    Write-Output "FONT SWF OK"
} finally {
    if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
}
