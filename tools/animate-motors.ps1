# Animate the four Modern Industrialization motors from GregTech base textures.
#
# GregTech's lv/mv/hv/ev electric motor textures are static 16x16, so the motion is
# generated here: the base pixels come straight from GregTech, and a highlight is swept
# vertically along the motor's shaft band to read as rotation.
#
# This script touches ONLY these four items. Nothing else in the pack is modified.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/animate-motors.ps1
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

$ItemDir = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$GtItem  = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/item'

if (-not (Test-Path $ItemDir)) { throw "Item dir not found: $ItemDir" }
if (-not (Test-Path $GtItem))  { throw "GregTech item textures not found: $GtItem" }

# ---------------------------------------------------------------- the four targets
#
# mi item name -> gregtech source texture (without the .png)

$Motors = [ordered]@{
    'motor'                = 'lv_electric_motor'
    'large_motor'          = 'mv_electric_motor'
    'advanced_motor'       = 'hv_electric_motor'
    'large_advanced_motor' = 'ev_electric_motor'
}

$FrameCount = 8      # frames in the generated strip
$FrameTime  = 2      # ticks per frame; 8 frames * 2 = 16 ticks per loop

# ---------------------------------------------------------------- shaft detection

<#
  Locate the motor's shaft band.

  The motor art is a cylinder seen from the side with a vertical bright band down the middle
  of its body -- the shaft. Rather than hard-coding a column, the brightest vertical run
  through the body is found, so this keeps working if the art is swapped.
#>
function Find-ShaftColumn {
    param([Parameter(Mandatory)]$Bitmap)

    $w = $Bitmap.Width
    $bestX = -1
    $bestScore = -1.0

    for ($x = 2; $x -lt ($w - 2); $x++) {
        $sum = 0.0; $n = 0
        for ($y = 3; $y -le 12; $y++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $sum += ($c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114)
            $n++
        }
        if ($n -lt 6) { continue }
        $score = $sum / $n
        if ($score -gt $bestScore) { $bestScore = $score; $bestX = $x }
    }
    return $bestX
}

<#
  Build the animated strip.

  Each frame dims the whole shaft and restores full brightness over a short vertical window,
  with the window marching top to bottom and wrapping. Brightening alone does not work here:
  the GregTech shaft is already 226/255 at its core, so anything brighter saturates and the
  sweep becomes invisible. Dimming first gives the highlight somewhere to travel.

  This is the same idea as GregTech's own animated motors, where a highlight moves across the
  centre rather than the whole part brightening at once.
#>
function New-AnimatedMotor {
    param(
        [Parameter(Mandatory)][string]$GtBase,
        [Parameter(Mandatory)][string]$OutPath,
        [Parameter(Mandatory)][int]$Frames,
        [Parameter(Mandatory)][int]$ShaftX
    )

    $size = 16
    $src = [System.Drawing.Bitmap]::FromFile($GtBase)

    $bmp = New-Object System.Drawing.Bitmap $size, ($size * $Frames), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

    # The shaft's vertical extent, so the highlight travels over the visible band only.
    $top = 3; $bottom = 12
    $span = $bottom - $top + 1
    $bandHeight = 3            # how many pixels wide the highlight is

    for ($f = 0; $f -lt $Frames; $f++) {
        $baseY = $f * $size

        # Where this frame's highlight sits on the band.
        $head = $top + [int][math]::Round(($span - 1) * $f / $Frames)

        for ($y = 0; $y -lt $size; $y++) {
            for ($x = 0; $x -lt $size; $x++) {
                $c = $src.GetPixel($x, $y)
                $r = $c.R; $g = $c.G; $b = $c.B

                if ($c.A -gt 16 -and $x -eq $ShaftX -and $y -ge $top -and $y -le $bottom) {
                    # Distance from this frame's highlight head, wrapping around the band.
                    $d = [math]::Abs($y - $head)
                    if ($d -gt ($span / 2)) { $d = $span - $d }

                    if ($d -lt $bandHeight) {
                        # Inside the highlight: full original brightness, fading at the edge.
                        $k = 1.0 - 0.35 * ($d / $bandHeight)
                        $r = [math]::Min(255, [int]($r * $k))
                        $g = [math]::Min(255, [int]($g * $k))
                        $b = [math]::Min(255, [int]($b * $k))
                    } else {
                        # Away from the highlight: dim the shaft, which is what makes the
                        # travelling bright window readable.
                        $r = [int]($r * 0.52); $g = [int]($g * 0.52); $b = [int]($b * 0.52)
                    }
                }

                $bmp.SetPixel($x, $baseY + $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
            }
        }
    }

    $dir = Split-Path -Parent $OutPath
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $bmp.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    $src.Dispose()
}

function Write-AnimationMeta {
    param(
        [Parameter(Mandatory)][string]$PngPath,
        [Parameter(Mandatory)][int]$FrameTime
    )
    $meta = @"
{
  "animation": {
    "frametime": $FrameTime
  }
}
"@
    [System.IO.File]::WriteAllText("$PngPath.mcmeta", $meta)
}

# ---------------------------------------------------------------- plan

$plan = New-Object System.Collections.Generic.List[object]
foreach ($mi in $Motors.Keys) {
    $gtRel = $Motors[$mi]
    $gtPath = Join-Path $GtItem "$gtRel.png"
    $miPath = Join-Path $ItemDir "$mi.png"

    if (-not (Test-Path $gtPath)) { Write-Warning "missing GT source: $gtRel.png"; continue }
    if (-not (Test-Path $miPath)) { Write-Warning "missing MI target: $mi.png"; continue }

    $probe = [System.Drawing.Bitmap]::FromFile($gtPath)
    $shaftX = Find-ShaftColumn -Bitmap $probe
    $probe.Dispose()
    if ($shaftX -lt 0) { Write-Warning "no shaft column found in $gtRel"; continue }

    $plan.Add([pscustomobject]@{
        Mi     = $mi
        GtRel  = $gtRel
        GtPath = $gtPath
        MiPath = $miPath
        ShaftX = $shaftX
    })
}

Write-Host "motors to animate : $($plan.Count)"
Write-Host "frames            : $FrameCount"
Write-Host "frametime         : $FrameTime ticks"
Write-Host ''
foreach ($p in $plan) {
    Write-Host ("  {0,-24} <- gtceu:{1,-20} shaft column x={2}" -f $p.Mi, $p.GtRel, $p.ShaftX)
}
Write-Host ''

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    exit 0
}

# ---------------------------------------------------------------- write

foreach ($p in $plan) {
    New-AnimatedMotor -GtBase $p.GtPath -OutPath $p.MiPath -Frames $FrameCount -ShaftX $p.ShaftX
    Write-AnimationMeta -PngPath $p.MiPath -FrameTime $FrameTime
    Write-Host "  wrote $($p.Mi).png ($FrameCount frames) + .mcmeta"
}

Write-Host ''
Write-Host 'Done.'
