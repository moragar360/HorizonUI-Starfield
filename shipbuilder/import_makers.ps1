# Purpose: turn a maker spreadsheet into makers_user.json.
# Inputs: -Csv, the spreadsheet path. -Out, the folder or file to write. When -Out is a
#    folder, the file is makers_user.json in that folder. An existing file is never
#    replaced. A new name is used instead.
# Outputs: one JSON file. A row with an empty Maker is skipped. Category is Horizon's
#    visual group. It does not move the part to another game tab.
# Dependencies: none. The script does not read or write a game master.
# Author: Moragar. Last modified: 2026-12-04.

param(
    [Parameter(Mandatory = $true)]
    [string]$Csv,
    [string]$Out = ""
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Test-PlainPlugin([string]$Name) {
    if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
    if ($Name.Length -gt 80) { return $false }
    if ($Name.Contains("\") -or $Name.Contains("/") -or $Name.Contains("..")) { return $false }
    if ($Name.IndexOfAny([char[]]@(':', '*', '?', '"', '<', '>', '|')) -ge 0) { return $false }
    return $true
}

function ConvertTo-JsonText([string]$Text) {
    if ($null -eq $Text) { return "" }
    return ($Text -replace '\\', '\\' -replace '"', '\"' -replace "`r", '' -replace "`n", ' ')
}

function Get-FreePath([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return $Path }
    $dir = [System.IO.Path]::GetDirectoryName($Path)
    $stem = [System.IO.Path]::GetFileNameWithoutExtension($Path)
    $ext = [System.IO.Path]::GetExtension($Path)
    $n = 2
    while ($n -lt 1000) {
        $next = Join-Path $dir ($stem + "_" + $n + $ext)
        if (-not (Test-Path -LiteralPath $next)) { return $next }
        $n++
    }
    throw "No free file name beside $Path"
}

if (-not (Test-Path -LiteralPath $Csv)) { throw "CSV not found." }
$rows = Import-Csv -LiteralPath $Csv
if ($null -eq $rows) { throw "The CSV has no rows." }

$target = $Out
if ([string]::IsNullOrWhiteSpace($target)) {
    $target = Join-Path ([System.IO.Path]::GetDirectoryName((Resolve-Path -LiteralPath $Csv))) "makers_user.json"
} elseif (Test-Path -LiteralPath $target -PathType Container) {
    $target = Join-Path $target "makers_user.json"
}
$target = Get-FreePath $target

$parts = New-Object System.Collections.Generic.List[string]
$kept = 0
$skipped = 0
foreach ($row in $rows) {
    $plugin = [string]$row.Plugin
    $form = ([string]$row.FormID).Trim()
    $maker = ([string]$row.Maker).Trim()
    if ([string]::IsNullOrWhiteSpace($maker)) { $skipped++; continue }
    if (-not (Test-PlainPlugin $plugin)) { $skipped++; continue }
    if ($form -notmatch '^[0-9A-Fa-f]{1,8}$') { $skipped++; continue }
    $form = $form.ToUpperInvariant().PadLeft(8, '0')
    $type = ([string]$row.Type).Trim()
    $sub = ([string]$row.HabSubtype).Trim()
    $category = ""
    if ($row.PSObject.Properties.Name -contains "Category") { $category = ([string]$row.Category).Trim() }
    $name = ([string]$row.Name).Trim()
    $notes = [string]$row.Notes
    if ([string]::IsNullOrWhiteSpace($sub) -and $notes -match 'Weapon class:\s*([^.;]+)') {
        $sub = $Matches[1].Trim()
    }
    $fields = New-Object System.Collections.Generic.List[string]
    $fields.Add(('      "plugin": "{0}"' -f (ConvertTo-JsonText $plugin.Trim())))
    $fields.Add(('      "form": "{0}"' -f $form))
    $fields.Add(('      "maker": "{0}"' -f (ConvertTo-JsonText $maker)))
    if (-not [string]::IsNullOrWhiteSpace($name)) { $fields.Add(('      "name": "{0}"' -f (ConvertTo-JsonText $name))) }
    if (-not [string]::IsNullOrWhiteSpace($type)) { $fields.Add(('      "type": "{0}"' -f (ConvertTo-JsonText $type))) }
    if (-not [string]::IsNullOrWhiteSpace($sub)) { $fields.Add(('      "subtype": "{0}"' -f (ConvertTo-JsonText $sub))) }
    if (-not [string]::IsNullOrWhiteSpace($category)) { $fields.Add(('      "category": "{0}"' -f (ConvertTo-JsonText $category))) }
    $parts.Add(("    {`r`n" + ($fields -join ",`r`n") + "`r`n    }"))
    $kept++
}

if ($kept -eq 0) { throw "No rows had a maker and a plain plugin name." }
$json = "{`r`n  `"version`": 2,`r`n  `"parts`": [`r`n" + ($parts -join ",`r`n") + "`r`n  ]`r`n}`r`n"
$dir = [System.IO.Path]::GetDirectoryName($target)
if (-not [string]::IsNullOrWhiteSpace($dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($target, $json, $utf8)
Write-Output ("WROTE " + $target)
Write-Output ("KEPT " + $kept)
Write-Output ("SKIPPED " + $skipped)
