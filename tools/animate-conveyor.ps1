# Animate modern_industrialization:conveyor from gtceu:lv_conveyor_module.
#
# GregTech ships no animated conveyor to copy. The motion is designed here: the two bright clusters
# at the ends of the belt are its ROLLERS, and a highlight ORBITS each one so they read as turning.
#
# Base art: `gtceu:lv_conveyor_module` (native 16x16), copied through unchanged apart from the
# roller rim pixels.
#
# Wheel geometry (measured). Each roller is a ring with a dark hub in the middle:
#
#     LEFT  x=1..4, y=9..12            RIGHT x=11..14, y=8..12
#       h O O h                          h O O h
#       O h h O                          O h h O
#       O h h O                          O h h O
#       h O O h                          h O O h   (+ an extra row below on the right)
#
# The hub is the 2x2 dark block at the centre; the ring is the eight bright cells around it.
#
# Motion: a highlight travels around each ring, one cell per frame. Because a ring has eight cells
# and the strip has eight frames, the highlight returns to its start exactly once per cycle -- a
# real orbit with no stutter. Both rollers are driven on the SAME frame, since they are two ends of
# one belt and alternating them would read as a fault rather than as rotation.
#
# Each roller's ring is walked in the rotational order measured from its own centre, so the
# highlight goes round rather than jumping between opposite sides.
#
# This script touches ONLY this one item. Nothing else in the pack is modified.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/animate-conveyor.ps1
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

$GtSource = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/item/lv_conveyor_module.png'
$Target   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item/conveyor.png'

if (-not (Test-Path $GtSource)) { throw "source not found: $GtSource" }
if (-not (Test-Path $Target))   { throw "target not found: $Target" }

# Each roller: its ring cells (the eight bright cells around the hub) and its centre, used to order
# the ring rotationally.
$Rollers = @(
    @{
        Name   = 'left'
        Centre = @{ X = 2.5; Y = 10.5 }
        Ring   = @(
            @(2, 9), @(3, 9), @(4, 10), @(4, 11),
            @(3, 12), @(2, 12), @(1, 11), @(1, 10)
        )
    },
    @{
        Name   = 'right'
        Centre = @{ X = 12.5; Y = 9.5 }
        Ring   = @(
            @(12, 8), @(13, 8), @(14, 9), @(14, 10),
            @(13, 11), @(12, 11), @(11, 10), @(11, 9)
        )
    }
)

$FrameCount = 8      # matches the ring size, so the highlight laps exactly once per cycle
$FrameTime  = 2      # 8 frames * 2 = 16 ticks per revolution

# Highlight strength: the rim cell under the highlight is lifted by this fraction OF ITS OWN
# HEADROOM towards full brightness.
#
# Scaling by headroom rather than by a flat multiplier matters here: the ring cells carry quite
# different base values (201, 166, 132), so a flat multiplier lifts the already-bright cells to 255
# and leaves the dimmer ones looking untouched. That made the highlight appear to skip cells and sit
# on the brightest ones for two frames running, instead of advancing one cell per frame. Using the
# remaining headroom makes every cell reach the same visual peak.
$HighlightLevel = 1.0     # head cell goes to full brightness
$TrailLevel     = 0.55    # the cell behind it follows part way, giving the light a direction

# ---------------------------------------------------------------- build

$src = [System.Drawing.Bitmap]::FromFile($GtSource)
if ($src.Width -ne 16 -or $src.Height -ne 16) { throw "source is $($src.Width)x$($src.Height), expected 16x16" }

# Verify each ring: cells must exist, and they must be ordered rotationally about the roller centre.
foreach ($r in $Rollers) {
    foreach ($pt in $r.Ring) {
        if ($src.GetPixel($pt[0], $pt[1]).A -le 16) {
            $src.Dispose()
            throw "$($r.Name) ring cell ($($pt[0]),$($pt[1])) is transparent"
        }
    }
    # Rotational order check: the angles must advance monotonically around the circle. This is
    # asserted rather than assumed, because a mis-ordered ring would make the highlight jump across
    # the wheel instead of circling it.
    #
    # The check is done on UNWRAPPED angles: the ring closes on itself, so the final cell legitimately
    # sits just before the first one, and comparing raw atan2 values at that seam would report a
    # large negative delta for a perfectly valid ring.
    $angles = @()
    foreach ($pt in $r.Ring) {
        $angles += [math]::Atan2($pt[1] - $r.Centre.Y, $pt[0] - $r.Centre.X)
    }
    $total = 0.0
    for ($i = 1; $i -lt $angles.Count; $i++) {
        $d = $angles[$i] - $angles[$i - 1]
        # Unwrap: a delta below -pi means we crossed the -pi/+pi seam going forwards.
        if ($d -lt -[math]::PI) { $d += 2 * [math]::PI }
        if ($d -lt 0) {
            $src.Dispose()
            throw "$($r.Name) ring is not in rotational order at index $i (delta $([math]::Round($d,3)))"
        }
        $total += $d
    }
    # A full lap must exceed pi; less than that means the cells cluster on one arc.
    if ($total -lt [math]::PI) {
        $src.Dispose()
        throw "$($r.Name) ring does not wrap around its centre (total sweep $([math]::Round($total,3)) rad)"
    }
}

$bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

for ($f = 0; $f -lt $FrameCount; $f++) {
    $baseY = $f * 16

    # Highlight position within each ring, and the trailing cell behind it.
    $weights = @{}
    foreach ($r in $Rollers) {
        $n = $r.Ring.Count
        $head = $f % $n
        $tail = (($head - 1) % $n + $n) % $n

        $hp = $r.Ring[$head]
        $tp = $r.Ring[$tail]
        $weights["$($hp[0]),$($hp[1])"] = $HighlightLevel
        $weights["$($tp[0]),$($tp[1])"] = $TrailLevel
    }

    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $src.GetPixel($x, $y)
            $r = $c.R; $g = $c.G; $b = $c.B

            # Only ring cells are ever rewritten; the hub, the belt and the rest of the module are
            # copied through byte-for-byte.
            #
            # The lift moves the pixel a fraction of the way from its own value to full brightness,
            # so every ring cell can reach the same peak regardless of how bright it started.
            $w = if ($weights.ContainsKey("$x,$y")) { $weights["$x,$y"] } else { 0.0 }
            if ($w -gt 0 -and $c.A -gt 16) {
                $r = [int]($c.R + ((255 - $c.R) * $w))
                $g = [int]($c.G + ((255 - $c.G) * $w))
                $b = [int]($c.B + ((255 - $c.B) * $w))
            }

            $bmp.SetPixel($x, $baseY + $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
        }
    }

    $lp = $Rollers[0].Ring[$f % $Rollers[0].Ring.Count]
    $rp = $Rollers[1].Ring[$f % $Rollers[1].Ring.Count]
    Write-Host ("  frame $f : left highlight ($($lp[0]),$($lp[1]))   right highlight ($($rp[0]),$($rp[1]))")
}

$src.Dispose()

if ($WhatIf) {
    Write-Host ''
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $bmp.Dispose()
    exit 0
}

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
Write-Host "wrote conveyor.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
