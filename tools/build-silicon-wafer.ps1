# Build modern_industrialization:silicon_wafer from gtceu:silicon_wafer, with a diagonal sheen sweep.
#
# Requested: GregTech's shape with MI's colours, plus a soft diagonal light band sweeping across the wafer.
#
# Colour: a plain rank map onto MI's own silicon_wafer palette. That palette is a SINGLE GRADIENT (chroma
# climbing 12 -> 50 with luminance, from near-grey to blue), not two families, so all six tones are used as
# one ramp.
#
# Animation, designed here because the GregTech source is static (16x16, no mcmeta):
#
#   * the band runs at 45 degrees -- the sweep coordinate is (x + y), so the bright line travels from the
#     top-left corner to the bottom-right corner;
#   * a raised cosine gives the band a soft profile rather than a hard edge, so it reads as a sheen;
#   * the cycle is 16 frames, and (x + y) spans 0..30 across the disc, so the band crosses fully in one
#     cycle and the loop closes seamlessly -- at frame 0 the band is off one corner and at the last frame it
#     is off the other, both of which are indistinguishable from no band;
#   * the lift is deliberately small ($SheenStrength 0.22). A wafer is a dark matte disc; a strong highlight
#     would look like a glowing LED rather than reflected light.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-silicon-wafer.ps1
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
$Target  = Join-Path $ItemDir 'silicon_wafer.png'
$ShapeSrc = Join-Path $GtItem 'silicon_wafer.png'
$PaletteCache = Join-Path $PSScriptRoot '_palette_silicon_wafer.png'

foreach ($f in @($ShapeSrc, $Target)) {
    if (-not (Test-Path $f)) { throw "not found: $f" }
}

$FrameCount = 16
$FrameTime  = 3
$SheenStrength = 0.22    # gentle: the wafer is matte, not a light source
$BandWidth = 4.0         # half-width of the soft band, in (x + y) units

if (-not (Test-Path $PaletteCache)) {
    $probe = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile($Target)
    $ok = ($probe.Width -eq 16 -and $probe.Height -eq 16)
    $probe.Dispose()
    if (-not $ok) { throw "target is not a plain 16x16 and no palette cache exists" }
    Copy-Item -LiteralPath $Target -Destination $PaletteCache -Force
    Write-Host "seeded palette cache: _palette_silicon_wafer.png"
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
    return @{
        R = [int][math]::Round($a.R + ($b.R - $a.R) * $frac)
        G = [int][math]::Round($a.G + ($b.G - $a.G) * $frac)
        B = [int][math]::Round($a.B + ($b.B - $a.B) * $frac)
    }
}

# ---------------------------------------------------------------- read sources

$shape = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $ShapeSrc).Path)
if ($shape.Width -ne 16 -or $shape.Height -ne 16) {
    $w = $shape.Width; $h = $shape.Height
    $shape.Dispose()
    throw "shape is ${w}x${h}, expected 16x16"
}

$mi = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $PaletteCache).Path)
$miTones = Get-Tones -Bitmap $mi
$mi.Dispose()
if ($miTones.Count -lt 4) { $shape.Dispose(); throw "MI palette has too few tones ($($miTones.Count))" }

# Source luminance range.
$srcMin = 999.0; $srcMax = -1.0
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $l = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
        if ($l -lt $srcMin) { $srcMin = $l }
        if ($l -gt $srcMax) { $srcMax = $l }
    }
}

Write-Host "shape        : gtceu:silicon_wafer (16x16, static source)"
Write-Host "palette      : MI silicon_wafer ($($miTones.Count) tones, single gradient)"
Write-Host "source range : luminance $([int]$srcMin) .. $([int]$srcMax)"
Write-Host "sheen        : 45-degree band at (x + y), width $BandWidth, strength $SheenStrength"
Write-Host "cycle        : $FrameCount frames x $FrameTime ticks = $($FrameCount * $FrameTime) ticks"
Write-Host ''

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $shape.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

# The recoloured base, built once.
$base = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { $base.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
        $l = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
        $t = Resolve-RampColor -Ramp $miTones -Lum $l -SrcMin $srcMin -SrcMax $srcMax
        $base.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
    }
}
$shape.Dispose()

# (x + y) ranges 0..30 over the canvas; the band travels that span plus its own width at each end, so it
# starts fully off one corner and finishes fully off the other.
$sweepSpan = 30.0 + 2 * $BandWidth

$bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($f = 0; $f -lt $FrameCount; $f++) {
    $centre = -$BandWidth + $sweepSpan * ($f / [double]$FrameCount)
    $peak = 0.0

    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $base.GetPixel($x, $y)
            if ($c.A -le 16) {
                $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                continue
            }

            # Soft band: a raised cosine centred on the sweep position, falling to zero at the band edge.
            $d = ($x + $y) - $centre
            $k = 0.0
            if ([math]::Abs($d) -lt $BandWidth) {
                $k = (1.0 + [math]::Cos([math]::PI * $d / $BandWidth)) / 2.0 * $SheenStrength
            }
            if ($k -gt $peak) { $peak = $k }

            # Lift towards white only slightly; scaling the existing colour keeps the hue and the disc's own
            # shading, which a flat white overlay would flatten.
            $r = $c.R + (255 - $c.R) * $k
            $g = $c.G + (255 - $c.G) * $k
            $b = $c.B + (255 - $c.B) * $k

            $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, [int]$r, [int]$g, [int]$b))
        }
    }
    Write-Host ("  frame {0,2} : band centre {1,5:N1}  peak lift {2:N3}" -f $f, $centre, $peak)
}
$base.Dispose()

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
Write-Host "wrote silicon_wafer.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
