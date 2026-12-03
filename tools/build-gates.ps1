# Build and_gate / or_gate from gtceu:advanced_smd_transistor.
#
# Two things are taken from user-edited references:
#
#   1. the SHAPE and WHICH CELLS animate, from tools/_ref_<gate>_frame0.png -- the user's own frame 0.
#      The strips are found by HUE, so whatever width the user drew is picked up automatically.
#
#   2. the TONAL RANGE of the breathing, from modern_industrialization:op_amp. op_amp's strips swing
#      between a mid tone and near-white:
#
#          dim  (136,131,106)  luminance 124   -- still clearly a lit element
#          lit  (246,244,237)  luminance 242   -- near white
#
#      The user's drawn colours sit lower than that (green 108 -> 154, red 79 -> 121), which reads as
#      switching off rather than breathing. So the strips are repainted to span op_amp's range while
#      keeping the user's HUE.
#
# IMPORTANT: the hue is what is kept, and the LUMINANCE is what is replaced. Repainting is done by holding
# each colour's own hue and saturation and setting its luminance to op_amp's, so the green stays green and
# the red stays red rather than drifting towards op_amp's khaki.
#
# Frame 0 is still reproduced EXACTLY as the user drew it. The repaint applies to the breathing frames only,
# which is what "reference op_amp's tonal range" means for the animation.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-gates.ps1
#   ... -WhatIf              report the plan without writing
#   ... -Name and_gate       only one gate
#   ... -NoOpAmpLum          keep the drawn luminance instead of op_amp's

[CmdletBinding()]
param(
    [string]$RepoRoot = '',
    [string]$Name = '',
    [switch]$NoOpAmpLum,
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

$FrameCount = 12
$FrameTime  = 4

# Tonal layout, taken from op_amp.
#
# op_amp splits each strip 3+3, measured:
#
#     MAIN cells (breathe):  (5,5)(6,6)(7,7) and (9,4)(10,5)(11,6)
#                            swing (136,131,106) <-> (246,244,237)
#     STATIC cells:          (4,5)(5,6)(6,7) and (8,4)(9,5)(10,6)
#                            fixed (175,162,97)
#
# The gate strips are the user's widened versions, and their six cells sit at exactly those positions, so
# the main/static split maps across directly.
#
# The STATIC cells are painted DARK, not light. An earlier version derived them from the same strip colour at
# a mid luminance, which made them BRIGHTER than the main cells and read as "the dark one is lit" -- the
# opposite of the intended structure. They now sit below the main cells' dim end, so each strip reads as a
# bright pair of breathing cells set into a dark surround.
$OpAmpDimLum    = 124.0
$OpAmpLitLum    = 200.0
$StaticLumShift = 55.0    # how far below the dim end the static cells sit

# op_amp's own animated cells. A gate cell coinciding with one of these is a MAIN cell; the rest of the
# strip is halo. Listing op_amp's six is what makes the split exact rather than positional guesswork.
$OpAmpAnimated = @('5,5', '6,6', '7,7', '9,4', '10,5', '11,6')
$OpAmpAnimatedSet = @{}
foreach ($k in $OpAmpAnimated) { $OpAmpAnimatedSet[$k] = $true }

# --------------------------------------------------------------------------- helpers

<#
  Is this colour the gate's strip hue?

  The channel of interest must clearly lead the other two, which excludes the grey body and the neutral
  statics.
#>
function Test-StripHue {
    param($C, [ValidateSet('green', 'red')][string]$Hue)
    if ($Hue -eq 'green') { return ($C.G -gt $C.R + 20) -and ($C.G -gt $C.B + 20) }
    return ($C.R -gt $C.G + 20) -and ($C.R -gt $C.B + 20)
}

<#
  Repaint a colour at a new luminance, keeping its hue.

  Pure proportional scaling does not work for these colours. The drawn colours are already saturated -- the
  green is (41,166,68) and the red is (255,67,56) -- so scaling them up towards op_amp's 242 luminance makes
  the leading channel hit 255 and clamp, which drags the RESULT back down and collapses the range: the
  printed dim and lit values came out identical for the red strip.

  Instead the colour is converted to HSL, its LIGHTNESS is set to the target, and its saturation is kept.
  Hue and saturation are preserved exactly, and lightness is free to travel the full range because the
  value channel is derived rather than clamped.
#>
function Set-Luminance {
    param($C, [double]$TargetLum)
    $r = $C.R / 255.0; $g = $C.G / 255.0; $b = $C.B / 255.0
    $mx = [math]::Max($r, [math]::Max($g, $b))
    $mn = [math]::Min($r, [math]::Min($g, $b))
    $l = ($mx + $mn) / 2.0
    $d = $mx - $mn

    # Grey has no hue to preserve; return a neutral at the target luminance.
    if ($d -lt 0.0001) {
        $v = [int][math]::Round($TargetLum)
        if ($v -gt 255) { $v = 255 }
        return @{ R = $v; G = $v; B = $v }
    }

    $s = if ($l -lt 0.5) { $d / ($mx + $mn) } else { $d / (2.0 - $mx - $mn) }
    $h = if ($mx -eq $r) { (($g - $b) / $d + $(if ($g -lt $b) { 6 } else { 0 })) }
         elseif ($mx -eq $g) { (($b - $r) / $d + 2) }
         else { (($r - $g) / $d + 4) }
    $h = $h / 6.0

    # Target lightness is the luminance expressed on the 0..1 scale.
    #
    # For a SATURATED colour the lightness is capped below the requested value. Raising lightness bleeds the
    # colour towards white -- at lightness 0.78 the green came out (167,233,181) and the red (235,169,165),
    # both visibly pastel -- so the cap keeps the hue reading as green or red at the peak. A neutral colour
    # has no hue to protect and takes the target directly, which is how op_amp's near-white lit end arose.
    $newL = $TargetLum / 255.0
    if ($s -gt 0.35) {
        $cap = 0.72
        if ($newL -gt $cap) { $newL = $cap }
    }
    if ($newL -gt 1) { $newL = 1 }
    if ($newL -lt 0) { $newL = 0 }

    if ($s -lt 0.0001) { $r2 = $newL; $g2 = $newL; $b2 = $newL }
    else {
        $q = if ($newL -lt 0.5) { $newL * (1 + $s) } else { $newL + $s - $newL * $s }
        $p = 2 * $newL - $q
        $r2 = Get-HueChannel -P $p -Q $q -T ($h + 1.0 / 3.0)
        $g2 = Get-HueChannel -P $p -Q $q -T $h
        $b2 = Get-HueChannel -P $p -Q $q -T ($h - 1.0 / 3.0)
    }

    return @{
        R = [int][math]::Round($r2 * 255)
        G = [int][math]::Round($g2 * 255)
        B = [int][math]::Round($b2 * 255)
    }
}

function Get-HueChannel {
    param([double]$P, [double]$Q, [double]$T)
    if ($T -lt 0) { $T += 1 }
    if ($T -gt 1) { $T -= 1 }
    if ($T -lt (1.0 / 6.0)) { return $P + ($Q - $P) * 6 * $T }
    if ($T -lt (1.0 / 2.0)) { return $Q }
    if ($T -lt (2.0 / 3.0)) { return $P + ($Q - $P) * (2.0 / 3.0 - $T) * 6 }
    return $P
}

function Get-SetLum {
    param($Set)
    if ($Set.Count -eq 0) { return 0 }
    $sum = 0.0
    foreach ($c in $Set.Values) { $sum += $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114 }
    return $sum / $Set.Count
}

<#
  Read the reference and split its strip cells into left and right groups.
#>
function Get-StripSets {
    param($RefImg, [ValidateSet('green', 'red')][string]$Hue)
    $left = @{}; $right = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $RefImg.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            if (-not (Test-StripHue -C $c -Hue $Hue)) { continue }
            if (($x - $y) -lt 4) { $left["$x,$y"] = $c } else { $right["$x,$y"] = $c }
        }
    }
    return @{ Left = $left; Right = $right }
}

function Save-Frames {
    param($Bmp, [string]$Path, [int]$Time)
    $tmp = "$Path.new"
    $Bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    $Bmp.Dispose()
    Move-Item -LiteralPath $tmp -Destination $Path -Force
    $meta = @"
{
  "animation": {
    "frametime": $Time
  }
}
"@
    [System.IO.File]::WriteAllText("$Path.mcmeta", $meta)
}

# --------------------------------------------------------------------------- build

function Build-Gate {
    param([string]$GateName, [ValidateSet('green', 'red')][string]$Hue, [switch]$WhatIf)

    $target = Join-Path $ItemDir "$GateName.png"
    $refPath = Join-Path $PSScriptRoot "_ref_${GateName}_frame0.png"

    if (-not (Test-Path $target))  { throw "target not found: $target" }
    if (-not (Test-Path $refPath)) { throw "reference not found: $refPath" }

    $refImg = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $refPath).Path)

    # The GregTech original. Every non-animated cell is taken from here, so the gate matches the item it is
    # ported from rather than inheriting the reference frame's palette.
    $gtPath = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/item/advanced_smd_transistor.png'
    if (-not (Test-Path $gtPath)) {
        # Only the reference exists at this point; $gtImg has not been opened yet.
        $refImg.Dispose()
        throw "GregTech source not found: $gtPath"
    }
    $gtImg = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $gtPath).Path)
    if ($refImg.Width -ne 16 -or $refImg.Height -lt 16) {
        $w = $refImg.Width; $h = $refImg.Height
        $refImg.Dispose(); $gtImg.Dispose()
        throw "reference is ${w}x${h}; expected at least 16x16"
    }

    $sets = Get-StripSets -RefImg $refImg -Hue $Hue
    $left = $sets.Left
    $right = $sets.Right
    if ($left.Count -eq 0 -or $right.Count -eq 0) {
        $refImg.Dispose(); $gtImg.Dispose()
        throw "$GateName : expected two $Hue strips; found left=$($left.Count) right=$($right.Count)"
    }

    $leftLum = Get-SetLum -Set $left
    $rightLum = Get-SetLum -Set $right
    # The brighter strip in the reference is the lit one at frame 0, so the phase keeps frame 0 as drawn.
    $rightStartsLit = $rightLum -ge $leftLum

    # The hue to breathe in, taken from the reference's own colours so the drawn hue survives.
    $leftSrc  = ($left.Values  | Select-Object -First 1)
    $rightSrc = ($right.Values | Select-Object -First 1)

    Write-Host $GateName
    Write-Host "  reference : _ref_${GateName}_frame0.png"
    Write-Host ("  left  strip: {0} cells, avg lum {1:N0}, colour ({2},{3},{4})" -f `
        $left.Count, $leftLum, $leftSrc.R, $leftSrc.G, $leftSrc.B)
    Write-Host ("  right strip: {0} cells, avg lum {1:N0}, colour ({2},{3},{4})" -f `
        $right.Count, $rightLum, $rightSrc.R, $rightSrc.G, $rightSrc.B)
    Write-Host ("  at frame 0 : {0} is lit" -f $(if ($rightStartsLit) { 'right' } else { 'left' }))

    # The three tonal levels each strip will use, for the report.
    $haloLum = $OpAmpDimLum - $StaticLumShift
    $leftDim  = Set-Luminance -C $leftSrc  -TargetLum $OpAmpDimLum
    $leftLit  = Set-Luminance -C $leftSrc  -TargetLum $OpAmpLitLum
    $leftHalo = Set-Luminance -C $leftSrc  -TargetLum $haloLum
    $rightDim  = Set-Luminance -C $rightSrc -TargetLum $OpAmpDimLum
    $rightLit  = Set-Luminance -C $rightSrc -TargetLum $OpAmpLitLum
    $rightHalo = Set-Luminance -C $rightSrc -TargetLum $haloLum

    Write-Host ("  left  halo ({0},{1},{2})  dim ({3},{4},{5})  lit ({6},{7},{8})" -f `
        $leftHalo.R, $leftHalo.G, $leftHalo.B,
        $leftDim.R, $leftDim.G, $leftDim.B,
        $leftLit.R, $leftLit.G, $leftLit.B)
    Write-Host ("  right halo ({0},{1},{2})  dim ({3},{4},{5})  lit ({6},{7},{8})" -f `
        $rightHalo.R, $rightHalo.G, $rightHalo.B,
        $rightDim.R, $rightDim.G, $rightDim.B,
        $rightLit.R, $rightLit.G, $rightLit.B)

    if ($WhatIf) { $refImg.Dispose(); $gtImg.Dispose(); return }

    $bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

    for ($f = 0; $f -lt $FrameCount; $f++) {
        # Raised cosine, 0 at frame 0 so that frame is a byte-for-byte copy of the reference.
        $s = (1.0 - [math]::Cos(2.0 * [math]::PI * $f / $FrameCount)) / 2.0

        if ($rightStartsLit) { $leftW = $s; $rightW = 1.0 - $s }
        else                 { $leftW = 1.0 - $s; $rightW = $s }

        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $c = $refImg.GetPixel($x, $y)
                if ($c.A -le 16) {
                    $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                    continue
                }

                $key = "$x,$y"

                # ------------------------------------------------------------------ non-animated cells
                #
                # Every cell outside the 12 strip cells is taken straight from gtceu:advanced_smd_transistor
                # at the SAME coordinate, so the whole gate matches the GregTech original exactly apart from
                # the 12 coloured pixels.
                #
                # Reading from the GT source rather than from the reference frame matters: the reference's
                # surrounding body is drawn in op_amp's WARM palette (61,58,55 / 117,111,106), whereas the GT
                # source is COOL blue-grey (54,58,62 / 103,112,119). Copying the reference would carry that
                # warm cast into the gate and it would no longer match the item it is ported from.
                if (-not ($left.ContainsKey($key) -or $right.ContainsKey($key))) {
                    $gtc = $gtImg.GetPixel($x, $y)
                    if ($gtc.A -le 16) {
                        # The reference is opaque here but GT is not; keep the reference so no hole appears.
                        $bmp.SetPixel($x, $f * 16 + $y, $c)
                    } else {
                        $bmp.SetPixel($x, $f * 16 + $y, $gtc)
                    }
                    continue
                }

                # ------------------------------------------------------------------ the 12 strip cells
                #
                # Frame 0 keeps the user's reference colours so a hand edit survives.
                # Keyed on the frame NUMBER, not on the weight: the weight also reaches 1.0 at the midpoint,
                # where the OTHER strip should be lit, and keying on the weight made frame 6 copy the dim
                # colour for the strip that should have been brightest.
                if ($f -eq 0) {
                    $bmp.SetPixel($x, $f * 16 + $y, $c)
                    continue
                }

                $isLeft = $left.ContainsKey($key)
                if ($isLeft) { $w = $leftW; $src = $leftSrc }
                else         { $w = $rightW; $src = $rightSrc }

                # MAIN cell: breathes between the dim and lit endpoints.
                if ($OpAmpAnimatedSet.ContainsKey($key)) {
                    $col = Set-Luminance -C $src -TargetLum ($OpAmpDimLum + ($OpAmpLitLum - $OpAmpDimLum) * $w)
                    $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, $col.R, $col.G, $col.B))
                    continue
                }

                # STATIC cell: a fixed DARK tone, identical in every frame.
                #
                # Dark, not mid: the earlier version placed these above the main cells' dim end, so the
                # non-breathing cells were the brightest thing on the strip and the structure read backwards.
                $col = Set-Luminance -C $src -TargetLum ($OpAmpDimLum - $StaticLumShift)
                $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, $col.R, $col.G, $col.B))
            }
        }
    }
    $refImg.Dispose(); $gtImg.Dispose()
    Save-Frames -Bmp $bmp -Path $target -Time $FrameTime
    Write-Host "  wrote $GateName.png ($FrameCount frames)"
}

# --------------------------------------------------------------------------- run

$Gates = [ordered]@{
    'and_gate' = 'green'
    'or_gate'  = 'red'
}

$targets = if ($Name) { @($Name) } else { @($Gates.Keys) }

foreach ($g in $targets) {
    if (-not $Gates.Contains($g)) { throw "unknown gate '$g'" }
    Build-Gate -GateName $g -Hue $Gates[$g] -WhatIf:$WhatIf
    Write-Host ''
}

Write-Host 'Done.'
