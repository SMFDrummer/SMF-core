# Build modern_industrialization:op_amp from gtceu:smd_transistor.
#
# Requested: use the GregTech texture AS-IS -- no recolouring -- and animate ONLY the two middle diagonals
# of the bright artwork, leaving the other bright parts still.
#
# Colour: the source is copied through unchanged, alpha included. MI's op_amp artwork is not used as a
# palette source because the request is explicitly "this one does not need recolouring".
#
# The bright artwork is FIVE separate parts. Only the two middle diagonals animate:
#
#     part 1  (4,3)                    top-left dot         STATIC
#     part 2  (5,5) (6,6) (7,7)        left diagonal        ANIMATED
#     part 3  (9,4) (10,5) (11,6)      right diagonal       ANIMATED
#     part 4  (8,10)                   lower-left           STATIC
#     part 5  (12,8) (13,9) (9,11)     bottom-right         STATIC
#
# The parts are listed explicitly. All eleven cells sit on one bright diagonal chain at luminance 191-238,
# so neither a brightness threshold nor x - y separates them -- both were tried, and the first swept all
# eleven into the animation while the second still included part 4 and (12,8). Listing the six animated
# cells is the only reliable description, and it documents the grouping.
#
# Motion: the two diagonals alternate, in antiphase via a raised cosine, so one brightens exactly as the
# other dims and the loop closes cleanly.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-op-amp.ps1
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
$Target  = Join-Path $ItemDir 'op_amp.png'
$ShapeSrc = Join-Path $GtItem 'smd_transistor.png'

foreach ($f in @($ShapeSrc, $Target)) {
    if (-not (Test-Path $f)) { throw "not found: $f" }
}

$FrameCount = 12
$FrameTime  = 4      # 12 frames * 4 = 48 ticks (~2.4s) per cycle

# The two animated diagonals.
$LeftStrip  = @('5,5', '6,6', '7,7')
$RightStrip = @('9,4', '10,5', '11,6')

$LeftSet = @{}
foreach ($k in $LeftStrip)  { $LeftSet[$k] = $true }
$RightSet = @{}
foreach ($k in $RightStrip) { $RightSet[$k] = $true }

# How far the ACTIVE diagonal brightens and the INACTIVE one dims.
#
# Both need a symmetric treatment: with the active one merely boosted and the inactive one merely dimmed,
# the diagonal that starts brighter stayed brighter all the way through and the alternation did not read.
#
# The dim must stay GENTLE. At 0.70 the inactive strip fell from its resting 191 all the way to 57, which
# read as the strip switching OFF -- like an eye closing -- rather than as a breath. At 0.35 it settles
# near 124, roughly two thirds of its resting brightness: clearly dimmer than the active strip at 242,
# but still present as a lit element.
$GlowBoost = 0.80
$DimAmount = 0.35

# ---------------------------------------------------------------- read source

$shape = [System.Drawing.Bitmap]::FromFile($ShapeSrc)
if ($shape.Width -ne 16 -or $shape.Height -ne 16) {
    $w = $shape.Width; $h = $shape.Height
    $shape.Dispose()
    throw "shape is ${w}x${h}, expected 16x16"
}

# Every animated cell must exist on the source.
foreach ($k in ($LeftStrip + $RightStrip)) {
    $q = $k -split ','
    if ($shape.GetPixel([int]$q[0], [int]$q[1]).A -le 16) {
        $shape.Dispose()
        throw "animated cell $k is transparent on the source"
    }
}

Write-Host "source      : gtceu:smd_transistor (16x16), colours copied unchanged"
Write-Host "left  strip : $($LeftStrip -join ' ')   (animated)"
Write-Host "right strip : $($RightStrip -join ' ')  (animated)"
Write-Host "static parts: 4,3 | 8,10 | 12,8 13,9 9,11"
Write-Host "cycle       : $FrameCount frames x $FrameTime ticks = $($FrameCount * $FrameTime) ticks"
Write-Host ''

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $shape.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

$bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($f = 0; $f -lt $FrameCount; $f++) {
    # Raised cosine, 0 at frame 0 and 1 at the midpoint, so the loop closes cleanly.
    $s = (1.0 - [math]::Cos(2.0 * [math]::PI * $f / $FrameCount)) / 2.0
    $lWeight = $s
    $rWeight = 1.0 - $s

    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $shape.GetPixel($x, $y)
            if ($c.A -le 16) {
                $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                continue
            }

            $key = "$x,$y"
            $r = $c.R; $g = $c.G; $b = $c.B

            if ($LeftSet.ContainsKey($key)) {
                $k = $GlowBoost * $lWeight - $DimAmount * (1.0 - $lWeight)
            }
            elseif ($RightSet.ContainsKey($key)) {
                $k = $GlowBoost * $rWeight - $DimAmount * (1.0 - $rWeight)
            }
            else {
                # Everything else -- including the other three bright parts -- is copied untouched.
                $k = 0.0
            }

            if ($k -gt 0) {
                $r = [math]::Min(255, [int]($c.R + (255 - $c.R) * $k))
                $g = [math]::Min(255, [int]($c.G + (255 - $c.G) * $k))
                $b = [math]::Min(255, [int]($c.B + (255 - $c.B) * $k))
            }
            elseif ($k -lt 0) {
                # Dim by the negative amount. Named dimFactor, not f2: a variable called $f2 alongside the
                # frame counter $f is confusing and easy to mistype into a real shadowing bug.
                $dimFactor = 1.0 + $k
                $r = [int]($c.R * $dimFactor)
                $g = [int]($c.G * $dimFactor)
                $b = [int]($c.B * $dimFactor)
            }

            $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
        }
    }

    Write-Host ("  frame {0,2} : left weight {1:N2}  right weight {2:N2}" -f $f, $lWeight, $rWeight)
}
$shape.Dispose()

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
Write-Host "wrote op_amp.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
