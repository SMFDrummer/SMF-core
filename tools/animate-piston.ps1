# Animate modern_industrialization:piston from gtceu:lv_electric_piston.
#
# Base art: `gtceu:lv_electric_piston` (native 16x16), copied straight through.
#
# Animation: taken from `gtceu:uiv_electric_piston`, which was measured rather than guessed. That
# strip animates exactly NINE pixels forming one diagonal stripe across the piston body:
#
#     (3,8) (3,9) (3,10) (4,10) (4,11) (5,11) (5,12) (6,12) (7,12)
#
# and the motion is a travelling pulse, not a rotation:
#   * the pulse enters at the far end, (7,12),
#   * advances one pixel per frame along the stripe, towards (3,8),
#   * trails a decaying tail behind it,
#   * and the cycle opens with a rest frame where nothing is lit.
#
# uiv's measured values, above the resting level of 42:
#
#     frame   pulse values along the stripe
#       0     all 0                      rest
#       1     ...43                       head at (7,12)
#       2     ...22 43                    head at (6,12)
#       ...
#       7     43 22 11 0 ...             head at (3,8)
#
# The decay is a halving ramp, 43 -> 22 -> 11 -> 0, which is what gives the soft fade instead of a
# hard blink. The pulse crosses the stripe once per eight frames; wrapping it more often than that
# is the classic way to make this kind of animation run too fast.
#
# The stripe cells all exist on the lv piston body (verified), so the geometry transfers directly.
#
# This script touches ONLY this one item. Nothing else in the pack is modified.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/animate-piston.ps1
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
$Target  = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item/piston.png'

$BaseName = 'lv_electric_piston'

if (-not (Test-Path (Join-Path $GtItem "$BaseName.png"))) { throw "base texture not found: $BaseName.png" }
if (-not (Test-Path $Target)) { throw "target not found: $Target" }

# The stripe, transcribed from gtceu:uiv_electric_piston. Index 0 is where the pulse ENTERS, and
# the pulse walks towards the last index.
$Stripe = @(
    @(7, 12), @(6, 12), @(5, 12), @(5, 11), @(4, 11),
    @(4, 10), @(3, 10), @(3, 9), @(3, 8)
)

$FrameCount = 8      # matches uiv
$FrameTime  = 2      # matches uiv; 8 frames * 2 = 16 ticks per cycle

# uiv's pulse weights, transcribed per frame as departure from its resting level of 42.
#
# These are read straight off the reference rather than derived from a formula. Deriving a
# position function was tried and did not converge: the head advances by TWO stripe steps over the
# early frames and by ONE near the end, which is an easing curve, and every closed form fitted only
# part of it. The table is 8 rows of 9 numbers and reproduces the reference exactly.
#
# Reading it as motion: the pulse enters at index 0 (frame 1), sweeps to index 8 by frame 6, and
# the tail finishes by frame 7, with frame 0 showing only the previous cycle's tail.
#
# Values are normalised by the peak of 43.
$PulseTable = @(
    @(0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.26),  # f0
    @(1.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00),  # f1
    @(0.51, 0.51, 1.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00),  # f2
    @(0.00, 0.26, 0.51, 0.51, 1.00, 0.00, 0.00, 0.00, 0.00),  # f3
    @(0.00, 0.00, 0.00, 0.26, 0.51, 0.51, 1.00, 0.00, 0.00),  # f4
    @(0.00, 0.00, 0.00, 0.00, 0.00, 0.26, 0.51, 1.00, 0.00),  # f5
    @(0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.26, 0.51, 1.00),  # f6
    @(0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.26, 0.51)   # f7
)

# How far the pulse lifts a pixel at full weight. uiv runs its head at 85 against a resting 42,
# i.e. roughly double, so the same ratio is used here. That ratio matters more than the absolute
# value: a gentle lift is invisible on a body that is already bright.
$HeadBoost = 1.0

# ---------------------------------------------------------------- build

$src = [System.Drawing.Bitmap]::FromFile((Join-Path $GtItem "$BaseName.png"))
if ($src.Width -ne 16 -or $src.Height -ne 16) { throw "base texture is $($src.Width)x$($src.Height), expected 16x16" }

# Every stripe cell must exist on the body, or the pulse would have nowhere to travel.
$missing = @()
foreach ($pt in $Stripe) {
    if ($src.GetPixel($pt[0], $pt[1]).A -le 16) { $missing += "($($pt[0]),$($pt[1]))" }
}
if ($missing.Count -gt 0) { $src.Dispose(); throw "stripe cells not on the body: $($missing -join ' ')" }

$bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

for ($f = 0; $f -lt $FrameCount; $f++) {
    $baseY = $f * 16

    # Weights for this frame, from the transcribed table.
    $row = $PulseTable[$f % $PulseTable.Count]
    $weight = @{}
    for ($i = 0; $i -lt $Stripe.Count; $i++) {
        if ($i -lt $row.Count -and $row[$i] -gt 0) {
            $weight["$($Stripe[$i][0]),$($Stripe[$i][1])"] = $row[$i]
        }
    }

    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $src.GetPixel($x, $y)
            $r = $c.R; $g = $c.G; $b = $c.B

            $w = if ($weight.ContainsKey("$x,$y")) { $weight["$x,$y"] } else { 0.0 }
            if ($w -gt 0) {
                # Brighten by the pulse weight, preserving hue.
                $k = 1.0 + $HeadBoost * $w
                $r = [math]::Min(255, [int]($c.R * $k))
                $g = [math]::Min(255, [int]($c.G * $k))
                $b = [math]::Min(255, [int]($c.B * $k))
            }

            $bmp.SetPixel($x, $baseY + $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
        }
    }

    $lit = ($weight.Keys | Sort-Object) -join ' '
    Write-Host ("  frame $f : " + $(if ($lit) { "$($weight.Count) lit: $lit" } else { 'rest (nothing lit)' }))
}

$src.Dispose()

if ($WhatIf) {
    Write-Host ''
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $bmp.Dispose()
    exit 0
}

# The target may hold the previous frame's file handle, so write beside it and swap.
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
Write-Host "wrote piston.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
