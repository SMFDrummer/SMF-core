# One-off probe: verify every MIText constant used by SMF still exists in a given MI jar.
param(
    [string]$Version = "2.5.14"
)
$ErrorActionPreference = 'Stop'
$x = "$env:TEMP\mi-jars\x\$Version"
$javap = & javap -p "$x\aztech\modern_industrialization\MIText.class"
$text = $javap -join "`n"

$pat = 'MIText\.([A-Za-z0-9_]+)'
$used = @{}
foreach ($f in (Get-ChildItem "D:\IdeaProjects\SMF-core\src" -Recurse -Include *.kt, *.java)) {
    $t = Get-Content $f.FullName -Raw
    foreach ($m in [regex]::Matches($t, $pat)) { $used[$m.Groups[1].Value] = $f.Name }
}

$missing = @()
foreach ($k in ($used.Keys | Sort-Object)) {
    if ($text -notmatch "\b$([regex]::Escape($k))\b") {
        $missing += "$k  (used in $($used[$k]))"
    }
}
Write-Host "MIText constants checked: $($used.Keys.Count)"
if ($missing.Count -eq 0) {
    Write-Host "MISSING: none"
} else {
    Write-Host "MISSING:"
    $missing | ForEach-Object { "  $_" }
}
