# heat_vent CTM tile  ->  gtceu:annealed_copper_block
#
# Overwrites ONE tile of the smfcore heat_vent athena:ctm set:
#
#   run/resourcepacks/GregTech-Refreshed-SMF/assets/smfcore/textures/block/casings/heat_vent/ctm/0.png
#
# ASCII-only source (PowerShell 5.1 decodes a BOM-less .ps1 as ANSI).
#
# ---------------------------------------------------------------------------
# What "gtceu:annealed_copper_block's texture" actually is
# ---------------------------------------------------------------------------
# The material block is not one texture. MaterialIconType.getBlockModelPath walks up the
# icon set parent chain until a model exists, and AnnealedCopper uses BRIGHT, whose parent
# is SHINY (MaterialIconSet.java:17), so the block resolves to
# models/block/material_sets/shiny/block.json -- another neoforge:composite:
#
#   base      parent gtceu:block/cube/tinted/all_0, render_type solid
#             texture block/material_sets/shiny/block.png          (16x16, 598 B)
#   secondary parent gtceu:block/cube/tinted/all, render_type translucent
#             texture block/material_sets/shiny/block_secondary.png (16x16, 761 B)
#
# Both layers are multiplied by the material colours
# (FirstDegreeMaterials.java:41):
#
#   annealed_copper  .color(0xf2c079)  .secondaryColor(0xe45534)
#
# base.png is 83 tones of pure neutral grey (mean luminance 173.7), so on its own it is a
# white-ish tile -- tinting is what makes it copper. The secondary texture is a soft sheen
# (alpha histogram: 8 px below 32, 36 px 32..63, 119 px 64..95, 33 px 96..127, 62 px >=128).
#
# Recipe, identical to the one the pack already uses for GT frames:
#
#   out = base x primary/255
#   out = out x (1 - a) + (secondary_tex x secondaryColor/255) x a ,  a = secondary alpha/255
#
# Checked against the reference render GregTech_Refreshed ships at
# assets/gtceu/annealed_copper_block.png (128x128 isometric preview, not a scaled texture:
# 212 tones, mean luminance 79.2). With both layers the mean ratio is
# 121.3 / 79.2 = 1.532 -- the same ~0.65 face-shading factor as every other GT block
# reproduced in this pack -- and all eight dominant render tones match a flattened tone
# within distance 0.3. Base layer alone gives a mean ratio of 1.711 and misses those tones
# by 3.9..8.2, i.e. the wrong hue, which is why the second layer is baked in here too.
#
# ---------------------------------------------------------------------------
# Scope
# ---------------------------------------------------------------------------
# Only ctm/0.png is touched. tiles 1..4 are left exactly as they were, so the five-tile set
# is no longer visually consistent -- that is intentional: this script does what it is told
# and nothing else.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-heat-vent-tile.ps1
#   ... -Tile 2      write a different index instead
#   ... -WhatIf

[CmdletBinding()]
param(
    [int]$Tile = 0,
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Drawing

$Root    = Split-Path $PSScriptRoot -Parent
$GtShiny = Join-Path $Root '.refer\GregTech-Modern-1.21\src\main\resources\assets\gtceu\textures\block\material_sets\shiny'
$BasePng = Join-Path $GtShiny 'block.png'
$SecPng  = Join-Path $GtShiny 'block_secondary.png'
$Render  = Join-Path $Root '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu\annealed_copper_block.png'
$CtmDir  = Join-Path $Root 'run\resourcepacks\GregTech-Refreshed-SMF\assets\smfcore\textures\block\casings\heat_vent\ctm'
$Target  = Join-Path $CtmDir ("{0}.png" -f $Tile)
$Backup  = Join-Path (Join-Path $env:TEMP 'heat-vent-tile0-before') ("{0}.png" -f $Tile)

# annealed_copper: .color(0xf2c079) .secondaryColor(0xe45534)
$Primary   = @(0xF2, 0xC0, 0x79)
$Secondary = @(0xE4, 0x55, 0x34)

function Mul-C([int]$v, [int]$c) { return [int][math]::Round($v * $c / 255.0) }
function Lum([int]$r, [int]$g, [int]$b) { return ($r * 0.299) + ($g * 0.587) + ($b * 0.114) }

Write-Host '=== sources'
foreach ($p in @($BasePng, $SecPng)) {
    if (-not (Test-Path $p)) { throw "missing $p" }
    Write-Host ("  {0,-22} {1} bytes" -f (Split-Path $p -Leaf), (Get-Item $p).Length)
}
if (-not (Test-Path $Target)) { throw "missing target tile $Target" }

$baseSrc = New-Object System.Drawing.Bitmap($BasePng)
$secSrc  = New-Object System.Drawing.Bitmap($SecPng)
if ($baseSrc.Width -ne 16 -or $baseSrc.Height -ne 16) { throw 'shiny/block.png is not 16x16' }

# ------------------------------------------------------------------ flatten
$out = New-Object System.Drawing.Bitmap(16, 16)
$tones = @{}
$sumOut = 0.0
$sumBase = 0.0
$changed = 0
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $b = $baseSrc.GetPixel($x, $y)
        $r = Mul-C $b.R $Primary[0]
        $g = Mul-C $b.G $Primary[1]
        $bl = Mul-C $b.B $Primary[2]
        $sumBase += Lum $r $g $bl
        $r0 = $r; $g0 = $g; $b0 = $bl

        $s = $secSrc.GetPixel($x, $y)
        if ($s.A -ge 8) {
            $sr = Mul-C $s.R $Secondary[0]
            $sg = Mul-C $s.G $Secondary[1]
            $sb = Mul-C $s.B $Secondary[2]
            $a  = $s.A / 255.0
            $r  = [int][math]::Round($r  * (1.0 - $a) + $sr * $a)
            $g  = [int][math]::Round($g  * (1.0 - $a) + $sg * $a)
            $bl = [int][math]::Round($bl * (1.0 - $a) + $sb * $a)
        }
        if ([math]::Abs($r - $r0) -ge 2 -or [math]::Abs($g - $g0) -ge 2 -or [math]::Abs($bl - $b0) -ge 2) { $changed++ }

        $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($b.A, $r, $g, $bl))
        $sumOut += Lum $r $g $bl
        $k = '{0},{1},{2}' -f $r, $g, $bl
        if ($tones.ContainsKey($k)) { $tones[$k]++ } else { $tones[$k] = 1 }
    }
}

Write-Host ''
Write-Host '=== flatten  (shiny/block + shiny/block_secondary x annealed_copper 0xf2c079 / 0xe45534)'
Write-Host ("  mean luminance : base layer {0:N1}  ->  flattened {1:N1}" -f ($sumBase / 256), ($sumOut / 256))
Write-Host ("  distinct tones : {0}" -f $tones.Count)
Write-Host ("  changed by 2nd : {0} px" -f $changed)
$top = $tones.GetEnumerator() | Sort-Object { -$_.Value } | Select-Object -First 5
Write-Host ("  most common    : {0}" -f (($top | ForEach-Object { '{0}x{1}' -f $_.Key, $_.Value }) -join '  '))
if ($changed -lt 60) { throw "the secondary layer only moved $changed pixel(s)" }
# The base texture is neutral grey, so every surviving tone must carry the copper tint:
# red well clear of blue, and red above green above blue.
foreach ($k in $tones.Keys) {
    $q = $k -split ','
    if (([int]$q[0] - [int]$q[2]) -lt 40) { throw "tone $k is not copper-toned" }
    if (-not ([int]$q[0] -gt [int]$q[1] -and [int]$q[1] -gt [int]$q[2])) { throw "tone $k does not run R>G>B" }
}

# ------------------------------------------------------------------ backup
Write-Host ''
Write-Host '=== backup'
if (-not $WhatIf) {
    $bkDir = Split-Path $Backup -Parent
    if (-not (Test-Path $bkDir)) { New-Item -ItemType Directory -Path $bkDir -Force | Out-Null }
    # Only ever save the first copy: this is the rollback point.
    if (-not (Test-Path $Backup)) {
        Copy-Item $Target $Backup
        Write-Host ("  saved {0}" -f $Backup)
    } else {
        Write-Host ("  rollback copy already at {0}" -f $Backup)
    }
} else {
    Write-Host ("  (WhatIf) would back up to {0}" -f $Backup)
}

# ------------------------------------------------------------------ write
Write-Host ''
Write-Host '=== write'
if ($WhatIf) {
    Write-Host ("  (WhatIf) {0}" -f $Target)
} else {
    $tmp = Join-Path $env:TEMP 'heat-vent-tile-new.png'
    if (Test-Path $tmp) { Remove-Item $tmp -Force }
    $out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    Copy-Item $tmp $Target -Force
    Write-Host ("  {0}  {1} bytes" -f (Split-Path $Target -Leaf), (Get-Item $Target).Length)
}

# ------------------------------------------------------------------ verify
Write-Host ''
Write-Host '=== verify'
$ok = $true
if (-not $WhatIf) {
    $v = New-Object System.Drawing.Bitmap($Target)
    $bad = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $e = $out.GetPixel($x, $y)
            $d = $v.GetPixel($x, $y)
            if ($d.A -ne $e.A -or $d.R -ne $e.R -or $d.G -ne $e.G -or $d.B -ne $e.B) { $bad++ }
        }
    }
    $opaque = $true
    for ($y = 0; $y -lt 16; $y++) { for ($x = 0; $x -lt 16; $x++) { if ($v.GetPixel($x, $y).A -ne 255) { $opaque = $false } } }
    $v.Dispose()
    if ($bad -ne 0) { $ok = $false }
    Write-Host ("  {0,-34} {1}" -f 'tile matches the computed flatten', $(if ($bad -eq 0) { 'yes' } else { "NO, $bad pixel(s) differ" }))
    Write-Host ("  {0,-34} {1}" -f 'fully opaque like the GT block', $(if ($opaque) { 'yes' } else { 'NO' }))
}
if (Test-Path $Render) {
    $r = New-Object System.Drawing.Bitmap($Render)
    $cnt = 0; $s = 0.0
    for ($y = 0; $y -lt $r.Height; $y++) { for ($x = 0; $x -lt $r.Width; $x++) {
        $p = $r.GetPixel($x, $y)
        if ($p.A -lt 200) { continue }
        $cnt++; $s += Lum $p.R $p.G $p.B
    } }
    $r.Dispose()
    Write-Host ("  {0,-34} {1:N1}  (render {2:N1}, ratio {3:N3})" -f 'flattened vs 128x128 preview', ($sumOut / 256), ($s / $cnt), (($sumOut / 256) / ($s / $cnt)))
}
Write-Host ''
if ($ok) { Write-Host ("HEAT VENT TILE {0} DONE: gtceu:annealed_copper_block" -f $Tile) }
else { Write-Host 'HEAT VENT TILE INCOMPLETE'; exit 1 }

$out.Dispose(); $baseSrc.Dispose(); $secSrc.Dispose()
