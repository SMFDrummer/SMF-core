# Build modern_industrialization:robot_arm as a 5-frame clamp cycle.
#
# Requested cycle, with the starting pose OPEN:
#
#     f0  open      (initial)
#     f1  half-closed
#     f2  closed
#     f3  half-open
#     f4  open      (same as f0, so the loop closes cleanly)
#
# Base art: `gtceu:lv_robot_arm`. The head is a 4-wide, 8-tall block with a waist through the middle:
#
#     y=0  ####
#     y=1  ####
#     y=2  ####        <- upper jaw's inner row
#     y=3  ...#        <- waist: only the x=4 column connects the lobes
#     y=4  ...#
#     y=5  ####        <- lower jaw's inner row
#     y=6  ####
#     y=7  .###
#
# The clamp works by RETRACTING THE INNER ROWS towards the waist, never by moving the lobes. That
# keeps the head's outer boundary fixed, so the hand never changes thickness. Two rows per jaw give
# the three distinct closure levels the 5-frame cycle needs:
#
#     open        : both inner rows given up   (mouth wide)
#     half-closed : one inner row given up
#     closed      : no rows given up           (mouth shut)
#
# The arm shaft and everything below the head are copied through unchanged in every frame.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/animate-robot-arm-5frame.ps1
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

# The retractable rows, nearest the waist first.
#
# Rows are listed explicitly rather than as rectangles: the head is not rectangular, and a rectangle
# would drag the x=4 connecting column along with the jaw.
$UpperInnerRows = @(
    @(@(1, 2), @(2, 2), @(3, 2)),          # nearest the waist
    @(@(0, 1), @(1, 1), @(2, 1), @(3, 1))  # next
)
$LowerInnerRows = @(
    @(@(1, 5), @(2, 5), @(3, 5)),          # nearest the waist
    @(@(1, 6), @(2, 6), @(3, 6))           # next
)

# Closure level per frame: how many inner rows each jaw gives up.
#
#   level 2 = open      (both inner rows retracted)
#   level 1 = half      (one row retracted)
#   level 0 = closed    (no rows retracted)
#
# The cycle reads 2,1,0,1,2 so it opens, shuts, and opens again, and frame 4 repeats frame 0 exactly,
# which makes the loop seamless.
$FrameLevels = @(2, 1, 0, 1, 2)

$FrameCount = $FrameLevels.Count
$FrameTime  = 3      # 5 frames * 3 = 15 ticks (~0.75s) per cycle

# ---------------------------------------------------------------- build

$src = [System.Drawing.Bitmap]::FromFile($GtSource)
if ($src.Width -ne 16 -or $src.Height -ne 16) { throw "source is $($src.Width)x$($src.Height), expected 16x16" }

# Snapshot each retractable row so a restored row is painted from the original art, never re-read
# from a generated frame.
function Get-RowCells {
    param([Parameter(Mandatory)]$Cells, [Parameter(Mandatory)]$Bitmap)
    $out = @{}
    foreach ($pt in $Cells) {
        $c = $Bitmap.GetPixel($pt[0], $pt[1])
        if ($c.A -gt 16) { $out["$($pt[0]),$($pt[1])"] = @{ R = $c.R; G = $c.G; B = $c.B; A = $c.A } }
        else { $out["$($pt[0]),$($pt[1])"] = $null }
    }
    return $out
}

$upperRows = @($UpperInnerRows | ForEach-Object { Get-RowCells -Cells $_ -Bitmap $src })
$lowerRows = @($LowerInnerRows | ForEach-Object { Get-RowCells -Cells $_ -Bitmap $src })

# Which row index each cell belongs to, so a cell can be cleared or restored without rescanning.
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
    $retract = $FrameLevels[$f]

    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $key = "$x,$y"
            $c = $src.GetPixel($x, $y)
            $r = $c.R; $g = $c.G; $b = $c.B; $a = $c.A

            if ($upperIndex.ContainsKey($key)) {
                $idx = $upperIndex[$key]
                if ($idx -lt $retract) { $a = 0; $r = 0; $g = 0; $b = 0 }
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

    $pose = switch ($retract) { 2 { 'open' } 1 { 'half' } default { 'closed' } }
    Write-Host ("  frame $f : level $retract -> $pose")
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
