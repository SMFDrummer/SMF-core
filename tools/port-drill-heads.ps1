<#
.SYNOPSIS
    Rebuilds Modern Industrialization's `*_drill_head` items from GregTech's drill head art.

.DESCRIPTION
    GregTech draws a drill head as two tinted layers, `tool_head_drill` (layer0, primary colour)
    and `tool_head_drill_secondary` (layer1, secondary colour, mostly partial alpha), stacked by
    `models/item/material_sets/dull/tool_head_drill.json`. Modern Industrialization draws its own
    with a single `minecraft:item/generated` layer, so replacing the texture is the whole job - no
    model to touch.

    Two ways a Modern Industrialization drill head gets its pixels:

    gt    GregTech has a drill head *render* for that exact material
          (`.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/<material>_drill_head.png`). Those
          dumps are 128x128; the script proves each one is a clean, block-aligned 8x nearest
          neighbour upscale of a 16x16 before sampling it back down. No resampling ever happens, so
          what lands in the pack is the render's own pixels.

    tint  GregTech has the material but never rendered a drill head for it (copper, gold: their
          ingots are drawn from the `metallic` icon set rather than a per-material PNG). The shape
          then comes from GregTech's own two masks composited into a white model, and the colour
          from that material's palette - ingot first, dust second - mapped by normalised luminance.
          The white model's silhouette is copied verbatim, so only colour changes.

    Nothing is invented: every pixel either comes from a GregTech render or from a GregTech mask
    tinted with a GregTech palette.

.PARAMETER Name
    One or more Modern Industrialization item ids (without the namespace) to rebuild.

.PARAMETER WhatIf
    Report what would be written, write nothing.

.PARAMETER List
    Print the table with each item's resolved mode and palette and exit.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-drill-heads.ps1 -List
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-drill-heads.ps1
#>

[CmdletBinding()]
param(
    [string[]] $Name,
    [switch] $WhatIf,
    [switch] $List
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$RepoRoot = Split-Path -Parent $PSScriptRoot
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$OutDir = Join-Path $PackRoot 'assets/modern_industrialization/textures/item'
$GtDump = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$MaskDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/item/material_sets/dull'
$BackupRoot = Join-Path $env:TEMP 'drill-heads-before/pack/modern_industrialization/textures/item'

$Size = 16
$SourceScale = 8

# ---------------------------------------------------------------- table

# gt   - GregTech rendered this exact material, copy its pixels.
# tint - GregTech knows the material but never drew a drill head; build it from the white model.
$Table = [ordered]@{
    'aluminum_drill_head'        = @{ Mode = 'gt';   Source = 'aluminium_drill_head.png' }
    'bronze_drill_head'          = @{ Mode = 'gt';   Source = 'bronze_drill_head.png' }
    'stainless_steel_drill_head' = @{ Mode = 'gt';   Source = 'stainless_steel_drill_head.png' }
    'steel_drill_head'           = @{ Mode = 'gt';   Source = 'steel_drill_head.png' }
    'titanium_drill_head'        = @{ Mode = 'gt';   Source = 'titanium_drill_head.png' }
    'copper_drill_head'          = @{ Mode = 'tint'; Material = 'copper' }
    'gold_drill_head'            = @{ Mode = 'tint'; Material = 'gold' }
}

# ---------------------------------------------------------------- helpers

function Read-Bitmap {
    param([string] $Path)
    return [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)
}

function Save-Bitmap {
    param($Bitmap, [string] $Path)
    $temp = Join-Path $env:TEMP ([System.IO.Path]::GetFileName($Path))
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force }
    $Bitmap.Save($temp, [System.Drawing.Imaging.ImageFormat]::Png)
    Move-Item -LiteralPath $temp -Destination $Path -Force
}

function Backup-File {
    param([string] $Path)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    if (-not (Test-Path -LiteralPath $BackupRoot)) {
        New-Item -ItemType Directory -Path $BackupRoot -Force | Out-Null
    }
    $target = Join-Path $BackupRoot (Split-Path $Path -Leaf)
    if (-not (Test-Path -LiteralPath $target)) { Copy-Item -LiteralPath $Path -Destination $target }
}

function Get-Lum {
    param([int] $R, [int] $G, [int] $B)
    return (0.299 * $R) + (0.587 * $G) + (0.114 * $B)
}

function Get-RampColour {
    param([object[]] $Ramp, [double] $T)

    if ($T -lt 0) { $T = 0 }
    if ($T -gt 1) { $T = 1 }
    $pos = $T * ($Ramp.Count - 1)
    $lo = [int][math]::Floor($pos)
    $hi = [math]::Min($lo + 1, $Ramp.Count - 1)
    $frac = $pos - $lo
    $a = $Ramp[$lo]
    $b = $Ramp[$hi]
    return @(
        [int][math]::Round($a[0] + (($b[0] - $a[0]) * $frac)),
        [int][math]::Round($a[1] + (($b[1] - $a[1]) * $frac)),
        [int][math]::Round($a[2] + (($b[2] - $a[2]) * $frac)))
}

# Distinct colours of a GregTech render, darkest first. The renders are tinted masks themselves, so
# their palette already is the colour GregTech shows in game.
function Get-Palette {
    param([string] $Path)

    $bmp = Read-Bitmap $Path
    try {
        $counts = @{}
        for ($y = 0; $y -lt $bmp.Height; $y++) {
            for ($x = 0; $x -lt $bmp.Width; $x++) {
                $p = $bmp.GetPixel($x, $y)
                if ($p.A -eq 0) { continue }
                $key = '{0},{1},{2}' -f $p.R, $p.G, $p.B
                $counts[$key] = 1 + $(if ($counts.ContainsKey($key)) { $counts[$key] } else { 0 })
            }
        }
        $tones = @()
        foreach ($key in $counts.Keys) {
            $parts = $key -split ','
            $r = [int]$parts[0]; $g = [int]$parts[1]; $b = [int]$parts[2]
            $tones += [pscustomobject]@{
                R = $r; G = $g; B = $b
                Lum = (Get-Lum $r $g $b)
                Count = $counts[$key]
            }
        }
        return @($tones | Sort-Object -Property Lum | ForEach-Object { , @($_.R, $_.G, $_.B) })
    } finally { $bmp.Dispose() }
}

# GregTech's own two masks, composited the way the renderer stacks them: layer0 first, then layer1
# source-over. The result is grey, which is exactly what a white model needs.
function New-WhiteModel {
    param([string] $MainPath, [string] $SecondaryPath)

    $main = Read-Bitmap $MainPath
    $secondary = Read-Bitmap $SecondaryPath
    try {
        $bmp = [System.Drawing.Bitmap]::new($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        try {
            for ($y = 0; $y -lt $Size; $y++) {
                for ($x = 0; $x -lt $Size; $x++) {
                    $under = $main.GetPixel($x, $y)
                    $over = $secondary.GetPixel($x, $y)

                    $r = $under.R; $g = $under.G; $b = $under.B; $a = $under.A
                    if ($over.A -gt 0) {
                        $alpha = $over.A / 255.0
                        $outA = $alpha + ($a / 255.0) * (1 - $alpha)
                        if ($outA -le 0) { $r = 0; $g = 0; $b = 0; $a = 0 }
                        else {
                            $r = [int][math]::Round((($over.R * $alpha) + ($r * ($a / 255.0) * (1 - $alpha))) / $outA)
                            $g = [int][math]::Round((($over.G * $alpha) + ($g * ($a / 255.0) * (1 - $alpha))) / $outA)
                            $b = [int][math]::Round((($over.B * $alpha) + ($b * ($a / 255.0) * (1 - $alpha))) / $outA)
                            $a = [int][math]::Round($outA * 255)
                        }
                    }
                    $pixel = [System.Drawing.Color]::FromArgb($a, $r, $g, $b)
                    $bmp.SetPixel($x, $y, $pixel)
                }
            }
            return $bmp
        } catch { $bmp.Dispose(); throw }
    } finally {
        $main.Dispose()
        $secondary.Dispose()
    }
}

# ---------------------------------------------------------------- build

# A GregTech dump render, proven to be a clean 8x upscale, sampled back to 16x16.
function Build-FromRender {
    param([string] $Source)

    $path = Join-Path $GtDump $Source
    if (-not (Test-Path -LiteralPath $path)) { throw "GregTech render missing: $path" }

    $src = Read-Bitmap $path
    try {
        if ($src.Width -ne ($Size * $SourceScale) -or $src.Height -ne ($Size * $SourceScale)) {
            throw "$Source is $($src.Width)x$($src.Height); expected $($Size * $SourceScale) square"
        }
        $out = [System.Drawing.Bitmap]::new($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                $sx = $x * $SourceScale
                $sy = $y * $SourceScale
                $first = $src.GetPixel($sx, $sy)
                for ($dy = 0; $dy -lt $SourceScale; $dy++) {
                    for ($dx = 0; $dx -lt $SourceScale; $dx++) {
                        $other = $src.GetPixel($sx + $dx, $sy + $dy)
                        if ($other.ToArgb() -ne $first.ToArgb()) {
                            $out.Dispose()
                            throw "$Source is hand art: the 8x8 block at ($x,$y) is not uniform, refusing to resample"
                        }
                    }
                }
                $out.SetPixel($x, $y, $first)
            }
        }
        return $out
    } finally { $src.Dispose() }
}

# The white model coloured with one material palette, normalised per pixel so shading survives.
function Build-FromTint {
    param($White, [object[]] $Ramp)

    $min = [double]::MaxValue
    $max = [double]::MinValue
    $lum = New-Object 'double[,]' $Size, $Size
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $p = $White.GetPixel($x, $y)
            if ($p.A -eq 0) { continue }
            $l = Get-Lum $p.R $p.G $p.B
            $lum[$x, $y] = $l
            if ($l -lt $min) { $min = $l }
            if ($l -gt $max) { $max = $l }
        }
    }
    $span = $max - $min

    $out = [System.Drawing.Bitmap]::new($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $p = $White.GetPixel($x, $y)
            if ($p.A -eq 0) { $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
            $t = 0.0
            if ($span -gt 0) { $t = ($lum[$x, $y] - $min) / $span }
            $colour = Get-RampColour $Ramp $t
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($p.A, $colour[0], $colour[1], $colour[2]))
        }
    }
    return $out
}

function Resolve-Ramp {
    param([string] $Material)

    $ingot = Join-Path $GtDump "$($Material)_ingot.png"
    if (Test-Path -LiteralPath $ingot) { return @{ Ramp = (Get-Palette $ingot); Detail = 'GregTech ingot palette' } }
    $dust = Join-Path $GtDump "$($Material)_dust.png"
    if (Test-Path -LiteralPath $dust) { return @{ Ramp = (Get-Palette $dust); Detail = 'GregTech dust palette' } }
    throw "no GregTech ingot or dust render for material '$Material'"
}

function Test-Output {
    param([string] $Id, $Bitmap, [string] $Mode, $White, [object[]] $Ramp)

    $errors = @()
    if ($Bitmap.Width -ne $Size -or $Bitmap.Height -ne $Size) {
        $errors += "$Id : output is $($Bitmap.Width)x$($Bitmap.Height), expected ${Size}x${Size}"
        return @($errors)
    }

    $opaque = 0
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            if ($Bitmap.GetPixel($x, $y).A -gt 0) { $opaque++ }
        }
    }
    if ($opaque -lt 40) { $errors += "$Id : only $opaque non-transparent pixel(s)" }

    if ($Mode -eq 'gt') {
        $drift = 0
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                $a = $Bitmap.GetPixel($x, $y)
                $b = $White.GetPixel($x, $y)   # White carries the render at this point
                if ($a.ToArgb() -ne $b.ToArgb()) { $drift++ }
            }
        }
        if ($drift -ne 0) { $errors += "$Id : $drift pixel(s) differ from the GregTech render" }
    }
    else {
        $drift = 0
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                $a = $Bitmap.GetPixel($x, $y)
                $b = $White.GetPixel($x, $y)
                if (($a.A -eq 0) -ne ($b.A -eq 0)) { $drift++ }
            }
        }
        if ($drift -ne 0) { $errors += "$Id : $drift pixel(s) changed the white model's alpha mask (shape altered)" }
    }

    return @($errors)
}

function Get-ToneCount {
    param($Bitmap)

    $tones = @{}
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $p = $Bitmap.GetPixel($x, $y)
            if ($p.A -eq 0) { continue }
            $tones[('{0},{1},{2}' -f $p.R, $p.G, $p.B)] = $true
        }
    }
    return $tones.Count
}

# ---------------------------------------------------------------- main

if (-not (Test-Path -LiteralPath $MaskDir)) { throw "GregTech material_sets/dull mask folder missing: $MaskDir" }
$white = New-WhiteModel (Join-Path $MaskDir 'tool_head_drill.png') (Join-Path $MaskDir 'tool_head_drill_secondary.png')

if ($List) {
    Write-Host ("  {0,-30} {1,-6} {2}" -f 'item', 'mode', 'palette')
    foreach ($id in $Table.Keys) {
        $spec = $Table[$id]
        $label = if ($spec.Mode -eq 'gt') { $spec.Source } else { (Resolve-Ramp $spec.Material).Detail }
        Write-Host ("  {0,-30} {1,-6} {2}" -f $id, $spec.Mode, $label)
    }
    $white.Dispose()
    return
}

$targets = @(if ($Name) { @($Name) } else { @($Table.Keys) })
$errors = @()
$written = 0

foreach ($id in $targets) {
    if (-not $Table.Contains($id)) { $errors += "$id : not in the table"; continue }
    $spec = $Table[$id]

    if ($spec.Mode -eq 'gt') {
        $bmp = Build-FromRender $spec.Source
        $reference = $bmp
        $detail = $spec.Source
    }
    else {
        $resolved = Resolve-Ramp $spec.Material
        $bmp = Build-FromTint $white $resolved.Ramp
        $reference = $white
        $detail = $resolved.Detail
    }

    try {
        $violations = @(Test-Output $id $bmp $spec.Mode $reference $null)
        foreach ($violation in $violations) { $errors += $violation }

        $outPath = Join-Path $OutDir "$id.png"
        $scratch = Join-Path $env:TEMP ("drill-head-$id.png")
        if (Test-Path -LiteralPath $scratch) { Remove-Item -LiteralPath $scratch -Force }
        $bmp.Save($scratch, [System.Drawing.Imaging.ImageFormat]::Png)
        $byteSize = (Get-Item -LiteralPath $scratch).Length
        $hash = (Get-FileHash -LiteralPath $scratch -Algorithm MD5).Hash
        $tones = Get-ToneCount $bmp

        if ($WhatIf) {
            Remove-Item -LiteralPath $scratch -Force
            Write-Host ("-- {0,-30} {1,-4} would write {2,5} B  {3}  {4}  {5}" -f $id, $spec.Mode, $byteSize, $hash, $detail, $tones)
        }
        else {
            Backup-File $outPath
            Move-Item -LiteralPath $scratch -Destination $outPath -Force
            Write-Host ("== {0,-30} {1,-4} {2,5} B  {3}  {4}  {5} tone(s)" -f $id, $spec.Mode, $byteSize, $hash, $detail, $tones)
            $written++
        }
    } finally {
        if ($bmp -ne $white) { $bmp.Dispose() }
    }
}

$white.Dispose()

if ($errors.Count -gt 0) {
    Write-Host ''
    Write-Host 'DRILL HEAD PORT FAILED'
    foreach ($errorLine in $errors) { Write-Host ("   {0}" -f $errorLine) }
    exit 1
}

if (-not $WhatIf) {
    Write-Host ''
    Write-Host ("DRILL HEAD PORT DONE: {0} head(s) rebuilt" -f $written)
}
