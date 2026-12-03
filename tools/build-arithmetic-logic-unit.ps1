# Build modern_industrialization:arithmetic_logic_unit from gtceu:crystal_processor_computer.
#
# Requested: use the GregTech texture AS-IS -- no recolouring at all -- and animate only its BLUE parts with
# a breathing effect. The grey casing stays perfectly still.
#
# Colour: every pixel is copied from the source unchanged. MI's own palette is not used, because the request
# is to take the GregTech colours directly.
#
# The blue cells are found by HUE, not by a coordinate list: a cell is blue when its blue channel leads red
# by a wide margin. On this texture that selects 57 cells -- the blue circuit core -- and leaves the grey
# casing (chroma near zero) and the neutral highlights alone. Measuring rather than listing keeps this
# working if the art changes.
#
# Motion: all blue cells breathe together. Each cell's own colour is scaled, so the core's internal shading
# survives; only the overall level moves. The cycle is 16 frames at frametime 4 (64 ticks, about 3.2s),
# driven by a raised cosine so the rise and fall are smooth and the loop closes.
#
# Frame 0 is at rest, so the first frame is a byte-for-byte copy of the source.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-arithmetic-logic-unit.ps1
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
$Target  = Join-Path $ItemDir 'arithmetic_logic_unit.png'
$ShapeSrc = Join-Path $GtItem 'crystal_processor_computer.png'

foreach ($f in @($ShapeSrc, $Target)) {
    if (-not (Test-Path $f)) { throw "not found: $f" }
}

$FrameCount = 16
$FrameTime  = 4

# How far the blue core brightens at the peak. Moderate: the core is already vivid blue, and pushing hard
# would drive the channels to 255 and flatten the internal shading.
$GlowStrength = 0.45

# A blue cell: blue leads red by this much. The casing is near-neutral (chroma ~8), so the margin separates
# them cleanly.
$BlueMargin = 80

# ---------------------------------------------------------------- read source

$shape = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $ShapeSrc).Path)
if ($shape.Width -ne 16 -or $shape.Height -ne 16) {
    $w = $shape.Width; $h = $shape.Height
    $shape.Dispose()
    throw "shape is ${w}x${h}, expected 16x16"
}

$blueCells = @{}
$toneSet = @{}
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $toneSet["$($c.R),$($c.G),$($c.B)"] = $true
        if (($c.B - $c.R) -ge $BlueMargin) { $blueCells["$x,$y"] = $true }
    }
}

if ($blueCells.Count -eq 0) {
    $shape.Dispose()
    throw "no blue cells found; expected the blue circuit core"
}

Write-Host "source       : gtceu:crystal_processor_computer (16x16, static)"
Write-Host "colours      : taken from the source UNCHANGED (no recolouring)"
Write-Host "blue cells   : $($blueCells.Count) (breathing)"
Write-Host "static cells : $(256 - $blueCells.Count) transparent-or-casing (unchanged)"
Write-Host "distinct tones in source: $($toneSet.Count)"
Write-Host "cycle        : $FrameCount frames x $FrameTime ticks = $($FrameCount * $FrameTime) ticks"
Write-Host ''

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $shape.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

$bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

for ($f = 0; $f -lt $FrameCount; $f++) {
    # Raised cosine: 0 at frame 0, 1 at the midpoint, back to 0, so frame 0 is the untouched source and the
    # loop closes cleanly.
    $s = (1.0 - [math]::Cos(2.0 * [math]::PI * $f / $FrameCount)) / 2.0
    $k = $GlowStrength * $s

    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $shape.GetPixel($x, $y)
            if ($c.A -le 16) {
                $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                continue
            }

            if (-not $blueCells.ContainsKey("$x,$y")) {
                # Casing and highlights: copied verbatim in every frame.
                $bmp.SetPixel($x, $f * 16 + $y, $c)
                continue
            }

            # Blue cell: lift towards white, preserving the cell's own hue and relative shading. A
            # multiplicative scale is not used here because the brightest blue is already (10,158,255), whose
            # blue channel would clamp; blending towards white keeps the shading differences intact.
            $r = $c.R + (255 - $c.R) * $k
            $g = $c.G + (255 - $c.G) * $k
            $b = $c.B + (255 - $c.B) * $k

            $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, [int]$r, [int]$g, [int]$b))
        }
    }
    Write-Host ("  frame {0,2} : breath {1:N3}" -f $f, $k)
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
Write-Host "wrote arithmetic_logic_unit.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
