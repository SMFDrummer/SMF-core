# Rebuild the four circuit boards from gtceu:epoxy_printed_circuit_board.
#
# Requested: one shared shape (the GregTech epoxy board) with each board keeping its own MI palette:
#
#     analog_circuit_board     -> warm orange   7 tones
#     electronic_circuit_board -> blue          7 tones
#     digital_circuit_board    -> blue-grey     7 tones
#     quantum_circuit_board    -> purple        (6 of its 12 tones; see below)
#
# All four source textures are the CTMI originals, restored by hand before this run, and each is a
# SINGLE colour family. That makes this a plain 7 -> 7 rank map, which is the safe case: no cross-family
# pairing and no range compression, so the trace/plate contrast is preserved instead of flattened.
#
# Earlier attempts at these boards went wrong precisely by trying to be cleverer than this -- pairing
# families by hue, or identifying trace cells by brightness on an already-broken image -- so this version
# deliberately keeps to the simple monotonic map that already worked for analog_circuit_board.
#
# quantum_circuit_board is the one exception: its palette carries purple AND tan (12 tones). Mapping onto
# all 12 would interleave them, because the two families overlap in luminance. Only the purple family is
# used, which gives a clean titanium-pink board.
#
# The palette of each board is read from a pristine cache, never from the target, since this script
# overwrites the target and re-reading it would map colours onto themselves on a second run.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/rebuild-circuit-boards.ps1
#   ... -WhatIf                    report the plan without writing
#   ... -Name electronic_circuit_board    only one board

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

$GtItem  = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/item'
$ItemDir = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$ShapeSrc = Join-Path $GtItem 'epoxy_printed_circuit_board.png'

if (-not (Test-Path $ShapeSrc)) { throw "shape not found: $ShapeSrc" }

# board -> whether to restrict the target palette to its purple family
$Boards = [ordered]@{
    'analog_circuit_board'     = $false
    'electronic_circuit_board' = $false
    'digital_circuit_board'    = $false
    'quantum_circuit_board'    = $true
}

# ---------------------------------------------------------------- helpers

<#
  Distinct opaque tones of a bitmap, sorted by luminance.

  Sorting is done on objects carrying their own luminance. Sorting bare colour strings with a script
  block that looks the luminance up in a hashtable does not work -- the block does not receive the key as
  expected, so the order comes out arbitrary and the ramp silently scrambles.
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
        $list.Add([pscustomobject]@{ R = $v.R; G = $v.G; B = $v.B
                                     Lum = ($v.R * 0.299 + $v.G * 0.587 + $v.B * 0.114) })
    }
    return @($list | Sort-Object -Property Lum)
}

# ---------------------------------------------------------------- shape

$shape = [System.Drawing.Bitmap]::FromFile($ShapeSrc)
$shapeTones = Get-Tones -Bitmap $shape
Write-Host "shape : gtceu:epoxy_printed_circuit_board ($($shapeTones.Count) tones)"
Write-Host ''

$targets = if ($Name) { @($Name) } else { @($Boards.Keys) }

foreach ($board in $targets) {
    if (-not $Boards.Contains($board)) { throw "unknown board '$board'" }

    $target = Join-Path $ItemDir "$board.png"
    if (-not (Test-Path $target)) { Write-Warning "target not found: $board.png"; continue }

    # Pristine palette cache.
    $cache = Join-Path $PSScriptRoot "_palette_$board.png"
    if (-not (Test-Path $cache)) {
        $probe = [System.Drawing.Bitmap]::FromFile($target)
        $ok = ($probe.Width -eq 16 -and $probe.Height -eq 16)
        $probe.Dispose()
        if (-not $ok) { Write-Warning "$board.png is not a plain 16x16; skipping"; continue }
        Copy-Item -LiteralPath $target -Destination $cache -Force
        Write-Host "  seeded palette cache: _palette_$board.png"
    }

    $mi = [System.Drawing.Bitmap]::FromFile($cache)
    $miTones = Get-Tones -Bitmap $mi
    $mi.Dispose()

    $restrict = $Boards[$board]
    if ($restrict) {
        # Purple family only: blue leads red.
        $miTones = @($miTones | Where-Object { $_.B -gt $_.R })
    }
    if ($miTones.Count -lt 4) { Write-Warning "$board palette too small ($($miTones.Count)); skipping"; continue }

    # Rank map: GT tone i -> MI tone at the same relative position.
    $map = @{}
    for ($i = 0; $i -lt $shapeTones.Count; $i++) {
        $rank = if ($shapeTones.Count -gt 1) { $i / ($shapeTones.Count - 1) } else { 0 }
        $ti = [int][math]::Round($rank * ($miTones.Count - 1))
        if ($ti -ge $miTones.Count) { $ti = $miTones.Count - 1 }
        $map["$($shapeTones[$i].R),$($shapeTones[$i].G),$($shapeTones[$i].B)"] = $miTones[$ti]
    }

    Write-Host "$board  (MI palette: $($miTones.Count) tones$(if ($restrict) { ', purple family only' }))"
    foreach ($t in $shapeTones) {
        $m = $map["$($t.R),$($t.G),$($t.B)"]
        Write-Host ("  ({0,3},{1,3},{2,3}) lum {3,6:N1} -> ({4,3},{5,3},{6,3}) lum {7,6:N1}" -f `
            $t.R, $t.G, $t.B, $t.Lum, $m.R, $m.G, $m.B, $m.Lum)
    }

    if ($WhatIf) { Write-Host ''; continue }

    $out = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $shape.GetPixel($x, $y)
            if ($c.A -le 16) { $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
            $t = $map["$($c.R),$($c.G),$($c.B)"]
            if (-not $t) { throw "$board : no mapping for tone ($($c.R),$($c.G),$($c.B))" }
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
        }
    }

    $tmp = "$target.new"
    $out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    $out.Dispose()
    Move-Item -LiteralPath $tmp -Destination $target -Force
    if (Test-Path "$target.mcmeta") { Remove-Item -LiteralPath "$target.mcmeta" -Force }

    Write-Host "  wrote $board.png"
    Write-Host ''
}

$shape.Dispose()
Write-Host 'Done.'
