# Build modern_industrialization:transistor from gtceu:transistor, adding a slow blink.
#
# Requested: GregTech's shape with MI's colours, plus a SLOW cyclic blink on the two decorative dots in
# the middle of the body.
#
# The GT source is a STATIC 16x16 texture -- it ships no animation -- so the blink is designed here rather
# than copied. That is why this script has no reference mcmeta to transcribe.
#
# The two dots, measured from the source:
#
#     (6,7) (7,7) (8,7)     upper dot row
#     (6,9) (7,9)           lower dot row
#
# They are the two brightest groups inside the body (luminance 191/143 against a body of 106-134), so they
# are identified as the cells on the dot rows at or above a luminance threshold, rather than by listing
# coordinates.
#
# Motion: BOTH dot rows brighten and dim together, driven by a raised cosine so the rise and fall are
# smooth. The cycle is deliberately slow -- the strip holds 12 frames at frametime 6, i.e. 72 ticks
# (3.6 seconds) per cycle -- and frame 0 sits at rest so the static pose is unchanged.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-transistor.ps1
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
$Target  = Join-Path $ItemDir 'transistor.png'
$ShapeSrc = Join-Path $GtItem 'transistor.png'
$PaletteCache = Join-Path $PSScriptRoot '_palette_transistor.png'

foreach ($f in @($ShapeSrc, $Target)) {
    if (-not (Test-Path $f)) { throw "not found: $f" }
}

$FrameCount = 12
$FrameTime  = 6      # 12 frames * 6 = 72 ticks (~3.6s) per cycle: deliberately slow

# The decorative dot rows, measured from the source.
$DotRows = @(7, 9)
# A dot cell is a bright cell on those rows.
$DotThreshold = 140

# How far the dots brighten at the peak of the cycle.
$GlowBoost = 0.75

if (-not (Test-Path $PaletteCache)) {
    $probe = [System.Drawing.Bitmap]::FromFile($Target)
    $ok = ($probe.Width -eq 16 -and $probe.Height -eq 16)
    $probe.Dispose()
    if (-not $ok) { throw "target is not a plain 16x16 and no palette cache exists" }
    Copy-Item -LiteralPath $Target -Destination $PaletteCache -Force
    Write-Host "seeded palette cache: _palette_transistor.png"
}

# ---------------------------------------------------------------- helpers

function Get-Tones {
    param([Parameter(Mandatory)]$Bitmap)
    $seen = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $seen["$($c.R),$($c.G),$($c.B)"] = @{ R = $c.R; G = $c.G; B = $c.B }
        }
    }
    $list = New-Object System.Collections.Generic.List[object]
    foreach ($k in $seen.Keys) {
        $v = $seen[$k]
        $list.Add([pscustomobject]@{ R = $v.R; G = $v.G; B = $v.B
                                     Lum = ($v.R * 0.299 + $v.G * 0.587 + $v.B * 0.114) })
    }
    return @($list | Sort-Object -Property Lum)
}

function Resolve-RampColor {
    param($Ramp, [double]$Lum, [double]$SrcMin, [double]$SrcMax)
    $span = [math]::Max(1.0, ($SrcMax - $SrcMin))
    $t = ($Lum - $SrcMin) / $span
    if ($t -lt 0) { $t = 0 }
    if ($t -gt 1) { $t = 1 }
    $pos = $t * ($Ramp.Count - 1)
    $lo = [int][math]::Floor($pos)
    $hi = $lo + 1
    if ($lo -ge $Ramp.Count) { $lo = $Ramp.Count - 1 }
    if ($hi -ge $Ramp.Count) { $hi = $Ramp.Count - 1 }
    $frac = $pos - $lo
    $a = $Ramp[$lo]; $b = $Ramp[$hi]
    return [pscustomobject]@{
        R = [int][math]::Round($a.R + ($b.R - $a.R) * $frac)
        G = [int][math]::Round($a.G + ($b.G - $a.G) * $frac)
        B = [int][math]::Round($a.B + ($b.B - $a.B) * $frac)
    }
}

# ---------------------------------------------------------------- read sources

$shape = [System.Drawing.Bitmap]::FromFile($ShapeSrc)
if ($shape.Width -ne 16 -or $shape.Height -ne 16) {
    $w = $shape.Width; $h = $shape.Height
    $shape.Dispose()
    throw "shape is ${w}x${h}, expected 16x16"
}

$mi = [System.Drawing.Bitmap]::FromFile($PaletteCache)
$miTones = Get-Tones -Bitmap $mi
$mi.Dispose()
if ($miTones.Count -lt 4) { $shape.Dispose(); throw "MI palette has too few tones ($($miTones.Count))" }

# Luminance range of the SOURCE art, used to place each tone on MI's ramp.
$srcMin = 999.0; $srcMax = -1.0
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $l = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
        if ($l -lt $srcMin) { $srcMin = $l }
        if ($l -gt $srcMax) { $srcMax = $l }
    }
}

# The dot cells: bright cells on the dot rows.
$dotCells = New-Object System.Collections.Generic.List[string]
for ($y = 0; $y -lt 16; $y++) {
    if ($DotRows -notcontains $y) { continue }
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $l = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
        if ($l -ge $DotThreshold) { $dotCells.Add("$x,$y") }
    }
}
if ($dotCells.Count -eq 0) { $shape.Dispose(); throw "no decorative dot cells found on rows $($DotRows -join ', ')" }

Write-Host "shape        : gtceu:transistor (16x16, static -- the blink is designed here)"
Write-Host "palette      : MI transistor ($($miTones.Count) tones)"
Write-Host "source range : luminance $([int]$srcMin) .. $([int]$srcMax)"
Write-Host "dot cells    : $($dotCells.Count) -> $($dotCells -join ' ')"
Write-Host "cycle        : $FrameCount frames x $FrameTime ticks = $($FrameCount * $FrameTime) ticks"
Write-Host ''

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $shape.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

# Recolour the static art first.
$base = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { $base.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
        $l = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
        $t = Resolve-RampColor -Ramp $miTones -Lum $l -SrcMin $srcMin -SrcMax $srcMax
        $base.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
    }
}
$shape.Dispose()

$bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($f = 0; $f -lt $FrameCount; $f++) {
    # Raised cosine: 0 at frame 0, 1 at the midpoint, back to 0 at the end, so the loop closes cleanly and
    # frame 0 is the untouched art.
    $glow = (1.0 - [math]::Cos(2.0 * [math]::PI * $f / $FrameCount)) / 2.0 * $GlowBoost

    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $base.GetPixel($x, $y)
            $r = $c.R; $g = $c.G; $b = $c.B

            if ($glow -gt 0 -and $dotCells.Contains("$x,$y")) {
                # Brighten towards white, preserving the cell's own hue.
                $r = [math]::Min(255, [int]($c.R + (255 - $c.R) * $glow))
                $g = [math]::Min(255, [int]($c.G + (255 - $c.G) * $glow))
                $b = [math]::Min(255, [int]($c.B + (255 - $c.B) * $glow))
            }

            $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
        }
    }
    Write-Host ("  frame $f : glow {0:N2}" -f $glow)
}
$base.Dispose()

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
Write-Host "wrote transistor.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
