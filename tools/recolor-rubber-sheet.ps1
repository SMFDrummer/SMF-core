# Recolour modern_industrialization:rubber_sheet with GregTech's rubber_foil shape.
#
# Requested: GregTech's shape, Modern Industrialization's own colour tone.
#
# The GregTech export (`.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/rubber_foil.png`) is
# 128x128, but it is an exact 8x nearest-neighbour upscale of a 16x16 texture -- verified by
# checking that every 8x8 block is uniform. So the real 16x16 source is recovered losslessly by
# sampling one pixel per block, and no detail is lost or invented.
#
# GregTech's foil is drawn with eight tones: a near-black outline (v=2) around the edge, a face
# ramp (v=7..40) giving the sheet its shading, and four highlight pixels (v=89) for the shine.
# MI's rubber sheet uses seven warm-grey tones from (18,17,17) to (105,97,97).
#
# The two are combined by mapping GregTech's tone rank onto MI's tone ramp: GregTech supplies the
# SHAPE (which pixel is outline, which is face, which is highlight) and MI supplies the COLOUR
# (the warm grey the item is drawn in). Each GregTech tone is replaced by the MI tone of the same
# relative position in its ramp, so the shading structure survives while the palette becomes MI's.
#
# This script touches ONLY this one item. Nothing else in the pack is modified.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/recolor-rubber-sheet.ps1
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

$GtSource = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/rubber_foil.png'
$MiTarget = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item/rubber_sheet.png'

if (-not (Test-Path $GtSource)) { throw "GregTech source not found: $GtSource" }
if (-not (Test-Path $MiTarget)) { throw "MI target not found: $MiTarget" }

# ---------------------------------------------------------------- recover the 16x16 source

$src = [System.Drawing.Bitmap]::FromFile($GtSource)

$scale = [int]($src.Width / 16)
if ($scale -lt 1 -or ($src.Width % 16) -ne 0 -or ($src.Height % 16) -ne 0) {
    throw "unexpected source size $($src.Width)x$($src.Height)"
}

# Verify the upscale assumption rather than trusting it: every scale x scale block must be uniform.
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
    throw "source is not a clean ${scale}x upscale ($nonUniform differing pixels); refusing to resample"
}

# Sample the genuine 16x16 pixels.
$gt = New-Object 'System.Drawing.Color[,]' 16, 16
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $gt[$x, $y] = $src.GetPixel($x * $scale, $y * $scale)
    }
}
$src.Dispose()

# ---------------------------------------------------------------- take MI's colour ramp

$mi = [System.Drawing.Bitmap]::FromFile($MiTarget)
$miRamp = @{}
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $mi.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $key = "$($c.R),$($c.G),$($c.B)"
        $miRamp[$key] = @{ R = $c.R; G = $c.G; B = $c.B; Lum = ($c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114) }
    }
}
$mi.Dispose()

# MI's tones, darkest first.
#
# Built as a plain array of objects rather than sorting the hashtable's .Values directly: on a
# Hashtable, .Values hands back a live collection whose enumeration order is the hash order, and
# piping it straight into Sort-Object left the ramp unsorted in practice -- the mapping came out
# as 17 -> 48 -> 99 -> 28 -> 28 -> 76 -> 37 -> 63 instead of a monotonic ramp.
$miToneList = New-Object System.Collections.Generic.List[object]
foreach ($k in $miRamp.Keys) {
    $v = $miRamp[$k]
    $miToneList.Add([pscustomobject]@{ R = $v.R; G = $v.G; B = $v.B; Lum = $v.Lum })
}
$miTones = @($miToneList | Sort-Object -Property Lum)
if ($miTones.Count -eq 0) { throw "no opaque pixels found in the MI target" }

# ---------------------------------------------------------------- map GT tones onto MI tones

# GregTech's tones, darkest first.
$gtTones = @{}
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $gt[$x, $y]
        if ($c.A -le 16) { continue }
        $key = "$($c.R),$($c.G),$($c.B)"
        if (-not $gtTones.ContainsKey($key)) {
            $gtTones[$key] = @{ Lum = ($c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114) }
        }
    }
}
# GregTech's tones, darkest first.
#
# Sorting must be done on objects carrying their own luminance, not on bare colour strings. A
# script block that looks the luminance up in a hashtable from $_ does not receive the key the way
# it appears to, and Sort-Object then leaves the order arbitrary. That silently scrambled the ramp
# on the first attempt -- the second-darkest GregTech tone was mapped to MI's brightest, which
# would have produced a visibly wrong result.
$gtToneList = New-Object System.Collections.Generic.List[object]
foreach ($k in $gtTones.Keys) {
    $gtToneList.Add([pscustomobject]@{ Key = $k; Lum = $gtTones[$k].Lum })
}
$gtOrdered = @($gtToneList | Sort-Object -Property Lum | ForEach-Object { $_.Key })

# Each GT tone takes the MI tone at the same relative rank.
$map = @{}
for ($i = 0; $i -lt $gtOrdered.Count; $i++) {
    $rank = if ($gtOrdered.Count -gt 1) { $i / ($gtOrdered.Count - 1) } else { 0 }
    $miIdx = [int][math]::Round($rank * ($miTones.Count - 1))
    if ($miIdx -ge $miTones.Count) { $miIdx = $miTones.Count - 1 }
    $map[$gtOrdered[$i]] = $miTones[$miIdx]
}

Write-Host "source          : gtceu/rubber_foil.png ($($scale)x upscale, recovered losslessly)"
Write-Host "target          : modern_industrialization:rubber_sheet"
Write-Host "GT tones        : $($gtOrdered.Count)"
Write-Host "MI tones        : $($miTones.Count)"
Write-Host ''
Write-Host 'tone mapping (darkest first):'
foreach ($k in $gtOrdered) {
    $t = $map[$k]
    Write-Host ("  GT ({0,-12}) lum {1,5:N1}  ->  MI ({2},{3},{4}) lum {5,5:N1}" -f `
        $k, $gtTones[$k].Lum, $t.R, $t.G, $t.B, $t.Lum)
}
Write-Host ''

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    exit 0
}

# ---------------------------------------------------------------- write

$out = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $gt[$x, $y]
        if ($c.A -le 16) {
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
            continue
        }
        $t = $map["$($c.R),$($c.G),$($c.B)"]
        $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
    }
}

# GDI+ keeps the source handle open, so write beside the target and swap it in.
$tmp = "$MiTarget.new"
$out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$out.Dispose()
Move-Item -LiteralPath $tmp -Destination $MiTarget -Force

# The original is a static 16x16 texture, so any leftover animation metadata must go.
if (Test-Path "$MiTarget.mcmeta") { Remove-Item -LiteralPath "$MiTarget.mcmeta" -Force }

Write-Host "wrote rubber_sheet.png (16x16, GT shape, MI palette)"
Write-Host 'Done.'
