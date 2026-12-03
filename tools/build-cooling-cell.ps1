# Build modern_industrialization:cooling_cell from gtceu:nano_processor_computer.
#
# Requested: copy the GregTech texture directly -- no recolouring -- and breathe all of its BLUE and WHITE
# parts together. The neutral grey casing stays still.
#
# Colour: every pixel is copied from the source unchanged. MI's own palette is not consulted.
#
# The animated cells, measured on the source:
#
#     blue   49 cells, four tones: (55,148,198) (64,172,207) (74,197,217) (87,230,230)
#     white  20 cells, three tones: (174,174,174) (215,215,215) (245,245,245)
#
#     total  69 cells breathe; the remaining neutrals are the casing and stay fixed.
#
# Both groups are found by measurement rather than by listing coordinates:
#   * blue  -- blue leads red by a wide margin;
#   * white -- a bright neutral, i.e. chroma near zero AND luminance at or above 174.
#
# The white test needs the luminance floor. Without it every grey casing tone would qualify, because those
# are near-neutral too; the floor separates the three bright highlight tones from the darker body greys.
#
# Motion: both groups breathe in step. Each cell's own colour is blended towards white, so the core's
# internal shading survives -- its four blue tones stay distinct as they rise -- rather than the core
# flattening to one value at the peak.
#
# Frame 0 is at rest and is therefore a byte-for-byte copy of the source.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-cooling-cell.ps1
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
$Target  = Join-Path $ItemDir 'cooling_cell.png'
$ShapeSrc = Join-Path $GtItem 'nano_processor_computer.png'

foreach ($f in @($ShapeSrc, $Target)) {
    if (-not (Test-Path $f)) { throw "not found: $f" }
}

$FrameCount = 12
$FrameTime  = 4

# How far the blue and white parts brighten at the peak. Moderate: the whites are already 245, and pushing
# hard would clamp them while the blues moved much further, which would break the two apart visually.
$GlowStrength = 0.35

# Thresholds for the two animated groups.
$BlueMargin = 30      # blue must lead red by this much
$WhiteMinLum = 174    # bright neutral: chroma near zero AND at least this bright
$NeutralChroma = 20

# ---------------------------------------------------------------- read source

$shape = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $ShapeSrc).Path)
if ($shape.Width -ne 16 -or $shape.Height -ne 16) {
    $w = $shape.Width; $h = $shape.Height
    $shape.Dispose()
    throw "shape is ${w}x${h}, expected 16x16"
}

$animCells = @{}
$blueCount = 0
$whiteCount = 0
$casingCount = 0
$tones = @{}

for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $tones["$($c.R),$($c.G),$($c.B)"] = $true

        $mx = [math]::Max($c.R, [math]::Max($c.G, $c.B))
        $mn = [math]::Min($c.R, [math]::Min($c.G, $c.B))
        $chroma = $mx - $mn
        $lum = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114

        $isBlue  = ($c.B - $c.R) -ge $BlueMargin
        $isWhite = ($chroma -le $NeutralChroma) -and ($lum -ge $WhiteMinLum)

        if ($isBlue) {
            $animCells["$x,$y"] = $true; $blueCount++
        } elseif ($isWhite) {
            $animCells["$x,$y"] = $true; $whiteCount++
        } else {
            $casingCount++
        }
    }
}

Write-Host "source       : gtceu:nano_processor_computer (16x16, static)"
Write-Host "colours      : copied from the source UNCHANGED"
Write-Host "blue cells   : $blueCount (breathe)"
Write-Host "white cells  : $whiteCount (breathe)"
Write-Host "casing cells : $casingCount (still, in every frame)"
Write-Host "source tones : $($tones.Count)"
Write-Host "cycle        : $FrameCount frames x $FrameTime ticks"
Write-Host ''

if ($blueCount -eq 0 -or $whiteCount -eq 0) {
    $shape.Dispose()
    throw "expected both blue and white groups; found blue=$blueCount white=$whiteCount"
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

            if (-not $animCells.ContainsKey("$x,$y")) {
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
Write-Host "wrote cooling_cell.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
