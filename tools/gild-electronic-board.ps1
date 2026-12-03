# Gild the dark trace on modern_industrialization:electronic_circuit_board with an amber accent.
#
# Requested: put a little amber gold on the dark blue traces in the middle of the board.
#
# The trace is identified BY COLOUR rather than by hand-listed coordinates, so it stays correct if the
# art changes. Measured, the darkest tone in the board is (21,42,115): nine cells forming a diagonal
# run down the lower right:
#
#     (14,5) (14,6) (14,7) (13,8) (13,9) (12,10) (12,11) (11,12) (11,13)
#
# The gild is a PER-CELL BLEND from each cell's own colour towards amber, not a flat fill. A flat fill
# would erase the trace's shading; blending keeps each cell's relative brightness so the gild sits in
# the artwork instead of on top of it.
#
# The amber is deliberately applied at partial strength: the request was "a little" amber, so the trace
# should read as gold-tinted while staying recognisably the same trace.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/gild-electronic-board.ps1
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

$Target = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item/electronic_circuit_board.png'
if (-not (Test-Path $Target)) { throw "not found: $Target" }

# Amber gold to blend towards.
$Amber = @{ R = 255; G = 190; B = 60 }

# Blend strength. Deliberately partial -- "a little" amber.
$Blend = 0.55

# ---------------------------------------------------------------- build

$src = [System.Drawing.Bitmap]::FromFile($Target)
if ($src.Width -ne 16 -or $src.Height -ne 16) { throw "target is $($src.Width)x$($src.Height), expected 16x16" }

# Find the trace: the darkest opaque tone on the board. Identified dynamically rather than by listing
# coordinates, so this keeps working if the art is regenerated.
$minLum = 999.0
$traceTone = $null
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $src.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $lum = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
        if ($lum -lt $minLum) { $minLum = $lum; $traceTone = "$($c.R),$($c.G),$($c.B)" }
    }
}
if (-not $traceTone) { $src.Dispose(); throw "no opaque pixels found" }

$traceCells = @()
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $src.GetPixel($x, $y)
        if ($c.A -gt 16 -and "$($c.R),$($c.G),$($c.B)" -eq $traceTone) { $traceCells += "$x,$y" }
    }
}

Write-Host "target        : electronic_circuit_board.png"
Write-Host "trace tone    : ($traceTone)  luminance $([math]::Round($minLum,1))"
Write-Host "trace cells   : $($traceCells.Count) -> $($traceCells -join ' ')"
Write-Host "amber         : ($($Amber.R),$($Amber.G),$($Amber.B))  blend $Blend"
Write-Host ''

if ($traceCells.Count -eq 0) { $src.Dispose(); throw "trace tone has no cells" }

# ---------------------------------------------------------------- render

$out = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$changed = 0
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $src.GetPixel($x, $y)
        if ($c.A -le 16) { $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }

        if ($traceCells -contains "$x,$y") {
            # Blend from the cell's own colour so its shading survives the gild.
            $r = [int]($c.R + ($Amber.R - $c.R) * $Blend)
            $g = [int]($c.G + ($Amber.G - $c.G) * $Blend)
            $b = [int]($c.B + ($Amber.B - $c.B) * $Blend)
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
            $changed++
        } else {
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $c.R, $c.G, $c.B))
        }
    }
}
$src.Dispose()

if ($WhatIf) {
    Write-Host "Set -WhatIf was given; nothing was written. Would gild $changed cells."
    $out.Dispose()
    exit 0
}

$tmp = "$Target.new"
$out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$out.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

Write-Host "gilded $changed trace cells"
Write-Host 'Done.'
