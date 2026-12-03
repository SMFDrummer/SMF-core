# Build modern_industrialization:electronic_circuit from gtceu:nano_processor, animated with the
# crystal_processor burst.
#
# Three parts:
#   1. SHAPE     : gtceu:nano_processor (native 16x16, static)
#   2. COLOUR    : MI's own electronic_circuit palette, materials kept distinct
#   3. ANIMATION : the expanding-cross burst from gtceu:crystal_processor, same as analog_circuit
#
# Material mapping:
#   GT's palette carries THREE families and MI's carries TWO, so they are matched by material rather
#   than collapsed onto one ramp:
#     * greys (the chip body)   -> MI's blue ramp
#     * warm ambers (traces)    -> MI's gold ramp
#     * two cyan accent dots    -> MI's gold ramp as well, since MI has no cyan; folding them into the
#                                  gold family keeps them as bright accents instead of turning them grey
#
# Animation, decoded from crystal_processor (identical to the analog_circuit treatment):
#   * 7 frames; frame 0 rests and is held 35 ticks;
#   * two expanding crosses, at (5,6) and (10,7): one cell, then the 4 cells one step out, then the 4
#     cells two steps out;
#   * mcmeta timeline: 0:35, 1, 2, 2, 3, 3, 0:35, 4, 5, 5, 6, 6.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-electronic-circuit.ps1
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
$Target  = Join-Path $ItemDir 'electronic_circuit.png'
$ShapeSrc = Join-Path $GtItem 'nano_processor.png'

if (-not (Test-Path $ShapeSrc)) { throw "shape not found: $ShapeSrc" }
if (-not (Test-Path $Target))   { throw "target not found: $Target" }

$NeutralChroma = 20
$FrameCount = 7

# The two bursts, transcribed from crystal_processor. Single-cell frames use the unary comma to stay a
# one-element list: without it PowerShell unwraps @(@(5,6)) into a flat @(5,6) and the coordinates come
# back as two separate Int32s.
$LitByFrame = @{
    0 = @()
    1 = @(,@(5, 6))
    2 = @(@(5, 5), @(4, 6), @(6, 6), @(5, 7))
    3 = @(@(5, 4), @(3, 6), @(7, 6), @(5, 8))
    4 = @(,@(10, 7))
    5 = @(@(10, 6), @(9, 7), @(11, 7), @(10, 8))
    6 = @(@(10, 5), @(8, 7), @(12, 7), @(10, 9))
}

# crystal_processor's exact timeline.
$Timeline = @(
    @{ Index = 0; Time = 35 },
    @{ Index = 1 }, @{ Index = 2 }, @{ Index = 2 }, @{ Index = 3 }, @{ Index = 3 },
    @{ Index = 0; Time = 35 },
    @{ Index = 4 }, @{ Index = 5 }, @{ Index = 5 }, @{ Index = 6 }, @{ Index = 6 }
)

# ---------------------------------------------------------------- helpers

function Get-ToneRamps {
    param([Parameter(Mandatory)]$Bitmap)

    $seen = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $seen["$($c.R),$($c.G),$($c.B)"] = @{ R = $c.R; G = $c.G; B = $c.B }
        }
    }
    $neutral = New-Object System.Collections.Generic.List[object]
    $colored = New-Object System.Collections.Generic.List[object]
    foreach ($k in $seen.Keys) {
        $v = $seen[$k]
        $mx = [math]::Max($v.R, [math]::Max($v.G, $v.B))
        $mn = [math]::Min($v.R, [math]::Min($v.G, $v.B))
        $o = [pscustomobject]@{ R = $v.R; G = $v.G; B = $v.B; Lum = ($v.R * 0.299 + $v.G * 0.587 + $v.B * 0.114) }
        if (($mx - $mn) -lt $NeutralChroma) { $neutral.Add($o) } else { $colored.Add($o) }
    }
    return @{
        Neutral = @($neutral | Sort-Object -Property Lum)
        Colored = @($colored | Sort-Object -Property Lum)
    }
}

<#
  Split a palette into its two material families by HUE RELATIONSHIP, not by chroma.

  Chroma alone does not identify a material. GT's greys are near-zero chroma, so a chroma test finds
  them, but MI's electronic_circuit has NO neutral tones at all: its "body" material is BLUE, with
  chroma 94-120, and its traces are gold. A chroma-based classifier therefore reported zero body tones
  and the script refused to run.

  The reliable signal is which channel leads:
    * a blue body  -> B leads R
    * a gold trace -> R leads B
  So tones are split by whether blue or red leads, which works for both palettes.
#>
function Split-ByHue {
    param([Parameter(Mandatory)]$Tones)

    $blue = New-Object System.Collections.Generic.List[object]
    $warm = New-Object System.Collections.Generic.List[object]
    foreach ($t in $Tones) {
        if ($t.B -gt $t.R) { $blue.Add($t) } else { $warm.Add($t) }
    }
    return @{
        Blue = @($blue | Sort-Object -Property Lum)
        Warm = @($warm | Sort-Object -Property Lum)
    }
}

function New-ToneMap {
    param([Parameter(Mandatory)]$Source, [Parameter(Mandatory)]$Target)
    $m = @{}
    if ($Source.Count -eq 0 -or $Target.Count -eq 0) { return $m }
    for ($i = 0; $i -lt $Source.Count; $i++) {
        $rank = if ($Source.Count -gt 1) { $i / ($Source.Count - 1) } else { 0 }
        $ti = [int][math]::Round($rank * ($Target.Count - 1))
        if ($ti -ge $Target.Count) { $ti = $Target.Count - 1 }
        $m["$($Source[$i].R),$($Source[$i].G),$($Source[$i].B)"] = $Target[$ti]
    }
    return $m
}

# ---------------------------------------------------------------- read sources

$shape = [System.Drawing.Bitmap]::FromFile($ShapeSrc)

# MI's palette comes from a pristine cached copy, never from the target: this script overwrites the
# target, so reading it back would make a second run map the colours onto themselves.
$PaletteCache = Join-Path $PSScriptRoot '_palette_electronic_circuit.png'
if (-not (Test-Path $PaletteCache)) {
    $probe = [System.Drawing.Bitmap]::FromFile($Target)
    $isPristine = ($probe.Width -eq 16 -and $probe.Height -eq 16)
    $probe.Dispose()
    if (-not $isPristine) {
        $shape.Dispose()
        throw "target is already animated and no pristine palette cache exists"
    }
    Copy-Item -LiteralPath $Target -Destination $PaletteCache -Force
    Write-Host "  seeded palette cache: _palette_electronic_circuit.png"
}

$mi = [System.Drawing.Bitmap]::FromFile($PaletteCache)
$miRamps = Get-ToneRamps -Bitmap $mi
$mi.Dispose()
$gtRamps = Get-ToneRamps -Bitmap $shape

# Split each palette by hue relationship. GT's greys have no leading channel, so they land in the warm
# group by the B>R test; they are separated out first by chroma.
$gtNeutral = @($gtRamps.Neutral)
$gtWarm = @($gtRamps.Colored | Where-Object { $_.B -le $_.R })
$gtBlue = @($gtRamps.Colored | Where-Object { $_.B -gt $_.R })

$miHue = Split-ByHue -Tones @($miRamps.Neutral + $miRamps.Colored)
$miBlue = $miHue.Blue
$miWarm = $miHue.Warm

if ($miBlue.Count -eq 0) { throw "MI palette has no blue tones" }
if ($miWarm.Count -eq 0) { throw "MI palette has no warm tones" }
if ($gtNeutral.Count -eq 0) { throw "shape has no neutral tones" }

# Body: GT greys -> MI blues.
# Traces: GT warm + any GT cyan accents -> MI warm golds. MI has no cyan, so folding the accents into
# the gold family keeps them as accents rather than turning them grey.
$bodyMap = New-ToneMap -Source $gtNeutral -Target $miBlue
$traceMap = New-ToneMap -Source @($gtWarm + $gtBlue) -Target $miWarm

$toneMap = @{}
foreach ($k in $bodyMap.Keys) { $toneMap[$k] = $bodyMap[$k] }
foreach ($k in $traceMap.Keys) { $toneMap[$k] = $traceMap[$k] }

Write-Host "shape        : gtceu:nano_processor (16x16 static)"
Write-Host "animation    : gtceu:crystal_processor ($FrameCount frames, 2 bursts)"
Write-Host "palette      : MI electronic_circuit (cached pristine copy)"
Write-Host ''
Write-Host "GT tones     : $($gtNeutral.Count) grey + $($gtWarm.Count) warm + $($gtBlue.Count) cyan"
Write-Host "MI tones     : $($miBlue.Count) blue + $($miWarm.Count) gold"
Write-Host ''
Write-Host 'body (GT grey -> MI blue):'
foreach ($t in $gtNeutral) {
    $m = $bodyMap["$($t.R),$($t.G),$($t.B)"]
    Write-Host ("  ({0,3},{1,3},{2,3}) -> ({3,3},{4,3},{5,3})" -f $t.R, $t.G, $t.B, $m.R, $m.G, $m.B)
}
Write-Host 'trace (GT warm/cyan -> MI gold):'
foreach ($t in @($gtWarm + $gtBlue)) {
    $m = $traceMap["$($t.R),$($t.G),$($t.B)"]
    Write-Host ("  ({0,3},{1,3},{2,3}) -> ({3,3},{4,3},{5,3})" -f $t.R, $t.G, $t.B, $m.R, $m.G, $m.B)
}
Write-Host ''

# Every burst cell must exist on the shape.
foreach ($f in $LitByFrame.Keys) {
    foreach ($pt in $LitByFrame[$f]) {
        if ($shape.GetPixel($pt[0], $pt[1]).A -le 16) {
            $fx = $pt[0]; $fy = $pt[1]
            $shape.Dispose()
            throw "frame ${f}: cell (${fx},${fy}) is transparent on the shape"
        }
    }
}

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $shape.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

$base = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { $base.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
        $t = $toneMap["$($c.R),$($c.G),$($c.B)"]
        if (-not $t) { throw "no mapping for tone ($($c.R),$($c.G),$($c.B))" }
        $base.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
    }
}
$shape.Dispose()

# The lit accent: pure white. It must be strictly brighter than every tone in the resting palette --
# MI's brightest is (245,232,196), and using it directly would leave cells that already rest at that
# colour unchanged, which is exactly the trap that made an earlier burst light only 3 of 4 cells.
$accent = [pscustomobject]@{ R = 255; G = 255; B = 255 }
$LitBlend = 0.80

$bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($f = 0; $f -lt $FrameCount; $f++) {
    $baseY = $f * 16
    $lit = @{}
    foreach ($pt in $LitByFrame[$f]) { $lit["$($pt[0]),$($pt[1])"] = $true }

    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $base.GetPixel($x, $y)
            if ($lit.ContainsKey("$x,$y")) {
                # Blend from the cell's own colour so the burst keeps the texture's shading variation.
                $r = [int]($c.R + ($accent.R - $c.R) * $LitBlend)
                $g = [int]($c.G + ($accent.G - $c.G) * $LitBlend)
                $b = [int]($c.B + ($accent.B - $c.B) * $LitBlend)
                $bmp.SetPixel($x, $baseY + $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
            } else {
                $bmp.SetPixel($x, $baseY + $y, [System.Drawing.Color]::FromArgb($c.A, $c.R, $c.G, $c.B))
            }
        }
    }
    Write-Host ("  frame $f : $($lit.Count) lit" + $(if ($lit.Count -eq 0) { ' (rest)' } else { '' }))
}
$base.Dispose()

$tmp = "$Target.new"
$bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

$entries = foreach ($e in $Timeline) {
    if ($e.ContainsKey('Time')) { "      { ""index"": $($e.Index), ""time"": $($e.Time) }" }
    else { "      $($e.Index)" }
}
$meta = @"
{
  "animation": {
    "frametime": 1,
    "interpolate": false,
    "frames": [
$($entries -join ",`n")
    ]
  }
}
"@
[System.IO.File]::WriteAllText("$Target.mcmeta", $meta)

Write-Host ''
Write-Host "wrote electronic_circuit.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
