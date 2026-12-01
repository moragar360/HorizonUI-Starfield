# Purpose: pack entry for the Horizon font library and the movie gate.
# Builds fonts_horizon.swf (Exo 2 ids 1-3 from the subset OFL faces), then
# fails if the committed coverage table does not match that SWF. Then runs
# the trait-collision test and the compiled-ABC check on the packed movies.
# Inputs: -BaseSwf / -Python / -Ffdec (optional), -MovieDir (required).
# -Update rewrites the committed coverage table from the new SWF. Without
# -Update the pack only checks and fails when the table is stale.
# Outputs: exit 0 when the SWF, the table, and the movies agree.
# Does not zip a FOMOD, install the mod, or launch the game.
# Author: Moragar. Last modified: 2026-11-28.
param(
    [string]$BaseSwf = "",
    [string]$Python = "",
    [string]$Ffdec = "",
    [string]$MovieDir = "",
    [switch]$Update
)
$ErrorActionPreference = "Stop"
$fontArgs = @{}
if ($BaseSwf) { $fontArgs.BaseSwf = $BaseSwf }
if ($Python) { $fontArgs.Python = $Python }
if ($Ffdec) { $fontArgs.Ffdec = $Ffdec }
if ($Update) { $fontArgs.Update = $true }
& (Join-Path $PSScriptRoot "build_fonts_horizon.ps1") @fontArgs
if ($LASTEXITCODE -ne 0) { throw "font build failed" }
& (Join-Path $PSScriptRoot "pack_gate.ps1") -MovieDir $MovieDir -RequireMovies
if ($LASTEXITCODE -ne 0) { throw "pack gate failed" }
Write-Output "PACK CHECK OK"
