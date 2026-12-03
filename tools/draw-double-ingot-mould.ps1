# Build modern_industrialization:packer_double_ingot_template from gtceu:ingot_casting_mold.
#
# Requested: take GregTech's ingot casting mould and turn it into a DOUBLE-ingot mould, coloured
# with Modern Industrialization's own palette.
#
# What the GregTech source looks like (measured):
#   * `gtceu:ingot_casting_mold` shares its HOUSING byte-for-byte with `block_casting_mold` -- the
#     silhouettes and rim tones are identical, only the cavity differs;
#   * its cavity is a recessed basin spanning roughly x=1..14, y=3..13, drawn in three tonal tiers:
#     a rim tone, a recess tone, and a darker core tone that traces the ingot's outline.
#
# What this script does:
#   * keeps the GregTech housing and its tonal structure exactly as drawn;
#   * replaces the cavity with TWO ingot forms side by side, each carrying the parting seam that
#     makes a double ingot a double ingot;
#   * recolours the result onto MI's grey ramp, the same rank-mapping treatment used for the block
#     template, so the two moulds in this pack share one palette.
#
# The ingot forms are drawn at cavity scale rather than downscaled from the 16x16 item art: the
# source item's parting seam is a 2-pixel band, and scaling it into a 7-cell cavity shatters it
# into disconnected dots (verified), so it stops reading as a double ingot.
#
# This script touches ONLY this one item. Nothing else in the pack is modified.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/draw-double-ingot-mould.ps1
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

$GtMold   = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/item/ingot_casting_mold.png'
$BlockTpl = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item/packer_block_template.png'
$Target   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item/packer_double_ingot_template.png'

foreach ($f in @($GtMold, $BlockTpl, $Target)) {
    if (-not (Test-Path $f)) { throw "not found: $f" }
}

# The cavity area to rebuild. Taken from the GregTech ingot mould's basin.
$CavityX0 = 2; $CavityX1 = 13
$CavityY0 = 3; $CavityY1 = 13

# ---------------------------------------------------------------- helpers

<#
  Build a luminance-sorted list of the distinct opaque tones in a bitmap.

  Sorting is done on objects carrying their own luminance. Sorting bare colour strings with a
  script block that looks the luminance up in a hashtable does not work -- the block does not
  receive the key as expected and the order comes out arbitrary. A Hashtable's .Values has the
  same problem: it returns a live collection in hash order whose pipe into Sort-Object did not
  sort it in practice. Either way the ramp silently scrambles.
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

$gt = [System.Drawing.Bitmap]::FromFile($GtMold)
$mi = [System.Drawing.Bitmap]::FromFile($BlockTpl)

# GT's tonal structure, darkest first. Index 0 is the rim outline, and the cavity tones follow.
$gtTones = Get-ToneRamp -Bitmap $gt

# MI's palette, darkest first, taken from the block template so both moulds match.
$miTones = Get-ToneRamp -Bitmap $mi

if ($gtTones.Count -lt 4) { throw "GT mold has too few tones ($($gtTones.Count))" }
if ($miTones.Count -lt 4) { throw "block template has too few tones ($($miTones.Count))" }

# Rank-map GT tones onto MI tones, so the GregTech shading structure is preserved while the
# palette becomes MI's.
$toneMap = @{}
for ($i = 0; $i -lt $gtTones.Count; $i++) {
    $rank = if ($gtTones.Count -gt 1) { $i / ($gtTones.Count - 1) } else { 0 }
    $miIdx = [int][math]::Round($rank * ($miTones.Count - 1))
    if ($miIdx -ge $miTones.Count) { $miIdx = $miTones.Count - 1 }
    $toneMap["$($gtTones[$i].R),$($gtTones[$i].G),$($gtTones[$i].B)"] = $miTones[$miIdx]
}

# Cavity tones, picked from MI's ramp:
#   recess  = the basin floor
#   outline = the ingot's edge, a shade darker
#   seam    = the parting line, darker still so it reads as a split
#   face/lit = the ingot's body and its cast highlight
$recess  = $miTones[1]
$face    = $miTones[[int][math]::Floor($miTones.Count * 0.55)]
$lit     = $miTones[$miTones.Count - 1]
$outline = $miTones[0]
$seam    = $miTones[0]

Write-Host "GT source        : gtceu:ingot_casting_mold.png ($($gtTones.Count) tones)"
Write-Host "MI palette       : packer_block_template.png ($($miTones.Count) tones)"
Write-Host "cavity           : x=$CavityX0..$CavityX1  y=$CavityY0..$CavityY1"
Write-Host ''
Write-Host 'tone mapping (darkest first):'
foreach ($t in $gtTones) {
    $m = $toneMap["$($t.R),$($t.G),$($t.B)"]
    Write-Host ("  GT ({0,3},{1,3},{2,3}) lum {3,5:N1}  ->  MI ({4,3},{5,3},{6,3}) lum {7,5:N1}" -f `
        $t.R, $t.G, $t.B, $t.Lum, $m.R, $m.G, $m.B, $m.Lum)
}
Write-Host ''

# ---------------------------------------------------------------- cavity plan
#
# TWO ingots side by side, each split by a continuous parting seam. That pairing plus the seam is
# what distinguishes a double-ingot mould from the single-ingot one it is derived from.
#
# Layout inside the cavity (cavity is 12 wide, 11 tall):
#
#     = = =   = = =      lit upper edge
#     = = #   # = =      bodies with the seam beginning
#     = # =   = # =
#     # = =   = = #      seam crossing the middle of each
#     = = =   = = =
#     = = =   = = =
#     . = .   . = .      tapered bases
#
$cavityW = $CavityX1 - $CavityX0 + 1
$cavityH = $CavityY1 - $CavityY0 + 1

$ingotW = 5
$ingotH = 7
$gap    = 2

$pairW  = $ingotW * 2 + $gap
$startX = $CavityX0 + [int][math]::Floor(($cavityW - $pairW) / 2)
$startY = $CavityY0 + [int][math]::Floor(($cavityH - $ingotH) / 2)

$plan = @{}
# Basin floor everywhere first.
for ($y = $CavityY0; $y -le $CavityY1; $y++) {
    for ($x = $CavityX0; $x -le $CavityX1; $x++) {
        $plan["$x,$y"] = 'recess'
    }
}

for ($n = 0; $n -lt 2; $n++) {
    $ix0 = $startX + $n * ($ingotW + $gap)
    for ($iy = 0; $iy -lt $ingotH; $iy++) {
        for ($ix = 0; $ix -lt $ingotW; $ix++) {
            # Taper: the base row narrows by one pixel each side.
            if ($iy -eq ($ingotH - 1) -and ($ix -eq 0 -or $ix -eq ($ingotW - 1))) { continue }

            $tx = $ix0 + $ix
            $ty = $startY + $iy
            if ($tx -lt $CavityX0 -or $tx -gt $CavityX1) { continue }
            if ($ty -lt $CavityY0 -or $ty -gt $CavityY1) { continue }

            # Parting seam: one unbroken anti-diagonal per ingot (ix + iy constant), matching the
            # geometry of MI's double-ingot item art.
            $onSeam = (($ix + $iy) -eq ($ingotW - 1))
            if ($onSeam) {
                $plan["$tx,$ty"] = 'seam'
            } elseif ($iy -eq 0 -or $iy -eq ($ingotH - 1)) {
                $plan["$tx,$ty"] = 'lit'
            } else {
                $plan["$tx,$ty"] = 'face'
            }
        }
    }
}

Write-Host 'cavity layout (# lit, = face, | seam, . basin):'
for ($y = $CavityY0; $y -le $CavityY1; $y++) {
    $r = ''
    for ($x = $CavityX0; $x -le $CavityX1; $x++) {
        $r += switch ($plan["$x,$y"]) {
            'lit'   { ' #' }
            'face'  { ' =' }
            'seam'  { ' |' }
            default { ' .' }
        }
    }
    Write-Host ("  y=$y $r")
}
Write-Host ''

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $gt.Dispose(); $mi.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

$colorFor = @{
    'recess' = $recess
    'face'   = $face
    'lit'    = $lit
    'seam'   = $seam
    'outline' = $outline
}

$out = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $gt.GetPixel($x, $y)

        if ($c.A -le 16) { $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }

        $key = "$x,$y"
        if ($plan.ContainsKey($key)) {
            # Cavity: rebuild from the plan.
            $t = $colorFor[$plan[$key]]
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
        } else {
            # Housing: keep GregTech's own shading, recoloured onto MI's ramp.
            $t = $toneMap["$($c.R),$($c.G),$($c.B)"]
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
        }
    }
}
$gt.Dispose(); $mi.Dispose()

$tmp = "$Target.new"
$out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$out.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

if (Test-Path "$Target.mcmeta") { Remove-Item -LiteralPath "$Target.mcmeta" -Force }

Write-Host "wrote packer_double_ingot_template.png (16x16, GT ingot-mould housing + double-ingot cavity, MI palette)"
Write-Host 'Done.'
