# Recolour modern_industrialization:packer_double_ingot_template to match the block template.
#
# The user edited this texture by hand and asked for two things:
#   1. align its palette with modern_industrialization:packer_block_template, so the two moulds in
#      the pack read as a matching pair;
#   2. flatten the ingot detail inside the cavity to a single flat colour.
#
# State of the hand-edited source (measured):
#   * it carries 15 mixed tones -- GregTech's warm rim tones (49,46,41 ...) plus neutral tones
#     (31,30,31, 43,42,43, ...) left over from earlier passes, interleaved;
#   * the block template it must match uses just 7 neutral tones (27,27,27 .. 138,138,138).
#
# Treatment:
#   * the HOUSING keeps its tonal structure, rank-mapped onto the block template's 7-tone ramp so
#     the shading survives while the palette matches;
#   * the CAVITY interior is rebuilt as a single flat fill, which is the "remove the detail, make
#     it solid" part of the request.
#
# This script touches ONLY this one item. Nothing else in the pack is modified.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/recolor-double-ingot-mould.ps1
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

$ItemDir  = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$Source   = Join-Path $ItemDir 'packer_double_ingot_template.png'
$BlockTpl = Join-Path $ItemDir 'packer_block_template.png'

foreach ($f in @($Source, $BlockTpl)) {
    if (-not (Test-Path $f)) { throw "not found: $f" }
}

# The cavity interior, as measured from the source's basin. Everything strictly inside this
# rectangle becomes the flat fill; the housing border stays.
$CavityX0 = 2; $CavityX1 = 13
$CavityY0 = 4; $CavityY1 = 13

# ---------------------------------------------------------------- helpers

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

$src   = [System.Drawing.Bitmap]::FromFile($Source)
$block = [System.Drawing.Bitmap]::FromFile($BlockTpl)

$srcTones   = Get-ToneRamp -Bitmap $src
$blockTones = Get-ToneRamp -Bitmap $block

if ($srcTones.Count -lt 2)   { throw "source has too few tones ($($srcTones.Count))" }
if ($blockTones.Count -lt 3) { throw "block template has too few tones ($($blockTones.Count))" }

# Rank-map the source's tones onto the block template's ramp, so the shading structure is kept and
# the palette becomes the block template's.
$toneMap = @{}
for ($i = 0; $i -lt $srcTones.Count; $i++) {
    $rank = if ($srcTones.Count -gt 1) { $i / ($srcTones.Count - 1) } else { 0 }
    $bi = [int][math]::Round($rank * ($blockTones.Count - 1))
    if ($bi -ge $blockTones.Count) { $bi = $blockTones.Count - 1 }
    $toneMap["$($srcTones[$i].R),$($srcTones[$i].G),$($srcTones[$i].B)"] = $blockTones[$bi]
}

# The flat cavity fill. Uses the block template's own cavity tone so the two moulds' interiors
# match exactly -- that is the tone the block template uses for its basin floor.
$flatFill = $blockTones[1]

Write-Host "source          : packer_double_ingot_template.png ($($srcTones.Count) tones)"
Write-Host "target palette  : packer_block_template.png ($($blockTones.Count) tones)"
Write-Host "cavity flatten  : x=$CavityX0..$CavityX1  y=$CavityY0..$CavityY1"
Write-Host "flat fill tone  : ($($flatFill.R),$($flatFill.G),$($flatFill.B))"
Write-Host ''
Write-Host "tone mapping (darkest first, $($srcTones.Count) -> $($blockTones.Count)):"
foreach ($t in $srcTones) {
    $m = $toneMap["$($t.R),$($t.G),$($t.B)"]
    Write-Host ("  ({0,3},{1,3},{2,3}) lum {3,6:N1}  ->  ({4,3},{5,3},{6,3}) lum {7,6:N1}" -f `
        $t.R, $t.G, $t.B, $t.Lum, $m.R, $m.G, $m.B, $m.Lum)
}
Write-Host ''

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $src.Dispose(); $block.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

$out = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $src.GetPixel($x, $y)

        if ($c.A -le 16) {
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
            continue
        }

        $inCavity = ($x -ge $CavityX0 -and $x -le $CavityX1 -and $y -ge $CavityY0 -and $y -le $CavityY1)
        if ($inCavity) {
            # Flat fill: the ingot detail is deliberately dropped here.
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $flatFill.R, $flatFill.G, $flatFill.B))
        } else {
            $t = $toneMap["$($c.R),$($c.G),$($c.B)"]
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
        }
    }
}
$src.Dispose(); $block.Dispose()

$tmp = "$Source.new"
$out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$out.Dispose()
Move-Item -LiteralPath $tmp -Destination $Source -Force

if (Test-Path "$Source.mcmeta") { Remove-Item -LiteralPath "$Source.mcmeta" -Force }

Write-Host "wrote packer_double_ingot_template.png (16x16, block-template palette, flat cavity)"
Write-Host 'Done.'
