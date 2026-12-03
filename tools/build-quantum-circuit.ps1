# Rebuild modern_industrialization:quantum_circuit with a metal frame and blue pins.
#
# Requested, on top of the previous wetware_processor port:
#   1. keep the grey METAL FRAME on the outside of the main body;
#   2. make the PINS blue;
#   3. take both colours from modern_industrialization:cooling_cell.
#
# Structure, decoded from gtceu:wetware_processor. Its palette carries exactly two coloured families, and
# they map onto the two requested parts:
#
#   * the RED-HOT family -- (204,38,38), (218,60,45), (234,83,50), green/red ratio 0.19-0.35 -- occupies
#     the upper ring of the shape, rows 3-9. That is the metal frame.
#   * the TAN family -- (58,35,26) .. (252,184,130), ratio 0.60-0.77 -- forms the outer shell and the
#     descending leads in rows 7-14. That is the housing plus the pins.
#
# A green/red ratio cleanly separates the two (0.19-0.35 against 0.60-0.77), so the parts are identified
# by measurement rather than by hand-listing cells.
#
# Colours, taken from cooling_cell:
#   * GREY ramp  (37,41,46) .. (120,135,149)  -> the metal frame
#   * BLUE ramp  (51,113,229) .. (146,224,255) -> the pins
#   * PURPLE ramp, MI's own quantum_circuit purples -> the main body, unchanged from the previous pass
#
# The animation from wetware_processor is preserved: 9 frames, and each pixel keeps its own brightness
# trajectory. Colours are resolved by BLENDING between the two neighbouring ramp tones, not by rounding to
# the nearest one -- rounding flattened four of the twelve animated cells, because their whole variation
# (18 luminance) fell inside a single tone.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-quantum-circuit.ps1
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
$Target  = Join-Path $ItemDir 'quantum_circuit.png'
$ShapeSrc = Join-Path $GtItem 'wetware_processor.png'
$CoolingSrc = Join-Path $ItemDir 'cooling_cell.png'
$PaletteCache = Join-Path $PSScriptRoot '_palette_quantum_circuit.png'

foreach ($f in @($ShapeSrc, $CoolingSrc, $Target)) {
    if (-not (Test-Path $f)) { throw "not found: $f" }
}

$FrameCount = 9

# The row where the descending leads begin. Below this row the shape tapers 8 -> 6 -> 4 -> 2 cells, which
# is the classic lead shape; above it, the tan pixels are the surrounding shell. Measured from the source.
$PinTopRow = 11

# wetware_processor's exact timeline.
$Timeline = @(
    @{ Index = 0; Time = 40 },
    @{ Index = 1 }, @{ Index = 2; Time = 30 }, @{ Index = 3 },
    @{ Index = 4; Time = 40 }, @{ Index = 3 }, @{ Index = 2; Time = 20 }, @{ Index = 1 },
    @{ Index = 0; Time = 40 },
    @{ Index = 5 }, @{ Index = 6; Time = 60 }, @{ Index = 7 },
    @{ Index = 8; Time = 30 }, @{ Index = 5 }
)

if (-not (Test-Path $PaletteCache)) {
    $probe = [System.Drawing.Bitmap]::FromFile($Target)
    $ok = ($probe.Width -eq 16 -and $probe.Height -eq 16)
    $probe.Dispose()
    if (-not $ok) { throw "target is not a plain 16x16 and no palette cache exists" }
    Copy-Item -LiteralPath $Target -Destination $PaletteCache -Force
    Write-Host "seeded palette cache: _palette_quantum_circuit.png"
}

# ---------------------------------------------------------------- helpers

<#
  Distinct opaque tones of a bitmap, sorted by luminance.

  Sorting is on objects carrying their own luminance. Sorting bare colour strings with a script block that
  looks the luminance up in a hashtable does not work -- the block does not receive the key as expected, so
  the order comes out arbitrary.
#>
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

  Blending between the two bracketing tones rather than rounding to the nearest preserves small variations.
  That matters here: four of the twelve animated cells vary by only 18 luminance, which rounding would
  collapse onto a single tone and freeze.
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

$cooling = [System.Drawing.Bitmap]::FromFile($CoolingSrc)
$coolTones = Get-Tones -Bitmap $cooling
$cooling.Dispose()

# cooling_cell's grey ramp: near-equal channels, dark to mid.
$greyRamp = @($coolTones | Where-Object {
    $mx = [math]::Max($_.R, [math]::Max($_.G, $_.B))
    $mn = [math]::Min($_.R, [math]::Min($_.G, $_.B))
    ($mx - $mn) -lt 20
})
# cooling_cell's blue ramp: blue leads red, and red is NOT a large fraction of blue (that excludes the
# purple tones, whose red fraction is high).
$blueRamp = @($coolTones | Where-Object {
    $_.B -gt $_.R -and ($_.R / [math]::Max(1.0, $_.B)) -lt 0.60
})

# The body keeps MI's own purples from the board's palette.
$mi = [System.Drawing.Bitmap]::FromFile($PaletteCache)
$miTones = Get-Tones -Bitmap $mi
$mi.Dispose()
$purpleRamp = @($miTones | Where-Object {
    $_.B -gt $_.R -and ($_.R / [math]::Max(1.0, $_.B)) -ge 0.60
})

if ($greyRamp.Count -lt 2)   { $shape.Dispose(); throw "cooling_cell has too few grey tones" }
if ($blueRamp.Count -lt 2)   { $shape.Dispose(); throw "cooling_cell has too few blue tones" }
if ($purpleRamp.Count -lt 3) { $shape.Dispose(); throw "MI palette has too few purple tones" }

Write-Host "shape        : gtceu:wetware_processor (16x$($FrameCount * 16), $FrameCount frames)"
Write-Host "colours      : modern_industrialization:cooling_cell + MI purple for the body"
Write-Host ''
Write-Host 'grey   (metal frame): ' + (($greyRamp   | ForEach-Object { "($($_.R),$($_.G),$($_.B))" }) -join ' ')
Write-Host 'blue   (pins)       : ' + (($blueRamp   | ForEach-Object { "($($_.R),$($_.G),$($_.B))" }) -join ' ')
Write-Host 'purple (body)       : ' + (($purpleRamp | ForEach-Object { "($($_.R),$($_.G),$($_.B))" }) -join ' ')
Write-Host ''

# Luminance ranges of each family in the SOURCE, so each ramp is used across its own full span.
function Get-Range {
    param($Bitmap, [double]$MinRatio, [double]$MaxRatio, [int]$Frames)
    $mn = 999.0; $mx = -1.0
    for ($f = 0; $f -lt $Frames; $f++) {
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $c = $Bitmap.GetPixel($x, $f * 16 + $y)
                if ($c.A -le 16) { continue }
                $ratio = $c.G / [math]::Max(1.0, $c.R)
                if ($ratio -lt $MinRatio -or $ratio -ge $MaxRatio) { continue }
                $l = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
                if ($l -lt $mn) { $mn = $l }
                if ($l -gt $mx) { $mx = $l }
            }
        }
    }
    return @{ Min = $mn; Max = $mx }
}

# frame family = low green/red ratio; pin+shell family = high ratio
$frameRange = Get-Range -Bitmap $shape -MinRatio 0.0 -MaxRatio 0.5 -Frames $FrameCount
$pinRange   = Get-Range -Bitmap $shape -MinRatio 0.5 -MaxRatio 99.0 -Frames $FrameCount
Write-Host "frame family luminance range: $([int]$frameRange.Min) .. $([int]$frameRange.Max)"
Write-Host "pin   family luminance range: $([int]$pinRange.Min) .. $([int]$pinRange.Max)"
Write-Host ''

if ($frameRange.Max -lt 0 -or $pinRange.Max -lt 0) { $shape.Dispose(); throw "a source family was not found" }

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $shape.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

$out = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$counts = @{ frame = 0; pin = 0; body = 0 }

for ($f = 0; $f -lt $FrameCount; $f++) {
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $shape.GetPixel($x, $f * 16 + $y)
            if ($c.A -le 16) {
                $out.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                continue
            }
            $l = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
            $ratio = $c.G / [math]::Max(1.0, $c.R)

            if ($ratio -lt 0.5) {
                # Metal frame: the red-hot family forms the upper ring.
                $t = Resolve-RampColor -Ramp $greyRamp -Lum $l -SrcMin $frameRange.Min -SrcMax $frameRange.Max
                $counts.frame++
            }
            elseif ($y -ge $PinTopRow) {
                # Pins: the descending leads, identified by POSITION.
                #
                # The tan family covers both the outer shell and the leads. Sending the whole family to blue
                # left the board with no purple at all (measured: 718 blue pixels, 0 purple). The leads are
                # the narrow run at the bottom -- rows 11 to 14 taper from 8 cells down to 2, the classic
                # lead shape -- so only those rows take the blue ramp.
                $t = Resolve-RampColor -Ramp $blueRamp -Lum $l -SrcMin $pinRange.Min -SrcMax $pinRange.Max
                $counts.pin++
            }
            else {
                # Body and shell: MI's purples.
                $t = Resolve-RampColor -Ramp $purpleRamp -Lum $l -SrcMin $pinRange.Min -SrcMax $pinRange.Max
                $counts.body++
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

Write-Host "pixels: frame $($counts.frame), pin/shell $($counts.pin)"
Write-Host "wrote quantum_circuit.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
