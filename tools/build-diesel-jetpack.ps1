# Build modern_industrialization:diesel_jetpack from gtceu:advanced_electric_jetpack.
#
# Requested: copy the GregTech texture directly -- no recolouring -- and breathe its BLUE parts.
# The neutral greys are the casing and stay perfectly still.
#
# Source resolution
# -----------------
# gtceu:advanced_electric_jetpack ships ONLY in the pack's 128x128 root export; there is no native
# 16x16 copy under textures/item/. The 128x128 file is verified here to be a clean 8x nearest-neighbour
# upscale (every 8x8 block uniform), so sampling the top-left pixel of each block recovers the original
# 16x16 art losslessly. If that check ever fails the script aborts rather than smearing the texture.
#
# Colour
# ------
# Every pixel comes from the source unchanged. MI's palette is not consulted.
#
# The animated cells, measured on the downsampled source:
#
#     blue   22 cells, two tones: (0,209,252) bright  and  (0,167,252) deep
#     grey   96 cells across many tones: the casing, still in every frame
#
# The two blues sit in three places -- the two shoulder intakes, the central core, and the twin
# exhaust nozzles -- and they breathe together. Both tones blend towards white by the same fraction,
# so the deep tone stays visibly deeper than the bright one at the peak and the part keeps its
# internal shading instead of flattening to one value.
#
# Blue is detected by measurement, not by listing coordinates: blue leads red by a wide margin.
# Every grey in this texture is exactly neutral (B - R == 0), so the test is unambiguous.
#
# Motion
# ------
# Raised cosine over $FrameCount frames: 0 at frame 0, so frame 0 is a byte-for-byte copy of the
# source and the loop closes seamlessly.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-diesel-jetpack.ps1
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

# The 128x128 root export -- there is no native 16x16 copy of this texture.
$ShapeSrc = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/advanced_electric_jetpack.png'
$ItemDir  = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$Target   = Join-Path $ItemDir 'diesel_jetpack.png'

if (-not (Test-Path $ShapeSrc)) { throw "not found: $ShapeSrc" }
if (-not (Test-Path $ItemDir))  { throw "not found: $ItemDir" }

$FrameCount = 12
$FrameTime  = 4

# How far the blues brighten at the peak. The bright tone is (0,209,252): its blue is already 252, so
# the blend mostly lifts red and green, turning pure cyan into a pale glow. Kept moderate so the hue
# survives instead of washing out to plain white.
$GlowStrength = 0.38

# Blue must lead red by this much. Casing greys are exactly neutral here, so there is a wide margin.
$BlueMargin = 30

$Scale = 8   # 128 -> 16

# ---------------------------------------------------------------- read + downsample

$src = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $ShapeSrc).Path)
try {
    if ($src.Width -ne 16 * $Scale -or $src.Height -ne 16 * $Scale) {
        throw "source is $($src.Width)x$($src.Height), expected $(16*$Scale)x$(16*$Scale)"
    }

    # Prove the upscale is clean before trusting the downsample.
    $uneven = 0
    for ($by = 0; $by -lt 16; $by++) {
        for ($bx = 0; $bx -lt 16; $bx++) {
            $p0 = $src.GetPixel($bx * $Scale, $by * $Scale)
            $ok = $true
            for ($dy = 0; $dy -lt $Scale -and $ok; $dy++) {
                for ($dx = 0; $dx -lt $Scale -and $ok; $dx++) {
                    $p = $src.GetPixel($bx * $Scale + $dx, $by * $Scale + $dy)
                    if ($p.R -ne $p0.R -or $p.G -ne $p0.G -or $p.B -ne $p0.B -or $p.A -ne $p0.A) { $ok = $false }
                }
            }
            if (-not $ok) { $uneven++ }
        }
    }
    if ($uneven -gt 0) {
        throw "source is not a clean ${Scale}x nearest-neighbour upscale ($uneven / 256 blocks uneven); refusing to downsample"
    }

    $shape = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $shape.SetPixel($x, $y, $src.GetPixel($x * $Scale, $y * $Scale))
        }
    }
} finally {
    $src.Dispose()
}

# ---------------------------------------------------------------- classify

$blueCells  = @{}
$blueTones  = @{}
$greyTones  = @{}
$blueCount  = 0
$greyCount  = 0
$clearCount = 0

for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { $clearCount++; continue }

        $key = '{0},{1},{2}' -f $c.R, $c.G, $c.B
        if (($c.B - $c.R) -ge $BlueMargin) {
            $blueCells["$x,$y"] = $true
            $blueTones[$key] = $true
            $blueCount++
        } else {
            $greyTones[$key] = $true
            $greyCount++
        }
    }
}

Write-Host "source       : gtceu:advanced_electric_jetpack (128x128 root export -> ${Scale}x downsample)"
Write-Host "upscale check: clean ${Scale}x nearest-neighbour, 0 / 256 blocks uneven"
Write-Host "colours      : copied from the source UNCHANGED"
Write-Host "blue cells   : $blueCount (breathe)  tones: $(($blueTones.Keys | Sort-Object) -join ' ')"
Write-Host "casing cells : $greyCount (still, in every frame)  tones: $($greyTones.Count)"
Write-Host "transparent  : $clearCount"
Write-Host "cycle        : $FrameCount frames x $FrameTime ticks"
Write-Host ''

if ($blueCount -eq 0) {
    $shape.Dispose()
    throw 'expected a blue group; found none'
}

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $shape.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

$bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

for ($f = 0; $f -lt $FrameCount; $f++) {
    # Raised cosine: 0 at frame 0, so frame 0 is the untouched source, and the loop closes cleanly.
    $s = (1.0 - [math]::Cos(2.0 * [math]::PI * $f / $FrameCount)) / 2.0
    $k = $GlowStrength * $s

    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $shape.GetPixel($x, $y)
            if ($c.A -le 16) {
                # The source keeps colour data inside transparent pixels; copy verbatim so frame 0 stays
                # byte-exact rather than being flattened to (0,0,0,0).
                $bmp.SetPixel($x, $f * 16 + $y, $c)
                continue
            }

            $key = "$x,$y"
            if (-not $blueCells.ContainsKey($key)) {
                # Casing: verbatim in every frame.
                $bmp.SetPixel($x, $f * 16 + $y, $c)
                continue
            }

            # Blend towards white, preserving each cell's own hue and relative shading.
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
Write-Host "wrote diesel_jetpack.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
