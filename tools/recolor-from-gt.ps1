# Recolour MI item textures with GregTech shapes.
#
# Requested: GregTech's shape, Modern Industrialization's own colour tone. This is the same
# treatment already applied to rubber_sheet, generalised so further items are a one-line addition.
#
# How it works:
#   * the GregTech export supplies the SHAPE -- a ranked tonal structure (outline, shaded faces,
#     highlights);
#   * the MI texture being replaced supplies the COLOUR -- its own palette of grey or tinted tones;
#   * each GregTech tone is replaced by the MI tone at the same RELATIVE POSITION in MI's ramp.
#
# That keeps the shading structure and swaps the palette, so the result reads as the original MI
# item but drawn with GregTech's silhouette.
#
# GregTech exports land in two places and both are handled: a 128x128 nearest-neighbour upscale in
# the gtceu root, and a native 16x16 under gtceu/textures/item. The native one is preferred when
# present; otherwise the upscale is verified block-by-block and sampled back down losslessly.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/recolor-from-gt.ps1
#   ... -WhatIf     report the plan without writing
#   ... -Name packer_block_template     process only one entry

[CmdletBinding()]
param(
    [string]$RepoRoot = '',
    [switch]$WhatIf,
    [string]$Name = ''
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

# ---------------------------------------------------------------- the mapping
#
# MI item name -> GregTech source texture (without .png).
$Mapping = [ordered]@{
    'rubber_sheet'          = 'rubber_foil'
    'packer_block_template' = 'block_casting_mold'
}

# ---------------------------------------------------------------- helpers

<#
  Load a GregTech texture as a 16x16 bitmap.

  Prefers a native 16x16 under textures/item. Otherwise falls back to the root export, verifies it
  is a clean integer nearest-neighbour upscale, and samples it back down -- refusing if any block
  is not uniform, since resampling real detail would lose information.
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
        $src.Dispose()
        throw "$Name.png is $($src.Width)x$($src.Height), not a 16-multiple"
    }

    # Verify the upscale assumption instead of trusting it.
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

  Sorting is done on objects carrying their own luminance. Sorting bare colour strings with a
  script block that looks the luminance up in a hashtable does not work -- the block does not
  receive the key as expected and the order comes out arbitrary, which silently scrambles the
  ramp. Hashtable .Values has the same problem: it hands back a live collection in hash order and
  piping it into Sort-Object left the ramp unsorted in practice.
#>
function Get-ToneRamp {
    param([Parameter(Mandatory)]$Bitmap, [int]$Step = 1)

    $seen = @{}
    for ($y = 0; $y -lt 16; $y += $Step) {
        for ($x = 0; $x -lt 16; $x += $Step) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $seen["$($c.R),$($c.G),$($c.B)"] = @{ R = $c.R; G = $c.G; B = $c.B }
        }
    }

    $list = New-Object System.Collections.Generic.List[object]
    foreach ($k in $seen.Keys) {
        $v = $seen[$k]
        $list.Add([pscustomobject]@{
            R = $v.R; G = $v.G; B = $v.B
            Lum = ($v.R * 0.299 + $v.G * 0.587 + $v.B * 0.114)
        })
    }
    return @($list | Sort-Object -Property Lum)
}

# ---------------------------------------------------------------- process

$targets = if ($Name) { @($Name) } else { @($Mapping.Keys) }

foreach ($mi in $targets) {
    if (-not $Mapping.Contains($mi)) { throw "no mapping entry for '$mi'" }
    $gtName = $Mapping[$mi]

    $miPath = Join-Path $ItemDir "$mi.png"
    if (-not (Test-Path $miPath)) { Write-Warning "MI target missing: $mi.png"; continue }

    $gt = Get-GtTexture16 -Name $gtName
    if (-not $gt) { Write-Warning "GregTech source missing: $gtName.png"; continue }

    # MI's colour ramp, read at full resolution.
    $miBmp = [System.Drawing.Bitmap]::FromFile($miPath)
    $miTones = Get-ToneRamp -Bitmap $miBmp -Step 1
    $miBmp.Dispose()

    if ($miTones.Count -eq 0) { Write-Warning "$mi.png has no opaque pixels"; $gt.Bitmap.Dispose(); continue }

    # GregTech's tonal structure. Sampled at full resolution so every distinct tone is seen.
    $gtTones = Get-ToneRamp -Bitmap $gt.Bitmap -Step 1

    # Rank-map GT tones onto MI tones.
    $map = @{}
    for ($i = 0; $i -lt $gtTones.Count; $i++) {
        $rank = if ($gtTones.Count -gt 1) { $i / ($gtTones.Count - 1) } else { 0 }
        $miIdx = [int][math]::Round($rank * ($miTones.Count - 1))
        if ($miIdx -ge $miTones.Count) { $miIdx = $miTones.Count - 1 }
        $map["$($gtTones[$i].R),$($gtTones[$i].G),$($gtTones[$i].B)"] = $miTones[$miIdx]
    }

    Write-Host "== $mi  <->  gtceu:$gtName"
    Write-Host "   source  : $($gt.Source)"
    Write-Host "   GT tones: $($gtTones.Count)   MI tones: $($miTones.Count)"
    foreach ($t in $gtTones) {
        $m = $map["$($t.R),$($t.G),$($t.B)"]
        Write-Host ("     GT ({0,3},{1,3},{2,3}) lum {3,5:N1}  ->  MI ({4,3},{5,3},{6,3}) lum {7,5:N1}" -f `
            $t.R, $t.G, $t.B, $t.Lum, $m.R, $m.G, $m.B, $m.Lum)
    }

    if ($WhatIf) { $gt.Bitmap.Dispose(); Write-Host ''; continue }

    $out = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $gt.Bitmap.GetPixel($x, $y)
            if ($c.A -le 16) { $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
            $t = $map["$($c.R),$($c.G),$($c.B)"]
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
        }
    }
    $gt.Bitmap.Dispose()

    # GDI+ keeps the source handle open, so write beside the target and swap it in.
    $tmp = "$miPath.new"
    $out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    $out.Dispose()
    Move-Item -LiteralPath $tmp -Destination $miPath -Force

    # These are static textures; any leftover animation metadata must go.
    if (Test-Path "$miPath.mcmeta") { Remove-Item -LiteralPath "$miPath.mcmeta" -Force }

    Write-Host "   wrote $mi.png (16x16, GT shape, MI palette)"
    Write-Host ''
}

Write-Host 'Done.'
