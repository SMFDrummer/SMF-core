#Requires -Version 5.1
<#
.SYNOPSIS
    Ports GregTech's gear art onto Modern Industrialization's `*_gear` items.

.DESCRIPTION
    GregTech draws a gear as three stacked layers over one grey mask:

        models/item/material_sets/<iconSet>/gear.json
            layer0  item/material_sets/<iconSet>/gear            tintindex 0 = material primary
            layer1  item/material_sets/<iconSet>/gear_secondary  tintindex 1 = material secondary
            layer2  item/material_sets/<iconSet>/gear_overlay    tintindex 2 = none (white)

    The icon set comes from the material (MaterialIconSet.java:13-36): `copper` is BRIGHT, `gold`
    is SHINY, `tin` is DULL, and a set without its own gear mask walks up to its parent.

    Two ways in, picked per item by the table below:

      gt    Take the 128x128 render the resource dump ships
            (`.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/<material>_gear.png`), prove it is
            a clean 8x nearest-neighbour blow-up, then sample it back down to 16x16. That is the
            exact in-game composite, all three layers already baked in.

      tint  GregTech ships no render for that material's gear (copper, gold, tin - their icon sets
            draw gear only from masks), so composite the three masks with the material's own tint
            pair, reproducing the tintindex maths rather than guessing a ramp.

    Modern Industrialization's gear item model is a plain single-layer `minecraft:item/generated`,
    so replacing the texture is the whole job - there is no model to touch.

.PARAMETER Name
    One or more Modern Industrialization item ids (without the namespace) to rebuild.

.PARAMETER WhatIf
    Print what would be written, write nothing.

.PARAMETER List
    Print the table and exit.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-gears.ps1 -List
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-gears.ps1
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-gears.ps1 -Name copper_gear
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

. (Join-Path $PSScriptRoot 'material-alias.ps1')

$RepoRoot   = Split-Path -Parent $PSScriptRoot
$PackRoot   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$PackItem   = Join-Path $PackRoot 'assets/modern_industrialization/textures/item'
$BackupRoot = Join-Path $env:TEMP 'gears-before/pack/modern_industrialization/textures/item'

$Refreshed  = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$GtItemDir  = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/item/material_sets'
$GtMatDir   = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials'

$Size = 16

# ---------------------------------------------------------------- table

$Table = [ordered]@{
    'aluminum_gear'        = @{ Mode = 'gt';   Source = 'aluminium_gear.png' }
    'bronze_gear'          = @{ Mode = 'gt';   Source = 'bronze_gear.png' }
    'invar_gear'           = @{ Mode = 'gt';   Source = 'invar_gear.png' }
    'iron_gear'            = @{ Mode = 'gt';   Source = 'iron_gear.png' }
    'stainless_steel_gear' = @{ Mode = 'gt';   Source = 'stainless_steel_gear.png' }
    'steel_gear'           = @{ Mode = 'gt';   Source = 'steel_gear.png' }
    'titanium_gear'        = @{ Mode = 'gt';   Source = 'titanium_gear.png' }
    # No 128x128 render exists for these three, so the masks are composited with their own tints.
    'copper_gear'          = @{ Mode = 'tint'; Material = 'copper' }
    'gold_gear'            = @{ Mode = 'tint'; Material = 'gold' }
    'tin_gear'             = @{ Mode = 'tint'; Material = 'tin' }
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

function Get-ToneCount {
    param($Bitmap)
    $seen = @{}
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $p = $Bitmap.GetPixel($x, $y)
            if ($p.A -lt 16) { continue }
            $seen[('{0},{1},{2}' -f $p.R, $p.G, $p.B)] = $true
        }
    }
    return $seen.Count
}

function Get-OpaqueCount {
    param($Bitmap)
    $n = 0
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            if ($Bitmap.GetPixel($x, $y).A -gt 0) { $n++ }
        }
    }
    return $n
}

# Straight-alpha source-over.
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

function Get-MaterialTable {
    $table = @{}
    foreach ($file in Get-ChildItem -LiteralPath $GtMatDir -Filter '*.java') {
        $text = [System.IO.File]::ReadAllText($file.FullName)
        foreach ($m in [regex]::Matches($text, 'new Material\.Builder\(GTCEu\.id\("([a-z0-9_]+)"\)\)(?<body>[\s\S]*?)\.buildAndRegister\(\)')) {
            $id = $m.Groups[1].Value
            $body = $m.Groups['body'].Value
            $primary = $null
            $secondary = $null
            $pm = [regex]::Match($body, '\.color\(0x([0-9a-fA-F]{6,8})\)')
            if ($pm.Success) { $primary = ConvertTo-GtColour $pm.Groups[1].Value }
            $sm = [regex]::Match($body, '\.secondaryColor\(0x([0-9a-fA-F]{6,8})\)')
            if ($sm.Success) { $secondary = ConvertTo-GtColour $sm.Groups[1].Value }
            $table[$id] = @{
                Primary   = $primary
                Secondary = $secondary
                IconSet   = Get-MaterialIconSet $body
            }
        }
    }
    return $table
}

function Hex-To-Rgb {
    param([string] $Hex)
    if (-not $Hex) { return $null }
    return @(
        [Convert]::ToInt32($Hex.Substring(0, 2), 16),
        [Convert]::ToInt32($Hex.Substring(2, 2), 16),
        [Convert]::ToInt32($Hex.Substring(4, 2), 16))
}

# ---------------------------------------------------------------- build

function Build-GtGear {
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

    $out = [System.Drawing.Bitmap]::new($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $out.SetPixel($x, $y, $src.GetPixel($x * 8, $y * 8))
        }
    }
    $src.Dispose()
    return $out
}

function Build-TintedGear {
    # Reproduces GregTech's tintindex maths: layer0 x primary, layer1 x secondary, layer2 as-is.
    param([string] $IconSet, [object[]] $Primary, [object[]] $Secondary)

    $resolved = Resolve-IconSet $IconSet 'gear.png' @($GtItemDir)
    if (-not $resolved) { throw "no gear mask anywhere in the '$IconSet' icon-set chain" }
    $dir = Join-Path $GtItemDir $resolved

    $specs = @(
        @{ File = Join-Path $dir 'gear.png';           Tint = $Primary }
        @{ File = Join-Path $dir 'gear_secondary.png'; Tint = $Secondary }
        @{ File = Join-Path $dir 'gear_overlay.png';   Tint = $null }
    )

    $maps = @()
    foreach ($spec in $specs) {
        if (Test-Path -LiteralPath $spec.File) { $maps += @{ Bitmap = (Read-Bitmap $spec.File); Tint = $spec.Tint } }
    }
    if ($maps.Count -eq 0) { throw "no gear mask anywhere in the '$IconSet' icon-set chain" }

    $out = [System.Drawing.Bitmap]::new($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $colour = @(0, 0, 0)
            $alpha = 0.0
            foreach ($entry in $maps) {
                $p = $entry.Bitmap.GetPixel($x, $y)
                if ($p.A -eq 0) { continue }
                $r = $p.R; $g = $p.G; $b = $p.B
                if ($entry.Tint) {
                    $r = [int][math]::Round($p.R * $entry.Tint[0] / 255.0)
                    $g = [int][math]::Round($p.G * $entry.Tint[1] / 255.0)
                    $b = [int][math]::Round($p.B * $entry.Tint[2] / 255.0)
                }
                $colour = Add-Layer $colour $alpha $r $g $b ($p.A / 255.0)
                $alpha = $colour[3]
            }
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(
                [int][math]::Round($alpha * 255), $colour[0], $colour[1], $colour[2]))
        }
    }
    foreach ($entry in $maps) { $entry.Bitmap.Dispose() }
    return @{ Bitmap = $out; IconSet = $resolved }
}

# ---------------------------------------------------------------- main

if ($List) {
    '{0,-24} {1,-6} {2}' -f 'item', 'mode', 'source'
    foreach ($id in $Table.Keys) {
        $spec = $Table[$id]
        $source = if ($spec.Mode -eq 'gt') { $spec.Source } else { "material $($spec.Material)" }
        '{0,-24} {1,-6} {2}' -f $id, $spec.Mode, $source
    }
    return
}

$targets = @()
if ($Name) { $targets = @($Name) } else { $targets = @($Table.Keys) }

$materials = $null
$written = 0
$errors = @()

foreach ($id in $targets) {
    if (-not $Table.Contains($id)) { $errors += "$id : not in the table"; continue }
    $spec = $Table[$id]
    $destination = Join-Path $PackItem ($id + '.png')

    if ($spec.Mode -eq 'gt') {
        $source = Join-Path $Refreshed $spec.Source
        $bmp = Build-GtGear $source
        $note = "sampled from $($spec.Source)"
    }
    else {
        if (-not $materials) { $materials = Get-MaterialTable }
        $key = Get-MaterialKey $materials $spec.Material
        if (-not $key) { $errors += "$id : GregTech has no material '$($spec.Material)'"; continue }
        $mat = $materials[$key]
        $primary = Hex-To-Rgb $mat.Primary
        if (-not $primary) { $errors += "$id : material '$key' carries no primary colour"; continue }
        $secondary = Hex-To-Rgb $mat.Secondary
        if (-not $secondary) { $secondary = $primary }
        $built = Build-TintedGear $mat.IconSet $primary $secondary
        $bmp = $built.Bitmap
        $note = "tinted through the $($built.IconSet) masks with #$($mat.Primary)/#$($mat.Secondary)"
    }

    $opaque = Get-OpaqueCount $bmp
    $tones = Get-ToneCount $bmp
    if ($bmp.Width -ne $Size -or $bmp.Height -ne $Size) { $errors += "$id : produced $($bmp.Width)x$($bmp.Height)" }
    if ($opaque -lt 60) { $errors += "$id : only $opaque opaque pixel(s)" }
    if ($tones -lt 4) { $errors += "$id : only $tones tone(s)" }

    if ($WhatIf) {
        '== {0} : {1} ({2} px, {3} tone(s))' -f $id, $note, $opaque, $tones
        $bmp.Dispose()
        continue
    }

    Backup-File $destination
    Save-Bitmap $bmp $destination
    $bmp.Dispose()

    $file = Get-Item -LiteralPath $destination
    $hash = (Get-FileHash -LiteralPath $destination -Algorithm MD5).Hash
    '  {0,-24} {1,4} B  {2}  {3} px, {4} tone(s)' -f $id, $file.Length, $hash, $opaque, $tones
    $written++
}

if ($WhatIf) { return }

if ($errors.Count -gt 0) {
    ''
    'GEAR PORT FAILED:'
    foreach ($e in $errors) { '  ' + $e }
    exit 1
}

"GEAR PORT DONE: $written gear(s) rebuilt"
