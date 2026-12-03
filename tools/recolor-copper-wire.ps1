# Recolour modern_industrialization:copper_wire with gtceu:fine_copper_wire's shape.
#
# Requested: GregTech's shape, MI's colour -- with one specific instruction for this item:
# KEEP the grey jacket, and map only the COPPER to MI's palette.
#
# The two textures carry different materials, so a single mapping would be wrong:
#   * gtceu:fine_copper_wire is TWO materials: a neutral grey jacket (25,25,25 .. 125,125,125) and
#     exposed copper (115,52,31 .. 243,204,190);
#   * MI's copper_wire is ENTIRELY copper -- 11 warm tones and no greys at all.
#
# Mapping everything onto MI's ramp would have turned GregTech's grey jacket copper and lost the
# jacket/copper distinction that makes the wire read as insulated. So:
#   * neutral tones  -> left exactly as GregTech draws them
#   * warm tones     -> rank-mapped onto MI's copper ramp
#
# Source note: gtceu:fine_copper_wire has NO native 16x16 copy -- only the 128x128 export in the gtceu
# root. That export is verified block-by-block to be a clean 8x nearest-neighbour upscale (0 of 256
# blocks non-uniform), so the true 16x16 is recovered losslessly by sampling. The script refuses to
# proceed if the upscale check fails, since resampling real detail would lose information.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/recolor-copper-wire.ps1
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
$Target  = Join-Path $ItemDir 'copper_wire.png'
$GtName  = 'fine_copper_wire'

if (-not (Test-Path $Target)) { throw "target not found: $Target" }

# A tone counts as NEUTRAL when its channels are close together. Measured: the jacket sits at chroma 0
# and the copper starts at chroma 33, so 12 separates them with room to spare.
$NeutralChroma = 12

# ---------------------------------------------------------------- helpers

<#
  Load a GregTech texture as a 16x16 bitmap.

  Prefers a native 16x16 under textures/item. Falls back to the root export only after checking that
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
  Distinct opaque tones split by material and sorted by luminance.

  Sorting is on objects carrying their own luminance. Sorting bare colour strings with a script block
  that looks the luminance up in a hashtable does not work -- the block does not receive the key as
  expected, so the order comes out arbitrary. A Hashtable's .Values has the same problem: it returns a
  live collection in hash order whose pipe into Sort-Object did not sort it in practice.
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
        $o = [pscustomobject]@{ R = $v.R; G = $v.G; B = $v.B; Lum = ($v.R * 0.299 + $v.G * 0.587 + $v.B * 0.114) }
        if (($mx - $mn) -lt $NeutralChroma) { $neutral.Add($o) } else { $colored.Add($o) }
    }
    return @{
        Neutral = @($neutral | Sort-Object -Property Lum)
        Colored = @($colored | Sort-Object -Property Lum)
    }
}

# ---------------------------------------------------------------- read sources

$gt = Get-GtTexture16 -Name $GtName
if (-not $gt) { throw "GregTech source not found: $GtName.png" }

$mi = [System.Drawing.Bitmap]::FromFile($Target)
$miRamps = Get-ToneRamps -Bitmap $mi
$mi.Dispose()
$gtRamps = Get-ToneRamps -Bitmap $gt.Bitmap

if ($gtRamps.Colored.Count -eq 0) { throw "GregTech texture has no copper tones" }
if ($miRamps.Colored.Count -eq 0) { throw "MI target has no copper tones" }

# Copper -> copper, rank-mapped onto MI's ramp. The jacket (neutral) is deliberately NOT mapped.
$copperMap = @{}
for ($i = 0; $i -lt $gtRamps.Colored.Count; $i++) {
    $rank = if ($gtRamps.Colored.Count -gt 1) { $i / ($gtRamps.Colored.Count - 1) } else { 0 }
    $miIdx = [int][math]::Round($rank * ($miRamps.Colored.Count - 1))
    if ($miIdx -ge $miRamps.Colored.Count) { $miIdx = $miRamps.Colored.Count - 1 }
    $t = $gtRamps.Colored[$i]
    $copperMap["$($t.R),$($t.G),$($t.B)"] = $miRamps.Colored[$miIdx]
}

Write-Host "source        : gtceu:$GtName  --  $($gt.Source)"
Write-Host "target        : modern_industrialization:copper_wire"
Write-Host ''
Write-Host "GT tones      : $($gtRamps.Colored.Count) copper + $($gtRamps.Neutral.Count) jacket (kept)"
Write-Host "MI tones      : $($miRamps.Colored.Count) copper + $($miRamps.Neutral.Count) neutral"
Write-Host ''
Write-Host 'copper mapping (darkest first):'
foreach ($t in $gtRamps.Colored) {
    $m = $copperMap["$($t.R),$($t.G),$($t.B)"]
    Write-Host ("  GT ({0,3},{1,3},{2,3}) lum {3,5:N1}  ->  MI ({4,3},{5,3},{6,3}) lum {7,5:N1}" -f $t.R, $t.G, $t.B, $t.Lum, $m.R, $m.G, $m.B, $m.Lum)
}
Write-Host 'jacket tones (left unchanged):'
foreach ($t in $gtRamps.Neutral) {
    Write-Host ("  ({0,3},{1,3},{2,3}) lum {3,5:N1}" -f $t.R, $t.G, $t.B, $t.Lum)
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
        $key = "$($c.R),$($c.G),$($c.B)"
        if ($copperMap.ContainsKey($key)) {
            $t = $copperMap[$key]
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
        } else {
            # Neutral jacket: copied through unchanged, as requested.
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $c.R, $c.G, $c.B))
        }
    }
}
$gt.Bitmap.Dispose()

$tmp = "$Target.new"
$out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$out.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

if (Test-Path "$Target.mcmeta") { Remove-Item -LiteralPath "$Target.mcmeta" -Force }

Write-Host "wrote copper_wire.png (16x16, GT shape, jacket kept grey, copper on MI palette)"
Write-Host 'Done.'
