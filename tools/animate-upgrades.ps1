# Add a breathing glow to the middle element of the six MI upgrade items.
#
# Requested design: each upgrade icon is made of two parts, and only the MIDDLE one breathes.
# Everything else stays exactly as the original.
#
# The two parts, per the user's description and confirmed by measurement:
#
#   steel_upgrade            middle = yellow block        left = grey
#   basic_upgrade            middle = grey-black block    left = red
#   advanced_upgrade         middle = grey-black block    left = blue
#   turbo_upgrade            middle = grey-black block    left = blue (diagonal strip)
#   highly_advanced_upgrade  middle = brown block         left = pink
#   quantum_upgrade          middle = blue block          left = skin
#
# Automatic detection was tried first and abandoned: in turbo and quantum the middle part and
# the outer part are the same colour family, so colour alone cannot separate them (the detector
# returned the entire icon for both). The parts are therefore expressed as explicit colour
# rules below, each derived from the actual pixel values rather than guessed.
#
# This script touches ONLY these six items. Nothing else in the pack is modified.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/animate-upgrades.ps1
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
$CtmiDir = Join-Path $RepoRoot '.refer/CTMI/assets/modern_industrialization/textures/item'

if (-not (Test-Path $ItemDir)) { throw "Item dir not found: $ItemDir" }
if (-not (Test-Path $CtmiDir)) { throw "CTMI item dir not found: $CtmiDir" }

$FrameCount = 8      # frames in the generated strip
$FrameTime  = 3      # ticks per frame; 8 frames * 3 = 24 ticks (~1.2s) per breath

$GlowUp   = 0.55     # +55% brightness at the top of the breath
$GlowDown = 0.20     # -20% at the bottom, so it visibly settles rather than only pulsing up

# ---------------------------------------------------------------- part classification
#
# Each entry says which pixels belong to the MIDDLE part. Everything else that is opaque is the
# left/outer part and is copied untouched.
#
# The tests are written on colour relationships (channel ordering and relative magnitude) rather
# than exact RGB triples, so they hold across the whole shaded ramp of each part instead of only
# its dominant tone.

$Classifiers = [ordered]@{
    # middle = yellow: red leads, green mid, blue lowest, and clearly warm
    'steel_upgrade' = {
        param($c)
        return ($c.R -gt ($c.B + 40)) -and ($c.G -gt $c.B) -and ($c.R -gt 90)
    }

    # middle = grey-black: near-equal channels and dark
    'basic_upgrade' = {
        param($c)
        $mx = [math]::Max($c.R, [math]::Max($c.G, $c.B))
        $mn = [math]::Min($c.R, [math]::Min($c.G, $c.B))
        return (($mx - $mn) -lt 20)
    }

    # middle = grey-black
    'advanced_upgrade' = {
        param($c)
        $mx = [math]::Max($c.R, [math]::Max($c.G, $c.B))
        $mn = [math]::Min($c.R, [math]::Min($c.G, $c.B))
        return (($mx - $mn) -lt 20)
    }

    # middle = grey-black (the blue here is the left strip)
    'turbo_upgrade' = {
        param($c)
        $mx = [math]::Max($c.R, [math]::Max($c.G, $c.B))
        $mn = [math]::Min($c.R, [math]::Min($c.G, $c.B))
        return (($mx - $mn) -lt 20)
    }

    # middle = brown: warm, red leads green, green leads blue, but darker than the pink
    'highly_advanced_upgrade' = {
        param($c)
        return ($c.R -gt $c.G) -and ($c.G -gt $c.B) -and ($c.R -lt 170)
    }

    # middle = blue: blue clearly leads red
    'quantum_upgrade' = {
        param($c)
        return ($c.B -gt ($c.R + 60))
    }
}

# ---------------------------------------------------------------- rendering

<#
  Build the animated strip.

  Only pixels the classifier accepts breathe; they follow a sine so the rise and fall are
  smooth. Every other opaque pixel is copied byte-for-byte in every frame, so the rest of the
  icon is identical to the original throughout the whole animation.
#>
function New-BreathingUpgrade {
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$OutPath,
        [Parameter(Mandatory)][int]$Frames,
        [Parameter(Mandatory)][scriptblock]$IsMiddle
    )

    $size = 16
    $src = [System.Drawing.Bitmap]::FromFile($Source)
    $bmp = New-Object System.Drawing.Bitmap $size, ($size * $Frames), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

    for ($f = 0; $f -lt $Frames; $f++) {
        $baseY = $f * $size

        # One breath per cycle. The sine starts at 0, so frame 0 is the untouched icon and the
        # glow peaks mid-cycle.
        $s = [math]::Sin(2.0 * [math]::PI * $f / $Frames)
        $k = if ($s -ge 0) { 1.0 + $GlowUp * $s } else { 1.0 - $GlowDown * (-$s) }

        for ($y = 0; $y -lt $size; $y++) {
            for ($x = 0; $x -lt $size; $x++) {
                $c = $src.GetPixel($x, $y)
                $r = $c.R; $g = $c.G; $b = $c.B

                if ($c.A -gt 16 -and (& $IsMiddle $c)) {
                    $r = [math]::Max(0, [math]::Min(255, [int]($c.R * $k)))
                    $g = [math]::Max(0, [math]::Min(255, [int]($c.G * $k)))
                    $b = [math]::Max(0, [math]::Min(255, [int]($c.B * $k)))
                }

                $bmp.SetPixel($x, $baseY + $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
            }
        }
    }

    $dir = Split-Path -Parent $OutPath
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }

    # The source is also the destination and $src still holds the file open, so write to a
    # temporary file and swap it in after releasing every handle.
    $tmp = "$OutPath.new"
    $bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    $src.Dispose()
    Move-Item -LiteralPath $tmp -Destination $OutPath -Force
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
foreach ($name in $Classifiers.Keys) {
    # Always start from the CTMI original so re-runs never compound the glow.
    $srcPng = Join-Path $CtmiDir "$name.png"
    if (-not (Test-Path $srcPng)) { Write-Warning "missing CTMI source: $name.png"; continue }

    $isMiddle = $Classifiers[$name]

    # Count the middle pixels, and sanity-check that both parts exist.
    $probe = [System.Drawing.Bitmap]::FromFile($srcPng)
    $mid = 0; $outer = 0
    $eMinX = 99; $eMaxX = -1; $eMinY = 99; $eMaxY = -1
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $probe.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            if (& $isMiddle $c) {
                $mid++
                if ($x -lt $eMinX) { $eMinX = $x }
                if ($x -gt $eMaxX) { $eMaxX = $x }
                if ($y -lt $eMinY) { $eMinY = $y }
                if ($y -gt $eMaxY) { $eMaxY = $y }
            } else { $outer++ }
        }
    }
    $probe.Dispose()

    $plan.Add([pscustomobject]@{
        Name  = $name
        Source = $srcPng
        Dest  = Join-Path $ItemDir "$name.png"
        Classifier = $isMiddle
        Mid   = $mid
        Outer = $outer
        Box   = if ($eMaxX -lt 0) { '-' } else { "x $eMinX-$eMaxX, y $eMinY-$eMaxY" }
    })
}

Write-Host "upgrades to animate : $($plan.Count)"
Write-Host "frames              : $FrameCount (frametime $FrameTime = $($FrameCount * $FrameTime) ticks per breath)"
Write-Host "motion              : middle part breathes; outer part copied untouched"
Write-Host ''
foreach ($p in $plan) {
    Write-Host ("  {0,-26} middle {1,3} px  outer {2,3} px   {3}" -f $p.Name, $p.Mid, $p.Outer, $p.Box)
}
Write-Host ''

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    exit 0
}

# ---------------------------------------------------------------- write

foreach ($p in $plan) {
    if ($p.Mid -eq 0)   { throw "classifier selected nothing for $($p.Name)" }
    if ($p.Outer -eq 0) { throw "classifier selected the whole icon for $($p.Name)" }
    New-BreathingUpgrade -Source $p.Source -OutPath $p.Dest -Frames $FrameCount -IsMiddle $p.Classifier
    Write-AnimationMeta -PngPath $p.Dest -FrameTime $FrameTime
    Write-Host "  wrote $($p.Name).png ($FrameCount frames, $($p.Mid) px breathing) + .mcmeta"
}

Write-Host ''
Write-Host 'Done.'
