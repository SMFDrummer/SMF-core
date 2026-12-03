# Probe: conservative decision table (exact + narrow alias only) + still source resolution.
# Read-only. Emits %TEMP%\fluid-final\plan.csv
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$RepoRoot = Split-Path -Parent $PSScriptRoot
$OutDir = Join-Path $env:TEMP 'fluid-final'
$MatDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials'
$StillDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/fluids'
$MiFluids = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/main/java/aztech/modern_industrialization/MIFluids.java'

# ---- materials: id -> color / kinds / customStill ----
$text = ''
foreach ($f in (Get-ChildItem $MatDir -File -Filter '*.java' | Sort-Object Name)) {
    $text += [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8) + "`n"
}
$rx = [regex]::new('new Material\.Builder\(GTCEu\.id\("([a-z0-9_]+)"\)\)(.*?)\.buildAndRegister\(\)', 'Singleline')
$mats = @{}
foreach ($m in $rx.Matches($text)) {
    $id = $m.Groups[1].Value; $body = $m.Groups[2].Value
    $col = ''
    $cm = [regex]::Match($body, '\.color\(0x([0-9A-Fa-f]{6})')
    if ($cm.Success) { $col = $cm.Groups[1].Value.ToUpper() }
    $k = @()
    foreach ($p in @(@('.liquid(', 'liquid'), @('.gas(', 'gas'), @('.plasma(', 'plasma'), @('.molten(', 'molten'))) {
        if ($body.Contains($p[0])) { $k += $p[1] }
    }
    $mats[$id] = [pscustomobject]@{ Id = $id; Color = $col; Kinds = ($k -join '+'); Custom = $body.Contains('customStill') }
}
Write-Output ("materials = {0}" -f $mats.Count)

# ---- MI fluids ----
$miText = [System.IO.File]::ReadAllText($MiFluids, [System.Text.Encoding]::UTF8)
$miRx = [regex]::new('fluid\("([^"]+)",\s*"([^"]+)",\s*0x([0-9a-fA-F]{8})\s*([^;]*)\)\s*;')
$mi = @()
foreach ($m in $miRx.Matches($miText)) {
    $mi += [pscustomobject]@{ Id = $m.Groups[2].Value; Arg = $m.Groups[4].Value }
}

# ---- conservative alias: same substance, different naming only ----
$Alias = [ordered]@{
    'crude_oil'      = 'oil'
    'biodiesel'      = 'bio_diesel'
    'boosted_diesel' = 'cetane_boosted_diesel'
    'plant_oil'      = 'seed_oil'
    'nylon'          = 'polycaprolactam'
    'molten_redstone' = 'redstone'
}

function Resolve-Still {
    param([string] $GtId, $Mat)
    $custom = Join-Path $StillDir ("fluid." + $GtId + ".png")
    if (Test-Path $custom) { return [pscustomobject]@{ Src = 'custom'; Path = $custom } }
    if ($Mat -and $Mat.Kinds -ne '') {
        $t = $null
        if ($Mat.Kinds -match 'plasma') { $t = 'dull/plasma' }
        elseif ($Mat.Kinds -match 'molten') { $t = 'dull/molten' }
        elseif ($Mat.Kinds -match 'gas') { $t = 'dull/gas' }
        elseif ($Mat.Kinds -match 'liquid') { $t = 'fluid/liquid' }
        if ($t) {
            $p = Join-Path $RepoRoot ".refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/material_sets/$t.png"
            if (Test-Path $p) { return [pscustomobject]@{ Src = $t; Path = $p } }
        }
    }
    return $null
}

$rows = @(); $skipped = @()
foreach ($f in ($mi | Sort-Object Id)) {
    $gtId = $f.Id; $how = 'exact'
    if (-not $mats.ContainsKey($gtId)) {
        if ($Alias.Contains($f.Id)) { $gtId = $Alias[$f.Id]; $how = 'alias' } else { $gtId = $null }
    }
    if (-not $gtId) { $skipped += [pscustomobject]@{ Id = $f.Id; Why = 'no GT material' }; continue }
    $mat = $mats[$gtId]
    $still = Resolve-Still $gtId $mat
    if (-not $still) { $skipped += [pscustomobject]@{ Id = $f.Id; Why = "GT $gtId has no fluid still" }; continue }
    $b = New-Object System.Drawing.Bitmap($still.Path)
    $frames = [int]($b.Height / 16); $h = $b.Height; $w = $b.Width
    $b.Dispose()
    $tint = if ($mat.Color -ne '') { $mat.Color } else { 'FFFFFF' }
    $rows += [pscustomobject]@{
        MiId = $f.Id; Match = $how; GtId = $gtId; GtKinds = $mat.Kinds
        GtColor = $(if ($mat.Color) { $mat.Color } else { '(none->white)' })
        Tint = $tint; StillSrc = $still.Src; W = $w; H = $h; Frames = $frames
        HasMcmeta = (Test-Path ($still.Path + '.mcmeta'))
    }
}

$rows | Export-Csv (Join-Path $OutDir 'plan.csv') -NoTypeInformation -Encoding UTF8
Write-Output ''
Write-Output ("PORT = {0}    SKIP = {1}" -f $rows.Count, $skipped.Count)
Write-Output ''
Write-Output '== ported =='
Write-Output ('  {0,-34} {1,-6} {2,-28} {3,-8} {4,-18} {5,4}x{6,-4} f={7,-3} {8}' -f 'MI', 'match', 'GT', 'tint', 'still', 'w', 'h', 'f', 'mc')
foreach ($r in $rows) { '  {0,-34} {1,-6} {2,-28} {3,-8} {4,-18} {5,4}x{6,-4} f={7,-3} {8}' -f $r.MiId, $r.Match, $r.GtId, $r.Tint, $r.StillSrc, $r.W, $r.H, $r.Frames, $r.HasMcmeta }
Write-Output ''
Write-Output '== skipped (MI original kept) =='
$skipped | ForEach-Object { "  {0,-34} {1}" -f $_.Id, $_.Why }
Write-Output ''
Write-Output '== still source distribution =='
$rows | Group-Object StillSrc | Sort-Object Count -Descending | ForEach-Object { "  {0,-16} : {1}" -f $_.Name, $_.Count }
Write-Output '== frame distribution =='
$rows | Group-Object Frames | Sort-Object Name | ForEach-Object { "  {0,3} frames : {1}" -f $_.Name, $_.Count }
