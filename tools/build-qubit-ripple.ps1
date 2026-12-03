# Animate modern_industrialization:qubit with a circular ripple expanding from the centre.
#
# Requested: keep MI's OWN qubit texture -- no GregTech porting -- and add the kind of outward circular
# ripple that gtceu:data_orb uses.
#
# The base art is MI's original qubit, read from the mod source. Its colours are used UNCHANGED; the
# animation only brightens cells as a ring passes over them, so the texture's own blue-violet gradient
# survives intact.
#
# The ripple, modelled on data_orb's measured behaviour: a ring starts at the centre and sweeps outward to
# the rim. Measured on data_orb, each frame transition touches cells whose average distance from the centre
# grows steadily (2.8 -> 3.2 -> 4.2 -> 4.9 -> 5.3), which is exactly this pattern.
#
# Implementation:
#   * distance is measured from the disc's centre, using the actual cell centres so the ring stays circular;
#   * the ring has a soft profile (a raised cosine across its half-width), so it reads as a glow rather than
#     a hard circle;
#   * the cycle runs 8 frames from radius 0 to past the rim, and each frame's ring is a full ring -- a
#     travelling wave -- rather than a permanent brightening;
#   * the last frame's ring is already outside the disc and frame 0's is at the centre at zero strength, so
#     the loop closes cleanly.
#
# Frame 0 is at rest and is therefore a byte-for-byte copy of the original texture.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-qubit-ripple.ps1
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

$ItemDir = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$Target  = Join-Path $ItemDir 'qubit.png'
$MiOriginal = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/main/resources/assets/modern_industrialization/textures/item/qubit.png'
$SourceCache = Join-Path $PSScriptRoot '_src_qubit.png'

$FrameCount = 8
$FrameTime  = 4

# How far the ring lifts a cell at its crest. Moderate: the disc is already bright in places, and a strong
# lift would blow those cells to white and erase the gradient.
$RippleStrength = 0.30

# Ring half-width in cell units. The disc's radius is about 6, so a half-width near 2 covers roughly a third
# of it at a time and reads as a travelling band rather than a full-disc flash.
$RingWidth = 2.0

# Where the ring starts and finishes.
#
# The disc's opaque cells reach a radius of 7.07, measured. Both ends of the sweep must therefore place the
# ring where it has NO effect, or the animation starts mid-glow and the loop will not close:
#
#   start at -RingWidth  -> the ring's entire profile lies inside the centre, so the nearest cell (d = 0)
#                           sits exactly at the half-width and receives zero lift. Frame 0 is then a
#                           byte-for-byte copy of the original.
#   end at 7.07 + RingWidth -> the ring has fully left the disc, so the last frame is also at rest and the
#                           cycle closes seamlessly.
#
# An earlier version used -1 and 7, which left frame 0 lifting 21 pixels and frame 7 still brightening the
# rim: neither end was clean.
$RingStart = -2.0    # = -RingWidth
$RingEnd = 9.1       # = 7.07 + RingWidth, rounded up

# ---------------------------------------------------------------- source

if (-not (Test-Path $SourceCache)) {
    if (-not (Test-Path $MiOriginal)) { throw "MI qubit original not found: $MiOriginal" }
    Copy-Item -LiteralPath $MiOriginal -Destination $SourceCache -Force
    Write-Host "seeded source cache: _src_qubit.png"
}

$img = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $SourceCache).Path)
if ($img.Width -ne 16 -or $img.Height -ne 16) {
    $w = $img.Width; $h = $img.Height
    $img.Dispose()
    throw "source is ${w}x${h}, expected 16x16"
}

Write-Host "source       : MI qubit original (colours used unchanged)"
Write-Host "ripple       : ring from radius $RingStart to $RingEnd, half-width $RingWidth, strength $RippleStrength"
Write-Host "cycle        : $FrameCount frames x $FrameTime ticks = $($FrameCount * $FrameTime) ticks"
Write-Host ''

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $img.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

$bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($f = 0; $f -lt $FrameCount; $f++) {
    $ringRadius = $RingStart + ($RingEnd - $RingStart) * ($f / [double]($FrameCount - 1))
    $peak = 0.0

    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $img.GetPixel($x, $y)
            if ($c.A -le 16) {
                # The source stores colour data inside its fully transparent pixels. Copying them as plain
                # (0,0,0,0) looks identical on screen but is not a faithful copy, and it made frame 0 differ
                # from the original on 20 pixels. Reproducing the source's RGB keeps frame 0 exact.
                $bmp.SetPixel($x, $f * 16 + $y, $c)
                continue
            }

            # Distance from the disc's centre. Cell centres are at x+0.5 / y+0.5, and the disc is centred on
            # (7.5, 7.5), so no offset is needed beyond that.
            $d = [math]::Sqrt([math]::Pow(($x + 0.5) - 7.5, 2) + [math]::Pow(($y + 0.5) - 7.5, 2))

            # Soft ring: full strength at the crest, tapering to zero at the half-width.
            $k = 0.0
            $delta = $d - $ringRadius
            if ([math]::Abs($delta) -lt $RingWidth) {
                $k = (1.0 + [math]::Cos([math]::PI * $delta / $RingWidth)) / 2.0 * $RippleStrength
            }
            if ($k -gt $peak) { $peak = $k }

            # Blend towards white. Blending preserves each cell's own hue and keeps the gradient readable;
            # a flat overlay would wash the middle of the disc out.
            $r = $c.R + (255 - $c.R) * $k
            $g = $c.G + (255 - $c.G) * $k
            $b = $c.B + (255 - $c.B) * $k

            $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, [int]$r, [int]$g, [int]$b))
        }
    }
    Write-Host ("  frame {0} : ring radius {1,4:N1}  peak lift {2:N3}" -f $f, $ringRadius, $peak)
}
$img.Dispose()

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
Write-Host "wrote qubit.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
