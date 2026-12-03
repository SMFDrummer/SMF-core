# Animate modern_industrialization:robot_arm from gtceu:lv_robot_arm.
#
# Motion: the claw at the head of the arm OPENS and CLOSES. Everything below the head -- the arm
# shaft and the lower body -- holds still.
#
# Base art: `gtceu:lv_robot_arm` (native 16x16), copied through unchanged apart from the two jaws.
#
# Head geometry (measured). The head is at the UPPER LEFT and consists of two jaws separated by a
# gap, which is what makes it a claw:
#
#     y=0..2   upper jaw, x=1..4        (x>=5 on these rows is the body, not the jaw)
#     y=3..4   neck,      x=4..6        the gap in front of the jaws is x=1..3
#     y=5..7   lower jaw, x=1..6        (narrowing to x=2..4 on the last row)
#
# The jaws close by sliding towards each other and open by sliding apart. The lower body and the
# shaft are never written.
#
# Seamlessness: the open/close cycle is driven by a sine whose period equals the strip length, so the
# last frame flows back into the first with no jump. Frame 0 sits at rest, matching the source art.
#
# This script touches ONLY this one item. Nothing else in the pack is modified.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/animate-robot-arm.ps1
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

$GtSource = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/item/lv_robot_arm.png'
$Target   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item/robot_arm.png'

if (-not (Test-Path $GtSource)) { throw "source not found: $GtSource" }
if (-not (Test-Path $Target))   { throw "target not found: $Target" }

# The two jaws and the head silhouette.
#
# The head is a single 4-wide, 8-tall block with a WAIST through the middle:
#
#     y=0  ####
#     y=1  ####
#     y=2  ####        <- upper jaw's inner row
#     y=3  ...#        <- waist: only the x=4 column connects the two lobes
#     y=4  ...#
#     y=5  ####        <- lower jaw's inner row
#     y=6  ####
#     y=7  .###        <- lower jaw's outer row (inset by one)
#
# The jaw opens and closes by RETRACTING ITS INNER ROW towards the waist -- the upper jaw gives up
# row y=2, the lower jaw gives up row y=5 -- and closing restores it.
#
# This keeps the head's thickness constant, which is the requirement. An earlier version TRANSLATED
# each lobe instead, sliding the upper lobe down by up to two cells. That filled the waist solid
# (27 pixels -> 35 in the head's left half), so the hand visibly thickened instead of clamping, and
# it also punched holes where the lobes moved off their original cells.
#
# Cells are listed explicitly rather than as rectangles: the head is not rectangular, and a
# rectangle would drag the x=4 connecting column along with the jaws.
# Two inner rows per jaw, retracted nearest-the-waist first.
#
# One row would give only two visual states (row present or absent), so the clamp would snap between
# open and shut with nothing in between. Two rows give three states -- 0, 1 or 2 rows given up --
# which lets the motion ease instead of jumping.
$UpperInnerRows = @(
    @(@(1, 2), @(2, 2), @(3, 2)),          # first to go: nearest the waist
    @(@(0, 1), @(1, 1), @(2, 1), @(3, 1))  # second
)
$LowerInnerRows = @(
    @(@(1, 5), @(2, 5), @(3, 5)),          # first to go: nearest the waist
    @(@(1, 6), @(2, 6), @(3, 6))           # second
)

# How many rows each jaw can give up. Two per side.
$MaxRetract = 2

$FrameCount = 16
$FrameTime  = 3      # 16 frames * 3 = 48 ticks (~2.4s) per cycle: deliberately slow

# ---------------------------------------------------------------- build

$src = [System.Drawing.Bitmap]::FromFile($GtSource)
if ($src.Width -ne 16 -or $src.Height -ne 16) { throw "source is $($src.Width)x$($src.Height), expected 16x16" }

# Snapshot every retractable row. Retracting clears a row; restoring paints these pixels back, so the
# values come from the original art and are never re-read from a generated frame.
function Get-Cells {
    param([Parameter(Mandatory)]$Cells, [Parameter(Mandatory)]$Bitmap)
    $out = @{}
    foreach ($pt in $Cells) {
        $c = $Bitmap.GetPixel($pt[0], $pt[1])
        if ($c.A -gt 16) { $out["$($pt[0]),$($pt[1])"] = @{ R = $c.R; G = $c.G; B = $c.B; A = $c.A } }
        else { $out["$($pt[0]),$($pt[1])"] = $null }
    }
    return $out
}

# Per row: cell -> original pixel.
$upperRows = @($UpperInnerRows | ForEach-Object { Get-Cells -Cells $_ -Bitmap $src })
$lowerRows = @($LowerInnerRows | ForEach-Object { Get-Cells -Cells $_ -Bitmap $src })

# Which row index a cell belongs to, if any. Lets a cell be cleared or restored without rescanning.
$upperIndex = @{}
for ($i = 0; $i -lt $UpperInnerRows.Count; $i++) {
    foreach ($pt in $UpperInnerRows[$i]) { $upperIndex["$($pt[0]),$($pt[1])"] = $i }
}
$lowerIndex = @{}
for ($i = 0; $i -lt $LowerInnerRows.Count; $i++) {
    foreach ($pt in $LowerInnerRows[$i]) { $lowerIndex["$($pt[0]),$($pt[1])"] = $i }
}

$bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

for ($f = 0; $f -lt $FrameCount; $f++) {
    $baseY = $f * 16

    # Closure amount for this frame: 1 at rest (mouth shut), 0 fully open.
    #
    # The curve is (1 + cos) / 2. Written this way it is 1 on frame 0 -- matching the source art, which
    # shows the mouth shut -- falls to 0 mid-cycle, and returns to 1 exactly at the end, so the loop is
    # seamless. A plain sine was tried first and started the animation half-open, which neither matched
    # the source nor closed the loop cleanly.
    $close = (1.0 + [math]::Cos(2.0 * [math]::PI * $f / $FrameCount)) / 2.0

    # Rows each jaw gives up this frame: 0 = shut, MaxRetract = fully open.
    $retract = [int][math]::Round((1.0 - $close) * $MaxRetract)

    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $key = "$x,$y"
            $c = $src.GetPixel($x, $y)
            $r = $c.R; $g = $c.G; $b = $c.B; $a = $c.A

            # Only the retractable rows ever change, so the head keeps its thickness and nothing is
            # displaced.
            if ($upperIndex.ContainsKey($key)) {
                $idx = $upperIndex[$key]
                if ($idx -lt $retract) { $a = 0; $r = 0; $g = 0; $b = 0 }        # this row is given up
                else { $p = $upperRows[$idx][$key]; if ($p) { $r = $p.R; $g = $p.G; $b = $p.B; $a = $p.A } }
            }
            elseif ($lowerIndex.ContainsKey($key)) {
                $idx = $lowerIndex[$key]
                if ($idx -lt $retract) { $a = 0; $r = 0; $g = 0; $b = 0 }
                else { $p = $lowerRows[$idx][$key]; if ($p) { $r = $p.R; $g = $p.G; $b = $p.B; $a = $p.A } }
            }

            $bmp.SetPixel($x, $baseY + $y, [System.Drawing.Color]::FromArgb($a, $r, $g, $b))
        }
    }

    Write-Host ("  frame $f : close $([math]::Round($close,2))  rows retracted per jaw: $retract")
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
Write-Host "wrote robot_arm.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
