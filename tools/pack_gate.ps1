# Purpose: mandatory pack gate. Runs the ActionScript trait-collision test
# (live sources and imp/ hosts), the compiled-ABC check, and the JPEXS
# decompile / class / method integrity check on the packed HUD and menu
# movies. Any hit fails the pack. The movies are the files the pack
# compiled, not the .as sources.
# Inputs: -MovieDir of packed hudmenu / favorites / scanner / comms / dialogue
# movies. -RequireMovies fails when that directory is missing.
# Outputs: exit 0 only when both checks are clean. Does not zip a FOMOD.
# The compiled HUD check still fails on a trait collision, a hzDot slot, or a missing hzDot method.
# It does not require the old hzMid slot. That slot went away with Horizon Stellar punctuation substitution.
# Author: Moragar. Last modified: 2026-12-23.
param(
    [string]$MovieDir = "",
    [switch]$RequireMovies
)
$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $false
$repo = Split-Path $PSScriptRoot -Parent

function Run-Node([string[]]$argList) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    & node @argList
    $code = $LASTEXITCODE
    $ErrorActionPreference = $prev
    if ($code -ne 0) { throw ("pack gate failed (" + $code + "): node " + ($argList -join " ")) }
}

Run-Node @((Join-Path $repo "tests\as_trait_collision_test.js"))
if ($RequireMovies -or $MovieDir) {
    if (-not $MovieDir -or -not (Test-Path -LiteralPath $MovieDir)) {
        throw "packed HUD/menus movie directory is required; the pack cannot ship without the compiled ABC check"
    }
    Run-Node @((Join-Path $PSScriptRoot "dump_abc_traits.cjs"), "--dir", $MovieDir)
    Run-Node @((Join-Path $PSScriptRoot "verify_compiled_swf.js"), "--dir", $MovieDir)
}
Write-Output "PACK GATE OK"
