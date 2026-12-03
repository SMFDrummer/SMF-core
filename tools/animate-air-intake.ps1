# Spin the rotor inside modern_industrialization:air_intake.
#
# The texture already contains the finished artwork: a shaded hollow at x=5..9, y=4..7 with a
# gradient that runs from its darkest core outward, plus three bright rotor blades.
#
#     y=4     129    59    45    45   144
#     y=5      59    49    37    37    20
#     y=6      50 BLADE     8 BLADE    20
#     y=7     144     6 BLADE     8   129
#
# This script rotates those three blades and changes NOTHING else. The hollow's gradient is left
# exactly as drawn, including the dark core cell at (7,6) -- an earlier revision of this script
# overwrote that cell while "restoring" the texture, which flattened the hole; that no longer
# happens because the hollow is never rewritten.
#
# Blades are placed evenly (120 degrees apart on a common radius) rather than rotated rigidly.
# Measured from the hollow's centre, the drawn blades sit at angles -153.4, -26.6 and +90 degrees
# with radii 1.12, 1.12 and 1.50 -- uneven in both angle and radius, so a rigid rotation makes
# them collide and some frames end up with only two blades.
#
# This script touches ONLY this one item. Nothing else in the pack is modified.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/animate-air-intake.ps1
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

$Png = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item/air_intake.png'
if (-not (Test-Path $Png)) { throw "texture not found: $Png" }

# The hollow interior: the area the rotor may occupy. Anything outside is housing.
$HollowX0 = 5; $HollowX1 = 9
$HollowY0 = 4; $HollowY1 = 7

# Centre of rotation: midpoint of the hollow.
$CentreX = ($HollowX0 + $HollowX1) / 2.0      # 7.0
$CentreY = ($HollowY0 + $HollowY1) / 2.0      # 5.5

# The rotor: three blades, evenly spaced on a radius that stays inside the hole.
$BladeCount  = 3
$BladeRadius = 1.5        # cells; matches the outermost drawn blade and stays inside the hole
$BladePhase  = -90.0      # first blade points up

# The cells the blades are drawn on. Only these are ever cleared; every other hollow cell keeps
# the artwork's own shading, so the hole's gradient survives untouched.
$OriginalBladeCells = @(@(6, 6), @(8, 6), @(7, 7))

$FrameCount = 8
$FrameTime  = 2
$DegreesPerFrame = 45     # 8 frames x 45 = one full turn

# ---------------------------------------------------------------- helpers

<#
  Rotate one blade about the hollow centre and snap it to a pixel.

  Returns $null if the rounded cell lands outside the hollow, so a blade is never drawn on the
  housing. Snapping is necessary because the artwork is pixel art: a blade can only occupy an
  existing pixel.
#>
function Get-RotatedCell {
    param([Parameter(Mandatory)][double]$Degrees)

    $rad = $Degrees * [math]::PI / 180.0
    $rx = $BladeRadius * [math]::Cos($rad)
    $ry = $BladeRadius * [math]::Sin($rad)

    $cellX = [int][math]::Round($CentreX + $rx)
    $cellY = [int][math]::Round($CentreY + $ry)

    if ($cellX -lt $HollowX0 -or $cellX -gt $HollowX1) { return $null }
    if ($cellY -lt $HollowY0 -or $cellY -gt $HollowY1) { return $null }

    return @{ X = $cellX; Y = $cellY }
}

# ---------------------------------------------------------------- build

$src = [System.Drawing.Bitmap]::FromFile($Png)

# Blade colour, sampled from a drawn blade so the spinning rotor matches the artwork exactly.
$bladeProbe = $src.GetPixel(6, 6)
$bladeR = $bladeProbe.R; $bladeG = $bladeProbe.G; $bladeB = $bladeProbe.B

# Colours for clearing a blade's original cell. The hollow is shaded, so a cleared cell is
# restored to its own painted value rather than a single flat colour -- that is what keeps the
# hole's gradient intact.
$BladeCellColor = @{}
foreach ($bc in $OriginalBladeCells) {
    $p = $src.GetPixel($bc[0], $bc[1])
    # The blades were the only bright cells here; their surrounding value is the hole's dark core.
    # Take the colour from a neighbouring hollow cell so the restored cell matches the gradient.
    $neighbour = $src.GetPixel($bc[0] - 1, $bc[1])
    if ($neighbour.R -ge 195 -and $neighbour.G -ge 212) {
        $neighbour = $src.GetPixel($bc[0], $bc[1] + 1)
    }
    $BladeCellColor["$($bc[0]),$($bc[1])"] = @{ R = $neighbour.R; G = $neighbour.G; B = $neighbour.B }
}

# Rebuild the pristine hollow: every original blade cell set back to hollow, so each frame starts
# from the un-animated artwork.
$base = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) { $base.SetPixel($x, $y, $src.GetPixel($x, $y)) }
}
foreach ($k in $BladeCellColor.Keys) {
    $c = $BladeCellColor[$k]
    $parts = $k -split ','
    $base.SetPixel([int]$parts[0], [int]$parts[1], [System.Drawing.Color]::FromArgb(255, $c.R, $c.G, $c.B))
}

Write-Host "texture          : air_intake.png"
Write-Host "hollow           : x=$HollowX0..$HollowX1  y=$HollowY0..$HollowY1"
Write-Host "centre           : ($CentreX, $CentreY)"
Write-Host "blades           : $BladeCount at ${BladeRadius} cells, 120 deg apart"
Write-Host "blade colour     : ($bladeR,$bladeG,$bladeB)"
Write-Host "cleared cells    : $(($OriginalBladeCells | ForEach-Object { "($($_[0]),$($_[1]))" }) -join ' ')"
Write-Host "frames           : $FrameCount x $DegreesPerFrame deg (frametime $FrameTime)"
Write-Host ''

$bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

for ($f = 0; $f -lt $FrameCount; $f++) {
    $baseY = $f * 16
    $deg = $BladePhase + ($f * $DegreesPerFrame)

    $placed = @{}
    for ($i = 0; $i -lt $BladeCount; $i++) {
        $cell = Get-RotatedCell -Degrees ($deg + $i * (360.0 / $BladeCount))
        if ($cell) { $placed["$($cell.X),$($cell.Y)"] = $true }
    }

    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $base.GetPixel($x, $y)
            $r = $c.R; $g = $c.G; $b = $c.B

            # Draw the blades. Only cells a blade occupies are written, so the hollow's gradient
            # and the housing are copied through byte-for-byte.
            if ($placed.ContainsKey("$x,$y")) {
                $r = $bladeR; $g = $bladeG; $b = $bladeB
            }

            $bmp.SetPixel($x, $baseY + $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
        }
    }

    $cells = ($placed.Keys | Sort-Object) -join ' '
    $degText = [int]$deg
    Write-Host ("  frame $f : ${degText}deg -> $cells  ($($placed.Count) blades)")
}

$base.Dispose()
$src.Dispose()

if ($WhatIf) {
    Write-Host ''
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $bmp.Dispose()
    exit 0
}

# The source is also the destination and GDI+ keeps the handle open, so write beside it and swap.
$tmp = "$Png.new"
$bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Move-Item -LiteralPath $tmp -Destination $Png -Force

$meta = @"
{
  "animation": {
    "frametime": $FrameTime
  }
}
"@
[System.IO.File]::WriteAllText("$Png.mcmeta", $meta)

Write-Host ''
Write-Host "wrote air_intake.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
