# One-off probe: diff public API signatures of MI classes referenced by SMF between two
# extracted MI jars. Read-only, writes two javap dumps into %TEMP%.
$ErrorActionPreference = 'Stop'

$x = "$env:TEMP\mi-jars\x"
$oldVer = "2.5.6"
$newVer = "2.5.14"

# Collect every MI package path referenced by SMF sources.
$pat = 'aztech\.modern_industrialization\.[A-Za-z0-9_.$]+'
$refs = @{}
foreach ($f in (Get-ChildItem "D:\IdeaProjects\SMF-core\src" -Recurse -Include *.kt, *.java)) {
    $t = Get-Content $f.FullName -Raw
    foreach ($m in [regex]::Matches($t, $pat)) { $refs[$m.Value] = $true }
}

function Dump-Class {
    param([string]$Root, [string]$BinaryName)
    $rel = $BinaryName.Replace('.', '\')
    $candidates = @("$Root\$rel.class")
    # inner classes: dump the outer only, nested are covered by the outer dump
    foreach ($c in $candidates) {
        if (Test-Path $c) {
            $out = & javap -p -s $c 2>&1
            return ($out -join "`n")
        }
    }
    return $null
}

$rows = @()
foreach ($bin in ($refs.Keys | Sort-Object)) {
    $a = Dump-Class -Root "$x\$oldVer" -BinaryName $bin
    $b = Dump-Class -Root "$x\$newVer" -BinaryName $bin
    if ($null -eq $a -and $null -eq $b) { continue }
    if ($null -eq $b) { $rows += [pscustomobject]@{ Class = $bin; Status = 'REMOVED' }; continue }
    if ($null -eq $a) { $rows += [pscustomobject]@{ Class = $bin; Status = 'NEW' }; continue }
    if ($a -ne $b) { $rows += [pscustomobject]@{ Class = $bin; Status = 'CHANGED' } }
}

Write-Host "=== REMOVED / NEW / CHANGED (relative to $oldVer -> $newVer) ==="
$rows | Sort-Object Status, Class | Format-Table -AutoSize

# Detailed member diff for changed classes
$detailDir = "$env:TEMP\mi-api-diff"
New-Item -ItemType Directory -Force -Path $detailDir | Out-Null
foreach ($r in ($rows | Where-Object Status -eq 'CHANGED')) {
    $rel = $r.Class.Replace('.', '\') + '.class'
    $a = (& javap -p "$x\$oldVer\$rel" 2>&1) -join "`n"
    $b = (& javap -p "$x\$newVer\$rel" 2>&1) -join "`n"
    $fa = "$detailDir\$($r.Class).$oldVer.txt"
    $fb = "$detailDir\$($r.Class).$newVer.txt"
    [System.IO.File]::WriteAllText($fa, $a, (New-Object System.Text.UTF8Encoding($false)))
    [System.IO.File]::WriteAllText($fb, $b, (New-Object System.Text.UTF8Encoding($false)))
}
Write-Host "details -> $detailDir"
