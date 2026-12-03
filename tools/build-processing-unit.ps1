# Build modern_industrialization:processing_unit from gtceu:wetware_processor_assembly.
#
# Requested: GregTech's shape and animation, with a four-region colour map:
#
#     top-left pins      white -> emerald green
#     bottom-right pins  white -> diamond blue
#     outer frame        brown -> stainless steel grey
#     centre + animation  -> MI's own processing_unit_board colours
#
# Structure, decoded from gtceu:wetware_processor_assembly (16x112, SEVEN frames):
#   * its palette holds exactly three visual groups, separated by the green/red ratio:
#         NEUTRAL   (174,174,174) (215,215,215) (245,245,245)   ratio 1.00  -- the PINS, 20 cells
#         RED-HOT   (189,34,47) .. (234,83,50)                  ratio 0.18-0.35 -- the CENTRE, 30 cells
#         TAN/BROWN (58,35,26) .. (173,134,129)                 ratio 0.60-0.78 -- the FRAME, 60 cells
#   * the 20 pin cells sit on two opposite edges, split by an anti-diagonal (x - y):
#         upper-left  -- (7,3) (5,4) (3,5) (1,6) and neighbours
#         lower-right -- (13,8) (11,9) (14,9) ... (8,13)
#     so the two pin groups are told apart by position, using the line x - y.
#   * ELEVEN pixels animate, in the centre, and the mcmeta is a hand-authored timeline.
#
# The animation is taken from THIS source (wetware_processor_assembly), not from
# processing_unit_board: its timeline, frame count and animated cells all come from here. Only the
# COLOURS for the animated pixels are borrowed from the newly-made processing_unit_board.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-processing-unit.ps1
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
$Target  = Join-Path $ItemDir 'processing_unit.png'
$ShapeSrc = Join-Path $GtItem 'wetware_processor_assembly.png'
$ColorRef = Join-Path $ItemDir 'processing_unit_board.png'
$PaletteCache = Join-Path $PSScriptRoot '_palette_processing_unit.png'

foreach ($f in @($ShapeSrc, $ColorRef, $Target)) {
    if (-not (Test-Path $f)) { throw "not found: $f" }
}

$FrameCount = 7

# Bevel parameters for the frame's side edges.
#
# |x - y| is small along the shape's main diagonal and grows towards the lower-left and upper-right
# edges, so it measures how far a cell sits towards either side. Cells at or beyond $BevelStart are
# darkened, reaching full strength $BevelDepth steps further out.
#
# $BevelFactor scales how far the bevel darkens, and it has to be well under 1. The frame's own darkest
# tone is already (120,126,132), so darkening only down to that step produced a 126-luminance edge that
# barely differed from the surrounding 145-208 greys -- the bevel was applied to 273 cells but read as
# noise rather than a corner. At 0.50 the edge lands near 63, clearly darker than the frame.
$BevelStart = 5
$BevelDepth = 3
$BevelFactor = 0.50

# wetware_processor_assembly's exact timeline.
$Timeline = @(
    @{ Index = 0; Time = 40 },
    @{ Index = 1 }, @{ Index = 2; Time = 20 }, @{ Index = 3 },
    @{ Index = 4; Time = 40 }, @{ Index = 6 }, @{ Index = 3; Time = 20 },
    @{ Index = 2 }, @{ Index = 5; Time = 40 }, @{ Index = 1 }
)

if (-not (Test-Path $PaletteCache)) {
    $probe = [System.Drawing.Bitmap]::FromFile($Target)
    $ok = ($probe.Width -eq 16 -and $probe.Height -eq 16)
    $probe.Dispose()
    if (-not $ok) { throw "target is not a plain 16x16 and no palette cache exists" }
    Copy-Item -LiteralPath $Target -Destination $PaletteCache -Force
    Write-Host "seeded palette cache: _palette_processing_unit.png"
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
  Blend a luminance onto a ramp.

  A two-colour target (such as emerald green, given as one base colour) is expanded to a ramp by
  blending the base towards black and white, so a region still shows shading rather than one flat tone.
#>
function New-RampFromColor {
    param([int]$R, [int]$G, [int]$B, [int]$Steps = 5)
    $ramp = New-Object System.Collections.Generic.List[object]
    for ($i = 0; $i -lt $Steps; $i++) {
        $t = $i / [double][math]::Max(1, ($Steps - 1))
        # Darkest step is 55% of the base, brightest is the base blended 45% toward white.
        if ($t -le 0.5) {
            $k = 0.55 + ($t / 0.5) * 0.45
            $ramp.Add([pscustomobject]@{ R = [int]($R * $k); G = [int]($G * $k); B = [int]($B * $k) })
        } else {
            $k = ($t - 0.5) / 0.5 * 0.45
            $ramp.Add([pscustomobject]@{
                R = [int]($R + (255 - $R) * $k)
                G = [int]($G + (255 - $G) * $k)
                B = [int]($B + (255 - $B) * $k)
            })
        }
    }
    # Returned as a plain array. Wrapping a generic List in the unary comma + array subexpression
    # (, @($ramp)) throws "parameter types do not match", so the list is converted directly.
    return $ramp.ToArray()
}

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

<#
  A luminance range across a chosen group of tones.
#>
function Get-LumRange {
    param($Bitmap, [int]$Frames, [scriptblock]$Predicate)
    $mn = 999.0; $mx = -1.0
    for ($f = 0; $f -lt $Frames; $f++) {
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $c = $Bitmap.GetPixel($x, $f * 16 + $y)
                if ($c.A -le 16) { continue }
                if (-not (& $Predicate $c)) { continue }
                $l = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
                if ($l -lt $mn) { $mn = $l }
                if ($l -gt $mx) { $mx = $l }
            }
        }
    }
    return @{ Min = $mn; Max = $mx }
}

# ---------------------------------------------------------------- read sources

$shape = [System.Drawing.Bitmap]::FromFile($ShapeSrc)
if ($shape.Width -ne 16 -or $shape.Height -ne (16 * $FrameCount)) {
    $w = $shape.Width; $h = $shape.Height
    $shape.Dispose()
    throw "shape is ${w}x${h}, expected 16x$((16 * $FrameCount))"
}

# Region predicates. The three groups are separated by the green/red ratio, measured above.
$isNeutral = { param($c) ($c.G / [math]::Max(1.0, $c.R)) -ge 0.9 }
$isRedHot  = { param($c) ($c.G / [math]::Max(1.0, $c.R)) -lt 0.5 }
$isBrown   = { param($c)
    $r = $c.G / [math]::Max(1.0, $c.R)
    ($r -ge 0.5) -and ($r -lt 0.9)
}

# Target ramps.
#   emerald green  (top-left pins)
#   diamond blue   (bottom-right pins)
#   stainless grey (outer frame)  -- a neutral ramp, so it has no chroma
#   MI processing_unit_board's own tones (centre + animation)
$emeraldRamp = New-RampFromColor -R 46 -G 204 -B 113
$diamondRamp = New-RampFromColor -R 92 -G 200 -B 255
$steelRamp = @(
    [pscustomobject]@{ R = 120; G = 126; B = 132 },
    [pscustomobject]@{ R = 145; G = 151; B = 158 },
    [pscustomobject]@{ R = 170; G = 176; B = 183 },
    [pscustomobject]@{ R = 195; G = 201; B = 208 }
)

$ref = [System.Drawing.Bitmap]::FromFile($ColorRef)
$centreRamp = Get-Tones -Bitmap $ref
$ref.Dispose()

$ranges = @{
    pins  = Get-LumRange -Bitmap $shape -Frames $FrameCount -Predicate $isNeutral
    frame = Get-LumRange -Bitmap $shape -Frames $FrameCount -Predicate $isBrown
    red   = Get-LumRange -Bitmap $shape -Frames $FrameCount -Predicate $isRedHot
}

Write-Host "shape     : gtceu:wetware_processor_assembly (16x$($FrameCount * 16), $FrameCount frames)"
Write-Host "centre ref: MI processing_unit_board ($($centreRamp.Count) tones)"
Write-Host ''
Write-Host "pin luminance range  : $([int]$ranges.pins.Min) .. $([int]$ranges.pins.Max)  (emerald / diamond)"
Write-Host "frame luminance range: $([int]$ranges.frame.Min) .. $([int]$ranges.frame.Max)  (stainless)"
Write-Host "centre luminance     : $([int]$ranges.red.Min) .. $([int]$ranges.red.Max)  (MI palette)"
Write-Host ''

if ($ranges.pins.Max -lt 0 -or $ranges.frame.Max -lt 0 -or $ranges.red.Max -lt 0) {
    $shape.Dispose()
    throw "a source region was not found"
}

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $shape.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

$out = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$counts = @{ tl = 0; br = 0; frame = 0; centre = 0; bevel = 0 }

for ($f = 0; $f -lt $FrameCount; $f++) {
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $shape.GetPixel($x, $f * 16 + $y)
            if ($c.A -le 16) {
                $out.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                continue
            }
            $l = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
            $gr = $c.G / [math]::Max(1.0, $c.R)

            if ($gr -ge 0.9) {
                # Pins. Split by POSITION along the x + y diagonal.
                #
                # An x - y test was tried first and put the groups on the wrong sides: the top-left pins run
                # (7,3) (5,4) (3,5) (1,6), whose x - y values (+4 .. -5) straddle zero and overlap the
                # bottom-right group, so the emerald cells landed lower-left and the diamond cells
                # upper-right -- the exact reverse of what was asked.
                #
                # x + y separates them with a wide margin instead: the top-left pins sum to 7-10 and the
                # bottom-right pins to 18-24, so a cut at 14 sits in the gap.
                if (($x + $y) -le 14) {
                    $t = Resolve-RampColor -Ramp $emeraldRamp -Lum $l -SrcMin $ranges.pins.Min -SrcMax $ranges.pins.Max
                    $counts.tl++
                } else {
                    $t = Resolve-RampColor -Ramp $diamondRamp -Lum $l -SrcMin $ranges.pins.Min -SrcMax $ranges.pins.Max
                    $counts.br++
                }
            }
            elseif ($gr -lt 0.5) {
                # Centre and animation: MI's palette.
                $t = Resolve-RampColor -Ramp $centreRamp -Lum $l -SrcMin $ranges.red.Min -SrcMax $ranges.red.Max
                $counts.centre++
            }
            else {
                # Outer frame: stainless steel grey.
                $t = Resolve-RampColor -Ramp $steelRamp -Lum $l -SrcMin $ranges.frame.Min -SrcMax $ranges.frame.Max

                # Bevel: darken the lower-left and upper-right edges.
                #
                # The shape runs diagonally from upper-left to lower-right, so its two SIDE edges are the
                # lower-left one (small x, large y) and the upper-right one (large x, small y). Darkening
                # those two edges leaves the upper-left and lower-right ends brighter, which reads as a
                # bevelled plate with the light coming from the ends -- giving the shape its corners.
                #
                # The distance used is |x - y|: large on both side edges, near zero along the main
                # diagonal. A ramp of the darkest few steps is applied, not a flat colour, so the bevel
                # keeps the frame's own shading.
                $bevel = [math]::Abs($x - $y)
                if ($bevel -ge $BevelStart) {
                    $strength = [math]::Min(1.0, ($bevel - $BevelStart + 1) / [double]$BevelDepth)
                    $darkest = $steelRamp[0]
                    $t = [pscustomobject]@{
                        R = [int][math]::Round($t.R + ($darkest.R * $BevelFactor - $t.R) * $strength)
                        G = [int][math]::Round($t.G + ($darkest.G * $BevelFactor - $t.G) * $strength)
                        B = [int][math]::Round($t.B + ($darkest.B * $BevelFactor - $t.B) * $strength)
                    }
                    $counts.bevel++
                }
                $counts.frame++
            }

            $out.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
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

Write-Host "pixels: top-left pin $($counts.tl), bottom-right pin $($counts.br), frame $($counts.frame) ($($counts.bevel) bevelled), centre $($counts.centre)"
Write-Host "wrote processing_unit.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
