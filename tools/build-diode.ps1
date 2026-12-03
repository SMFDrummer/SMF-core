# Build modern_industrialization:diode from gtceu:smd_diode.
#
# Requested: the SMD diode's shape, with the silver-white terminals turned GOLD. Static, no animation.
#
# The SMD diode is a wider, flatter chip than gtceu:diode, and its palette is entirely neutral -- ten
# greys and whites. MI's own diode, by contrast, carries four GOLD tones that give it its identity, so a
# plain grey-to-grey rank map would have produced a colourless part and lost that identity.
#
# Hence the two-part treatment:
#   * the BODY is rank-mapped onto MI's GREY ramp;
#   * the silver-white TERMINALS become MI's GOLD ramp.
#
# The terminals are identified by colour, not by hand-listing cells: they are the cells whose channels are
# equal (pure neutral) and bright (>= 160). Measured, that selects 14 cells in two groups:
#
#     left  -- (3,7) (2,8) (3,8) (4,8) (2,9) (3,9) (4,9) (5,9) (3,10) (4,10) (4,11)
#     right -- (11,4) (12,5) (13,6)
#
# which are exactly the two end caps.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-diode.ps1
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
$Target  = Join-Path $ItemDir 'diode.png'
$ShapeSrc = Join-Path $GtItem 'smd_diode.png'
$PaletteCache = Join-Path $PSScriptRoot '_palette_diode.png'

foreach ($f in @($ShapeSrc, $Target)) {
    if (-not (Test-Path $f)) { throw "not found: $f" }
}

# A terminal cell is a PURE neutral (all three channels equal) and bright.
$TerminalMinChroma = 0
$TerminalMinLum = 160

if (-not (Test-Path $PaletteCache)) {
    $probe = [System.Drawing.Bitmap]::FromFile($Target)
    $ok = ($probe.Width -eq 16 -and $probe.Height -eq 16)
    $probe.Dispose()
    if (-not $ok) { throw "target is not a plain 16x16 and no palette cache exists" }
    Copy-Item -LiteralPath $Target -Destination $PaletteCache -Force
    Write-Host "seeded palette cache: _palette_diode.png"
}

# ---------------------------------------------------------------- helpers

<#
  Distinct opaque tones, in luminance order.

  Sorting is on objects carrying their own luminance. Sorting bare colour strings with a script block that
  looks the luminance up in a hashtable does not work -- the block does not receive the key as expected, so
  the order comes out arbitrary.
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

function Resolve-RampColor {
    param($Ramp, [double]$Lum, [double]$SrcMin, [double]$SrcMax)
    $span = [math]::Max(1.0, ($SrcMax - $SrcMin))
    $t = ($Lum - $SrcMin) / $span
    if ($t -lt 0) { $t = 0 }
    if ($t -gt 1) { $t = 1 }
    $pos = $t * ($Ramp.Count - 1)
    $lo = [int][math]::Floor($pos)
    $hi = $lo + 1
    if ($lo -ge $Ramp.Count) { $lo = $Ramp.Count - 1 }
    if ($hi -ge $Ramp.Count) { $hi = $Ramp.Count - 1 }
    $frac = $pos - $lo
    $a = $Ramp[$lo]; $b = $Ramp[$hi]
    return [pscustomobject]@{
        R = [int][math]::Round($a.R + ($b.R - $a.R) * $frac)
        G = [int][math]::Round($a.G + ($b.G - $a.G) * $frac)
        B = [int][math]::Round($a.B + ($b.B - $a.B) * $frac)
    }
}

# ---------------------------------------------------------------- read sources

$shape = [System.Drawing.Bitmap]::FromFile($ShapeSrc)
if ($shape.Width -ne 16 -or $shape.Height -ne 16) {
    $w = $shape.Width; $h = $shape.Height
    $shape.Dispose()
    throw "shape is ${w}x${h}, expected 16x16"
}

$mi = [System.Drawing.Bitmap]::FromFile($PaletteCache)
$miTones = Get-Tones -Bitmap $mi
$mi.Dispose()

# MI's grey ramp: near-equal channels.
$greyRamp = @($miTones | Where-Object {
    $mx = [math]::Max($_.R, [math]::Max($_.G, $_.B))
    $mn = [math]::Min($_.R, [math]::Min($_.G, $_.B))
    ($mx - $mn) -lt 20
})
# MI's gold ramp: R leads, B trails.
$goldRamp = @($miTones | Where-Object {
    ($_.R -gt $_.B) -and (($_.R - $_.B) -ge 20)
})

if ($greyRamp.Count -lt 3) { $shape.Dispose(); throw "MI palette has too few grey tones" }
if ($goldRamp.Count -lt 2) { $shape.Dispose(); throw "MI palette has too few gold tones" }

# Luminance ranges, measured separately for the terminals and the body.
$termMin = 999.0; $termMax = -1.0
$bodyMin = 999.0; $bodyMax = -1.0
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $mx = [math]::Max($c.R, [math]::Max($c.G, $c.B))
        $mn = [math]::Min($c.R, [math]::Min($c.G, $c.B))
        $l = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
        $isTerminal = (($mx - $mn) -le $TerminalMinChroma) -and ($l -ge $TerminalMinLum)
        if ($isTerminal) {
            if ($l -lt $termMin) { $termMin = $l }
            if ($l -gt $termMax) { $termMax = $l }
        } else {
            if ($l -lt $bodyMin) { $bodyMin = $l }
            if ($l -gt $bodyMax) { $bodyMax = $l }
        }
    }
}
if ($termMax -lt 0) { $shape.Dispose(); throw "no terminal cells found in the shape" }

$termCells = New-Object System.Collections.Generic.List[string]
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $mx = [math]::Max($c.R, [math]::Max($c.G, $c.B))
        $mn = [math]::Min($c.R, [math]::Min($c.G, $c.B))
        $l = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
        if ((($mx - $mn) -le $TerminalMinChroma) -and ($l -ge $TerminalMinLum)) { $termCells.Add("$x,$y") }
    }
}

Write-Host "shape        : gtceu:smd_diode (16x16, static)"
Write-Host "palette      : MI diode ($($miTones.Count) tones: $($greyRamp.Count) grey + $($goldRamp.Count) gold)"
Write-Host "body range   : luminance $([int]$bodyMin) .. $([int]$bodyMax)"
Write-Host "terminal range: luminance $([int]$termMin) .. $([int]$termMax)"
Write-Host "terminal cells: $($termCells.Count) -> $($termCells -join ' ')"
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

        $l = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
        if ($termCells.Contains("$x,$y")) {
            $t = Resolve-RampColor -Ramp $goldRamp -Lum $l -SrcMin $termMin -SrcMax $termMax
        } else {
            $t = Resolve-RampColor -Ramp $greyRamp -Lum $l -SrcMin $bodyMin -SrcMax $bodyMax
        }
        $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
    }
}
$shape.Dispose()

$tmp = "$Target.new"
$out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$out.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

if (Test-Path "$Target.mcmeta") { Remove-Item -LiteralPath "$Target.mcmeta" -Force }

Write-Host "wrote diode.png (16x16, static, SMD shape with gold terminals)"
Write-Host 'Done.'
