# Build modern_industrialization:invar_rotary_blade from gtceu:diamond_grinding_head.
#
# Requested: GregTech's shape with MI's palette. No animation; the GregTech source is static.
#
# The source needs a small step first. diamond_grinding_head exists ONLY as a 128x128 root export --
# textures/item/ has no native 16x16 copy. Measured, that export is a clean 8x upscale: every 8x8 block is
# uniform (0 of 256 blocks non-uniform), so sampling the top-left pixel of each block recovers the original
# 16x16 art exactly, with no interpolation blur.
#
# Both palettes carry TWO families, so both sides are split and mapped family to family:
#
#   gtceu:diamond_grinding_head      10 tones
#       grey    7 tones, lum  47 .. 140    (50,47,42) .. (143,140,136)
#       teal    3 tones, lum 144 .. 219    (32,195,179) (73,234,214) (159,248,229)
#
#   MI invar_rotary_blade            12 tones
#       grey    5 tones, lum  56 .. 219    (71,51,41) .. (220,220,207)
#       teal    4 tones, lum 111 .. 222    (28,145,154) .. (175,245,231)
#
# Splitting matters: a single luminance map would interleave the two families, because their ranges overlap
# (GT's teal starts at lum 144, inside the grey range). Mapping grey to grey and teal to teal keeps the
# abrasive head's teeth the right colour instead of turning some of them grey.
#
# The families are told apart by hue: teal has green and blue both clearly leading red.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-invar-rotary-blade.ps1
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

$GtRoot  = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$ItemDir = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$Target  = Join-Path $ItemDir 'invar_rotary_blade.png'
$ShapeSrc = Join-Path $GtRoot 'diamond_grinding_head.png'   # 128x128 root export
$PaletteCache = Join-Path $PSScriptRoot '_palette_invar_rotary_blade.png'

foreach ($f in @($ShapeSrc, $Target)) {
    if (-not (Test-Path $f)) { throw "not found: $f" }
}

if (-not (Test-Path $PaletteCache)) {
    $probe = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile($Target)
    $ok = ($probe.Width -eq 16 -and $probe.Height -eq 16)
    $probe.Dispose()
    if (-not $ok) { throw "target is not a plain 16x16 and no palette cache exists" }
    Copy-Item -LiteralPath $Target -Destination $PaletteCache -Force
    Write-Host "seeded palette cache: _palette_invar_rotary_blade.png"
}

# ---------------------------------------------------------------- helpers

<#
  Distinct opaque tones of a 16x16 bitmap, sorted by luminance.

  Tones are PSCustomObjects, not hashtables: under Set-StrictMode a hashtable's .R lookup raises
  "The property 'R' cannot be found".
#>
function Get-Tones16 {
    param([Parameter(Mandatory)]$Bitmap)
    $seen = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $seen["$($c.R),$($c.G),$($c.B)"] = [pscustomobject]@{ R = $c.R; G = $c.G; B = $c.B }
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

<#
  Is this a teal tone? Green and blue must both lead red clearly.
#>
function Test-Teal {
    param($T)
    return ($T.G -gt $T.R + 30) -and ($T.B -gt $T.R + 30)
}

function New-BandMap {
    param($SourceRamp, $TargetRamp)
    $m = @{}
    for ($i = 0; $i -lt $SourceRamp.Count; $i++) {
        $rank = if ($SourceRamp.Count -gt 1) { $i / ($SourceRamp.Count - 1) } else { 0 }
        $ti = [int][math]::Round($rank * ($TargetRamp.Count - 1))
        if ($ti -ge $TargetRamp.Count) { $ti = $TargetRamp.Count - 1 }
        $t = $TargetRamp[$ti]
        $m["$($SourceRamp[$i].R),$($SourceRamp[$i].G),$($SourceRamp[$i].B)"] =
            [pscustomobject]@{ R = $t.R; G = $t.G; B = $t.B }
    }
    return $m
}

# ---------------------------------------------------------------- read sources

$big = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $ShapeSrc).Path)
if ($big.Width -ne 128 -or $big.Height -ne 128) {
    $w = $big.Width; $h = $big.Height
    $big.Dispose()
    throw "shape is ${w}x${h}, expected the 128x128 root export"
}

# Verify the clean-upscale assumption before relying on it.
$scale = 8
$nonUniform = 0
for ($by = 0; $by -lt 16; $by++) {
    for ($bx = 0; $bx -lt 16; $bx++) {
        $first = $big.GetPixel($bx * $scale, $by * $scale).ToArgb()
        for ($dy = 0; $dy -lt $scale; $dy++) {
            for ($dx = 0; $dx -lt $scale; $dx++) {
                if ($big.GetPixel($bx * $scale + $dx, $by * $scale + $dy).ToArgb() -ne $first) {
                    $nonUniform++
                    break
                }
            }
            if ($nonUniform -gt 0) { break }
        }
        if ($nonUniform -gt 0) { break }
    }
    if ($nonUniform -gt 0) { break }
}
if ($nonUniform -gt 0) {
    $big.Dispose()
    throw "the root export is not a clean ${scale}x upscale; sampling down would lose detail"
}

# Sample down to 16x16.
$shape = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $shape.SetPixel($x, $y, $big.GetPixel($x * $scale, $y * $scale))
    }
}
$big.Dispose()

$mi = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $PaletteCache).Path)
$miTones = Get-Tones16 -Bitmap $mi
$mi.Dispose()

$gtTones = Get-Tones16 -Bitmap $shape

$gtGrey  = @($gtTones | Where-Object { -not (Test-Teal -T $_) })
$gtTeal  = @($gtTones | Where-Object { Test-Teal -T $_ })
$miGrey  = @($miTones | Where-Object { -not (Test-Teal -T $_) })
$miTeal  = @($miTones | Where-Object { Test-Teal -T $_ })

if ($gtTeal.Count -eq 0 -or $miTeal.Count -eq 0) {
    $shape.Dispose()
    throw "teal family missing; found gt=$($gtTeal.Count) mi=$($miTeal.Count)"
}
if ($gtGrey.Count -eq 0 -or $miGrey.Count -eq 0) {
    $shape.Dispose()
    throw "grey family missing; found gt=$($gtGrey.Count) mi=$($miGrey.Count)"
}

$greyMap = New-BandMap -SourceRamp $gtGrey -TargetRamp $miGrey
$tealMap = New-BandMap -SourceRamp $gtTeal -TargetRamp $miTeal

$toneMap = @{}
foreach ($k in $greyMap.Keys) { $toneMap[$k] = $greyMap[$k] }
foreach ($k in $tealMap.Keys) { $toneMap[$k] = $tealMap[$k] }

Write-Host "shape        : gtceu:diamond_grinding_head (128x128 root export, clean ${scale}x upscale)"
Write-Host "palette      : MI invar_rotary_blade ($($miTones.Count) tones)"
Write-Host ''
Write-Host "grey  : GT $($gtGrey.Count) tones (lum $([int]$gtGrey[0].Lum)..$([int]$gtGrey[-1].Lum)) -> MI $($miGrey.Count) tones (lum $([int]$miGrey[0].Lum)..$([int]$miGrey[-1].Lum))"
Write-Host "teal  : GT $($gtTeal.Count) tones (lum $([int]$gtTeal[0].Lum)..$([int]$gtTeal[-1].Lum)) -> MI $($miTeal.Count) tones (lum $([int]$miTeal[0].Lum)..$([int]$miTeal[-1].Lum))"
Write-Host ''

$unmapped = @($gtTones | Where-Object { -not $toneMap.ContainsKey("$($_.R),$($_.G),$($_.B)") })
if ($unmapped.Count -gt 0) {
    $shape.Dispose()
    throw "$($unmapped.Count) source tones have no mapping"
}

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $shape.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

$out = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { $out.SetPixel($x, $y, $c); continue }
        $t = $toneMap["$($c.R),$($c.G),$($c.B)"]
        $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
    }
}
$shape.Dispose()

$tmp = "$Target.new"
$out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$out.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

if (Test-Path "$Target.mcmeta") { Remove-Item -LiteralPath "$Target.mcmeta" -Force }

Write-Host "wrote invar_rotary_blade.png (16x16, GT shape, MI palette)"
Write-Host 'Done.'
