<#
.SYNOPSIS
    Ports GregTech's turbine blade art onto Modern Industrialization's `*_blade` items.

.DESCRIPTION
    GregTech draws a turbine blade as three stacked layers over one grey mask:

        models/item/material_sets/dull/turbine_blade.json
            layer0  item/material_sets/dull/turbine_blade            tintindex 0 = material primary
            layer1  item/material_sets/dull/turbine_blade_secondary  tintindex 1 = material secondary
            layer2  item/material_sets/dull/turbine_blade_overlay    tintindex 2 = none (white)

    Two ways in, picked per item by the table below:

      gt     Take the 128x128 render GT's resource dump ships in
             (`.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/<material>_turbine_blade.png`),
             prove it is a clean 8x nearest-neighbour blow-up, and sample it back down to 16x16.
             That is the exact in-game composite - all three layers already baked in.

      ingot  GregTech has no blade for that material (copper, tin), so build the white model:
             composite the three masks untinted, then map the resulting grey ramp onto the
             palette of the matching ingot. Shape comes from GregTech, colour comes from the ingot.

    Modern Industrialization's blade item model is a plain single-layer
    `minecraft:item/generated`, so replacing the texture is the whole job - no model to touch.

.PARAMETER Name
    One or more Modern Industrialization item ids (without the namespace) to rebuild.

.PARAMETER WhatIf
    Print what would be written, write nothing.

.PARAMETER List
    Print the table and exit.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-blades.ps1
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-blades.ps1 -Name copper_blade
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
$MiItemDir = Join-Path $PackRoot 'assets/modern_industrialization/textures/item'
$BackupRoot = Join-Path $env:TEMP 'blades-before/pack/modern_industrialization/textures/item'

$Refreshed = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$GtItem = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/item'
$Vanilla = Join-Path $PSScriptRoot '_vanilla'

# ---------------------------------------------------------------- table

$Table = [ordered]@{
    'aluminum_blade'        = @{ Mode = 'gt';    Source = 'aluminium_turbine_blade.png' }
    'bronze_blade'          = @{ Mode = 'gt';    Source = 'bronze_turbine_blade.png' }
    'stainless_steel_blade' = @{ Mode = 'gt';    Source = 'stainless_steel_turbine_blade.png' }
    'titanium_blade'        = @{ Mode = 'gt';    Source = 'titanium_turbine_blade.png' }
    'copper_blade'          = @{ Mode = 'ingot'; Ingot = 'minecraft:copper_ingot' }
    'tin_blade'             = @{ Mode = 'ingot'; Ingot = 'gtceu:tin_ingot' }
}

# GregTech's tin: ElementMaterials.java  .color(0xfafeff).secondaryColor(0x4e676c)
$TinPrimary = @(250, 254, 255)
$TinSecondary = @(78, 103, 108)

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
    $leaf = Split-Path $Path -Leaf
    if (-not (Test-Path -LiteralPath $BackupRoot)) {
        New-Item -ItemType Directory -Path $BackupRoot -Force | Out-Null
    }
    $target = Join-Path $BackupRoot $leaf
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
        [int][math]::Round($a[0] + ($b[0] - $a[0]) * $frac),
        [int][math]::Round($a[1] + ($b[1] - $a[1]) * $frac),
        [int][math]::Round($a[2] + ($b[2] - $a[2]) * $frac))
}

# Straight-alpha source-over of one layer onto a destination colour.
function Add-Layer {
    param([object[]] $Dst, [double] $DstA, [int] $R, [int] $G, [int] $B, [double] $SrcA)
    if ($SrcA -le 0) { return @($Dst[0], $Dst[1], $Dst[2], $DstA) }
    $outA = $SrcA + $DstA * (1 - $SrcA)
    if ($outA -le 0) { return @(0, 0, 0, 0.0) }
    $r = ($R * $SrcA + $Dst[0] * $DstA * (1 - $SrcA)) / $outA
    $g = ($G * $SrcA + $Dst[1] * $DstA * (1 - $SrcA)) / $outA
    $b = ($B * $SrcA + $Dst[2] * $DstA * (1 - $SrcA)) / $outA
    return @([int][math]::Round($r), [int][math]::Round($g), [int][math]::Round($b), $outA)
}

# The three GregTech masks, composited untinted: GregTech's shape, GregTech's shading, no colour.
function New-WhiteModel {
    param([string] $MaskDir, [string] $Prefix)

    $layers = @(
        @{ File = Join-Path $MaskDir "$Prefix.png";           Alpha = 1.0 }
        @{ File = Join-Path $MaskDir "${Prefix}_secondary.png"; Alpha = 1.0 }
        @{ File = Join-Path $MaskDir "${Prefix}_overlay.png";   Alpha = 1.0 }
    )
    foreach ($layer in $layers) {
        if (-not (Test-Path -LiteralPath $layer.File)) {
            throw "missing GregTech mask: $($layer.File)"
        }
    }

    $maps = @()
    foreach ($layer in $layers) { $maps += Read-Bitmap $layer.File }

    $out = [System.Drawing.Bitmap]::new(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $colour = @(0, 0, 0)
            $alpha = 0.0
            for ($i = 0; $i -lt $maps.Count; $i++) {
                $p = $maps[$i].GetPixel($x, $y)
                $colour = Add-Layer $colour $alpha $p.R $p.G $p.B ($p.A / 255.0)
                $alpha = $colour[3]
            }
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(
                [int][math]::Round($alpha * 255), $colour[0], $colour[1], $colour[2]))
        }
    }
    foreach ($m in $maps) { $m.Dispose() }
    return $out
}

# Distinct opaque colours of a bitmap, ordered by luminance.
function Get-Palette {
    param($Bitmap)
    $seen = @{}
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $p = $Bitmap.GetPixel($x, $y)
            if ($p.A -lt 16) { continue }
            $key = '{0},{1},{2}' -f $p.R, $p.G, $p.B
            $seen[$key] = @($p.R, $p.G, $p.B)
        }
    }
    $list = @()
    foreach ($k in $seen.Keys) {
        $c = $seen[$k]
        $list += [pscustomobject]@{ R = $c[0]; G = $c[1]; B = $c[2]; Lum = (Get-Lum $c[0] $c[1] $c[2]) }
    }
    return @($list | Sort-Object Lum)
}

function Get-IngotPalette {
    param([string] $Ingot)

    if ($Ingot -eq 'minecraft:copper_ingot') {
        $path = Join-Path $Vanilla 'copper_ingot.png'
        if (-not (Test-Path -LiteralPath $path)) { throw "missing vanilla texture: $path" }
        $bmp = Read-Bitmap $path
        $palette = Get-Palette $bmp
        $bmp.Dispose()
        return , @($palette | ForEach-Object { , @($_.R, $_.G, $_.B) })
    }

    if ($Ingot -eq 'gtceu:tin_ingot') {
        # GregTech tints one grey ingot mask with these two colours, so the palette is the ramp
        # between them - exactly what the tin ingot looks like in game.
        $ramp = @()
        $steps = 8
        for ($i = 0; $i -lt $steps; $i++) {
            $t = $i / ($steps - 1.0)
            $ramp += , @(
                [int][math]::Round($TinSecondary[0] + ($TinPrimary[0] - $TinSecondary[0]) * $t),
                [int][math]::Round($TinSecondary[1] + ($TinPrimary[1] - $TinSecondary[1]) * $t),
                [int][math]::Round($TinSecondary[2] + ($TinPrimary[2] - $TinSecondary[2]) * $t))
        }
        return , $ramp
    }

    throw "unknown ingot palette: $Ingot"
}

# ---------------------------------------------------------------- build

function Build-GtBlade {
    param([string] $SourcePath)

    if (-not (Test-Path -LiteralPath $SourcePath)) { throw "missing source: $SourcePath" }
    $src = Read-Bitmap $SourcePath
    if ($src.Width -ne 128 -or $src.Height -ne 128) {
        $w = $src.Width; $h = $src.Height; $src.Dispose()
        throw "expected a 128x128 render, got ${w}x${h}: $SourcePath"
    }

    $bad = 0
    for ($by = 0; $by -lt 16; $by++) {
        for ($bx = 0; $bx -lt 16; $bx++) {
            $reference = $src.GetPixel($bx * 8, $by * 8).ToArgb()
            for ($dy = 0; $dy -lt 8; $dy++) {
                for ($dx = 0; $dx -lt 8; $dx++) {
                    if ($src.GetPixel($bx * 8 + $dx, $by * 8 + $dy).ToArgb() -ne $reference) { $bad++ }
                }
            }
        }
    }
    if ($bad -ne 0) {
        $src.Dispose()
        throw "$SourcePath is hand art ($bad non-uniform pixel(s) inside its 8x8 blocks), not a clean 8x upscale; refusing to resample it"
    }

    $out = [System.Drawing.Bitmap]::new(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $out.SetPixel($x, $y, $src.GetPixel($x * 8, $y * 8))
        }
    }
    $src.Dispose()
    return $out
}

function Build-IngotBlade {
    param([string] $Ingot)

    $maskDir = Join-Path $GtItem 'material_sets/dull'
    $white = New-WhiteModel $maskDir 'turbine_blade'
    $palette = Get-IngotPalette $Ingot

    # The white model's own luminance span, so the palette stretches across the shape instead of
    # being clipped by whatever the darkest/brightest mask pixel happens to be.
    $minLum = [double]::MaxValue
    $maxLum = [double]::MinValue
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $p = $white.GetPixel($x, $y)
            if ($p.A -eq 0) { continue }
            $lum = Get-Lum $p.R $p.G $p.B
            if ($lum -lt $minLum) { $minLum = $lum }
            if ($lum -gt $maxLum) { $maxLum = $lum }
        }
    }

    $out = [System.Drawing.Bitmap]::new(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $p = $white.GetPixel($x, $y)
            if ($p.A -eq 0) { $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
            $t = 0.0
            if ($maxLum -gt $minLum) { $t = ((Get-Lum $p.R $p.G $p.B) - $minLum) / ($maxLum - $minLum) }
            $c = Get-RampColour $palette $t
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($p.A, $c[0], $c[1], $c[2]))
        }
    }
    $white.Dispose()
    return $out
}

function Test-Output {
    param($Bitmap, [string] $Id, $Spec)

    $errors = @()
    if ($Bitmap.Width -ne 16 -or $Bitmap.Height -ne 16) {
        $errors += "$Id : expected 16x16, got $($Bitmap.Width)x$($Bitmap.Height)"
        return $errors
    }

    $opaque = 0
    $tones = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $p = $Bitmap.GetPixel($x, $y)
            if ($p.A -eq 0) { continue }
            if ($p.A -eq 255) { $opaque++ }
            $tones['{0},{1},{2}' -f $p.R, $p.G, $p.B] = 1
        }
    }
    if ($opaque -lt 100) { $errors += "$Id : only $opaque fully opaque pixel(s); the blade shape looks wrong" }
    if ($tones.Count -lt 6) { $errors += "$Id : only $($tones.Count) colour(s); the shading collapsed" }

    if ($Spec.Mode -eq 'gt') {
        # every output pixel must be a literal copy of its 8x8 block, so the alpha mask has to match
        $src = Read-Bitmap (Join-Path $Refreshed $Spec.Source)
        $drift = 0
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                if ($Bitmap.GetPixel($x, $y).ToArgb() -ne $src.GetPixel($x * 8, $y * 8).ToArgb()) { $drift++ }
            }
        }
        $src.Dispose()
        if ($drift -ne 0) { $errors += "$Id : $drift pixel(s) drifted from the 8x render" }
    }
    else {
        # shape must be GregTech's: identical alpha mask to the white model
        $white = New-WhiteModel (Join-Path $GtItem 'material_sets/dull') 'turbine_blade'
        $drift = 0
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                if ($Bitmap.GetPixel($x, $y).A -ne $white.GetPixel($x, $y).A) { $drift++ }
            }
        }
        $white.Dispose()
        if ($drift -ne 0) { $errors += "$Id : $drift pixel(s) changed the alpha mask (shape altered)" }
    }

    return @($errors)
}

# ---------------------------------------------------------------- main

if ($List) {
    foreach ($id in $Table.Keys) {
        $spec = $Table[$id]
        if ($spec.Mode -eq 'gt') { Write-Host ("  {0,-24} gt    {1}" -f $id, $spec.Source) }
        else                     { Write-Host ("  {0,-24} ingot {1}" -f $id, $spec.Ingot) }
    }
    return
}

$targets = @(if ($PSBoundParameters.ContainsKey('Name') -and @($Name).Count -gt 0) { @($Name) }
             else { @($Table.Keys) })

if (-not (Test-Path -LiteralPath $MiItemDir)) { throw "pack item folder missing: $MiItemDir" }

$written = 0
$failures = 0

foreach ($id in $targets) {
    if (-not $Table.Contains($id)) { throw "not in the table: $id (run -List)" }
    $spec = $Table[$id]
    $outPath = Join-Path $MiItemDir "$id.png"

    try {
        $bitmap =
            if ($spec.Mode -eq 'gt') { Build-GtBlade (Join-Path $Refreshed $spec.Source) }
            else { Build-IngotBlade $spec.Ingot }

        # @() keeps a single complaint from being unrolled into a bare string
        $errors = @(Test-Output $bitmap $id $spec)
        if ($errors.Count -gt 0) {
            $bitmap.Dispose()
            foreach ($e in $errors) { Write-Host "   FAIL $e" -ForegroundColor Red }
            $failures++
            continue
        }

        # Encode to a scratch file first so the reported size and hash describe what would be
        # written, not whatever is already sitting in the pack.
        $scratch = Join-Path $env:TEMP ("blade-$id.png")
        if (Test-Path -LiteralPath $scratch) { Remove-Item -LiteralPath $scratch -Force }
        $bitmap.Save($scratch, [System.Drawing.Imaging.ImageFormat]::Png)
        $size = (Get-Item -LiteralPath $scratch).Length
        $md5 = (Get-FileHash -LiteralPath $scratch -Algorithm MD5).Hash

        if (-not $WhatIf) {
            Backup-File $outPath
            Move-Item -LiteralPath $scratch -Destination $outPath -Force
        }
        else {
            Remove-Item -LiteralPath $scratch -Force
        }

        $tones = @{}
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $p = $bitmap.GetPixel($x, $y)
                if ($p.A -eq 0) { continue }
                $tones['{0},{1},{2}' -f $p.R, $p.G, $p.B] = 1
            }
        }
        $bitmap.Dispose()

        $mode = if ($spec.Mode -eq 'gt') { 'GT render' } else { $spec.Ingot }
        Write-Host ("== {0,-22} {1,-22} {2,4} B  {3}  {4} tone(s)" -f $id, $mode, $size, $md5, $tones.Count)
        $written++
    }
    catch {
        Write-Host "   FAIL $id : $($_.Exception.Message)" -ForegroundColor Red
        $failures++
    }
}

Write-Host ''
if ($failures -gt 0) {
    Write-Host "BLADE PORT DONE with $failures failure(s); $written file(s) written" -ForegroundColor Red
    exit 1
}
Write-Host ("BLADE PORT DONE: {0} blade(s) now carry GregTech's turbine blade art" -f $written)
