# Purpose: build fonts_horizon.swf with Exo 2 Regular/SemiBold/Bold replaced
# by a Latin subset (FontLib ids 1-3), Horizon Stellar Regular/SemiBold/Bold
# replaced from the OFL derivative (ids 10-12), and the one-weight CC0
# Horizon Aerospace face added as id 16, then regenerate or check the
# coverage table from that SWF. The pack fails when the committed table or
# either derivative font is stale.
# Inputs: base FontLib SWF (-BaseSwf or HORIZON_FONT_BASE, else the repo SWF),
# OFL TTFs, ffdec (HORIZON_FFDEC). Outputs: the SWF, and with -Update the
# coverage snapshot plus the ActionScript bitmasks.
# Does not zip a FOMOD, install the game, or embed CJK.
# Author: Moragar. Last modified: 2026-12-15.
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

try {
    Write-Output "check the derivative fonts against their build scripts"
    Run-Native $Python @((Join-Path $PSScriptRoot "build_horizon_aerospace.py"), "--check")
    Run-Native $Python @((Join-Path $PSScriptRoot "build_horizon_stellar.py"), "--check")
    Write-Output "instantiate OFL static faces"
    Run-Native $Python @((Join-Path $PSScriptRoot "instantiate_ofl_fonts.py"), $ttfDir)
    Write-Output "subset Exo 2 to Latin-1, Latin Extended-A, punctuation, and Latin JSON glyphs"
    Run-Native $Python @((Join-Path $PSScriptRoot "subset_exo2.py"), $ttfDir)
    $cloned = Join-Path $work "base.swf"
    Copy-Item -LiteralPath $BaseSwf -Destination $cloned -Force
    # Adds the empty Horizon Aerospace slot (id 16) to the work copy only.
    Run-Native "node" @((Join-Path $PSScriptRoot "add_font_slot.js"), $cloned)
    $replaced = Join-Path $work "fonts_horizon.swf"
    $ffArgs = @(
        "-replace", $cloned, $replaced,
        "1", (Join-Path $ttfDir "Exo2-Regular.ttf"),
        "2", (Join-Path $ttfDir "Exo2-SemiBold.ttf"),
        "3", (Join-Path $ttfDir "Exo2-Bold.ttf"),
        "10", (Join-Path $ttfDir "HorizonStellar-Regular.ttf"),
        "11", (Join-Path $ttfDir "HorizonStellar-SemiBold.ttf"),
        "12", (Join-Path $ttfDir "HorizonStellar-Bold.ttf"),
        "16", (Join-Path $ttfDir "HorizonAerospace-Regular.ttf")
    )
    Write-Output "ffdec replace FontLib ids 1 2 3 10 11 12 16"
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $ffOut = & $Ffdec @ffArgs 2>&1 | Out-String
    $ffCode = $LASTEXITCODE
    $ErrorActionPreference = $prev
    if ($ffCode -ne 0 -or $ffOut -match "SEVERE") {
        throw ("ffdec -replace failed`n" + $ffOut.Substring(0, [Math]::Min(2000, $ffOut.Length)))
    }
    if (-not (Test-Path -LiteralPath $replaced)) { throw "ffdec did not write the SWF" }
    # The FFDec replace updates Exo 2, Horizon Stellar, and Horizon Aerospace.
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
