# Four fixes to the circuit boards.
#
#   1. analog_circuit_board     -- tint the RIGHT EDGE with rubber_sheet's colour (its recipe uses a
#                                  rubber sheet)
#   2. electronic_circuit_board -- the middle TRACE is too white; make it deep blue. Also tint the
#                                  RIGHT EDGE with amber gold.
#   3. digital_circuit_board    -- the middle TRACE is too light: like analog_circuit_board, the trace
#                                  should read DARKER than the base plate.
#   4. quantum_circuit_board    -- tint the RIGHT EDGE with iridium white.
#
# The right edge is the same 9-cell diagonal on all four boards, verified by measurement:
#
#     (14,5) (14,6) (14,7) (13,8) (13,9) (12,10) (12,11) (11,12) (11,13)
#
# and on every board those cells carry the darkest tone, i.e. they are the rim.
#
# All edits blend FROM each cell's own colour towards the target colour, so the cells keep their relative
# shading instead of flattening to one tone.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/fix-circuit-boards.ps1
#   ... -WhatIf     report the plan without writing
#   ... -Name digital_circuit_board     only one board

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

$ItemDir = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'

# The right-edge diagonal, shared by all four boards.
$RightEdge = @(
    @(14, 5), @(14, 6), @(14, 7), @(13, 8), @(13, 9),
    @(12, 10), @(12, 11), @(11, 12), @(11, 13)
)

# ---------------------------------------------------------------- helpers

<#
  Copy a bitmap into a fresh 16x16 buffer and RELEASE the source.

  Disposing the source matters: GDI+ keeps the file handle open, and leaving it open made the later
  Move-Item over the same path fail with "Cannot create a file when that file already exists".
#>
function New-Image {
    param($Src)
    $b = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) { $b.SetPixel($x, $y, $Src.GetPixel($x, $y)) }
    }
    $Src.Dispose()
    return $b
}

<#
  Blend one cell from its own colour towards a target colour.
#>
function Set-Blended {
    param($Bmp, [int]$X, [int]$Y, [int]$R, [int]$G, [int]$B, [double]$Amount)
    $c = $Bmp.GetPixel($X, $Y)
    if ($c.A -le 16) { return }
    $nr = [int]($c.R + ($R - $c.R) * $Amount)
    $ng = [int]($c.G + ($G - $c.G) * $Amount)
    $nb = [int]($c.B + ($B - $c.B) * $Amount)
    $Bmp.SetPixel($X, $Y, [System.Drawing.Color]::FromArgb($c.A, $nr, $ng, $nb))
}

<#
  Read the mid-tone of a named reference texture, used as a tint source.

  The reference is read from its own file in the pack, and a middle tone of its ramp is taken rather
  than the extreme, so the tint stays visible instead of collapsing to near-black or near-white.
#>
function Get-ReferenceTint {
    param([Parameter(Mandatory)][string]$ItemName)
    $f = Join-Path $ItemDir "$ItemName.png"
    if (-not (Test-Path $f)) { throw "reference not found: $f" }
    $img = [System.Drawing.Bitmap]::FromFile($f)
    $seen = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $img.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $seen["$($c.R),$($c.G),$($c.B)"] = [pscustomobject]@{
                R = $c.R; G = $c.G; B = $c.B
                Lum = ($c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114)
            }
        }
    }
    $img.Dispose()
    $ramp = @($seen.Values | Sort-Object -Property Lum)
    if ($ramp.Count -eq 0) { throw "$ItemName has no opaque pixels" }
    return $ramp[[int][math]::Floor($ramp.Count / 2)]
}

function Save-Image {
    param($Bmp, [string]$Path)
    $tmp = "$Path.new"
    $Bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    $Bmp.Dispose()
    Move-Item -LiteralPath $tmp -Destination $Path -Force
}

# ---------------------------------------------------------------- per-board operations

<#
  1. analog_circuit_board: rubber-tint the right edge.

  Its recipe uses a rubber sheet, so the rim picks up that material. The rubber reference is dark, so the
  blend is applied moderately -- a strong blend would blacken the rim entirely.
#>
function Fix-Analog {
    param([switch]$WhatIf)
    $path = Join-Path $ItemDir 'analog_circuit_board.png'
    $rubber = Get-ReferenceTint -ItemName 'rubber_sheet'
    Write-Host "analog_circuit_board: right edge -> rubber ($($rubber.R),$($rubber.G),$($rubber.B)) blend 0.70"
    if ($WhatIf) { return }
    $img = New-Image ([System.Drawing.Bitmap]::FromFile($path))
    foreach ($pt in $RightEdge) { Set-Blended $img $pt[0] $pt[1] $rubber.R $rubber.G $rubber.B 0.70 }
    Save-Image $img $path
}

<#
  2. electronic_circuit_board: deep blue trace + amber right edge.

  Two things were wrong with this board, both found by comparing it against the GregTech source it came
  from (fiber_reinforced_printed_circuit_board):

    * the SOURCE draws the trace as YELLOW (255,243,0 / 231,214,0) over a GREEN plate (81,204,81);
    * the rank map scattered that two-tone structure across MI's whole ramp -- the brighter yellow went
      to MI's brightest (232,255,255) and the slightly darker yellow went all the way to MI's DARKEST
      (21,42,115). So the trace came out partly near-white and partly deep blue, with no coherent
      reading, and the plate ended up as the brightest tone on the board.

  The fix identifies the trace cells by the SOURCE, not by guessing from brightness: a cell is a trace
  cell when the GregTech source draws it with one of the yellow tones. Those cells are then recoloured to
  the board's DEEP BLUE, which is the darkest tone already in its palette, so the trace reads as
  recessed metal. The right edge gets amber gold.

  Identifying trace cells from the source is what makes this reliable: brightness heuristics failed
  because the brightest tone is also the most common on the broken version.
#>
function Fix-Electronic {
    param([switch]$WhatIf)
    $path = Join-Path $ItemDir 'electronic_circuit_board.png'
    $srcPath = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/item/fiber_reinforced_printed_circuit_board.png'
    if (-not (Test-Path $srcPath)) { throw "GregTech source not found: $srcPath" }

    $img = [System.Drawing.Bitmap]::FromFile($path)
    $src = [System.Drawing.Bitmap]::FromFile($srcPath)

    # The GregTech source's yellow tones = its trace.
    $gtTones = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $src.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $gtTones["$($c.R),$($c.G),$($c.B)"] = $true
        }
    }
    # Yellow on this source means red and green both high, blue low.
    $yellowTones = @{}
    foreach ($k in $gtTones.Keys) {
        $q = $k -split ','
        if (([int]$q[0] -gt 150) -and ([int]$q[1] -gt 150) -and ([int]$q[2] -lt 100)) { $yellowTones[$k] = $true }
    }
    if ($yellowTones.Count -eq 0) { $img.Dispose(); $src.Dispose(); throw "no yellow (trace) tones found in the source" }

    $edgeSet = @{}
    foreach ($pt in $RightEdge) { $edgeSet["$($pt[0]),$($pt[1])"] = $true }

    $traceCells = New-Object System.Collections.Generic.List[string]
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            if ($edgeSet.ContainsKey("$x,$y")) { continue }
            $c = $src.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            if ($yellowTones.ContainsKey("$($c.R),$($c.G),$($c.B)")) { $traceCells.Add("$x,$y") }
        }
    }
    $src.Dispose()

    # Deep blue: the darkest tone already present on the board.
    $counts = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $img.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $k = "$($c.R),$($c.G),$($c.B)"
            if (-not $counts.ContainsKey($k)) { $counts[$k] = 0 }
            $counts[$k]++
        }
    }
    $img.Dispose()
    $deepBlue = ($counts.Keys | ForEach-Object {
        $q = $_ -split ','
        [pscustomobject]@{ Key = $_; R = [int]$q[0]; G = [int]$q[1]; B = [int]$q[2]
                           Lum = ([int]$q[0] * 0.299 + [int]$q[1] * 0.587 + [int]$q[2] * 0.114) }
    } | Sort-Object -Property Lum | Select-Object -First 1)

    $amber = [pscustomobject]@{ R = 255; G = 190; B = 60 }

    Write-Host "electronic_circuit_board:"
    Write-Host "  source trace tones (yellow): $($yellowTones.Count)"
    Write-Host "  trace cells identified from source: $($traceCells.Count) -> deep blue ($($deepBlue.Key))"
    Write-Host "  right edge -> amber ($($amber.R),$($amber.G),$($amber.B)) blend 0.75"
    if ($WhatIf) { return }

    $img = [System.Drawing.Bitmap]::FromFile($path)
    $out = New-Image $img
    $img.Dispose()
    foreach ($k in $traceCells) {
        $q = $k -split ','
        Set-Blended $out ([int]$q[0]) ([int]$q[1]) $deepBlue.R $deepBlue.G $deepBlue.B 0.90
    }
    foreach ($pt in $RightEdge) { Set-Blended $out $pt[0] $pt[1] $amber.R $amber.G $amber.B 0.75 }
    Save-Image $out $path
}

<#
  3. digital_circuit_board: deepen the middle trace.

  Measured against the GregTech source it came from (multilayer_fiber_reinforced_printed...):
  the source draws a plate at luminance 192 with the trace at 104-134, i.e. the trace sits roughly 60-90
  BELOW the plate. After the rank map, MI's version has a plate at 198 and its trace tones at 132-174 --
  a gap of only 24-66, so the trace barely reads as recessed.

  The trace cells are identified from the SOURCE, not by brightness on the broken version: a cell is a
  trace cell when the source draws it at one of the mid tones, i.e. darker than the source's plate but
  lighter than its outline. Selecting by "darker than the plate" on MI's version alone caught 81 cells,
  which is most of the board, because the plate's own shading is also darker than the plate's main tone.
#>
function Fix-Digital {
    param([switch]$WhatIf)
    $path = Join-Path $ItemDir 'digital_circuit_board.png'
    $srcPath = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/item/multilayer_fiber_reinforced_printed_circuit_board.png'
    if (-not (Test-Path $srcPath)) { throw "GregTech source not found: $srcPath" }

    $img = [System.Drawing.Bitmap]::FromFile($path)
    $src = [System.Drawing.Bitmap]::FromFile($srcPath)

    # Source plate = its most common tone; source outline = its darkest.
    $srcCounts = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $src.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $k = "$($c.R),$($c.G),$($c.B)"
            if (-not $srcCounts.ContainsKey($k)) { $srcCounts[$k] = 0 }
            $srcCounts[$k]++
        }
    }
    $srcPlate = ($srcCounts.GetEnumerator() | Sort-Object { -$_.Value } | Select-Object -First 1).Name
    $spq = $srcPlate -split ','
    $srcPlateLum = [int]$spq[0] * 0.299 + [int]$spq[1] * 0.587 + [int]$spq[2] * 0.114

    $srcOutlineLum = 999.0
    foreach ($k in $srcCounts.Keys) {
        $q = $k -split ','
        $l = [int]$q[0] * 0.299 + [int]$q[1] * 0.587 + [int]$q[2] * 0.114
        if ($l -lt $srcOutlineLum) { $srcOutlineLum = $l }
    }

    # Trace cells: the source's trace TONES, not every tone between plate and outline.
    #
    # Using the whole mid range caught 88 cells -- most of the board -- because the plate's own shading
    # and the outline's antialiasing also fall between those bounds. The trace is instead the two most
    # common mid tones on the source: (115,104,71) at 21 cells and (131,116,81) at 17, i.e. 38 cells
    # forming the woven trace pattern. Those are picked as every mid tone that is at least half as
    # frequent as the most common mid tone.
    $midCounts = @{}
    foreach ($k in $srcCounts.Keys) {
        $q = $k -split ','
        $l = [int]$q[0] * 0.299 + [int]$q[1] * 0.587 + [int]$q[2] * 0.114
        if ($l -lt ($srcPlateLum - 5) -and $l -gt ($srcOutlineLum + 10)) { $midCounts[$k] = $srcCounts[$k] }
    }
    if ($midCounts.Count -eq 0) { $img.Dispose(); $src.Dispose(); throw "no mid tones found in the source" }
    $maxMid = ($midCounts.Values | Measure-Object -Maximum).Maximum
    $traceTones = @{}
    foreach ($k in $midCounts.Keys) {
        if ($midCounts[$k] -ge ($maxMid / 2)) { $traceTones[$k] = $true }
    }

    $edgeSet = @{}
    foreach ($pt in $RightEdge) { $edgeSet["$($pt[0]),$($pt[1])"] = $true }

    $traceCells = New-Object System.Collections.Generic.List[string]
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            if ($edgeSet.ContainsKey("$x,$y")) { continue }
            $c = $src.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            if ($traceTones.ContainsKey("$($c.R),$($c.G),$($c.B)")) { $traceCells.Add("$x,$y") }
        }
    }
    $src.Dispose()

    # MI's darkest tones to draw the deepened trace from.
    $counts = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $img.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $k = "$($c.R),$($c.G),$($c.B)"
            if (-not $counts.ContainsKey($k)) { $counts[$k] = 0 }
            $counts[$k]++
        }
    }
    $img.Dispose()
    $tones = @($counts.Keys | ForEach-Object {
        $q = $_ -split ','
        [pscustomobject]@{ Key = $_; R = [int]$q[0]; G = [int]$q[1]; B = [int]$q[2]
                           Lum = ([int]$q[0] * 0.299 + [int]$q[1] * 0.587 + [int]$q[2] * 0.114) }
    } | Sort-Object -Property Lum)
    $deep = $tones[0]

    Write-Host "digital_circuit_board:"
    Write-Host "  source plate lum $([int]$srcPlateLum), outline lum $([int]$srcOutlineLum)"
    Write-Host "  trace cells from source mid tones: $($traceCells.Count)"
    Write-Host "  deepening towards ($($deep.R),$($deep.G),$($deep.B)) lum $([int]$deep.Lum)"
    if ($WhatIf) { return }

    $img = [System.Drawing.Bitmap]::FromFile($path)
    $out = New-Image $img
    $img.Dispose()
    foreach ($k in $traceCells) {
        $q = $k -split ','
        Set-Blended $out ([int]$q[0]) ([int]$q[1]) $deep.R $deep.G $deep.B 0.75
    }
    Save-Image $out $path
}

<#
  4. quantum_circuit_board: iridium-white right edge.

  Iridium white is a bright cool white. It is applied as a bright tint rather than a flat white so the
  rim keeps its own shading, and at a partial strength so it reads as a plated edge, not a blown-out line.
#>
function Fix-Quantum {
    param([switch]$WhatIf)
    $path = Join-Path $ItemDir 'quantum_circuit_board.png'
    $iridium = [pscustomobject]@{ R = 232; G = 240; B = 248 }
    Write-Host "quantum_circuit_board: right edge -> iridium white ($($iridium.R),$($iridium.G),$($iridium.B)) blend 0.85"
    if ($WhatIf) { return }
    $img = New-Image ([System.Drawing.Bitmap]::FromFile($path))
    foreach ($pt in $RightEdge) { Set-Blended $img $pt[0] $pt[1] $iridium.R $iridium.G $iridium.B 0.85 }
    Save-Image $img $path
}

# ---------------------------------------------------------------- run

$ops = [ordered]@{
    'analog_circuit_board'     = { Fix-Analog  -WhatIf:$WhatIf }
    'electronic_circuit_board' = { Fix-Electronic -WhatIf:$WhatIf }
    'digital_circuit_board'    = { Fix-Digital -WhatIf:$WhatIf }
    'quantum_circuit_board'    = { Fix-Quantum -WhatIf:$WhatIf }
}

$targets = if ($Name) { @($Name) } else { @($ops.Keys) }
foreach ($t in $targets) {
    if (-not $ops.Contains($t)) { throw "unknown board '$t'" }
    & $ops[$t]
    Write-Host ''
}
Write-Host 'Done.'
