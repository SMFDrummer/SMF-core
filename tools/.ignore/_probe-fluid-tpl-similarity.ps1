# Probe: is MI's water_like the same geometry as GT's fluid/liquid?
# Compares the 16x16 luminance field of every frame, one-dimensional arrays only.
# Read-only.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem

$RepoRoot = Split-Path -Parent $PSScriptRoot
$GtMs = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/material_sets'
$MiJar = (Get-ChildItem 'D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization' -Recurse -File -Filter 'Modern-Industrialization-*.jar' |
    Where-Object { $_.Name -notmatch 'sources' } | Sort-Object Length -Descending)[0].FullName

function Get-Field {
    param([System.Drawing.Bitmap] $Bmp, [int] $Frame)
    $f = New-Object 'double[]' 256
    $y0 = $Frame * 16
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $Bmp.GetPixel($x, $y0 + $y)
            $f[$y * 16 + $x] = 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B
        }
    }
    return $f
}

function Get-AlphaField {
    param([System.Drawing.Bitmap] $Bmp, [int] $Frame)
    $f = New-Object 'int[]' 256
    $y0 = $Frame * 16
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) { $f[$y * 16 + $x] = $Bmp.GetPixel($x, $y0 + $y).A }
    }
    return $f
}

function Compare-Field {
    param([double[]] $A, [double[]] $B)
    $n = 256.0
    $sa = 0.0; $sb = 0.0
    for ($i = 0; $i -lt 256; $i++) { $sa += $A[$i]; $sb += $B[$i] }
    $ma = $sa / $n; $mb = $sb / $n
    $cov = 0.0; $va = 0.0; $vb = 0.0; $sad = 0.0
    for ($i = 0; $i -lt 256; $i++) {
        $da = $A[$i] - $ma; $db = $B[$i] - $mb
        $cov += $da * $db; $va += $da * $da; $vb += $db * $db
        $sad += [math]::Abs($da - $db)
    }
    $r = 0.0
    if ($va -gt 1e-9 -and $vb -gt 1e-9) { $r = $cov / [math]::Sqrt($va * $vb) }
    return @{ Corr = $r; MeanA = $ma; MeanB = $mb; Sad = ($sad / $n) }
}

# ---- load MI templates ----
$mi = @{}
$zip = [System.IO.Compression.ZipFile]::OpenRead($MiJar)
foreach ($n in @('water_like', 'steam_like', 'lava_like', 'plasma_like')) {
    $entry = $zip.GetEntry("assets/modern_industrialization/textures/fluid/template/$n.png")
    $ms = New-Object System.IO.MemoryStream
    $s = $entry.Open(); $s.CopyTo($ms); $s.Close(); $ms.Position = 0
    $tmp = Join-Path $env:TEMP ("_mi_tpl_$n.png")
    [System.IO.File]::WriteAllBytes($tmp, $ms.ToArray())
    $ms.Dispose()
    $bmp = New-Object System.Drawing.Bitmap($tmp)
    $frames = [int]($bmp.Height / 16)
    $fs = @()
    for ($f = 0; $f -lt $frames; $f++) { $fs += , (Get-Field $bmp $f) }
    $as = @()
    for ($f = 0; $f -lt $frames; $f++) { $as += , (Get-AlphaField $bmp $f) }
    $mi[$n] = @{ Frames = $frames; Fields = $fs; Alphas = $as }
    $bmp.Dispose()
}
$zip.Dispose()

# ---- load GT templates ----
$gt = @{}
foreach ($n in @('fluid/liquid', 'dull/liquid', 'dull/molten', 'dull/gas', 'dull/plasma')) {
    $p = Join-Path $GtMs ($n + '.png')
    $bmp = New-Object System.Drawing.Bitmap($p)
    $frames = [int]($bmp.Height / 16)
    $fs = @()
    for ($f = 0; $f -lt $frames; $f++) { $fs += , (Get-Field $bmp $f) }
    $as = @()
    for ($f = 0; $f -lt $frames; $f++) { $as += , (Get-AlphaField $bmp $f) }
    $gt[$n] = @{ Frames = $frames; Fields = $fs; Alphas = $as }
    $bmp.Dispose()
}

Write-Output '== frame-0 correlation matrix (16x16 luminance) =='
Write-Output ('  {0,-14} {1,-14} {2,7} {3,7} {4,7}' -f 'MI', 'GT', 'corr', 'meanMI', 'meanGT')
foreach ($mk in $mi.Keys) {
    foreach ($gk in $gt.Keys) {
        $c = Compare-Field $mi[$mk].Fields[0] $gt[$gk].Fields[0]
        '  {0,-14} {1,-14} {2,7:N3} {3,7:N1} {4,7:N1}' -f $mk, $gk, $c.Corr, $c.MeanA, $c.MeanB
    }
    Write-Output ''
}

Write-Output '== per-frame self-consistency (does frame 0 represent the whole animation?) =='
foreach ($mk in $mi.Keys) {
    $cs = @()
    for ($f = 1; $f -lt $mi[$mk].Frames; $f++) { $cs += (Compare-Field $mi[$mk].Fields[0] $mi[$mk].Fields[$f]).Corr }
    if ($cs.Count) {
        '  MI {0,-14} frames={1,-3} corr(f0,fN) min={2:N3} avg={3:N3}' -f $mk, $mi[$mk].Frames, ($cs | Measure-Object -Minimum).Minimum, ($cs | Measure-Object -Average).Average
    }
}
foreach ($gk in $gt.Keys) {
    $cs = @()
    for ($f = 1; $f -lt $gt[$gk].Frames; $f++) { $cs += (Compare-Field $gt[$gk].Fields[0] $gt[$gk].Fields[$f]).Corr }
    if ($cs.Count) {
        '  GT {0,-14} frames={1,-3} corr(f0,fN) min={2:N3} avg={3:N3}' -f $gk, $gt[$gk].Frames, ($cs | Measure-Object -Minimum).Minimum, ($cs | Measure-Object -Average).Average
    }
}

Write-Output ''
Write-Output '== alpha-mask equality (water_like vs fluid/liquid, lava_like vs dull/liquid) =='
foreach ($pair in @(@('water_like', 'fluid/liquid'), @('lava_like', 'dull/liquid'), @('lava_like', 'dull/molten'))) {
    $mk = $pair[0]; $gk = $pair[1]
    if ($mi[$mk].Frames -ne $gt[$gk].Frames) { '  {0} vs {1}: frame count differs ({2} vs {3})' -f $mk, $gk, $mi[$mk].Frames, $gt[$gk].Frames; continue }
    $diff = 0; $tot = 0
    for ($f = 0; $f -lt $mi[$mk].Frames; $f++) {
        for ($i = 0; $i -lt 256; $i++) {
            $tot++
            $a = $mi[$mk].Alphas[$f][$i]; $b = $gt[$gk].Alphas[$f][$i]
            if (($a -eq 0) -ne ($b -eq 0)) { $diff++ }
        }
    }
    '  {0,-12} vs {1,-14} opaque-mask mismatch = {2}/{3}' -f $mk, $gk, $diff, $tot
}
