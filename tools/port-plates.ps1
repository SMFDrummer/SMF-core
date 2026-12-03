# Port Modern Industrialization's plates (*_plate) onto GregTech's plate shape.
#
# GregTech draws a plate as three tinted layers (models/item/material_sets/<icon>/plate.json):
#   layer0 = plate            -> tintindex 0, the material's primary colour
#   layer1 = plate_secondary  -> tintindex 1, the secondary colour
#   layer2 = plate_overlay    -> tintindex 2, out of range for getLayerARGB -> untinted (white)
# MI draws one flat layer, so every plate is just a texture swap.
#
# Two ways to get the pixels:
#   gt   : the Refreshed dump has <material>_plate.png at 128x128 as a clean 8x nearest-neighbour
#          upscale of the real sprite -> prove that block by block, then sample (x*8, y*8).
#   tint : no render for that material (cadmium, carbon, blastproof_alloy, nuclear_alloy). Composites
#          the icon-set masks with real colours: primary/secondary from the GT material, or a ramp
#          lifted from an already ported texture (the blastproof / nuclear alloy casings).
#
# Large plates are deliberately out of scope: GregTech has plate_double, not a large plate.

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
$PackItems  = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$BackupRoot = Join-Path $env:TEMP 'plates-before'

. (Join-Path $PSScriptRoot 'material-alias.ps1')

function Get-MaterialTable {
    # Scans every material definition for its two colours and its icon set. Shared shape with the
    # other port tools: Primary/Secondary are 6-digit hex strings, IconSet is lower-case.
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

# Every plain MI plate. `Mode` decides how the pixels are produced; anything not listed here is a
# straight `gt` port of <material>_plate.png.
$Table = [ordered]@{
    'aluminum_plate'         = @{ Material = 'aluminum' }
    'annealed_copper_plate'  = @{ Material = 'annealed_copper' }
    'battery_alloy_plate'    = @{ Material = 'battery_alloy' }
    'beryllium_plate'        = @{ Material = 'beryllium' }
    'blastproof_alloy_plate' = @{ Material = 'blastproof_alloy'; Mode = 'ramp'; Source = 'textures/block/blastproof_casing.png' }
    'bronze_plate'           = @{ Material = 'bronze' }
    'cadmium_plate'          = @{ Material = 'cadmium';  Mode = 'tint' }
    'carbon_plate'           = @{ Material = 'carbon';   Mode = 'tint' }
    'chromium_plate'         = @{ Material = 'chromium' }
    'copper_plate'           = @{ Material = 'copper' }
    'cupronickel_plate'      = @{ Material = 'cupronickel' }
    'diamond_plate'          = @{ Material = 'diamond' }
    'electrum_plate'         = @{ Material = 'electrum' }
    'emerald_plate'          = @{ Material = 'emerald' }
    'gold_plate'             = @{ Material = 'gold' }
    'invar_plate'            = @{ Material = 'invar' }
    'iridium_plate'          = @{ Material = 'iridium' }
    'iron_plate'             = @{ Material = 'iron' }
    'kanthal_plate'          = @{ Material = 'kanthal' }
    'lead_plate'             = @{ Material = 'lead' }
    'nickel_plate'           = @{ Material = 'nickel' }
    'nuclear_alloy_plate'    = @{ Material = 'nuclear_alloy'; Mode = 'ramp'; Source = 'textures/block/pipe_casing/nuclear_alloy_all.png' }
    'platinum_plate'         = @{ Material = 'platinum' }
    'silicon_plate'          = @{ Material = 'silicon' }
    'silver_plate'           = @{ Material = 'silver' }
    'stainless_steel_plate'  = @{ Material = 'stainless_steel' }
    'steel_plate'            = @{ Material = 'steel' }
    'superconductor_plate'   = @{ Material = 'superconductor' }
    'tin_plate'              = @{ Material = 'tin' }
    'titanium_plate'         = @{ Material = 'titanium' }
    'tungsten_plate'         = @{ Material = 'tungsten' }
}

function Read-Bitmap {
    param([string] $Path)
    return [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)
}

function Save-Bitmap {
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path)
    $scratch = Join-Path $env:TEMP ('plate-' + [guid]::NewGuid().ToString('N') + '.png')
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
    # The dump renders are 128x128 composites. Only an exact 8x nearest-neighbour upscale can be
    # sampled back without inventing pixels; hand art has to be refused rather than blurred.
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

function Get-TintedPlate {
    # Replays GregTech's own stack: layer0 x primary, layer1 x secondary, layer2 untouched.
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

function Get-WhitePlate {
    param([string[]] $MaskFiles, [string] $IconSet)
    return Get-TintedPlate -MaskFiles $MaskFiles -IconSet $IconSet -Primary @(255, 255, 255) -Secondary @(255, 255, 255)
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
    $high = [math]::Min($low + 1, $Ramp.Count - 1)
    $fraction = $position - $low
    return @(
        [int][math]::Round($Ramp[$low][0] + ($Ramp[$high][0] - $Ramp[$low][0]) * $fraction),
        [int][math]::Round($Ramp[$low][1] + ($Ramp[$high][1] - $Ramp[$low][1]) * $fraction),
        [int][math]::Round($Ramp[$low][2] + ($Ramp[$high][2] - $Ramp[$low][2]) * $fraction)
    )
}

function Get-RampedPlate {
    # White composite, then one global luminance -> ramp mapping, so the plate keeps GregTech's own
    # light/shadow structure instead of a flat colour fill.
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

# ---- resolve every entry first, so -List and -WhatIf can report the whole plan ----

$maskFiles = @('plate.png', 'plate_secondary.png', 'plate_overlay.png')
$plan = @()
foreach ($id in $Table.Keys) {
    $spec = $Table[$id]
    if ($Name -and ($Name -notcontains $id)) { continue }
    $material = $spec.Material
    $key = Get-MaterialKey $Materials $material
    $gtId = if ($key) { $key } else { ($MaterialAliases[$material]) }
    $mode = if ($spec.ContainsKey('Mode')) { $spec.Mode } else { 'gt' }
    $render = if ($gtId) { Join-Path $GtDump ($gtId + '_plate.png') } else { $null }
    if ($mode -eq 'gt' -and -not (Test-Path -LiteralPath $render)) {
        # No render after all: fall back to tinting with whatever colour the material carries.
        $mode = 'tint'
    }
    $iconSet = if ($key -and $Materials[$key].IconSet) { $Materials[$key].IconSet } else { 'dull' }
    $plan += [pscustomobject]@{
        Id = $id; Material = $material; GtId = $gtId; Mode = $mode; IconSet = $iconSet
        Render = $render; Source = $spec.Source
    }
}

if ($List) {
    "materials parsed : $($Materials.Count)"
    '{0,-26} {1,-20} {2,-8} {3}' -f 'MI plate', 'GT id', 'mode', 'icon set'
    foreach ($entry in $plan) {
        '{0,-26} {1,-20} {2,-8} {3}' -f $entry.Id, $(if ($entry.GtId) { $entry.GtId } else { '(none)' }), $entry.Mode, $entry.IconSet
    }
    "total: $($plan.Count) plate(s)"
    return
}

# ---- build ----

$written = 0
$errors = @()
foreach ($entry in $plan) {
    try {
        $target = Join-Path $PackItems ($entry.Id + '.png')
        switch ($entry.Mode) {
            'gt' {
                Assert-Clean8x $entry.Render
                $bitmap = Get-SampledRender $entry.Render
            }
            'tint' {
                $colour = $Materials[$entry.GtId]
                if (-not $colour) { throw "material '$($entry.Material)' is not in the GregTech sources and has no alias" }
                $primary = @([Convert]::ToInt32($colour.Primary.Substring(0, 2), 16), [Convert]::ToInt32($colour.Primary.Substring(2, 2), 16), [Convert]::ToInt32($colour.Primary.Substring(4, 2), 16))
                $secondaryHex = if ($colour.Secondary) { $colour.Secondary } else { $colour.Primary }
                $secondary = @([Convert]::ToInt32($secondaryHex.Substring(0, 2), 16), [Convert]::ToInt32($secondaryHex.Substring(2, 2), 16), [Convert]::ToInt32($secondaryHex.Substring(4, 2), 16))
                $bitmap = Get-TintedPlate -MaskFiles $maskFiles -IconSet $entry.IconSet -Primary $primary -Secondary $secondary
            }
            'ramp' {
                $white = Get-WhitePlate -MaskFiles $maskFiles -IconSet $entry.IconSet
                try { $ramp = Get-RampFromTexture (Join-Path $RepoRoot ('run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/' + $entry.Source)) }
                finally { }
                $bitmap = Get-RampedPlate -White $white -Ramp $ramp
                $white.Dispose()
            }
            default { throw "unknown mode '$($entry.Mode)'" }
        }

        # verification: size, and the silhouette has to survive
        if ($bitmap.Width -ne 16 -or $bitmap.Height -ne 16) { throw "produced $($bitmap.Width)x$($bitmap.Height), expected 16x16" }
        $opaque = 0
        for ($y = 0; $y -lt 16; $y++) { for ($x = 0; $x -lt 16; $x++) { if ($bitmap.GetPixel($x, $y).A -gt 0) { $opaque++ } } }
        if ($opaque -lt 60) { throw "only $opaque opaque pixel(s); a plate silhouette is around 85" }
        if ($entry.Mode -eq 'gt') {
            $reference = Get-SampledRender $entry.Render
            try {
                for ($y = 0; $y -lt 16; $y++) {
                    for ($x = 0; $x -lt 16; $x++) {
                        if ($bitmap.GetPixel($x, $y).ToArgb() -ne $reference.GetPixel($x, $y).ToArgb()) {
                            throw "pixel ($x,$y) drifted from the 8x sample"
                        }
                    }
                }
            }
            finally { $reference.Dispose() }
        }

        $size = 0
        if ($WhatIf) {
            $probe = Join-Path $env:TEMP ('plate-preview-' + $entry.Id + '.png')
            Save-Bitmap -Bitmap $bitmap -Path $probe
            $size = (Get-Item -LiteralPath $probe).Length
            Remove-Item -LiteralPath $probe -Force
            "== {0,-26} {1,-8} {2,4} B (whatif) {3} px" -f $entry.Id, $entry.Mode, $size, $opaque
        }
        else {
            Backup-File -Path $target -Relative ('modern_industrialization/textures/item/' + $entry.Id + '.png')
            Save-Bitmap -Bitmap $bitmap -Path $target
            $size = (Get-Item -LiteralPath $target).Length
            "== {0,-26} {1,-8} {2,4} B {3} {4} px" -f $entry.Id, $entry.Mode, $size, (Get-FileHash -LiteralPath $target -Algorithm MD5).Hash, $opaque
            $written++
        }
        $bitmap.Dispose()
    }
    catch {
        $errors += "$($entry.Id): $($_.Exception.Message)"
        "!! {0,-26} {1}" -f $entry.Id, $_.Exception.Message
    }
}

if ($errors.Count -gt 0) {
    "PLATE PORT FAILED: $($errors.Count) error(s)"
    exit 1
}
if ($WhatIf) { "PLATE PORT (whatif): $($plan.Count) plate(s) planned" }
else { "PLATE PORT DONE: $written plate(s) rebuilt" }
