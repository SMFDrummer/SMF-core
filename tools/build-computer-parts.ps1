# Build MI computer parts from their GregTech counterparts, animating only the coloured core.
#
# Requested for both items: take the GregTech texture AS-IS -- no recolouring -- and breathe the COLOURED
# cells, leaving the grey casing still.
#
#     arithmetic_logic_unit   <- gtceu:crystal_processor_computer   blue core  (58 cells)
#     memory_management_unit  <- gtceu:quantum_processor_computer   green core (57 cells)
#
# Colour: every pixel is copied from the source unchanged. MI's own palette is not consulted, because the
# request is to take the GregTech colours directly.
#
# The animated cells are found by HUE, never by a coordinate list:
#
#     blue  -- blue leads red by a wide margin
#     green -- green leads both red and blue
#
# which selects each texture's coloured core and leaves the near-neutral casing alone. Measuring rather than
# listing means this keeps working if the artwork changes.
#
# Motion: all cells of the core breathe together. Each cell's own colour is blended towards white, so the
# core's internal shading survives and only the overall level moves. A raised cosine over 16 frames gives a
# smooth rise and fall, and frame 0 is at rest, so the first frame is a byte-for-byte copy of the source.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-computer-parts.ps1
#   ... -WhatIf                      report the plan without writing
#   ... -Name arithmetic_logic_unit  only one item

[CmdletBinding()]
param(
    [string]$RepoRoot = '',
    [string]$Name = '',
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

$FrameCount = 16
$FrameTime  = 4

# How far the core brightens at the peak. Moderate: the cores are already saturated, and pushing hard would
# drive channels to 255 and flatten the internal shading.
$GlowStrength = 0.45

# Items: MI name -> GT source, and which hue makes up the core.
$Parts = [ordered]@{
    'arithmetic_logic_unit'  = @{ Source = 'crystal_processor_computer'; Hue = 'blue' }
    'memory_management_unit' = @{ Source = 'quantum_processor_computer'; Hue = 'green' }
}

# --------------------------------------------------------------------------- helpers

<#
  Is this colour part of the animated core?

  The leading channel must clear the others by a wide margin, which excludes the near-neutral grey casing
  and the neutral highlights.
#>
function Test-CoreHue {
    param($C, [ValidateSet('blue', 'green')][string]$Hue)
    if ($Hue -eq 'blue') { return ($C.B - $C.R) -ge 80 }
    return ($C.G -gt $C.R + 40) -and ($C.G -gt $C.B + 20)
}

# --------------------------------------------------------------------------- build

function Build-Part {
    param([string]$MiName, [string]$SourceName, [string]$Hue, [switch]$WhatIf)

    $shapeSrc = Join-Path $GtItem "$SourceName.png"
    $target   = Join-Path $ItemDir "$MiName.png"
    if (-not (Test-Path $shapeSrc)) { throw "source not found: $shapeSrc" }
    if (-not (Test-Path $target))   { throw "target not found: $target" }

    $shape = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $shapeSrc).Path)
    if ($shape.Width -ne 16 -or $shape.Height -ne 16) {
        $w = $shape.Width; $h = $shape.Height
        $shape.Dispose()
        throw "$SourceName is ${w}x${h}, expected 16x16"
    }

    # Classify every opaque cell.
    $coreCells = @{}
    $casingCells = 0
    $tones = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $shape.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $tones["$($c.R),$($c.G),$($c.B)"] = $true
            if (Test-CoreHue -C $c -Hue $Hue) { $coreCells["$x,$y"] = $true }
            else { $casingCells++ }
        }
    }

    Write-Host "$MiName"
    Write-Host "  source      : gtceu:$SourceName (16x16, static)"
    Write-Host "  colours     : copied from the source UNCHANGED (no recolouring)"
    Write-Host "  $Hue core  : $($coreCells.Count) cells (breathe)"
    Write-Host "  casing      : $casingCells cells (still, in every frame)"
    Write-Host "  source tones: $($tones.Count)"
    Write-Host "  cycle       : $FrameCount frames x $FrameTime ticks"

    if ($coreCells.Count -eq 0) {
        $shape.Dispose()
        throw "$MiName : no $Hue core cells found"
    }

    if ($WhatIf) { $shape.Dispose(); return }

    $bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

    for ($f = 0; $f -lt $FrameCount; $f++) {
        # Raised cosine: 0 at frame 0 so that frame is the untouched source, 1 at the midpoint, back to 0.
        $s = (1.0 - [math]::Cos(2.0 * [math]::PI * $f / $FrameCount)) / 2.0
        $k = $GlowStrength * $s

        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $c = $shape.GetPixel($x, $y)
                if ($c.A -le 16) {
                    $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                    continue
                }

                if (-not $coreCells.ContainsKey("$x,$y")) {
                    # Casing and highlights: verbatim in every frame.
                    $bmp.SetPixel($x, $f * 16 + $y, $c)
                    continue
                }

                # Core cell: blend towards white. Blending rather than scaling keeps the shading intact --
                # the brightest core tones already sit at 255 in one channel, which a multiplicative scale
                # would clamp and flatten.
                $r = $c.R + (255 - $c.R) * $k
                $g = $c.G + (255 - $c.G) * $k
                $b = $c.B + (255 - $c.B) * $k

                $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, [int]$r, [int]$g, [int]$b))
            }
        }
    }
    $shape.Dispose()

    $tmp = "$target.new"
    $bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Move-Item -LiteralPath $tmp -Destination $target -Force

    $meta = @"
{
  "animation": {
    "frametime": $FrameTime
  }
}
"@
    [System.IO.File]::WriteAllText("$target.mcmeta", $meta)

    Write-Host "  wrote $MiName.png ($FrameCount frames) + .mcmeta"
}

# --------------------------------------------------------------------------- run

$targets = if ($Name) { @($Name) } else { @($Parts.Keys) }

foreach ($t in $targets) {
    if (-not $Parts.Contains($t)) { throw "unknown item '$t'" }
    Build-Part -MiName $t -SourceName $Parts[$t].Source -Hue $Parts[$t].Hue -WhatIf:$WhatIf
    Write-Host ''
}

Write-Host 'Done.'
