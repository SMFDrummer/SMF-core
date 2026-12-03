# Build modern_industrialization:overdrive_module from gtceu:smd_capacitor.
#
# Requested: GregTech's shape with MI's palette, plus a bright particle orbiting the cylinder's top face.
#
# ---------------------------------------------------------------- colour
#
# gtceu:smd_capacitor carries two families, 19 tones:
#
#     grey   9 tones, lum  46 .. 255
#     teal  10 tones, lum  65 .. 243    -- the cylindrical body, (43,74,79) .. (221,252,255)
#
# MI's overdrive_module carries three, 18 tones, and has NO teal. The request was to send the teal to MI's
# BLUE:
#
#     grey -> MI grey   6 tones, lum 39 .. 110
#     teal -> MI blue   6 tones, lum 44 .. 248   (21,42,115) .. (232,255,255)
#
# The families are told apart by hue -- teal has green and blue both clearly leading red, blue has blue
# leading red alone -- and mapped family to family, because their luminance ranges overlap and a single
# rank map would interleave them.
#
# ---------------------------------------------------------------- animation
#
# A single bright particle orbits the cylinder's top face, with a fading tail behind it.
#
# The orbit is a TRUE CIRCLE. Each cell's angle is measured from the centre of the teal region, and the
# particle's position is (cos, sin) of a phase that advances one full turn per cycle. Cells are lit by
# angular distance from the particle, so the bright spot traces a circle rather than moving along a row or
# column.
#
# The tail is what makes the sweep read as motion: behind the particle the lift decays with ANGULAR
# distance, so the lit region is a comet, not a dot.
#
# The centre is measured from the teal cells themselves rather than assumed, so it stays correct if the art
# changes.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-overdrive-module.ps1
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
$Target  = Join-Path $ItemDir 'overdrive_module.png'
$ShapeSrc = Join-Path $GtItem 'smd_capacitor.png'
$PaletteCache = Join-Path $PSScriptRoot '_palette_overdrive_module.png'

foreach ($f in @($ShapeSrc, $Target)) {
    if (-not (Test-Path $f)) { throw "not found: $f" }
}

$FrameCount = 16
$FrameTime  = 3

# How far the particle lifts a cell at its head. Strong: it is meant to read as a travelling highlight.
$ParticleStrength = 0.65

# Tail length in radians. A little over half the circle, so the comet has a visible trail without washing
# out the whole face.
$TailSpan = 2.4

if (-not (Test-Path $PaletteCache)) {
    $probe = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile($Target)
    $ok = ($probe.Width -eq 16 -and $probe.Height -eq 16)
    $probe.Dispose()
    if (-not $ok) { throw "target is not a plain 16x16 and no palette cache exists" }
    Copy-Item -LiteralPath $Target -Destination $PaletteCache -Force
    Write-Host "seeded palette cache: _palette_overdrive_module.png"
}

# ---------------------------------------------------------------- helpers

function Get-Tones16 {
    param([Parameter(Mandatory)]$Bitmap)
    $seen = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $seen["$($c.R),$($c.G),$($c.B)"] = [pscustomobject]@{ R = $c.R; G = $c.G; B = $c.B }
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

# A COOL tone: green and blue both lead red.
#
# The same test classifies both sides, because MI's "blue" family is in fact a CYAN ramp, not a pure blue
# one. Measured, MI's tones run (21,42,115) -> (232,255,255) with green climbing alongside blue the whole
# way, exactly the shape the request calls "blue"; GT's teal is the same shape, 31 units of green over red
# throughout.
#
# A stricter test -- blue leads red while green stays low -- was tried first and found NO blue family in MI
# at all: (21,42,115) has G-R = 21, already past the threshold, and every brighter MI tone has more green,
# not less. The two families are the same kind of ramp, so they must be found the same way.
function Test-Cool { param($T) return ($T.G -gt $T.R + 20) -and ($T.B -gt $T.R + 20) }

function New-BandMap {
    param($SourceRamp, $TargetRamp)
    $m = @{}
    for ($i = 0; $i -lt $SourceRamp.Count; $i++) {
        $rank = if ($SourceRamp.Count -gt 1) { $i / ($SourceRamp.Count - 1) } else { 0 }
        $ti = [int][math]::Round($rank * ($TargetRamp.Count - 1))
        if ($ti -ge $TargetRamp.Count) { $ti = $TargetRamp.Count - 1 }
        $t = $TargetRamp[$ti]
        $m["$($SourceRamp[$i].R),$($SourceRamp[$i].G),$($SourceRamp[$i].B)"] =
            [pscustomobject]@{ R = $t.R; G = $t.G; B = $t.B }
    }
    return $m
}

# ---------------------------------------------------------------- read sources

$shape = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $ShapeSrc).Path)
if ($shape.Width -ne 16 -or $shape.Height -ne 16) {
    $w = $shape.Width; $h = $shape.Height
    $shape.Dispose()
    throw "shape is ${w}x${h}, expected 16x16"
}

$mi = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $PaletteCache).Path)
$miTones = Get-Tones16 -Bitmap $mi
$mi.Dispose()
$gtTones = Get-Tones16 -Bitmap $shape

$gtGrey = @($gtTones | Where-Object { -not (Test-Cool -T $_) })
$gtTeal = @($gtTones | Where-Object { Test-Cool -T $_ })
$miGrey = @($miTones | Where-Object { -not (Test-Cool -T $_) })
$miCool = @($miTones | Where-Object { Test-Cool -T $_ })

if ($gtTeal.Count -eq 0) { $shape.Dispose(); throw "no teal family in the source" }
if ($miCool.Count -eq 0) { $shape.Dispose(); throw "no cool (cyan) family in the MI palette" }
if ($gtGrey.Count -eq 0) { $shape.Dispose(); throw "no grey family in the source" }
if ($miGrey.Count -eq 0) { $shape.Dispose(); throw "no grey family in the MI palette" }

$toneMap = @{}
foreach ($k in (New-BandMap -SourceRamp $gtGrey -TargetRamp $miGrey).Keys) {
    $toneMap[$k] = (New-BandMap -SourceRamp $gtGrey -TargetRamp $miGrey)[$k]
}
foreach ($k in (New-BandMap -SourceRamp $gtTeal -TargetRamp $miCool).Keys) {
    $toneMap[$k] = (New-BandMap -SourceRamp $gtTeal -TargetRamp $miCool)[$k]
}

Write-Host "shape   : gtceu:smd_capacitor (16x16)"
Write-Host "palette : MI overdrive_module ($($miTones.Count) tones)"
Write-Host "grey : GT $($gtGrey.Count) -> MI $($miGrey.Count)"
Write-Host "cool : GT $($gtTeal.Count) teal -> MI $($miCool.Count) cyan"
Write-Host ''

# The cylinder face: the teal cells. Their centroid is the orbit centre.
# The TOP FACE of the cylinder, which is the only part the particle travels over.
#
# The cylinder is drawn as an ellipse seen from above, sitting on a short side wall:
#
#     rows 1-6   top face   -- the bright disc, with a darker 85,116,121 rim at its edge
#     rows 7-9   side wall  -- the darker 62,93,98 / 43,74,79 band below it
#
# Only the top face carries the orbit; the side wall is unchanged in every frame, as requested.
#
# The boundary is found from the art rather than hard-coded to "row 6": the side wall is where the cool
# tones turn markedly darker, so the split is placed at the first row whose mean cool luminance drops below
# a threshold. That keeps working if the artwork shifts by a row.
$faceCells = @{}
$coolRows = @{}
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $t = [pscustomobject]@{ R = $c.R; G = $c.G; B = $c.B }
        if (-not (Test-Cool -T $t)) { continue }
        if (-not $coolRows.ContainsKey($y)) { $coolRows[$y] = New-Object System.Collections.Generic.List[double] }
        $coolRows[$y].Add(($c.R + $c.G + $c.B) / 3.0)
    }
}

# The cylinder's top face, rows 1..6 on the shipped artwork.
#
# The boundary is stated outright rather than inferred. Three attempts at deriving it from luminance all
# landed on a different row: a flat threshold of 120 put the wall start on the rim row (empty face), 150 ran
# on to row 7, and "clearly off the plateau" stopped early at row 5. The rows involved are 107 (rim), then
# 181 184 189 194 (the disc), then 159 163 144 (the rounded shoulder) and 65 (the base), so no single
# luminance rule separates the disc from the shoulder cleanly.
#
# The boundary was confirmed with the user as rows 1-6, so it is written down. A sanity check below still
# verifies that the rows it selects really do carry cool tones, so a badly mismatched source fails loudly
# instead of animating the wrong band.
$topFaceFirstRow = 1
$topFaceLastRow  = 6

$sumX = 0.0; $sumY = 0.0
for ($y = $topFaceFirstRow; $y -le $topFaceLastRow; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $t = [pscustomobject]@{ R = $c.R; G = $c.G; B = $c.B }
        if (Test-Cool -T $t) {
            $faceCells["$x,$y"] = $true
            $sumX += $x; $sumY += $y
        }
    }
}
if ($faceCells.Count -eq 0) { $shape.Dispose(); throw "no cylinder face cells found" }
$cx = $sumX / $faceCells.Count
$cy = $sumY / $faceCells.Count

Write-Host ("top face rows : {0} .. {1}" -f $topFaceFirstRow, $topFaceLastRow)
Write-Host ("orbit face    : {0} cells, centre ({1:N1}, {2:N1})" -f $faceCells.Count, $cx, $cy)
Write-Host ("animation     : one particle, {0} frames x {1} ticks, tail {2:N1} rad" -f $FrameCount, $FrameTime, $TailSpan)
Write-Host ''

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $shape.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

$bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$base = @{}

for ($f = 0; $f -lt $FrameCount; $f++) {
    $phase = 2.0 * [math]::PI * $f / $FrameCount

    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $shape.GetPixel($x, $y)
            if ($c.A -le 16) {
                $bmp.SetPixel($x, $f * 16 + $y, $c)
                continue
            }

            $t = $toneMap["$($c.R),$($c.G),$($c.B)"]
            $key = "$x,$y"

            if (-not $faceCells.ContainsKey($key)) {
                # Not on the cylinder face: the ported colour, unchanged in every frame.
                $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
                continue
            }

            # Angular distance behind the particle, wrapped to (-pi, pi].
            $cellAngle = [math]::Atan2($y - $cy, $x - $cx)
            $delta = $phase - $cellAngle
            while ($delta -gt [math]::PI) { $delta -= 2.0 * [math]::PI }
            while ($delta -lt -[math]::PI) { $delta += 2.0 * [math]::PI }

            # The particle sits at delta = 0 and the tail trails behind it. Cells AHEAD of the particle
            # (delta < 0) get nothing, so the comet has a clean leading edge.
            $k = 0.0
            if ($delta -ge 0 -and $delta -le $TailSpan) {
                $k = (1.0 - $delta / $TailSpan) * $ParticleStrength
            }

            $r = $t.R + (255 - $t.R) * $k
            $g = $t.G + (255 - $t.G) * $k
            $b = $t.B + (255 - $t.B) * $k
            $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, [int]$r, [int]$g, [int]$b))
        }
    }
    # Report which face cell the head is nearest to, so the sweep is visible in the log.
    $hx = $cx + 4.0 * [math]::Cos($phase)
    $hy = $cy + 4.0 * [math]::Sin($phase)
    Write-Host ("  frame {0,2} : particle at ({1,4:N1}, {2,4:N1})" -f $f, $hx, $hy)
}
$shape.Dispose()

$tmp = "$Target.new"
$bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

$meta = @"
{
  "animation": {
    "frametime": $FrameTime
  }
}
"@
[System.IO.File]::WriteAllText("$Target.mcmeta", $meta)

Write-Host ''
Write-Host "wrote overdrive_module.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
