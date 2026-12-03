# Build modern_industrialization:processing_unit_board from gtceu:neuro_processing_unit.
#
# Requested: GregTech's shape and its animation, recoloured to MI's palette -- EXCEPT the animation
# cells, which keep GregTech's own colours.
#
# Shape + animation, decoded from gtceu:neuro_processing_unit:
#   * the strip is 16x160 -- TEN frames;
#   * exactly SIX pixels animate, in two horizontal triples:
#         (8,6) (9,6) (10,6)    upper cluster
#         (4,9) (5,9) (6,9)    lower cluster
#   * each cell alternates between two states: bright (215,228,214) and dark (38,50,35), and they do it
#     in a staggered order, so the effect is a chasing indicator rather than a simultaneous blink;
#   * its mcmeta is a hand-authored timeline with uneven timings, reproduced exactly below.
#
# Colour handling is split deliberately:
#   * the STATIC art is rank-mapped onto MI's own processing_unit_board palette, so the board reads as MI;
#   * the SIX ANIMATION CELLS are copied through unchanged in the colour channels, and only their ALPHA is
#     taken from the source. That is what was asked for: keep GregTech's flashing pixels as they are.
#
# Because the animation cells are copied verbatim, the animation's own contrast (bright 223 against dark
# 45) survives exactly -- nothing is remapped or blended, so there is nothing to flatten.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-processing-unit-board.ps1
#   ... -WhatIf     report the plan without writing

[CmdletBinding()]
param(
    [string]$RepoRoot = '',
    [switch]$WhatIf
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

if ([string]::IsNullOrWhiteSpace($RepoRoot)) {
    $here = $PSScriptRoot
    if ([string]::IsNullOrWhiteSpace($here)) { $here = Split-Path -Parent $MyInvocation.MyCommand.Definition }
    $RepoRoot = Split-Path -Parent $here
}
$RepoRoot = (Resolve-Path $RepoRoot).Path

$GtItem  = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/item'
$ItemDir = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$Target  = Join-Path $ItemDir 'processing_unit_board.png'
$ShapeSrc = Join-Path $GtItem 'neuro_processing_unit.png'
$PaletteCache = Join-Path $PSScriptRoot '_palette_processing_unit_board.png'

foreach ($f in @($ShapeSrc, $Target)) {
    if (-not (Test-Path $f)) { throw "not found: $f" }
}

$FrameCount = 10

# The six animation cells, transcribed from the source. These keep GregTech's colours.
$AnimCells = @(
    '8,6', '9,6', '10,6',
    '4,9', '5,9', '6,9'
)
$AnimSet = @{}
foreach ($k in $AnimCells) { $AnimSet[$k] = $true }

# neuro_processing_unit's exact timeline.
$Timeline = @(
    @{ Index = 0; Time = 20 },
    @{ Index = 1 }, @{ Index = 2 },
    @{ Index = 3; Time = 10 },
    @{ Index = 4 },
    @{ Index = 5; Time = 10 },
    @{ Index = 6 },
    @{ Index = 7; Time = 10 },
    @{ Index = 8 }, @{ Index = 9 }
)

if (-not (Test-Path $PaletteCache)) {
    $probe = [System.Drawing.Bitmap]::FromFile($Target)
    $ok = ($probe.Width -eq 16 -and $probe.Height -eq 16)
    $probe.Dispose()
    if (-not $ok) { throw "target is not a plain 16x16 and no palette cache exists" }
    Copy-Item -LiteralPath $Target -Destination $PaletteCache -Force
    Write-Host "seeded palette cache: _palette_processing_unit_board.png"
}

# ---------------------------------------------------------------- helpers

function Get-Tones {
    param([Parameter(Mandatory)]$Bitmap)
    $seen = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $seen["$($c.R),$($c.G),$($c.B)"] = @{ R = $c.R; G = $c.G; B = $c.B }
        }
    }
    $list = New-Object System.Collections.Generic.List[object]
    foreach ($k in $seen.Keys) {
        $v = $seen[$k]
        $list.Add([pscustomobject]@{ R = $v.R; G = $v.G; B = $v.B
                                     Lum = ($v.R * 0.299 + $v.G * 0.587 + $v.B * 0.114) })
    }
    return @($list | Sort-Object -Property Lum)
}

<#
  Blend a luminance onto a ramp, interpolating between the two bracketing tones.

  Interpolation rather than nearest-tone rounding: the static art has fine shading steps, and rounding
  would band them.
#>
function Resolve-RampColor {
    param($Ramp, [double]$Lum, [double]$SrcMin, [double]$SrcMax)
    $span = [math]::Max(1.0, ($SrcMax - $SrcMin))
    $t = ($Lum - $SrcMin) / $span
    if ($t -lt 0) { $t = 0 }
    if ($t -gt 1) { $t = 1 }
    $pos = $t * ($Ramp.Count - 1)
    $lo = [int][math]::Floor($pos)
    $hi = $lo + 1
    if ($lo -ge $Ramp.Count) { $lo = $Ramp.Count - 1 }
    if ($hi -ge $Ramp.Count) { $hi = $Ramp.Count - 1 }
    $frac = $pos - $lo
    $a = $Ramp[$lo]; $b = $Ramp[$hi]
    return [pscustomobject]@{
        R = [int][math]::Round($a.R + ($b.R - $a.R) * $frac)
        G = [int][math]::Round($a.G + ($b.G - $a.G) * $frac)
        B = [int][math]::Round($a.B + ($b.B - $a.B) * $frac)
    }
}

# ---------------------------------------------------------------- read sources

$shape = [System.Drawing.Bitmap]::FromFile($ShapeSrc)
if ($shape.Width -ne 16 -or $shape.Height -ne (16 * $FrameCount)) {
    $w = $shape.Width; $h = $shape.Height
    $shape.Dispose()
    throw "shape is ${w}x${h}, expected 16x$((16 * $FrameCount))"
}

$mi = [System.Drawing.Bitmap]::FromFile($PaletteCache)
$miTones = Get-Tones -Bitmap $mi
$mi.Dispose()
if ($miTones.Count -lt 4) { $shape.Dispose(); throw "MI palette has too few tones ($($miTones.Count))" }

# Luminance range of the STATIC art only. The animation cells are excluded, because their extreme values
# (bright 223, dark 45) would stretch the range and compress the static shading into the middle.
$srcMin = 999.0; $srcMax = -1.0
for ($f = 0; $f -lt $FrameCount; $f++) {
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            if ($AnimSet.ContainsKey("$x,$y")) { continue }
            $c = $shape.GetPixel($x, $f * 16 + $y)
            if ($c.A -le 16) { continue }
            $l = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
            if ($l -lt $srcMin) { $srcMin = $l }
            if ($l -gt $srcMax) { $srcMax = $l }
        }
    }
}

Write-Host "shape        : gtceu:neuro_processing_unit (16x$($FrameCount * 16), $FrameCount frames)"
Write-Host "palette      : MI processing_unit_board ($($miTones.Count) tones)"
Write-Host "animation    : $($AnimCells.Count) cells keep GregTech's own colours"
Write-Host "static range : luminance $([int]$srcMin) .. $([int]$srcMax)"
Write-Host ''

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $shape.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

$out = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$kept = 0
for ($f = 0; $f -lt $FrameCount; $f++) {
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $shape.GetPixel($x, $f * 16 + $y)
            if ($c.A -le 16) {
                $out.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                continue
            }
            if ($AnimSet.ContainsKey("$x,$y")) {
                # Animation cell: keep GregTech's colour verbatim.
                $out.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, $c.R, $c.G, $c.B))
                $kept++
            } else {
                $l = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
                $t = Resolve-RampColor -Ramp $miTones -Lum $l -SrcMin $srcMin -SrcMax $srcMax
                $out.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
            }
        }
    }
}
$shape.Dispose()

$tmp = "$Target.new"
$out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$out.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

$entries = foreach ($e in $Timeline) {
    if ($e.ContainsKey('Time')) { "      { ""index"": $($e.Index), ""time"": $($e.Time) }" }
    else { "      $($e.Index)" }
}
$meta = @"
{
  "animation": {
    "frametime": 2,
    "frames": [
$($entries -join ",`n")
    ]
  }
}
"@
[System.IO.File]::WriteAllText("$Target.mcmeta", $meta)

Write-Host "animation pixels kept in GregTech colours: $kept"
Write-Host "wrote processing_unit_board.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
