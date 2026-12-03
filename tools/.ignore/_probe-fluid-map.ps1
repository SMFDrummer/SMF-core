# Probe: measure GT's four fluid templates and the 434 GT buckets, then try to
# map every Modern Industrialization fluid id onto a GT fluid id.
# Read-only. Writes nothing into the resource pack.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Drawing

$Root = Split-Path -Parent $PSScriptRoot
$Sets = Join-Path $Root '.refer\GregTech-Modern-1.21\src\main\resources\assets\gtceu\textures\block\material_sets'
$GtBk = Join-Path $Root '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu'
$MiSrc = Join-Path $Root '.refer\Modern-Industrialization-1.21.x\src\main\java\aztech\modern_industrialization\MIFluids.java'
$OutDir = Join-Path $env:TEMP 'fluid-map-probe'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

function Get-Px {
    param([System.Drawing.Bitmap]$Bmp, [int]$X, [int]$Y)
    return $Bmp.GetPixel($X, $Y)
}

# ---------------------------------------------------------------- templates
Write-Output '=== GT fluid templates ==='
$Tpl = [ordered]@{
    'liquid'  = 'dull\liquid.png'
    'gas'     = 'dull\gas.png'
    'plasma'  = 'dull\plasma.png'
    'molten'  = 'dull\molten.png'
    'fluid'   = 'fluid\liquid.png'
}
$TplInfo = @{}
foreach ($k in $Tpl.Keys) {
    $p = Join-Path $Sets $Tpl[$k]
    if (-not (Test-Path -LiteralPath $p)) { Write-Output ("  MISSING {0}" -f $Tpl[$k]); continue }
    $b = [System.Drawing.Bitmap]::FromFile($p)
    $hist = @{}
    $alphas = @{}
    $maxComp = 0
    $chroma = 0
    for ($y = 0; $y -lt $b.Height; $y++) {
        for ($x = 0; $x -lt $b.Width; $x++) {
            $c = Get-Px $b $x $y
            if ($c.A -eq 0) { continue }
            $key = '{0},{1},{2},{3}' -f $c.R, $c.G, $c.B, $c.A
            if ($hist.ContainsKey($key)) { $hist[$key]++ } else { $hist[$key] = 1 }
            if ($alphas.ContainsKey($c.A)) { $alphas[$c.A]++ } else { $alphas[$c.A] = 1 }
            $m = [Math]::Max($c.R, [Math]::Max($c.G, $c.B))
            if ($m -gt $maxComp) { $maxComp = $m }
            if (-not ($c.R -eq $c.G -and $c.G -eq $c.B)) { $chroma++ }
        }
    }
    $frames = [int]($b.Height / $b.Width)
    $frameH = $b.Width
    $b.Dispose()
    $TplInfo[$k] = @{ Path = $p; W = 16; H = $frames * $frameH; Frame = $frames; Max = $maxComp; Chroma = $chroma
    }
    $alphaList = ($alphas.Keys | Sort-Object) -join ','
    Write-Output ("  {0,-7} {1,3}x{2,-3} frames={3,-3} maxComp={4,3} chromaPx={5,-5} alphas=[{6}] colors={7}" -f `
            $k, 16, ($frames * 16), $frames, $maxComp, $chroma, $alphaList, $hist.Count)
    $hist.GetEnumerator() | Sort-Object -Property Value -Descending | Select-Object -First 6 | ForEach-Object {
        Write-Output ("      {0,-20} x{1}" -f $_.Key, $_.Value)
    }
}

# ---------------------------------------------------------------- buckets
Write-Output ''
Write-Output '=== GT buckets ==='
$Files = @(Get-ChildItem -LiteralPath $GtBk -File -Filter '*_bucket.png')
Write-Output ("  files = {0}" -f $Files.Count)

$Samples = @{}
$GroupOf = @{}
foreach ($f in $Files) {
    $id = $f.BaseName -replace '_bucket$', ''
    $b = [System.Drawing.Bitmap]::FromFile($f.FullName)
    if ($b.Width -ne 128 -or $b.Height -ne 128) {
        Write-Output ("  WARN {0} is {1}x{2}" -f $f.Name, $b.Width, $b.Height)
    }
    $grid = New-Object 'object[,]' 16, 16
    $mask = New-Object System.Text.StringBuilder
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = Get-Px $b ($x * 8 + 4) ($y * 8 + 4)
            $grid[$x, $y] = ('{0},{1},{2},{3}' -f $c.R, $c.G, $c.B, $c.A)
            [void]$mask.Append($(if ($c.A -gt 0) { '#' } else { '.' }))
        }
    }
    $b.Dispose()
    # crude gas/fluid split: where does the liquid band sit vertically?
    $sumY = 0
    $nY = 0
    $opaque = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            if ($grid[$x, $y] -notmatch ',0$') { $opaque++ }
        }
    }
    $Samples[$id] = @{ Grid = $grid; Mask = $mask.ToString(); Opaque = $opaque }
    $GroupOf[$id] = $mask.ToString()
}

# group by alpha mask; the group with the most members is 'fluid', the small one 'gas'
$byMask = @{}
foreach ($id in $Samples.Keys) {
    $m = $Samples[$id].Mask
    if ($byMask.ContainsKey($m)) { $byMask[$m] += $id } else { $byMask[$m] = @($id) }
}
$maskRank = $byMask.GetEnumerator() | Sort-Object -Property { $_.Value.Count } -Descending
Write-Output ("  distinct alpha masks = {0}" -f $byMask.Count)
foreach ($e in $maskRank) {
    Write-Output ("      mask count={0} opaque={1}" -f $e.Value.Count, $Samples[$e.Value[0]].Opaque)
}
$FluidMask = $maskRank[0].Key
$GasMask = $maskRank[$maskRank.Count - 1].Key

# body colour per mask group = per-cell mode over the whole group
$Body = @{}
foreach ($m in @($FluidMask, $GasMask)) {
    $ids = $byMask[$m]
    $cellMode = New-Object 'object[,]' 16, 16
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $h = @{}
            foreach ($id in $ids) {
                $v = $Samples[$id].Grid[$x, $y]
                if ($v -match ',0$') { continue }
                if ($h.ContainsKey($v)) { $h[$v]++ } else { $h[$v] = 1 }
            }
            if ($h.Count -eq 0) { $cellMode[$x, $y] = $null; continue }
            $best = $h.GetEnumerator() | Sort-Object -Property Value -Descending | Select-Object -First 1
            $cellMode[$x, $y] = $best.Key
        }
    }
    $Body[$m] = $cellMode
}

# liquid cells + theme colour per bucket
$Rows = @()
foreach ($id in ($Samples.Keys | Sort-Object)) {
    $s = $Samples[$id]
    $mode = $Body[$s.Mask]
    $liquid = @()
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $v = $s.Grid[$x, $y]
            if ($v -match ',0$') { continue }
            if ($mode[$x, $y] -ne $v) { $liquid += , @($x, $y, $v) }
        }
    }
    $best = $null
    $bestL = -1
    $sumY = 0
    foreach ($c in $liquid) {
        $parts = $c[2] -split ','
        $l = [int]$parts[0] + [int]$parts[1] + [int]$parts[2]
        if ($l -gt $bestL) { $bestL = $l; $best = $c[2] }
        $sumY += $c[1]
    }
    $avgY = if ($liquid.Count -gt 0) { [Math]::Round($sumY / $liquid.Count, 2) } else { -1 }
    $kind = if ($s.Mask -eq $FluidMask) { 'fluid' } else { 'gas' }
    if ($id -match '_plasma$') { $kind = 'plasma' }
    $Rows += [pscustomobject]@{
        Id = $id; Kind = $kind; LiquidCells = $liquid.Count; AvgY = $avgY
        Bright = $(if ($null -eq $best) { '' } else { $best })
        Rgb = $(if ($null -eq $best) { '' } else { ($best -split ',')[0..2] -join ',' })
    }
}
$Rows | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $OutDir 'gt-fluid-themes.csv')
Write-Output ("  theme table -> {0}\gt-fluid-themes.csv" -f $OutDir)
Write-Output ''
Write-Output '  sample rows:'
$Rows | Select-Object -First 12 | ForEach-Object { "      {0,-32} {1,-7} cells={2,-3} avgY={3,-6} {4}" -f $_.Id, $_.Kind, $_.LiquidCells, $_.AvgY, $_.Rgb }
Write-Output ''
$kindCount = $Rows | Group-Object Kind | ForEach-Object { '{0}={1}' -f $_.Name, $_.Count }
Write-Output ("  kinds: {0}" -f ($kindCount -join '  '))
$noLiquid = @($Rows | Where-Object { $_.LiquidCells -eq 0 })
Write-Output ("  buckets with no liquid cells = {0}" -f $noLiquid.Count)
$noLiquid | Select-Object -First 10 | ForEach-Object { "      {0}" -f $_.Id }

# ---------------------------------------------------------------- MI list
Write-Output ''
Write-Output '=== MI fluids ==='
$mi = @()
foreach ($ln in [System.IO.File]::ReadAllLines($MiSrc, [System.Text.Encoding]::UTF8)) {
    if ($ln -match 'fluid\("([^"]+)",\s*"([^"]+)",\s*0x([0-9a-fA-F]{8})\s*,(.*)\)\s*;') {
        $name = $Matches[1]; $fid = $Matches[2]; $argb = [Convert]::ToUInt32($Matches[3], 16); $tail = $Matches[4]
        $fam = 'WATER'
        if ($tail -match 'LAVA_LIKE') { $fam = 'LAVA' }
        elseif ($tail -match 'PLASMA_LIKE') { $fam = 'PLASMA' }
        elseif ($tail -match 'STEAM_LIKE') { $fam = 'STEAM' }
        $gas = $false
        if ($tail -match '(^|,)\s*true\s*$') { $gas = $true }
        $mi += [pscustomobject]@{
            Id = $fid; Name = $name; Fam = $fam; MiGas = $gas
            R = [int](($argb -shr 16) -band 0xFF); G = [int](($argb -shr 8) -band 0xFF); B = [int]($argb -band 0xFF)
        }
    }
}
Write-Output ("  parsed = {0}" -f $mi.Count)

$gtById = @{}
foreach ($r in $Rows) { $gtById[$r.Id] = $r }

# a few hand-written aliases where MI and GT spell the same thing differently
$Alias = @{
    'uu_matter'          = 'uu_amplifier'
    'boosted_diesel'     = 'diesel'
    'raw_synthetic_oil'  = 'oil'
    'raw_biodiesel'      = 'seed_oil'
    'high_pressure_water' = 'water'
    'liquid_air'         = 'air'
}

Write-Output ''
Write-Output '=== exact / alias match ==='
$matched = @()
$unmatched = @()
foreach ($f in $mi) {
    $gt = $null
    $how = ''
    if ($gtById.ContainsKey($f.Id)) { $gt = $gtById[$f.Id]; $how = 'exact' }
    elseif ($Alias.ContainsKey($f.Id) -and $gtById.ContainsKey($Alias[$f.Id])) { $gt = $gtById[$Alias[$f.Id]]; $how = 'alias' }
    if ($null -eq $gt) { $unmatched += $f; continue }
    $matched += [pscustomobject]@{
        MiId = $f.Id; MiFam = $f.Fam; MiGas = $f.MiGas; MiRgb = ('{0},{1},{2}' -f $f.R, $f.G, $f.B)
        GtId = $gt.Id; GtKind = $gt.Kind; GtRgb = $gt.Rgb; How = $how
    }
}
Write-Output ("  matched = {0} / {1}   unmatched = {2}" -f $matched.Count, $mi.Count, $unmatched.Count)
Write-Output ''
foreach ($m in $matched) {
    Write-Output ("  {0,-40} {1,-6} mi({2,-11}) -> {3,-30} {4,-6} gt({5})" -f $m.MiId, $m.MiFam, $m.MiRgb, $m.GtId, $m.GtKind, $m.GtRgb)
}
Write-Output ''
Write-Output '=== unmatched ==='
$unmatched | ForEach-Object { "  {0,-42} {1,-6} mi({2,3},{3,3},{4,3})" -f $_.Id, $_.Fam, $_.R, $_.G, $_.B }
$matched | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $OutDir 'mi-to-gt.csv')
Write-Output ''
Write-Output ("DONE  -> {0}" -f $OutDir)
