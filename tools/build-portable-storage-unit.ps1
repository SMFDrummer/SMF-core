# Build modern_industrialization:portable_storage_unit from gtceu:mv_cadmium_battery.
#
# Requested: transplant the GregTech texture wholesale. That means BOTH the shape and the colours come
# from GregTech -- MI's own palette is not consulted and nothing is recoloured. Contrast with the usual
# "GregTech shape, MI palette" brief: here the battery keeps GregTech's colours too.
#
# Source resolution
# -----------------
# gtceu:mv_cadmium_battery ships in the Refreshed pack ONLY as the 128x128 root export; that tree has no
# native 16x16 copy under textures/item/. The 128x128 file is verified here to be a clean 8x
# nearest-neighbour upscale (every 8x8 block uniform), so sampling the top-left pixel of each block
# recovers the original 16x16 art losslessly, with no interpolation blur. If that check fails the script
# aborts rather than smearing the texture.
#
# Note: .refer/GregTech-Modern-1.21 does carry a native 16x16 mv_cadmium_battery, but it is a different
# artwork entirely (125 tones against the Refreshed variant's 12), so it is NOT used. Every other port in
# this pack is built from the Refreshed tree, and this one stays consistent with that.
#
# Output is a single static frame, so no .mcmeta is written.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-portable-storage-unit.ps1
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
$Target  = Join-Path $ItemDir 'portable_storage_unit.png'
$ShapeSrc = Join-Path $GtRoot 'mv_cadmium_battery.png'   # 128x128 root export

if (-not (Test-Path $ShapeSrc)) { throw "not found: $ShapeSrc" }
if (-not (Test-Path $ItemDir))  { throw "not found: $ItemDir" }

$Scale = 8   # 128 -> 16

# ---------------------------------------------------------------- read, verify, downsample

$src = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $ShapeSrc).Path)
try {
    if ($src.Width -ne 16 * $Scale -or $src.Height -ne 16 * $Scale) {
        throw "source is $($src.Width)x$($src.Height), expected $(16*$Scale)x$(16*$Scale)"
    }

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

# ---------------------------------------------------------------- report

$tones   = @{}
$opaque  = 0
$clear   = 0

for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { $clear++; continue }
        $tones['{0},{1},{2}' -f $c.R, $c.G, $c.B] = $true
        $opaque++
    }
}

Write-Host "source       : gtceu:mv_cadmium_battery (128x128 root export -> ${Scale}x downsample)"
Write-Host "upscale check: clean ${Scale}x nearest-neighbour, 0 / 256 blocks uneven"
Write-Host "colours      : GregTech's own, transplanted unchanged"
Write-Host "opaque cells : $opaque    transparent: $clear"
Write-Host "tones        : $($tones.Count)"
Write-Host ''

if ($opaque -eq 0) { $shape.Dispose(); throw 'source produced an empty texture' }

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $shape.Dispose()
    exit 0
}

# ---------------------------------------------------------------- write

$tmp = "$Target.new"
$shape.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$shape.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

# The texture is static; make sure no stale animation metadata survives from a previous build.
if (Test-Path "$Target.mcmeta") {
    Remove-Item -LiteralPath "$Target.mcmeta" -Force
    Write-Host 'removed stale .mcmeta (this texture is static)'
}

Write-Host ''
Write-Host 'wrote portable_storage_unit.png (single static frame)'
Write-Host 'Done.'
