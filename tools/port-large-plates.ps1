<#
    Large plates: Modern Industrialization's <material>_large_plate, rebuilt from GregTech's dense plate.

    GregTech has no large plate -- its "dense plate" (TagPrefix.plateDense, idPattern dense_%s_plate,
    tag dense_plates/%s) is the closest thing, so that is what these borrow. Same three-layer stack as
    a normal plate:

        models/item/material_sets/<set>/plate_dense.json
            layer0 = plate_dense            tintindex 0 -> material primary colour
            layer1 = plate_dense_secondary  tintindex 1 -> material secondary colour
            layer2 = plate_dense_overlay    tintindex 2 -> out of range, getLayerARGB returns -1 (white)

    Three ways a plate is produced, decided per material:

        gt    a 128x128 dense_<material>_plate.png render exists in the dump. It must be an exact 8x
              nearest-neighbour upscale, which is proven block by block before sampling, so the result
              is pixel-identical to what GregTech shows in game.
        tint  no render, but the material exists in GregTech: the icon set's plate_dense masks are
              tinted with its two colours, exactly like GregTech's own item renderer does.
        ramp  the material is Modern Industrialization only (blastproof_alloy, nuclear_alloy): the same
              masks, painted from an 8-step ramp taken out of a casing this pack already ported, so the
              item matches the block it is made from.

    Usage:
        powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-large-plates.ps1 -List
        ... -Name steel_large_plate -WhatIf
        ... (no -Name: every plate)
#>
param(
    [string[]] $Name,
    [switch]   $List,
    [switch]   $WhatIf
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$RepoRoot   = Split-Path -Parent $PSScriptRoot
$GtDump     = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$GtMasks    = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/item/material_sets'
$MiModels   = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/generated/resources/assets/modern_industrialization/models/item'
$GtMatDir   = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials'
$PackRoot   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$PackItems  = Join-Path $PackRoot 'assets/modern_industrialization/textures/item'
$BackupRoot = Join-Path $env:TEMP 'large-plates-before'

. (Join-Path $PSScriptRoot 'material-alias.ps1')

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

$Materials = Get-MaterialTable

# Every large plate Modern Industrialization 2.5.6 ships. Mode is decided in the planner below; the two
# alloys have no GregTech counterpart at all, so they point at a casing this pack already rebuilt.
$Table = [ordered]@{
    'aluminum_large_plate'        = @{ Material = 'aluminum' }
    'blastproof_alloy_large_plate' = @{ Material = 'blastproof_alloy'; Mode = 'ramp'; Source = 'textures/block/blastproof_casing.png' }
    'carbon_large_plate'          = @{ Material = 'carbon' }
    'diamond_large_plate'         = @{ Material = 'diamond' }
    'invar_large_plate'           = @{ Material = 'invar' }
    'iron_large_plate'            = @{ Material = 'iron' }
    'nuclear_alloy_large_plate'   = @{ Material = 'nuclear_alloy'; Mode = 'ramp'; Source = 'textures/block/pipe_casing/nuclear_alloy_all.png' }
    'stainless_steel_large_plate' = @{ Material = 'stainless_steel' }
    'steel_large_plate'           = @{ Material = 'steel' }
    'titanium_large_plate'        = @{ Material = 'titanium' }
    'tungsten_large_plate'        = @{ Material = 'tungsten' }
}

function Read-Bitmap {
    param([string] $Path)
    return [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)
}

function Save-Bitmap {
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path)
    $scratch = Join-Path $env:TEMP ('large-plate-' + [guid]::NewGuid().ToString('N') + '.png')
    $Bitmap.Save($scratch, [System.Drawing.Imaging.ImageFormat]::Png)
    $directory = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $directory)) { New-Item -ItemType Directory -Path $directory -Force | Out-Null }
    if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Force }
    Move-Item -LiteralPath $scratch -Destination $Path
}

function Backup-File {
    param([string] $Path, [string] $Relative)
    $target = Join-Path $BackupRoot $Relative
    if (Test-Path -LiteralPath $target) { return }
    $directory = Split-Path -Parent $target
    if (-not (Test-Path -LiteralPath $directory)) { New-Item -ItemType Directory -Path $directory -Force | Out-Null }
    if (Test-Path -LiteralPath $Path) { Copy-Item -LiteralPath $Path -Destination $target }
}

function Assert-Clean8x {
    param([string] $Path)
    $bitmap = Read-Bitmap $Path
    try {
        if ($bitmap.Width -ne 128 -or $bitmap.Height -ne 128) {
            throw "$Path is $($bitmap.Width)x$($bitmap.Height), expected 128x128"
        }
        for ($blockY = 0; $blockY -lt 16; $blockY++) {
            for ($blockX = 0; $blockX -lt 16; $blockX++) {
                $reference = $bitmap.GetPixel($blockX * 8, $blockY * 8).ToArgb()
                for ($y = 0; $y -lt 8; $y++) {
                    for ($x = 0; $x -lt 8; $x++) {
                        if ($bitmap.GetPixel($blockX * 8 + $x, $blockY * 8 + $y).ToArgb() -ne $reference) {
                            throw "$Path is hand art: the 8x8 block at ($blockX,$blockY) is not uniform, refusing to resample"
                        }
                    }
                }
            }
        }
    }
    finally { $bitmap.Dispose() }
}

function Get-SampledRender {
    param([string] $Path)
    $bitmap = Read-Bitmap $Path
    try {
        $out = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) { $out.SetPixel($x, $y, $bitmap.GetPixel($x * 8, $y * 8)) }
        }
        return $out
    }
    finally { $bitmap.Dispose() }
}

function Get-MaskPath {
    param([string] $IconSet, [string] $File)
    $resolved = Resolve-IconSet $IconSet $File @($GtMasks)
    if (-not $resolved) { throw "no icon set on the parent chain of '$IconSet' provides $File" }
    return (Join-Path (Join-Path $GtMasks $resolved) $File)
}

function Get-TintedDense {
    # GregTech's stack, layer by layer: layer0 x primary, layer1 x secondary, layer2 untouched.
    param([string[]] $MaskFiles, [string] $IconSet, [object[]] $Primary, [object[]] $Secondary)
    $out = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $layers = @(
        @{ File = $MaskFiles[0]; Tint = $Primary },
        @{ File = $MaskFiles[1]; Tint = $Secondary },
        @{ File = $MaskFiles[2]; Tint = $null }
    )
    foreach ($layer in $layers) {
        $bitmap = Read-Bitmap (Get-MaskPath $IconSet $layer.File)
        try {
            for ($y = 0; $y -lt 16; $y++) {
                for ($x = 0; $x -lt 16; $x++) {
                    $source = $bitmap.GetPixel($x, $y)
                    if ($source.A -eq 0) { continue }
                    $r = $source.R; $g = $source.G; $b = $source.B
                    if ($null -ne $layer.Tint) {
                        $r = [int][math]::Round($r * $layer.Tint[0] / 255)
                        $g = [int][math]::Round($g * $layer.Tint[1] / 255)
                        $b = [int][math]::Round($b * $layer.Tint[2] / 255)
                    }
                    $under = $out.GetPixel($x, $y)
                    $alpha = $source.A / 255.0
                    $newAlpha = $alpha + ($under.A / 255.0) * (1 - $alpha)
                    if ($newAlpha -le 0) { continue }
                    $mix = { param($top, $bottom) [int][math]::Round(($top * $alpha + $bottom * ($under.A / 255.0) * (1 - $alpha)) / $newAlpha) }
                    $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(
                        [int][math]::Round($newAlpha * 255), (& $mix $r $under.R), (& $mix $g $under.G), (& $mix $b $under.B)))
                }
            }
        }
        finally { $bitmap.Dispose() }
    }
    return $out
}

function Get-WhiteDense {
    param([string[]] $MaskFiles, [string] $IconSet)
    return Get-TintedDense -MaskFiles $MaskFiles -IconSet $IconSet -Primary @(255, 255, 255) -Secondary @(255, 255, 255)
}

function Get-RampFromTexture {
    param([string] $Path)
    $bitmap = Read-Bitmap $Path
    try {
        $samples = @()
        for ($y = 0; $y -lt $bitmap.Height; $y++) {
            for ($x = 0; $x -lt $bitmap.Width; $x++) {
                $pixel = $bitmap.GetPixel($x, $y)
                if ($pixel.A -lt 128) { continue }
                $lum = 0.299 * $pixel.R + 0.587 * $pixel.G + 0.114 * $pixel.B
                $samples += [pscustomobject]@{ R = $pixel.R; G = $pixel.G; B = $pixel.B; Lum = $lum }
            }
        }
    }
    finally { $bitmap.Dispose() }
    $ordered = @($samples | Sort-Object -Property Lum)
    if ($ordered.Count -lt 2) { throw "$Path has too few opaque pixels to build a ramp" }
    $ramp = @()
    for ($i = 0; $i -lt 8; $i++) {
        $index = [int][math]::Round($i * ($ordered.Count - 1) / 7.0)
        $entry = $ordered[$index]
        $ramp += ,@($entry.R, $entry.G, $entry.B)
    }
    return ,$ramp
}

function Get-RampColour {
    param([object[]] $Ramp, [double] $T)
    if ($T -le 0) { return $Ramp[0] }
    if ($T -ge 1) { return $Ramp[$Ramp.Count - 1] }
    $position = $T * ($Ramp.Count - 1)
    $low = [int][math]::Floor($position)
    $high = [int][math]::Min($low + 1, $Ramp.Count - 1)
    $fraction = $position - $low
    return @(
        [int][math]::Round($Ramp[$low][0] + ($Ramp[$high][0] - $Ramp[$low][0]) * $fraction),
        [int][math]::Round($Ramp[$low][1] + ($Ramp[$high][1] - $Ramp[$low][1]) * $fraction),
        [int][math]::Round($Ramp[$low][2] + ($Ramp[$high][2] - $Ramp[$low][2]) * $fraction)
    )
}

function Get-RampedDense {
    param([System.Drawing.Bitmap] $White, [object[]] $Ramp)
    $lows = 255.0; $highs = 0.0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $pixel = $White.GetPixel($x, $y)
            if ($pixel.A -lt 128) { continue }
            $lum = 0.299 * $pixel.R + 0.587 * $pixel.G + 0.114 * $pixel.B
            if ($lum -lt $lows) { $lows = $lum }
            if ($lum -gt $highs) { $highs = $lum }
        }
    }
    $out = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $pixel = $White.GetPixel($x, $y)
            if ($pixel.A -eq 0) { $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
            $lum = 0.299 * $pixel.R + 0.587 * $pixel.G + 0.114 * $pixel.B
            $t = if ($highs - $lows -gt 0.001) { ($lum - $lows) / ($highs - $lows) } else { 0.5 }
            $colour = Get-RampColour $Ramp $t
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($pixel.A, $colour[0], $colour[1], $colour[2]))
        }
    }
    return $out
}

function Get-DominantTone {
    # Used to report what a plate actually came out as; purely informational.
    param([System.Drawing.Bitmap] $Bitmap)
    $counts = @{}
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $pixel = $Bitmap.GetPixel($x, $y)
            if ($pixel.A -lt 128) { continue }
            $key = '{0},{1},{2}' -f $pixel.R, $pixel.G, $pixel.B
            if ($counts.ContainsKey($key)) { $counts[$key]++ } else { $counts[$key] = 1 }
        }
    }
    if ($counts.Count -eq 0) { return '(empty)' }
    return ($counts.GetEnumerator() | Sort-Object -Property Value -Descending | Select-Object -First 1).Key
}

# ---- plan ----

$maskFiles = @('plate_dense.png', 'plate_dense_secondary.png', 'plate_dense_overlay.png')
$plan = @()
foreach ($id in $Table.Keys) {
    $spec = $Table[$id]
    if ($Name -and ($Name -notcontains $id)) { continue }
    $material = $spec.Material
    $key = Get-MaterialKey $Materials $material
    $gtId = if ($key) { $key } else { $null }
    $mode = if ($spec.ContainsKey('Mode')) { $spec.Mode } else { $null }
    $render = if ($gtId) { Join-Path $GtDump ('dense_' + $gtId + '_plate.png') } else { $null }
    $hasRender = $render -and (Test-Path -LiteralPath $render)
    if (-not $mode) { $mode = if ($hasRender) { 'gt' } elseif ($gtId) { 'tint' } else { 'skip' } }
    if ($mode -eq 'gt' -and -not $hasRender) { $mode = if ($gtId) { 'tint' } else { 'skip' } }

    $iconSet = if ($gtId) { $Materials[$gtId].IconSet } else { 'dull' }
    $plan += [pscustomobject]@{
        Id       = $id
        Material = $material
        GtId     = $gtId
        Mode     = $mode
        IconSet  = $iconSet
        Render   = $render
        Source   = if ($spec.ContainsKey('Source')) { $spec.Source } else { $null }
    }
}

if ($List) {
    Write-Host ''
    Write-Host ("materials parsed : {0}" -f $Materials.Count)
    Write-Host ("large plates     : {0}" -f $plan.Count)
    Write-Host ''
    foreach ($entry in $plan) {
        Write-Host ("   {0,-30} {1,-5} {2,-14} {3}" -f $entry.Id, $entry.Mode,
            $(if ($entry.GtId) { $entry.GtId } else { '-' }), $entry.IconSet)
    }
    $gtCount = @($plan | Where-Object { $_.Mode -eq 'gt' }).Count
    $tintCount = @($plan | Where-Object { $_.Mode -eq 'tint' }).Count
    $rampCount = @($plan | Where-Object { $_.Mode -eq 'ramp' }).Count
    $skipCount = @($plan | Where-Object { $_.Mode -eq 'skip' }).Count
    Write-Host ''
    Write-Host ("   gt {0} / tint {1} / ramp {2} / skip {3}" -f $gtCount, $tintCount, $rampCount, $skipCount)
    exit 0
}

# ---- build ----

$written = 0
$errors = @()
foreach ($entry in $plan) {
    if ($entry.Mode -eq 'skip') {
        Write-Host ("   {0,-30} kept on MI art (no GregTech counterpart)" -f $entry.Id)
        continue
    }
    $target = Join-Path $PackItems ($entry.Id + '.png')
    $bitmap = $null
    $note = ''

    switch ($entry.Mode) {
        'gt' {
            Assert-Clean8x $entry.Render
            $bitmap = Get-SampledRender $entry.Render
        }
        'tint' {
            $material = $Materials[$entry.GtId]
            if (-not $material.Primary) { $errors += "$($entry.Id): $($entry.GtId) has no colour"; continue }
            $secondary = if ($material.Secondary) {
                $value = [Convert]::ToInt32($material.Secondary, 16)
                @((($value -shr 16) -band 0xFF), (($value -shr 8) -band 0xFF), ($value -band 0xFF))
            } else {
                $value = [Convert]::ToInt32($material.Primary, 16)
                @((($value -shr 16) -band 0xFF), (($value -shr 8) -band 0xFF), ($value -band 0xFF))
            }
            $value = [Convert]::ToInt32($material.Primary, 16)
            $primary = @((($value -shr 16) -band 0xFF), (($value -shr 8) -band 0xFF), ($value -band 0xFF))
            $bitmap = Get-TintedDense -MaskFiles $maskFiles -IconSet $entry.IconSet -Primary $primary -Secondary $secondary
            $note = ("{0} tint" -f $entry.IconSet)
        }
        'ramp' {
            if (-not $entry.Source) { $errors += "$($entry.Id): ramp mode needs a Source"; continue }
            $sourcePath = Join-Path (Join-Path $PackRoot 'assets/modern_industrialization') $entry.Source
            if (-not (Test-Path -LiteralPath $sourcePath)) {
                $errors += "$($entry.Id): $($entry.Source) is missing from the pack"; continue
            }
            $white = Get-WhiteDense $maskFiles 'dull'
            try {
                $ramp = Get-RampFromTexture $sourcePath
                $bitmap = Get-RampedDense $white $ramp
            }
            finally { $white.Dispose() }
            $note = 'ramp from ' + (Split-Path $entry.Source -Leaf)
        }
    }
    if (-not $bitmap) { continue }

    $opaque = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) { if ($bitmap.GetPixel($x, $y).A -ge 128) { $opaque++ } }
    }
    $dominant = Get-DominantTone $bitmap
    if ($opaque -lt 60) { $errors += "$($entry.Id): only $opaque opaque pixel(s)" }

    if ($WhatIf) {
        $scratch = Join-Path $env:TEMP ('large-plate-dry-' + $entry.Id + '.png')
        $bitmap.Save($scratch, [System.Drawing.Imaging.ImageFormat]::Png)
        $bytes = (Get-Item $scratch).Length
        Remove-Item -LiteralPath $scratch -Force
        Write-Host ("   {0,-30} would write {1,5} B  {2,3} px  {3,-6} {4}" -f $entry.Id, $bytes, $opaque, $entry.Mode, $note)
    } else {
        Backup-File $target ('modern_industrialization/textures/item/' + $entry.Id + '.png')
        Save-Bitmap $bitmap $target
        $written++
        Write-Host ("   {0,-30} {1,5} B  {2,3} px  {3,-6} {4}   {5}" -f $entry.Id, (Get-Item $target).Length, $opaque, $entry.Mode, $dominant, $note)
    }
    $bitmap.Dispose()
}

Write-Host ''
if ($errors.Count -gt 0) {
    foreach ($line in $errors) { Write-Host "  ERROR $line" -ForegroundColor Red }
    Write-Host 'LARGE PLATE PORT FAILED'
    exit 1
}
if ($WhatIf) {
    Write-Host 'LARGE PLATE PORT DRY RUN: nothing written'
} else {
    Write-Host ("LARGE PLATE PORT DONE: {0} plate(s) rebuilt from GregTech's dense plate" -f $written)
}
