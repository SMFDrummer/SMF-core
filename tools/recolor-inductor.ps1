# Recolour modern_industrialization:inductor with gtceu:ulv_voltage_coil's shape.
#
# Requested: GregTech's shape, Modern Industrialization's colour -- and, specifically for this item,
# the two MATERIALS must stay distinct.
#
# Why a plain rank-map is wrong here: the two palettes are in different colour FAMILIES.
#   * gtceu:ulv_voltage_coil is violet (10,0,13 .. 134,117,133) plus neutral grey
#   * MI's inductor is warm copper (109,52,33 .. 252,153,130) plus two dark greys
#
# Mapping every GregTech tone onto MI's ramp by brightness alone would collapse both materials into
# one, turning the metal terminals into copper and losing the part's structure.
#
# Measured, both textures are built from the SAME two materials:
#   * the COIL  -- GregTech draws it violet;  MI draws it warm copper
#   * the CORE  -- GregTech draws it neutral grey; MI draws it neutral grey
#
# So each GregTech tone is classified by material (neutral vs coloured) and mapped onto the matching
# MI ramp by rank. Structure and material identity both survive.
#
# GregTech source is the native 16x16 under textures/item. The 128x128 root export is only a fallback,
# and only after verifying block-by-block that it is a clean integer upscale.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/recolor-inductor.ps1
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
$Target  = Join-Path $ItemDir 'inductor.png'
$GtName  = 'ulv_voltage_coil'

if (-not (Test-Path $Target)) { throw "target not found: $Target" }

# A tone counts as NEUTRAL when its channels are close together. Threshold chosen from measurement:
# GregTech's grey terminals sit at chroma 0, while its violet coil starts at chroma 13, so 12 separates
# them cleanly.
$NeutralChroma = 12

# ---------------------------------------------------------------- helpers

<#
  Load a GregTech texture as a 16x16 bitmap.

  Prefers the native 16x16 under textures/item. Falls back to the root export only after checking that
  it is a clean nearest-neighbour upscale, since resampling real detail would lose information.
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
        $w = $src.Width; $h = $src.Height
        $src.Dispose()
        throw "$Name.png is ${w}x${h}, not a 16-multiple"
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
  Distinct opaque tones, split by material and sorted by luminance.

  Sorting is done on objects carrying their own luminance. Sorting bare colour strings with a script
  block that looks the luminance up in a hashtable does not work -- the block does not receive the key
  as expected, so the order comes out arbitrary. A Hashtable's .Values has the same problem: it returns
  a live collection in hash order whose pipe into Sort-Object did not sort it in practice.
#>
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
        $lum = $v.R * 0.299 + $v.G * 0.587 + $v.B * 0.114
        $o = [pscustomobject]@{ R = $v.R; G = $v.G; B = $v.B; Lum = $lum }
        if (($mx - $mn) -lt $NeutralChroma) { $neutral.Add($o) } else { $colored.Add($o) }
    }
    return @{
        Neutral = @($neutral | Sort-Object -Property Lum)
        Colored = @($colored | Sort-Object -Property Lum)
    }
}

# Rank-map one material: each source tone takes the target tone at the same relative position.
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

$gt = Get-GtTexture16 -Name $GtName
if (-not $gt) { throw "GregTech source not found: $GtName.png" }

$mi = [System.Drawing.Bitmap]::FromFile($Target)
$miRamps = Get-ToneRamps -Bitmap $mi
$mi.Dispose()
$gtRamps = Get-ToneRamps -Bitmap $gt.Bitmap

if ($gtRamps.Colored.Count -eq 0) { throw "GregTech texture has no coloured (coil) tones" }
if ($miRamps.Colored.Count -eq 0) { throw "MI target has no coloured (coil) tones" }
if ($miRamps.Neutral.Count -eq 0) { throw "MI target has no neutral (core) tones" }

# Coil: coloured -> coloured. Core: neutral -> neutral.
$coilMap = New-ToneMap -Source $gtRamps.Colored -Target $miRamps.Colored
$coreMap = New-ToneMap -Source $gtRamps.Neutral -Target $miRamps.Neutral

$toneMap = @{}
foreach ($k in $coilMap.Keys) { $toneMap[$k] = $coilMap[$k] }
foreach ($k in $coreMap.Keys) { $toneMap[$k] = $coreMap[$k] }

Write-Host "source        : gtceu:$GtName  --  $($gt.Source)"
Write-Host "target        : modern_industrialization:inductor"
Write-Host ''
Write-Host "GT tones      : $($gtRamps.Colored.Count) coil + $($gtRamps.Neutral.Count) core"
Write-Host "MI tones      : $($miRamps.Colored.Count) coil + $($miRamps.Neutral.Count) core"
Write-Host ''
Write-Host 'MI coil ramp (warm)      : ' + (($miRamps.Colored | ForEach-Object { "($($_.R),$($_.G),$($_.B))" }) -join ' ')
Write-Host 'MI core ramp (neutral)   : ' + (($miRamps.Neutral | ForEach-Object { "($($_.R),$($_.G),$($_.B))" }) -join ' ')
Write-Host ''
Write-Host 'tone mapping:'
foreach ($t in $gtRamps.Colored) {
    $m = $coilMap["$($t.R),$($t.G),$($t.B)"]
    Write-Host ("  coil GT ({0,3},{1,3},{2,3}) lum {3,5:N1}  ->  MI ({4,3},{5,3},{6,3})" -f $t.R, $t.G, $t.B, $t.Lum, $m.R, $m.G, $m.B)
}
foreach ($t in $gtRamps.Neutral) {
    $m = $coreMap["$($t.R),$($t.G),$($t.B)"]
    Write-Host ("  core GT ({0,3},{1,3},{2,3}) lum {3,5:N1}  ->  MI ({4,3},{5,3},{6,3})" -f $t.R, $t.G, $t.B, $t.Lum, $m.R, $m.G, $m.B)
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
        if (-not $t) { throw "no mapping for tone ($($c.R),$($c.G),$($c.B))" }
        $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
    }
}
$gt.Bitmap.Dispose()

$tmp = "$Target.new"
$out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$out.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

if (Test-Path "$Target.mcmeta") { Remove-Item -LiteralPath "$Target.mcmeta" -Force }

Write-Host "wrote inductor.png (16x16, GT shape, MI palette, materials kept distinct)"
Write-Host 'Done.'
