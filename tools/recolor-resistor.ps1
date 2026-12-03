# Recolour modern_industrialization:resistor with gtceu:resistor's shape.
#
# Requested: GregTech's shape, Modern Industrialization's own colour tone -- the same treatment already
# applied to rubber_sheet, packer_block_template and the double-ingot mould.
#
# Source: the native 16x16 under gtceu/textures/item. A 128x128 export also exists in the gtceu root;
# that one is only a fallback, and only after verifying block-by-block that it is a clean integer
# upscale, so real detail is never resampled away.
#
# GregTech's resistor is a colour-coded part, and its shape is made of four distinct ROLES:
#
#   * OUTLINE : a red edge around the body      (204,20,20) and (229,45,45)
#   * BODY    : a tan/beige fill                (204,158,98), (241,224,162), (249,242,218)
#   * BAND    : a green colour-code stripe      (20,204,88) and (45,229,113)
#   * LEAD    : the bottom-left pin             (146,94,65), (88,39,30)
#
# MI's resistor is a warm metal-film part: a yellow/tan body running from (109,52,33) up to
# (255,236,79), with white highlights and a couple of bright accents.
#
# Mapping: role is preserved and colour comes from MI. Each GregTech tone is placed by RANK on MI's
# luminance ramp, so the outline stays the darkest element, the body occupies the middle, and the
# highlights stay brightest. Rank-mapping is used rather than a fixed table because it keeps working
# if either palette changes.
#
# This script touches ONLY this one item. Nothing else in the pack is modified.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/recolor-resistor.ps1
#   ... -WhatIf     report the plan without writing

[CmdletBinding()]
param(
    [string]$RepoRoot = '',
    [string]$Name = '',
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

# MI item -> GregTech source texture (without .png).
#
# Items are added here ONLY when this script's generic rank map is what produced them. Several MI textures
# were later hand-tuned or given their own dedicated script, and they must NOT be listed here:
#
#   quantum_circuit_board  built by build-quantum-board.ps1 (purple body + gold traces, plastic shape)
#   diode                  a straight copy of gtceu:smd_diode, no recolouring at all
#   analog/electronic/digital_circuit_board, and the animated items, are produced elsewhere too and were
#                          removed for the same reason
#
# Removing them is the fix for a real incident: running this script with NO -Name regenerates every entry in
# the table, and doing that silently overwrote the hand-tuned quantum_circuit_board and the copied diode.
# Listing only what this script owns makes an accidental full run harmless to everything else.
$Mapping = [ordered]@{
    'resistor'                = 'resistor'
    'capacitor'               = 'tantalum_capacitor'
    'monocrystalline_silicon' = 'silicon_boule'
}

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
  Build a luminance-sorted list of the distinct opaque tones in a bitmap.

  Sorting is done on objects carrying their own luminance. Sorting bare colour strings with a script
  block that looks the luminance up in a hashtable does not work -- the block does not receive the key
  as expected, so the order comes out arbitrary. A Hashtable's .Values has the same problem: it returns
  a live collection in hash order whose pipe into Sort-Object did not sort it in practice. Either way
  the ramp silently scrambles and the recolour comes out wrong.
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

# ---------------------------------------------------------------- process each item

$targets = if ($Name) { @($Name) } else { @($Mapping.Keys) }

foreach ($miName in $targets) {
if (-not $Mapping.Contains($miName)) { throw "no mapping entry for '$miName'" }
$GtName = $Mapping[$miName]
$Target = Join-Path $ItemDir "$miName.png"
if (-not (Test-Path $Target)) { Write-Warning "target not found: $miName.png"; continue }

$gt = Get-GtTexture16 -Name $GtName
if (-not $gt) { Write-Warning "GregTech source not found: $GtName.png"; continue }

# The MI palette is read from a PRISTINE copy, never from the target.
#
# Reading the target directly is subtly wrong: this script overwrites the target, so a second run would
# read its own previous output as "MI's palette" and map the colours onto themselves. That is exactly
# what happened to the resistor -- its accent blues were already gone from the target by the time the
# palette was re-read, so the off-family filter had nothing to exclude and silently stopped doing its job.
#
# A pristine copy is captured on first use and reused after, so re-runs are stable.
$PaletteCache = Join-Path $PSScriptRoot "_palette_$miName.png"
if (-not (Test-Path $PaletteCache)) {
    $probe = [System.Drawing.Bitmap]::FromFile($Target)
    $isPristine = ($probe.Width -eq 16 -and $probe.Height -eq 16)
    $probe.Dispose()
    if (-not $isPristine) {
        Write-Warning "$miName.png is already animated; and no pristine palette cache exists -- skipping"
        $gt.Bitmap.Dispose()
        continue
    }
    Copy-Item -LiteralPath $Target -Destination $PaletteCache -Force
    Write-Host "  seeded palette cache: $([System.IO.Path]::GetFileName($PaletteCache))"
}

$mi = [System.Drawing.Bitmap]::FromFile($PaletteCache)
$miTones = Get-ToneRamp -Bitmap $mi
$mi.Dispose()

$gtTones = Get-ToneRamp -Bitmap $gt.Bitmap

if ($gtTones.Count -lt 2) { throw "GregTech texture has too few tones ($($gtTones.Count))" }
if ($miTones.Count -lt 4) { throw "MI target has too few tones ($($miTones.Count))" }

# MI's palette is filtered to its dominant HUE FAMILY before mapping.
#
# Why filtering is needed at all: MI's resistor carries two saturated blue accent dots -- (21,50,236)
# and (28,169,255) -- that are not part of the resistor body. Rank-mapping included them, and because
# the first sits at the bottom of the luminance ramp it was picked as the outline colour, which painted
# the resistor's edge bright blue. Excluding off-family tones fixes that.
#
# The filter cannot assume the palette is warm: the original version hard-coded R >= G >= B, which
# rejected MI's electronic_circuit_board entirely (its palette is BLUE) and left nothing to map.
#
# Both sides are split into BODY and ACCENT groups by DOMINANCE -- see the block below.

# The GregTech side is split into BODY and ACCENT groups the same way, by dominance.
#
# Matching the exact lead CHANNEL on both sides proved too strict. MI's electronic_circuit_board leads
# with B (blue) while GT's equivalent leads with G (green) plus R (yellow): no GT tone leads with B, so
# the in-family set came out empty and the script refused to run. Channel identity is the wrong test --
# green and blue are both "the board body", while yellow is the accent.
#
# What actually distinguishes the two groups is which is larger, so that is what is used: the majority
# group is the body, the minority is the accent. This holds for every palette seen so far: greys plus
# golds, blues plus golds, greens plus yellows, purples plus tans.
$gtGroups = @{}
foreach ($t in $gtTones) {
    $mx = [math]::Max($t.R, [math]::Max($t.G, $t.B))
    $mn = [math]::Min($t.R, [math]::Min($t.G, $t.B))
    $k = if (($mx - $mn) -lt 20) { 'neutral' }
         elseif ($mx -eq $t.R) { 'R' } elseif ($mx -eq $t.G) { 'G' } else { 'B' }
    if (-not $gtGroups.ContainsKey($k)) { $gtGroups[$k] = New-Object System.Collections.Generic.List[object] }
    $gtGroups[$k].Add($t)
}
$gtBody = @(($gtGroups.GetEnumerator() | Sort-Object { -$_.Value.Count } | Select-Object -First 1).Value |
    Sort-Object -Property Lum)
$gtAccents = New-Object System.Collections.Generic.List[object]
foreach ($grp in $gtGroups.GetEnumerator()) {
    if ($grp.Value.Count -eq $gtBody.Count -and ($grp.Value[0].R -eq $gtBody[0].R) -and
        ($grp.Value[0].G -eq $gtBody[0].G) -and ($grp.Value[0].B -eq $gtBody[0].B)) { continue }
    foreach ($t in $grp.Value) { $gtAccents.Add($t) }
}

# Which families MI has, split the same way: majority is the body ramp, the rest are accents.
#
# EXCEPT when the palette is a SINGLE GRADIENT. monocrystalline_silicon's six tones run chroma 7 -> 12 -> 19
# -> 26 -> 35 -> 50, i.e. one ramp from near-grey to blue, not two families. The chroma<20 test cut it into
# 3 "neutral" + 3 "blue", leaving only 3 body tones and throwing "MI body ramp too small after filtering
# (3)". A gradient is detected by its chroma rising steadily with luminance and having no gap between
# groups; in that case the whole palette is the body ramp.
$miIsGradient = $false
if ($miTones.Count -ge 4) {
    $byLum = @($miTones | Sort-Object -Property Lum)
    $chromas = @($byLum | ForEach-Object {
        [math]::Max($_.R, [math]::Max($_.G, $_.B)) - [math]::Min($_.R, [math]::Min($_.G, $_.B))
    })
    # Chroma must never fall back as luminance rises, and must actually climb overall.
    $monotonic = $true
    for ($i = 1; $i -lt $chromas.Count; $i++) {
        if ($chromas[$i] -lt $chromas[$i - 1] - 4) { $monotonic = $false; break }
    }
    $span = $chromas[$chromas.Count - 1] - $chromas[0]
    if ($monotonic -and $span -ge 25) { $miIsGradient = $true }
}

$miGroups = @{}
if ($miIsGradient) {
    $miGroups['all'] = New-Object System.Collections.Generic.List[object]
    foreach ($t in $miTones) { $miGroups['all'].Add($t) }
    Write-Host "MI palette is a single gradient (chroma climbs with luminance) - using all tones as one ramp"
} else {
    foreach ($t in $miTones) {
        $mx = [math]::Max($t.R, [math]::Max($t.G, $t.B))
        $mn = [math]::Min($t.R, [math]::Min($t.G, $t.B))
        $k = if (($mx - $mn) -lt 20) { 'neutral' }
             elseif ($mx - $t.R) { 'R' } elseif ($mx - $t.G) { 'G' } else { 'B' }
        if (-not $miGroups.ContainsKey($k)) { $miGroups[$k] = New-Object System.Collections.Generic.List[object] }
        $miGroups[$k].Add($t)
    }
}
$miBody = @(($miGroups.GetEnumerator() | Sort-Object { -$_.Value.Count } | Select-Object -First 1).Value |
    Sort-Object -Property Lum)
$miAlt = New-Object System.Collections.Generic.List[object]
foreach ($grp in $miGroups.GetEnumerator()) {
    if ($grp.Value.Count -eq $miBody.Count -and ($grp.Value[0].R -eq $miBody[0].R) -and
        ($grp.Value[0].G -eq $miBody[0].G) -and ($grp.Value[0].B -eq $miBody[0].B)) { continue }
    foreach ($t in $grp.Value) { $miAlt.Add($t) }
}
$miAlt = @($miAlt | Sort-Object -Property Lum)

Write-Host "GT body ramp : $($gtBody.Count) of $($gtTones.Count) tones ($($gtAccents.Count) accents)"
Write-Host "MI body ramp : $($miBody.Count) of $($miTones.Count) tones ($($miAlt.Count) accents)"
if ($miBody.Count -lt 4) { throw "MI body ramp too small after filtering ($($miBody.Count))" }
if ($gtBody.Count -lt 2) { throw "GT body ramp too small after filtering ($($gtBody.Count))" }

# Rank-map within the family: each in-family GT tone takes an MI body tone at the same relative position.
$toneMap = @{}
for ($i = 0; $i -lt $gtBody.Count; $i++) {
    $rank = if ($gtBody.Count -gt 1) { $i / ($gtBody.Count - 1) } else { 0 }
    $miIdx = [int][math]::Round($rank * ($miBody.Count - 1))
    if ($miIdx -ge $miBody.Count) { $miIdx = $miBody.Count - 1 }
    $toneMap["$($gtBody[$i].R),$($gtBody[$i].G),$($gtBody[$i].B)"] = $miBody[$miIdx]
}

# Off-family GT tones (the accents) are matched to MI's accent family, not forced onto the body ramp.
#
# Forcing them onto the body ramp was visibly wrong on quantum_circuit_board: GT's warm golds are its
# bright accents, but MI's body ramp there is PURPLE and dark, so the golds came out as dark purples --
# darker than the body around them, inverting the shading. Both sides' accent groups are matched to each
# other, so accents stay bright.
#
# $miAlt was computed above as MI's minority family.
$gtOffFamily = @($gtTones | Where-Object { -not $toneMap.ContainsKey("$($_.R),$($_.G),$($_.B)") })

if ($gtOffFamily.Count -gt 0) {
    # Prefer a COLOURED accent family over a near-neutral one.
    #
    # MI's resistor carries two blues AND two near-neutrals as its minority groups. Using the neutral
    # group as the accent target re-introduced the exact blues the filter exists to remove -- the
    # near-neutral MI tones (184,187,200) and (240,240,240) are the ones the blues were being folded
    # into. Choosing a coloured family keeps the accents coloured and keeps the blues out.
    $miAccentPool = @($miAlt | Where-Object {
        $mx = [math]::Max($_.R, [math]::Max($_.G, $_.B))
        $mn = [math]::Min($_.R, [math]::Min($_.G, $_.B))
        ($mx - $mn) -ge 20
    })
    if ($miAccentPool.Count -lt 2) { $miAccentPool = $miAlt }

    if ($miAccentPool.Count -ge 2) {
        Write-Host "GT accent tones     : $($gtOffFamily.Count) -> MI accent family ($($miAccentPool.Count) tones)"
        for ($i = 0; $i -lt $gtOffFamily.Count; $i++) {
            $rank = if ($gtOffFamily.Count -gt 1) { $i / ($gtOffFamily.Count - 1) } else { 0.5 }
            $miIdx = [int][math]::Round($rank * ($miAccentPool.Count - 1))
            if ($miIdx -ge $miAccentPool.Count) { $miIdx = $miAccentPool.Count - 1 }
            $toneMap["$($gtOffFamily[$i].R),$($gtOffFamily[$i].G),$($gtOffFamily[$i].B)"] = $miAccentPool[$miIdx]
        }
    } else {
        # No second family to use: fall back to the body ramp, spread by rank.
        Write-Host "GT accent tones     : $($gtOffFamily.Count) -> body ramp (no accent family available)"
        for ($i = 0; $i -lt $gtOffFamily.Count; $i++) {
            $rank = if ($gtOffFamily.Count -gt 1) { $i / ($gtOffFamily.Count - 1) } else { 0.5 }
            $miIdx = [int][math]::Round($rank * ($miBody.Count - 1))
            if ($miIdx -ge $miBody.Count) { $miIdx = $miBody.Count - 1 }
            $toneMap["$($gtOffFamily[$i].R),$($gtOffFamily[$i].G),$($gtOffFamily[$i].B)"] = $miBody[$miIdx]
        }
    }
}

# Classify each GT tone by role, so the mapping can be reported meaningfully.
function Get-GtRole {
    param([Parameter(Mandatory)]$Tone)
    $c = $Tone
    $mx = [math]::Max($c.R, [math]::Max($c.G, $c.B))
    $mn = [math]::Min($c.R, [math]::Min($c.G, $c.B))
    if (($mx - $mn) -lt 30) { return 'neutral' }
    if ($mx -eq $c.G) { return 'band/lead' }
    if ($c.R -gt 150 -and $c.G -lt 100) { return 'outline' }
    return 'body'
}

Write-Host "source        : gtceu:$GtName  --  $($gt.Source)"
Write-Host "target        : modern_industrialization:$miName"
Write-Host "GT tones      : $($gtTones.Count)   MI body ramp: $($miBody.Count) of $($miTones.Count) tones"
Write-Host ''
Write-Host "MI body ramp used (accent tones excluded):"
foreach ($m in $miBody) { Write-Host ("  ({0,3},{1,3},{2,3})  lum {3,5:N1}" -f $m.R, $m.G, $m.B, $m.Lum) }
Write-Host ''
Write-Host 'tone mapping (darkest first):'
foreach ($t in $gtTones) {
    $m = $toneMap["$($t.R),$($t.G),$($t.B)"]
    $role = Get-GtRole -Tone $t
    Write-Host ("  {0,-10} GT ({1,3},{2,3},{3,3}) lum {4,5:N1}  ->  MI ({5,3},{6,3},{7,3}) lum {8,5:N1}" -f `
        $role, $t.R, $t.G, $t.B, $t.Lum, $m.R, $m.G, $m.B, $m.Lum)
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

Write-Host "  wrote $miName.png (16x16, GT shape, MI palette)"
Write-Host ''
}

Write-Host 'Done.'
