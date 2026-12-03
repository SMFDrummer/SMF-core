<#
.SYNOPSIS
    Ports GregTech's bolt art onto Modern Industrialization's `*_bolt` items.

.DESCRIPTION
    GregTech draws a bolt as three stacked layers over one grey mask:

        models/item/material_sets/dull/bolt.json
            layer0  item/material_sets/dull/bolt            tintindex 0 = material primary
            layer1  item/material_sets/dull/bolt_secondary  tintindex 1 = material secondary
            layer2  item/material_sets/dull/bolt_overlay    tintindex 2 = none (white)

    Two ways in, resolved per item:

      gt    GregTech's resource dump has `<material>_bolt.png` at 128x128. When it is a clean
            8x nearest-neighbour blow-up it is the exact in-game composite - all three layers
            already baked in - so we prove that and sample it back down to 16x16.

      tint  No bolt exists for that material. Build the white model (the three masks composited
            untinted), then colour it with the palette of GregTech's own ingot, falling back to
            its dust, and finally to the material's two declared colours.
            GregTech ingots and dusts are tinted masks themselves, so a render's palette already
            IS the colour GregTech shows in game.

    Modern Industrialization's bolt item model is a plain single-layer `minecraft:item/generated`,
    so replacing the texture is the whole job - no model to touch.

.PARAMETER Name
    One or more Modern Industrialization item ids (without the namespace) to rebuild.

.PARAMETER WhatIf
    Report what would be written, write nothing.

.PARAMETER List
    Print the table with each item's resolved source and exit.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-bolts.ps1
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-bolts.ps1 -Name tin_bolt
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
$BackupRoot = Join-Path $env:TEMP 'bolts-before/pack/modern_industrialization/textures/item'

$Refreshed = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$GtItem = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/item'
$MaterialDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials'

# Spelling-only divergences (MI is American, GregTech is British/IUPAC) live in one shared table.
. (Join-Path $PSScriptRoot 'material-alias.ps1')

# MI item id -> GregTech material id. aluminum resolves through the alias table.
$Table = [ordered]@{
    'aluminum_bolt'        = @{ Material = 'aluminum' }
    'bronze_bolt'          = @{ Material = 'bronze' }
    'copper_bolt'          = @{ Material = 'copper' }
    'gold_bolt'            = @{ Material = 'gold' }
    'invar_bolt'           = @{ Material = 'invar' }
    'iron_bolt'            = @{ Material = 'iron' }
    'stainless_steel_bolt' = @{ Material = 'stainless_steel' }
    'steel_bolt'           = @{ Material = 'steel' }
    'tin_bolt'             = @{ Material = 'tin' }
    'titanium_bolt'        = @{ Material = 'titanium' }
}

# ---------------------------------------------------------------- helpers

function Read-Bitmap {
    param([string] $Path)
    return [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)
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
        [int][math]::Round($a[0] + ($b[0] - $a[0]) * $frac),
        [int][math]::Round($a[1] + ($b[1] - $a[1]) * $frac),
        [int][math]::Round($a[2] + ($b[2] - $a[2]) * $frac))
}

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

function New-WhiteModel {
    param([string] $MaskDir, [string] $Prefix)

    $files = @(
        (Join-Path $MaskDir "$Prefix.png"),
        (Join-Path $MaskDir "${Prefix}_secondary.png"),
        (Join-Path $MaskDir "${Prefix}_overlay.png"))

    $maps = @()
    foreach ($f in $files) {
        if (-not (Test-Path -LiteralPath $f)) { throw "missing GregTech mask: $f" }
        $maps += Read-Bitmap $f
    }

    $out = [System.Drawing.Bitmap]::new(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $colour = @(0, 0, 0)
            $alpha = 0.0
            foreach ($m in $maps) {
                $p = $m.GetPixel($x, $y)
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

function Get-Palette {
    param($Bitmap)
    $seen = @{}
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $p = $Bitmap.GetPixel($x, $y)
            if ($p.A -lt 16) { continue }
            $seen['{0},{1},{2}' -f $p.R, $p.G, $p.B] = @($p.R, $p.G, $p.B)
        }
    }
    $list = @()
    foreach ($k in $seen.Keys) {
        $c = $seen[$k]
        $list += [pscustomobject]@{ R = $c[0]; G = $c[1]; B = $c[2]; Lum = (Get-Lum $c[0] $c[1] $c[2]) }
    }
    return , @($list | Sort-Object Lum | ForEach-Object { , @($_.R, $_.G, $_.B) })
}

function Test-CleanUpscale {
    param([string] $Path)
    $b = Read-Bitmap $Path
    if ($b.Width -ne 128 -or $b.Height -ne 128) {
        $w = $b.Width; $h = $b.Height; $b.Dispose(); return "size ${w}x${h}"
    }
    $bad = 0
    for ($by = 0; $by -lt 16; $by++) {
        for ($bx = 0; $bx -lt 16; $bx++) {
            $reference = $b.GetPixel($bx * 8, $by * 8).ToArgb()
            for ($dy = 0; $dy -lt 8; $dy++) {
                for ($dx = 0; $dx -lt 8; $dx++) {
                    if ($b.GetPixel($bx * 8 + $dx, $by * 8 + $dy).ToArgb() -ne $reference) { $bad++ }
                }
            }
        }
    }
    $b.Dispose()
    return "$bad"
}

function Get-MaterialTable {
    $table = @{}
    $pattern = 'new Material\.Builder\(GTCEu\.id\("([a-z0-9_]+)"\)\)(?<body>[\s\S]*?)\.buildAndRegister\(\)'
    foreach ($file in Get-ChildItem $MaterialDir -File -Filter '*.java') {
        $text = [System.IO.File]::ReadAllText($file.FullName)
        foreach ($m in [regex]::Matches($text, $pattern)) {
            $id = $m.Groups[1].Value
            if ($table.ContainsKey($id)) { continue }
            $body = $m.Groups['body'].Value
            $primary = $null
            $pm = [regex]::Match($body, '\.color\(0x([0-9a-fA-F]{6,8})')
            if ($pm.Success) { $primary = ConvertTo-GtColour $pm.Groups[1].Value }
            $secondary = $null
            $sm = [regex]::Match($body, '\.secondaryColor\(0x([0-9a-fA-F]{6,8})')
            if ($sm.Success) { $secondary = ConvertTo-GtColour $sm.Groups[1].Value }
            $table[$id] = @{ Primary = $primary; Secondary = $secondary }
        }
    }
    return $table
}

# ---------------------------------------------------------------- sources

function Resolve-BoltSource {
    param([string] $Material, $Materials)

    $bolt = Join-Path $Refreshed "$($Material)_bolt.png"
    if (Test-Path -LiteralPath $bolt) {
        $check = Test-CleanUpscale $bolt
        if ($check -eq '0') { return @{ Mode = 'gt'; Path = $bolt; Detail = 'GregTech bolt render' } }
        Write-Host ("   note: $Material bolt render is not a clean 8x upscale ($check), falling back to tinting")
    }

    foreach ($kind in @('ingot', 'dust')) {
        $candidate = Join-Path $Refreshed "$($Material)_$kind.png"
        if (-not (Test-Path -LiteralPath $candidate)) { continue }
        $check = Test-CleanUpscale $candidate
        if ($check -ne '0') { continue }
        return @{ Mode = 'tint'; Palette = $candidate; Detail = "GregTech $kind palette" }
    }

    $entry = $Materials[$Material]
    if ($entry -and $entry.Primary) {
        return @{ Mode = 'tint'; Material = $Material; Detail = 'material colours' }
    }

    throw "no GregTech bolt, ingot, dust or colour for material '$Material'"
}

# ---------------------------------------------------------------- build

function Build-FromRender {
    param([string] $Path)
    $src = Read-Bitmap $Path
    $out = [System.Drawing.Bitmap]::new(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) { $out.SetPixel($x, $y, $src.GetPixel($x * 8, $y * 8)) }
    }
    $src.Dispose()
    return $out
}

function Build-Tinted {
    param($Spec, $Materials)

    $white = New-WhiteModel (Join-Path $GtItem 'material_sets/dull') 'bolt'

    if ($Spec.ContainsKey('Palette')) {
        $src = Read-Bitmap $Spec.Palette
        $palette = Get-Palette $src
        $src.Dispose()
    }
    else {
        $entry = $Materials[$Spec.Material]
        $dark = if ($entry.Secondary) { $entry.Secondary } else { $entry.Primary }
        $light = $entry.Primary
        $darkRgb = @([Convert]::ToInt32($dark.Substring(0, 2), 16), [Convert]::ToInt32($dark.Substring(2, 2), 16), [Convert]::ToInt32($dark.Substring(4, 2), 16))
        $lightRgb = @([Convert]::ToInt32($light.Substring(0, 2), 16), [Convert]::ToInt32($light.Substring(2, 2), 16), [Convert]::ToInt32($light.Substring(4, 2), 16))
        $palette = @()
        $steps = 8
        for ($i = 0; $i -lt $steps; $i++) {
            $t = $i / ($steps - 1.0)
            $palette += , @(
                [int][math]::Round($darkRgb[0] + ($lightRgb[0] - $darkRgb[0]) * $t),
                [int][math]::Round($darkRgb[1] + ($lightRgb[1] - $darkRgb[1]) * $t),
                [int][math]::Round($darkRgb[2] + ($lightRgb[2] - $darkRgb[2]) * $t))
        }
    }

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
        return @("$Id : expected 16x16, got $($Bitmap.Width)x$($Bitmap.Height)")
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
    # A bolt is a 32-pixel sprite (hex head plus shaft); anything well under that means the
    # shape, not the colour, went wrong.
    if ($opaque -lt 28) { $errors += "$Id : only $opaque opaque pixel(s); the bolt shape looks wrong" }
    if ($tones.Count -lt 4) { $errors += "$Id : only $($tones.Count) colour(s); the shading collapsed" }

    if ($Spec.Mode -eq 'gt') {
        $src = Read-Bitmap $Spec.Path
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
        $white = New-WhiteModel (Join-Path $GtItem 'material_sets/dull') 'bolt'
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

$materials = Get-MaterialTable

if ($List) {
    foreach ($id in $Table.Keys) {
        $material = Get-MaterialKey $materials $Table[$id].Material
        $spec = Resolve-BoltSource $material $materials
        Write-Host ("  {0,-22} {1,-6} {2,-14} {3}" -f $id, $material, $spec.Mode, $spec.Detail)
    }
    return
}

$targets = @(if ($PSBoundParameters.ContainsKey('Name') -and @($Name).Count -gt 0) { @($Name) }
             else { @($Table.Keys) })

if (-not (Test-Path -LiteralPath $MiItemDir)) { throw "pack item folder missing: $MiItemDir" }

$written = 0
$failures = 0
$modes = @{}

foreach ($id in $targets) {
    if (-not $Table.Contains($id)) { throw "not in the table: $id (run -List)" }
    $outPath = Join-Path $MiItemDir "$id.png"

    try {
        $key = Get-MaterialKey $materials $Table[$id].Material
        if (-not $key) { throw "no GregTech material for '$($Table[$id].Material)'" }
        $spec = Resolve-BoltSource $key $materials

        $bitmap =
            if ($spec.Mode -eq 'gt') { Build-FromRender $spec.Path }
            else { Build-Tinted $spec $materials }

        $errors = @(Test-Output $bitmap $id $spec)
        if ($errors.Count -gt 0) {
            $bitmap.Dispose()
            foreach ($e in $errors) { Write-Host "   FAIL $e" -ForegroundColor Red }
            $failures++
            continue
        }

        $scratch = Join-Path $env:TEMP ("bolt-$id.png")
        if (Test-Path -LiteralPath $scratch) { Remove-Item -LiteralPath $scratch -Force }
        $bitmap.Save($scratch, [System.Drawing.Imaging.ImageFormat]::Png)
        $size = (Get-Item -LiteralPath $scratch).Length
        $md5 = (Get-FileHash -LiteralPath $scratch -Algorithm MD5).Hash

        if (-not $WhatIf) {
            Backup-File $outPath
            Move-Item -LiteralPath $scratch -Destination $outPath -Force
        }
        else { Remove-Item -LiteralPath $scratch -Force }

        $tones = @{}
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $p = $bitmap.GetPixel($x, $y)
                if ($p.A -eq 0) { continue }
                $tones['{0},{1},{2}' -f $p.R, $p.G, $p.B] = 1
            }
        }
        $bitmap.Dispose()

        $modes[$spec.Mode] = 1 + $(if ($modes.ContainsKey($spec.Mode)) { $modes[$spec.Mode] } else { 0 })
        Write-Host ("== {0,-22} {1,-12} {2,-5} {3,4} B  {4}  {5} tone(s)" -f $id, $key, $spec.Mode, $size, $md5, $tones.Count)
        $written++
    }
    catch {
        Write-Host "   FAIL $id : $($_.Exception.Message)" -ForegroundColor Red
        $failures++
    }
}

Write-Host ''
if ($failures -gt 0) {
    Write-Host "BOLT PORT DONE with $failures failure(s); $written file(s) written" -ForegroundColor Red
    exit 1
}
$summary = ($modes.Keys | Sort-Object | ForEach-Object { "$($modes[$_]) $_" }) -join ', '
Write-Host ("BOLT PORT DONE: {0} bolt(s) ported ({1})" -f $written, $summary)
