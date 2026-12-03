# Overwrite modern_industrialization:packer_double_ingot_template with a recoloured copy of
# gtceu:ingot_casting_mold.
#
# Requested: straight copy of GregTech's ingot casting mould, recoloured to this pack's palette,
# written over the double-ingot template. No cavity redesign -- the shape comes from GregTech
# unchanged; any further editing is done by hand afterwards.
#
# Palette: GT ships 8 warm tones (49,46,41 .. 133,128,123). Both MI mould templates in this pack
# already share one 7-tone neutral ramp (27,27,27 .. 138,138,138), so GT's tones are rank-mapped
# onto that ramp -- the shading structure is preserved and the palette becomes the pack's, which
# keeps all three moulds visually consistent.
#
# The GregTech source is the native 16x16 under textures/item. A 128x128 export also exists in the
# gtceu root; that one is only used as a fallback, and only after verifying block-by-block that it
# is a clean integer upscale, so real detail is never resampled away.
#
# This script touches ONLY this one item. Nothing else in the pack is modified.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/copy-ingot-mould.ps1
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

$GtRoot   = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$ItemDir  = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$BlockTpl = Join-Path $ItemDir 'packer_block_template.png'
$Target   = Join-Path $ItemDir 'packer_double_ingot_template.png'

$GtName = 'ingot_casting_mold'

if (-not (Test-Path $BlockTpl)) { throw "palette source not found: $BlockTpl" }
if (-not (Test-Path $Target))   { throw "target not found: $Target" }

# ---------------------------------------------------------------- helpers

<#
  Load a GregTech texture as a 16x16 bitmap.

  Prefers the native 16x16 under textures/item. Falls back to the root export only after checking
  that it is a clean nearest-neighbour upscale, since resampling real detail would lose
  information.
#>
function Get-GtTexture16 {
    param([Parameter(Mandatory)][string]$Name)

    $native = Join-Path $GtRoot "textures/item/$Name.png"
    if (Test-Path $native) {
        $b = [System.Drawing.Bitmap]::FromFile($native)
        if ($b.Width -eq 16 -and $b.Height -eq 16) {
            $copy = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            for ($y = 0; $y -lt 16; $y++) {
                for ($x = 0; $x -lt 16; $x++) { $copy.SetPixel($x, $y, $b.GetPixel($x, $y)) }
            }
            $b.Dispose()
            return @{ Bitmap = $copy; Source = "textures/item/$Name.png (native 16x16)" }
        }
        $b.Dispose()
    }

    $root = Join-Path $GtRoot "$Name.png"
    if (-not (Test-Path $root)) { return $null }

    $src = [System.Drawing.Bitmap]::FromFile($root)
    $scale = [int]($src.Width / 16)
    if ($scale -lt 1 -or ($src.Width % 16) -ne 0 -or ($src.Height % 16) -ne 0) {
        $src.Dispose()
        throw "$Name.png is $($src.Width)x$($src.Height), not a 16-multiple"
    }

    $nonUniform = 0
    for ($by = 0; $by -lt 16; $by++) {
        for ($bx = 0; $bx -lt 16; $bx++) {
            $first = $src.GetPixel($bx * $scale, $by * $scale)
            for ($y = 0; $y -lt $scale; $y++) {
                for ($x = 0; $x -lt $scale; $x++) {
                    $c = $src.GetPixel($bx * $scale + $x, $by * $scale + $y)
                    if ($c.R -ne $first.R -or $c.G -ne $first.G -or
                        $c.B -ne $first.B -or $c.A -ne $first.A) { $nonUniform++ }
                }
            }
        }
    }
    if ($nonUniform -gt 0) {
        $src.Dispose()
        throw "$Name.png is not a clean ${scale}x upscale ($nonUniform differing pixels)"
    }

    $copy = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) { $copy.SetPixel($x, $y, $src.GetPixel($x * $scale, $y * $scale)) }
    }
    $src.Dispose()
    return @{ Bitmap = $copy; Source = "$Name.png (${scale}x upscale, recovered)" }
}

<#
  Build a luminance-sorted list of the distinct opaque tones in a bitmap.

  Sorting is done on objects carrying their own luminance. Sorting bare colour strings with a
  script block that looks the luminance up in a hashtable does not work -- the block does not
  receive the key as expected, so the order comes out arbitrary. A Hashtable's .Values has the
  same problem: it returns a live collection in hash order whose pipe into Sort-Object did not
  sort it in practice. Either way the ramp silently scrambles and the recolour comes out wrong.
#>
function Get-ToneRamp {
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
        $list.Add([pscustomobject]@{ R = $v.R; G = $v.G; B = $v.B; Lum = ($v.R * 0.299 + $v.G * 0.587 + $v.B * 0.114) })
    }
    return @($list | Sort-Object -Property Lum)
}

# ---------------------------------------------------------------- read sources

$gt = Get-GtTexture16 -Name $GtName
if (-not $gt) { throw "GregTech source not found: $GtName.png" }

$block = [System.Drawing.Bitmap]::FromFile($BlockTpl)
$palette = Get-ToneRamp -Bitmap $block
$block.Dispose()

if ($palette.Count -lt 3) { throw "palette source has too few tones ($($palette.Count))" }

$gtTones = Get-ToneRamp -Bitmap $gt.Bitmap
if ($gtTones.Count -lt 2) { throw "GregTech texture has too few tones ($($gtTones.Count))" }

# Rank-map GT's tones onto the pack palette.
$toneMap = @{}
for ($i = 0; $i -lt $gtTones.Count; $i++) {
    $rank = if ($gtTones.Count -gt 1) { $i / ($gtTones.Count - 1) } else { 0 }
    $pi = [int][math]::Round($rank * ($palette.Count - 1))
    if ($pi -ge $palette.Count) { $pi = $palette.Count - 1 }
    $toneMap["$($gtTones[$i].R),$($gtTones[$i].G),$($gtTones[$i].B)"] = $palette[$pi]
}

Write-Host "source          : gtceu:$GtName  --  $($gt.Source)"
Write-Host "target          : packer_double_ingot_template.png"
Write-Host "palette         : packer_block_template.png ($($palette.Count) tones)"
Write-Host ''
Write-Host "tone mapping (darkest first, $($gtTones.Count) -> $($palette.Count)):"
foreach ($t in $gtTones) {
    $m = $toneMap["$($t.R),$($t.G),$($t.B)"]
    Write-Host ("  GT ({0,3},{1,3},{2,3}) lum {3,6:N1}  ->  ({4,3},{5,3},{6,3}) lum {7,6:N1}" -f `
        $t.R, $t.G, $t.B, $t.Lum, $m.R, $m.G, $m.B, $m.Lum)
}
Write-Host ''

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $gt.Bitmap.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

$out = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $gt.Bitmap.GetPixel($x, $y)
        if ($c.A -le 16) { $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
        $t = $toneMap["$($c.R),$($c.G),$($c.B)"]
        $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
    }
}
$gt.Bitmap.Dispose()

$tmp = "$Target.new"
$out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$out.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

if (Test-Path "$Target.mcmeta") { Remove-Item -LiteralPath "$Target.mcmeta" -Force }

Write-Host "wrote packer_double_ingot_template.png (16x16, recoloured copy of gtceu:$GtName)"
Write-Host 'Done.'
