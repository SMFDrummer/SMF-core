# Build modern_industrialization:analog_circuit from gtceu:micro_processor, with the animation
# borrowed from gtceu:crystal_processor.
#
# Three parts:
#   1. SHAPE     : gtceu:micro_processor (native 16x16, static)
#   2. COLOUR    : Modern Industrialization's own analog_circuit palette
#   3. ANIMATION : the expanding-cross burst from gtceu:crystal_processor
#
# The animation, decoded from crystal_processor:
#   * its strip is 16x112 -- SEVEN frames;
#   * frame 0 is the resting state and is held for 35 ticks;
#   * only 18 pixels ever change, and they form TWO EXPANDING CROSSES (plus-signs), each played as a
#     three-step burst:
#
#         burst 1, centred on (5,6):   f1 = 1 cell at the centre
#                                      f2 = the 4 cells one step out
#                                      f3 = the 4 cells two steps out
#         burst 2, centred on (10,7):  f4, f5, f6 repeat the identical shape
#
#     so the light radiates outward from a point, twice, at two different points. That reads far
#     better than a blink because each step is a growing shape rather than isolated dots.
#   * its mcmeta is a hand-authored timeline, reproduced here exactly:
#         frame 0 for 35 ticks, then 1, 2, 2, 3, 3, then frame 0 for 35 again, then 4, 5, 5, 6, 6.
#     The doubled entries make each ring flash twice before the next, which is what gives the pulse.
#
# Colour handling: the lit cells are blended from their OWN colour towards a bright accent rather than
# replaced with a flat colour. The burst cells have very different resting brightnesses, so a flat fill
# would erase that variation and make each lit cell look pasted on. The accent is a warm near-white
# taken from MI's own ramp, so the pulse stays in the item's palette.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-analog-circuit.ps1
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
$Target  = Join-Path $ItemDir 'analog_circuit.png'

$ShapeSrc = Join-Path $GtItem 'micro_processor.png'

# The palette source for MI's colours.
#
# This must NOT be the target file. The first version read $Target, which meant re-running the script
# after a successful build read the PREVIOUS run's output as the palette -- so the "MI palette" silently
# became the script's own result, and the second run mapped the colours onto themselves.
#
# The pristine original is kept at the path below, captured before the target was first overwritten.
$PaletteSrc = Join-Path $PSScriptRoot '_analog_circuit_palette.png'

foreach ($f in @($ShapeSrc, $Target)) {
    if (-not (Test-Path $f)) { throw "not found: $f" }
}

# If the pristine palette copy is missing, take one from the current target ONLY when the target is
# still a plain 16x16 (i.e. has not been animated yet). Otherwise refuse rather than silently
# re-mapping colours onto themselves.
if (-not (Test-Path $PaletteSrc)) {
    $probe = [System.Drawing.Bitmap]::FromFile($Target)
    $isPristine = ($probe.Width -eq 16 -and $probe.Height -eq 16)
    $probe.Dispose()
    if (-not $isPristine) {
        throw "palette source missing and the target is already animated; cannot recover MI's palette"
    }
    Copy-Item -LiteralPath $Target -Destination $PaletteSrc -Force
    Write-Host "seeded palette source: _analog_circuit_palette.png"
}

$NeutralChroma = 20
$FrameCount = 7

# The two bursts, transcribed from crystal_processor.
#
#   burst 1, centred on (5,6):  one cell, then the 4 cells one step out, then the 4 cells two steps out
#   burst 2, centred on (10,7): the identical shape, at a second location
#
# Written as two blocks rather than one nested structure because the cell lists are indexed directly
# below, and nesting them inside hashtable members made PowerShell unwrap the single-cell arrays.
$Burst1Centre = @(5, 6)
$Burst2Centre = @(10, 7)

# Frame index -> lit cells. Frame 0 is the resting state.
#
# The single-cell frames use the unary comma operator (`,@(5,6)`) to stay a one-element LIST.
#
# Without the comma PowerShell unwraps @(@(5,6)) into a flat @(5,6), and then `foreach ($pt in ...)`
# yields the two Int32s 5 and 6 separately instead of the coordinate pair -- so $pt[0] indexed an Int32
# and the script died with "Unable to index into an object of type System.Int32". The comma pins the
# nesting.
$LitByFrame = @{
    0 = @()
    1 = @(,@(5, 6))
    2 = @(@(5, 5), @(4, 6), @(6, 6), @(5, 7))
    3 = @(@(5, 4), @(3, 6), @(7, 6), @(5, 8))
    4 = @(,@(10, 7))
    5 = @(@(10, 6), @(9, 7), @(11, 7), @(10, 8))
    6 = @(@(10, 5), @(8, 7), @(12, 7), @(10, 9))
}

# crystal_processor's exact timeline.
$Timeline = @(
    @{ Index = 0; Time = 35 },
    @{ Index = 1 },
    @{ Index = 2 },
    @{ Index = 2 },
    @{ Index = 3 },
    @{ Index = 3 },
    @{ Index = 0; Time = 35 },
    @{ Index = 4 },
    @{ Index = 5 },
    @{ Index = 5 },
    @{ Index = 6 },
    @{ Index = 6 }
)

# ---------------------------------------------------------------- helpers

function Get-ToneRamps {
    param([Parameter(Mandatory)]$Bitmap)

    $seen = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $seen["$($c.R),$($c.G),$($c.B)"] = @{ R = $c.R; G = $c.G; B = $c.B }
        }
    }
    $neutral = New-Object System.Collections.Generic.List[object]
    $colored = New-Object System.Collections.Generic.List[object]
    foreach ($k in $seen.Keys) {
        $v = $seen[$k]
        $mx = [math]::Max($v.R, [math]::Max($v.G, $v.B))
        $mn = [math]::Min($v.R, [math]::Min($v.G, $v.B))
        $o = [pscustomobject]@{ R = $v.R; G = $v.G; B = $v.B; Lum = ($v.R * 0.299 + $v.G * 0.587 + $v.B * 0.114) }
        if (($mx - $mn) -lt $NeutralChroma) { $neutral.Add($o) } else { $colored.Add($o) }
    }
    return @{
        Neutral = @($neutral | Sort-Object -Property Lum)
        Colored = @($colored | Sort-Object -Property Lum)
    }
}

function New-ToneMap {
    param([Parameter(Mandatory)]$Source, [Parameter(Mandatory)]$Target)
    $m = @{}
    if ($Source.Count -eq 0 -or $Target.Count -eq 0) { return $m }
    for ($i = 0; $i -lt $Source.Count; $i++) {
        $rank = if ($Source.Count -gt 1) { $i / ($Source.Count - 1) } else { 0 }
        $ti = [int][math]::Round($rank * ($Target.Count - 1))
        if ($ti -ge $Target.Count) { $ti = $Target.Count - 1 }
        $m["$($Source[$i].R),$($Source[$i].G),$($Source[$i].B)"] = $Target[$ti]
    }
    return $m
}

# ---------------------------------------------------------------- read sources

$shape = [System.Drawing.Bitmap]::FromFile($ShapeSrc)
$mi = [System.Drawing.Bitmap]::FromFile($PaletteSrc)
$miRamps = Get-ToneRamps -Bitmap $mi
$mi.Dispose()
$gtRamps = Get-ToneRamps -Bitmap $shape

$warmMap = New-ToneMap -Source $gtRamps.Colored -Target $miRamps.Colored
$neutralMap = New-ToneMap -Source $gtRamps.Neutral -Target $miRamps.Neutral

$toneMap = @{}
foreach ($k in $warmMap.Keys) { $toneMap[$k] = $warmMap[$k] }
foreach ($k in $neutralMap.Keys) { $toneMap[$k] = $neutralMap[$k] }

Write-Host "shape        : gtceu:micro_processor (16x16 static)"
Write-Host "animation    : gtceu:crystal_processor ($FrameCount frames, 18 animated pixels, 2 bursts)"
Write-Host "palette      : modern_industrialization:analog_circuit"
Write-Host ''
Write-Host "GT tones     : $($gtRamps.Colored.Count) warm + $($gtRamps.Neutral.Count) neutral"
Write-Host "MI tones     : $($miRamps.Colored.Count) warm + $($miRamps.Neutral.Count) neutral"
Write-Host ''

# Every burst cell must exist on the shape.
#
# The check walks $LitByFrame rather than $Bursts. Reading cells back out of a hashtable member is
# unreliable: PowerShell unwraps single-element arrays in that position, so @(@(5,6)) came back as the
# pair (5,6) rather than a list containing it, and $pt[0] then indexed an Int32. $LitByFrame is a plain
# hashtable of arrays and indexes predictably.
foreach ($f in $LitByFrame.Keys) {
    foreach ($pt in $LitByFrame[$f]) {
        if ($shape.GetPixel($pt[0], $pt[1]).A -le 16) {
            $fx = $pt[0]; $fy = $pt[1]
            $shape.Dispose()
            throw "frame ${f}: cell (${fx},${fy}) is transparent on the shape"
        }
    }
}

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $shape.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

# The resting frame, recoloured onto MI's palette.
$base = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { $base.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
        $t = $toneMap["$($c.R),$($c.G),$($c.B)"]
        if (-not $t) { throw "no mapping for tone ($($c.R),$($c.G),$($c.B))" }
        $base.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
    }
}
$shape.Dispose()

# The lit accent.
#
# It must be strictly brighter than every tone in the resting palette. Using MI's own brightest tone
# (255,253,224) failed: three of the burst cells -- (6,6), (7,6) and (8,7) -- already rest at exactly
# that colour, so blending them towards it changed nothing and those three cells never lit. The result
# was bursts of 3 cells instead of 4.
#
# Pure white avoids the trap, since nothing in MI's palette reaches it. The blend is applied from each
# cell's OWN colour rather than as a flat fill, so the burst still keeps the texture's shading variation
# and does not look pasted on.
$accent = [pscustomobject]@{ R = 255; G = 255; B = 255 }
$LitBlend = 0.80

$bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($f = 0; $f -lt $FrameCount; $f++) {
    $baseY = $f * 16
    $lit = @{}
    foreach ($pt in $LitByFrame[$f]) { $lit["$($pt[0]),$($pt[1])"] = $true }

    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $base.GetPixel($x, $y)
            if ($lit.ContainsKey("$x,$y")) {
                # Blend from the cell's own colour so the burst keeps the texture's shading variation.
                $r = [int]($c.R + ($accent.R - $c.R) * $LitBlend)
                $g = [int]($c.G + ($accent.G - $c.G) * $LitBlend)
                $b = [int]($c.B + ($accent.B - $c.B) * $LitBlend)
                $bmp.SetPixel($x, $baseY + $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
            } else {
                $bmp.SetPixel($x, $baseY + $y, [System.Drawing.Color]::FromArgb($c.A, $c.R, $c.G, $c.B))
            }
        }
    }
    Write-Host ("  frame $f : $($lit.Count) lit" + $(if ($lit.Count -eq 0) { ' (rest)' } else { '' }))
}
$base.Dispose()

$tmp = "$Target.new"
$bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

# crystal_processor's exact timeline.
$entries = foreach ($e in $Timeline) {
    if ($e.ContainsKey('Time')) { "      { ""index"": $($e.Index), ""time"": $($e.Time) }" }
    else { "      $($e.Index)" }
}
$meta = @"
{
  "animation": {
    "frametime": 1,
    "interpolate": false,
    "frames": [
$($entries -join ",`n")
    ]
  }
}
"@
[System.IO.File]::WriteAllText("$Target.mcmeta", $meta)

Write-Host ''
Write-Host "wrote analog_circuit.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
