# Tint the bottom edge of modern_industrialization:analog_circuit_board with rubber_sheet's colour.
#
# Requested: give the bottom of the board a rubber-tinted edge, using the colour of
# modern_industrialization:rubber_sheet.
#
# What was measured first:
#   * the board's outline is drawn in its darkest tone, (109,52,33) -- 18 cells in total, tracing the
#     RIGHT edge (rows 5-12) and the BOTTOM edge (rows 12-14);
#   * the request is for the BOTTOM, so only rows 12-14 are in scope: 9 cells,
#         (2,12) (3,12) (4,12) (5,13) (6,13) (7,13) (8,14) (9,14) (10,14)
#     (the two cells at x=11 on rows 12-13 belong to the right edge and are left alone);
#   * rubber_sheet's palette is near-black to mid grey: (18,17,17) .. (105,97,97).
#
# Method: each bottom-edge cell is blended from its OWN colour towards the rubber colour, so the cells
# keep their relative shading instead of flattening to one flat tone. The blend is deliberately partial
# -- this is a tint, so the edge should read as rubber-darkened while still belonging to the board.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/tint-analog-board-edge.ps1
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

$ItemDir = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$Target  = Join-Path $ItemDir 'analog_circuit_board.png'
$Rubber  = Join-Path $ItemDir 'rubber_sheet.png'

foreach ($f in @($Target, $Rubber)) {
    if (-not (Test-Path $f)) { throw "not found: $f" }
}

# Which rows count as the bottom edge.
$EdgeY0 = 12; $EdgeY1 = 14

# Blend strength towards the rubber colour. Partial: this is a tint, not a repaint.
$Blend = 0.70

# ---------------------------------------------------------------- build

$src = [System.Drawing.Bitmap]::FromFile($Target)
if ($src.Width -ne 16 -or $src.Height -ne 16) { throw "target is $($src.Width)x$($src.Height), expected 16x16" }

# The rubber colour to blend towards: the midpoint of rubber_sheet's ramp. Taking one representative
# tone rather than the darkest keeps the board's edge visible against its own dark outline; the very
# darkest rubber tone is almost pure black.
$rubber = [System.Drawing.Bitmap]::FromFile($Rubber)
$rubTones = New-Object System.Collections.Generic.List[object]
$seen = @{}
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $rubber.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $seen["$($c.R),$($c.G),$($c.B)"] = @{ R = $c.R; G = $c.G; B = $c.B }
    }
}
foreach ($k in $seen.Keys) {
    $v = $seen[$k]
    $rubTones.Add([pscustomobject]@{ R = $v.R; G = $v.G; B = $v.B; Lum = ($v.R * 0.299 + $v.G * 0.587 + $v.B * 0.114) })
}
$rubber.Dispose()
# Sorted so the middle of the ramp is picked predictably rather than by hashtable order.
$rubOrdered = @($rubTones | Sort-Object -Property Lum)
$rubberTone = $rubOrdered[[int][math]::Floor($rubOrdered.Count / 2)]

# The board's own outline tone, found dynamically as its darkest colour, so this keeps working if the
# board is ever regenerated.
$minLum = 999.0
$outlineTone = $null
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $src.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $lum = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
        if ($lum -lt $minLum) { $minLum = $lum; $outlineTone = "$($c.R),$($c.G),$($c.B)" }
    }
}
if (-not $outlineTone) { $src.Dispose(); throw "no opaque pixels found" }

# Bottom-edge cells only: the outline tone within rows 12-14.
#
# Rows alone are not enough. The board's outline is one continuous diagonal, so it crosses into these
# rows on its way down the right side: (11,12) and (11,13) sit on the SAME diagonal as the right edge
# (14,5) (13,8) (12,10) (12,11), just as it descends past y=12. Including them would tint a slice of the
# right edge and leave a stray dark patch where the tint stops.
#
# They are excluded by requiring the cell to be part of a HORIZONTAL RUN within the rows -- the actual
# bottom edge reads as runs of three ((2,12)(3,12)(4,12), (5,13)(6,13)(7,13), (8,14)(9,14)(10,14)),
# whereas the diagonal arrives as isolated single cells at x=11.
$edgeCells = New-Object System.Collections.Generic.List[string]
for ($y = $EdgeY0; $y -le $EdgeY1; $y++) {
    # Find contiguous runs of the outline tone on this row.
    $runStart = -1
    for ($x = 0; $x -le 16; $x++) {
        $isOutline = $false
        if ($x -lt 16) {
            $c = $src.GetPixel($x, $y)
            $isOutline = ($c.A -gt 16 -and "$($c.R),$($c.G),$($c.B)" -eq $outlineTone)
        }
        if ($isOutline -and $runStart -lt 0) { $runStart = $x }
        elseif (-not $isOutline -and $runStart -ge 0) {
            $len = $x - $runStart
            # Only runs of 2+ are the flat bottom edge; a lone cell is the diagonal passing through.
            if ($len -ge 2) {
                for ($i = $runStart; $i -lt $x; $i++) { $edgeCells.Add("$i,$y") }
            }
            $runStart = -1
        }
    }
}

Write-Host "target        : analog_circuit_board.png"
Write-Host "outline tone  : ($outlineTone)"
Write-Host "scope         : rows $EdgeY0-$EdgeY1 (bottom edge)"
Write-Host "rubber tint   : ($($rubberTone.R),$($rubberTone.G),$($rubberTone.B))  blend $Blend"
Write-Host "edge cells    : $($edgeCells.Count) -> $($edgeCells -join ' ')"
Write-Host ''

if ($edgeCells.Count -eq 0) { $src.Dispose(); throw "no bottom-edge cells found" }

if ($WhatIf) {
    Write-Host "Set -WhatIf was given; nothing was written. Would tint $($edgeCells.Count) cells."
    $src.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

$out = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$changed = 0
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $src.GetPixel($x, $y)
        if ($c.A -le 16) { $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }

        if ($edgeCells.Contains("$x,$y")) {
            # Blend from the cell's own colour so its shading survives the tint.
            $r = [int]($c.R + ($rubberTone.R - $c.R) * $Blend)
            $g = [int]($c.G + ($rubberTone.G - $c.G) * $Blend)
            $b = [int]($c.B + ($rubberTone.B - $c.B) * $Blend)
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
            $changed++
        } else {
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $c.R, $c.G, $c.B))
        }
    }
}
$src.Dispose()

$tmp = "$Target.new"
$out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$out.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

Write-Host "tinted $changed bottom-edge cells"
Write-Host 'Done.'
