# One-off probe: exhaustive public-API compatibility check of every MI class SMF references.
# For each referenced MI class it lists members that existed in the old jar and are gone (or whose
# descriptor changed) in the new jar. Read-only.
param(
    [string]$Version = "2.5.14",
    [string]$Old = "2.5.6",
    [string]$New
)
$ErrorActionPreference = 'Stop'
# -Version is the shared contract used by tools\check-mi-compat.ps1; -New stays for direct calls.
if (-not $New) { $New = $Version }
$x = "$env:TEMP\mi-jars\x"

$pat = 'aztech\.modern_industrialization\.[A-Za-z0-9_.$]+'
$refs = @{}
foreach ($f in (Get-ChildItem "D:\IdeaProjects\SMF-core\src" -Recurse -Include *.kt, *.java)) {
    $t = Get-Content $f.FullName -Raw
    foreach ($m in [regex]::Matches($t, $pat)) { $refs[$m.Value] = $f.Name }
}

function Get-Members {
    param([string]$Root, [string]$Bin)
    $rel = $Bin.Replace('.', '\') + '.class'
    $p = "$Root\$rel"
    if (-not (Test-Path $p)) { return $null }
    $dump = (& javap -p $p) -join "`n"
    $members = @{}
    foreach ($line in ($dump -split "`n")) {
        $l = $line.Trim()
        if ($l -notmatch '^(public|protected|private|static|final|abstract|\s)') { continue }
        if ($l -match '^Compiled from' -or $l -match '^\}') { continue }
        # normalise: keep only the "name(params)" or "name" shape with modifiers stripped
        if ($l -match '([\w\$<>]+)\s*\(([^\)]*)\)\s*;?\s*$') {
            $key = "$($Matches[1])($($Matches[2]))"
            $members[$key] = $true
        } elseif ($l -match '([\w\$]+)\s*;\s*$' -and $l -notmatch '\(') {
            $members["field:$($Matches[1])"] = $true
        }
    }
    return $members
}

$report = @()
foreach ($bin in ($refs.Keys | Sort-Object)) {
    $a = Get-Members -Root "$x\$Old" -Bin $bin
    $b = Get-Members -Root "$x\$New" -Bin $bin
    if ($null -eq $a) { continue }               # type only exists in newer jar as nested/other
    if ($null -eq $b) { $report += "CLASS GONE: $bin (used by $($refs[$bin]))"; continue }
    $gone = @()
    foreach ($k in $a.Keys) { if (-not $b.ContainsKey($k)) { $gone += $k } }
    if ($gone.Count -gt 0) {
        $report += "CHANGED: $bin (used by $($refs[$bin]))"
        foreach ($g in ($gone | Sort-Object)) { $report += "    - $g" }
    }
}

if ($report.Count -eq 0) { Write-Host "API BREAKS: none" } else { $report | ForEach-Object { Write-Host $_ } }
