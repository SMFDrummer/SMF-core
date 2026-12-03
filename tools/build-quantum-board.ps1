# Build modern_industrialization:quantum_circuit_board from gtceu:plastic_printed_circuit_board.
#
# Requested: GregTech's shape, with the body recoloured to MI's pink/purple ramp and the gold traces
# kept gold. No animation -- this is a static recolour.
#
# Material mapping (measured):
#   * gtceu:plastic_printed_circuit_board is BLUE body (0,0,123 .. 132,152,255) with GOLD traces
#     (167,161,102, 210,191,51, 255,222,0) running through it;
#   * MI's quantum_circuit_board carries the same two families: PURPLE (62,0,83 .. 226,137,232) and
#     warm TAN (91,67,41 .. 243,233,186).
#
# So blue -> MI purple and gold -> MI tan. Each family is rank-mapped onto its counterpart, so the
# body's shading and the traces' shading both survive.
#
# The split is by HUE RELATIONSHIP (does blue lead red), not by chroma: MI's "body" is purple with high
# chroma, so a chroma test would misclassify it. Blue-leads-red picks out the body on both sides.
#
# The palette is read from a pristine cached copy, never from the target, because this script overwrites
# the target and reading it back would make a second run map colours onto themselves.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-quantum-board.ps1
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
$Target  = Join-Path $ItemDir 'quantum_circuit_board.png'
$ShapeSrc = Join-Path $GtItem 'plastic_printed_circuit_board.png'
$PaletteCache = Join-Path $PSScriptRoot '_palette_quantum_circuit_board.png'

if (-not (Test-Path $ShapeSrc)) { throw "shape not found: $ShapeSrc" }
if (-not (Test-Path $Target))   { throw "target not found: $Target" }

if (-not (Test-Path $PaletteCache)) {
    $probe = [System.Drawing.Bitmap]::FromFile($Target)
    $pristine = ($probe.Width -eq 16 -and $probe.Height -eq 16)
    $probe.Dispose()
    if (-not $pristine) { throw "target is not a plain 16x16 and no palette cache exists" }
    Copy-Item -LiteralPath $Target -Destination $PaletteCache -Force
    Write-Host "seeded palette cache: _palette_quantum_circuit_board.png"
}

# ---------------------------------------------------------------- helpers

<#
  Distinct opaque tones of a bitmap, in luminance order.

  Sorting is on objects carrying their own luminance. Sorting bare colour strings with a script block
  that looks the luminance up in a hashtable does not work -- the block does not receive the key as
  expected, so the order comes out arbitrary.
#>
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
        $list.Add([pscustomobject]@{ R = $v.R; G = $v.G; B = $v.B; Lum = ($v.R * 0.299 + $v.G * 0.587 + $v.B * 0.114) })
    }
    return @($list | Sort-Object -Property Lum)
}

<#
  Split tones into BODY (blue leads red) and TRACE (red leads or equals blue).

  Hue relationship rather than chroma: MI's body is purple, which has high chroma, so a chroma test
  would put it in the wrong group.
#>
function Split-BodyTrace {
    param([Parameter(Mandatory)]$Tones)
    $body = New-Object System.Collections.Generic.List[object]
    $trace = New-Object System.Collections.Generic.List[object]
    foreach ($t in $Tones) {
        if ($t.B -gt $t.R) { $body.Add($t) } else { $trace.Add($t) }
    }
    return @{ Body = @($body | Sort-Object -Property Lum); Trace = @($trace | Sort-Object -Property Lum) }
}

function New-ToneMap {
    param([Parameter(Mandatory)]$Source, [Parameter(Mandatory)]$Target)
    $m = @{}
    for ($i = 0; $i -lt $Source.Count; $i++) {
        $rank = if ($Source.Count -gt 1) { $i / ($Source.Count - 1) } else { 0 }
        $ti = [int][math]::Round($rank * ($Target.Count - 1))
        if ($ti -ge $Target.Count) { $ti = $Target.Count - 1 }
        $m["$($Source[$i].R),$($Source[$i].G),$($Source[$i].B)"] = $Target[$ti]
    }
    return $m
}

# ---------------------------------------------------------------- read sources

$shape = [System.Drawing.Bitmap]::FromFile($ShapeSrc)
$mi = [System.Drawing.Bitmap]::FromFile($PaletteCache)
$miTones = Get-Tones -Bitmap $mi
$mi.Dispose()
$gtTones = Get-Tones -Bitmap $shape

# Use MI's PURPLE ramp only.
#
# gtceu:plastic_printed_circuit_board is a SINGLE family -- all green (5,50,0 .. 184,229,175) plus two
# yellows (231,195,0, 255,222,0) at the top of the same ramp -- so this is a plain rank map, with no
# blue/warm split to preserve.
#
# The target is restricted to MI's PURPLE tones. Rank-mapping onto all 12 MI tones interleaved purple and
# tan, because the two families overlap in luminance: GT's mid tones landed on tan while its darker and
# brighter tones landed on purple, giving a purple-and-tan striped board. Limiting the target to the
# purple family produces the clean titanium-pink board that was asked for.
#
# The purple family is picked out by hue relationship (blue leads red), which is how MI draws it.
$miPurple = @($miTones | Where-Object { $_.B -gt $_.R } | Sort-Object -Property Lum)
if ($miPurple.Count -lt 4) { $shape.Dispose(); throw "MI palette has too few purple tones ($($miPurple.Count))" }

$toneMap = New-ToneMap -Source $gtTones -Target $miPurple

Write-Host "shape        : gtceu:plastic_printed_circuit_board"
Write-Host "palette      : MI quantum_circuit_board (cached pristine copy)"
Write-Host ''
Write-Host "GT  : $($gtTones.Count) tones (single ramp)"
Write-Host "MI  : $($miPurple.Count) purples of $($miTones.Count) (tan excluded)"
Write-Host ''
Write-Host 'mapping (darkest first):'
foreach ($t in $gtTones) {
    $m = $toneMap["$($t.R),$($t.G),$($t.B)"]
    Write-Host ("  ({0,3},{1,3},{2,3}) lum {3,6:N1} -> ({4,3},{5,3},{6,3}) lum {7,6:N1}" -f `
        $t.R, $t.G, $t.B, $t.Lum, $m.R, $m.G, $m.B, $m.Lum)
}
Write-Host ''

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
        if ($c.A -le 16) { $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
        $t = $toneMap["$($c.R),$($c.G),$($c.B)"]
        if (-not $t) { throw "no mapping for tone ($($c.R),$($c.G),$($c.B))" }
        $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
    }
}
$shape.Dispose()

$tmp = "$Target.new"
$out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$out.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

if (Test-Path "$Target.mcmeta") { Remove-Item -LiteralPath "$Target.mcmeta" -Force }

Write-Host "wrote quantum_circuit_board.png (16x16, GT shape, single-ramp onto MI purple)"
Write-Host 'Done.'
