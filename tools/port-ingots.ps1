<#
.SYNOPSIS
    Rebuilds Modern Industrialization's ingot sprites from GregTech's ingot rendering.

.DESCRIPTION
    GregTech draws an ingot in three layers, all from `models/item/material_sets/<iconSet>/ingot.json`:

        layer0  ingot            tintindex 0 -> the material's primary colour
        layer1  ingot_secondary  tintindex 1 -> the material's secondary colour
        layer2  ingot_overlay    tintindex 2 -> untinted (Material#getLayerARGB returns -1 -> white)

    The hot ingot (`material_sets/dull/ingot_hot.json`) is the same model with one more layer:

        layer3  ingot_hot_overlay  also untinted; it is the pre-coloured orange glow

    Note the hot model hard-codes the `dull` masks as its layers (its `parent` is
    `gtceu:item/material_sets/dull/ingot`), so the glow is the same for every icon set.

    Modern Industrialization's ingots are a single `item/generated` layer, so the composite has to
    be baked into one 16x16 sprite. Two ways to get there:

      gt    GregTech ships a 128x128 render of the finished item (`<material>_ingot.png`); when it is
            a clean 8x nearest-neighbour upscale we sample it back down, which is exact.
      tint  no render exists, so the masks are composited here with the material's two colours.

    Materials GregTech does not have at all are left on Modern Industrialization's own art.

.PARAMETER Kind
    plain (default) or hot.

.PARAMETER Name
    Only handle these item ids (e.g. steel_ingot). Defaults to the review batch.

.PARAMETER Discover
    Print what would be ported / tinted / kept, then exit.

.PARAMETER All
    Handle every matching item instead of just the review batch.

.PARAMETER WhatIf
    Report what would be written without touching the pack.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools/port-ingots.ps1 -Kind hot -WhatIf
#>
[CmdletBinding()]
param(
    [ValidateSet('plain', 'hot')]
    [string] $Kind = 'plain',

    [string[]] $Name,

    [switch] $Discover,

    [switch] $All,

    [switch] $WhatIf
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path $PSScriptRoot -Parent
. (Join-Path $PSScriptRoot 'material-alias.ps1')

$PackItemDir   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$MiModelDir    = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/generated/resources/assets/modern_industrialization/models/item'
$GtDump        = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$GtMaskDir     = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/item/material_sets'
$GtSourceDir   = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials'
$Size          = 16
$Scale         = 8
$RampSteps     = 8

$KindSpec = if ($Kind -eq 'hot') {
    @{ Suffix = '_hot_ingot'
       Label = 'hot ingot'
       RenderPrefix = 'hot_'
       Masks = @('ingot.png', 'ingot_secondary.png', 'ingot_overlay.png', 'ingot_hot_overlay.png')
       Backup = 'hot-ingots-before'
       MinOpaque = 100 }
} else {
    @{ Suffix = '_ingot'
       Label = 'ingot'
       RenderPrefix = ''
       Masks = @('ingot.png', 'ingot_secondary.png', 'ingot_overlay.png')
       Backup = 'ingots-before'
       MinOpaque = 100 }
}

# ---------------------------------------------------------------- helpers

function Read-Bitmap {
    param([string] $Path)
    return [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)
}

function Save-Bitmap {
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path)
    $folder = Split-Path $Path -Parent
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    $scratch = Join-Path $env:TEMP ('ingot-' + [System.IO.Path]::GetFileName($Path))
    if (Test-Path -LiteralPath $scratch) { Remove-Item -LiteralPath $scratch -Force }
    $Bitmap.Save($scratch, [System.Drawing.Imaging.ImageFormat]::Png)
    Move-Item -LiteralPath $scratch -Destination $Path -Force
}

function Backup-File {
    param([string] $Path, [string] $Relative)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $target = Join-Path (Join-Path $env:TEMP $KindSpec.Backup) $Relative
    if (Test-Path -LiteralPath $target) { return }
    $folder = Split-Path $target -Parent
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $target -Force
}

function Get-MaterialTable {
    $table = @{}
    $files = Get-ChildItem -LiteralPath $GtSourceDir -Filter '*.java' -File
    foreach ($file in $files) {
        $text = Get-Content -LiteralPath $file.FullName -Raw
        foreach ($match in [regex]::Matches($text, 'new Material\.Builder\(GTCEu\.id\("([a-z0-9_]+)"\)\)(?<body>[\s\S]*?)\.buildAndRegister\(\)')) {
            $id = $match.Groups[1].Value
            $body = $match.Groups['body'].Value
            $primary = $null
            $secondary = $null
            $cm = [regex]::Match($body, '\.color\(\s*0x([0-9a-fA-F]+)\s*\)')
            if ($cm.Success) { $primary = ConvertTo-GtColour $cm.Groups[1].Value }
            $sm = [regex]::Match($body, '\.secondaryColor\(\s*0x([0-9a-fA-F]+)\s*\)')
            if ($sm.Success) { $secondary = ConvertTo-GtColour $sm.Groups[1].Value }
            if (-not $secondary) { $secondary = $primary }
            $table[$id] = @{
                Primary   = $primary
                Secondary = $secondary
                IconSet   = Get-MaterialIconSet $body
            }
        }
    }
    return $table
}

function Split-IngotId {
    param([string] $Id)
    if (-not $Id.EndsWith($KindSpec.Suffix)) { return $null }
    return $Id.Substring(0, $Id.Length - $KindSpec.Suffix.Length)
}

function Get-MiIngots {
    $out = @()
    foreach ($file in (Get-ChildItem -LiteralPath $MiModelDir -Filter '*ingot*.json' -File | Sort-Object Name)) {
        $id = $file.BaseName
        if (-not $id.EndsWith($KindSpec.Suffix)) { continue }
        # `*_double_ingot` ends with `_ingot` too, so the suffix alone is not enough.
        if ($Kind -eq 'plain' -and ($id -match '_double_ingot$' -or $id -match '_hot_ingot$' -or $id -match '^mixed_ingot_' -or $id -eq 'packer_double_ingot_template')) { continue }
        $out += $id
    }
    return @($out)
}

function Get-MaskPaths {
    param([string] $IconSet)
    $resolved = Resolve-IconSet $IconSet $KindSpec.Masks[0] @($GtMaskDir)
    if (-not $resolved) { return $null }
    $paths = @()
    foreach ($mask in $KindSpec.Masks) {
        $candidate = Join-Path (Join-Path $GtMaskDir $resolved) $mask
        if (-not (Test-Path -LiteralPath $candidate)) {
            if ($mask -eq 'ingot_hot_overlay.png') { throw "GregTech has no $mask under the $resolved icon set" }
            return $null
        }
        $paths += $candidate
    }
    return @{ IconSet = $resolved; Paths = $paths }
}

function Test-CleanUpscale {
    param([System.Drawing.Bitmap] $Bitmap, [string] $Source)
    if ($Bitmap.Width -ne ($Size * $Scale) -or $Bitmap.Height -ne ($Size * $Scale)) {
        throw "$Source is $($Bitmap.Width)x$($Bitmap.Height); expected $($Size * $Scale)x$($Size * $Scale)"
    }
    for ($by = 0; $by -lt $Size; $by++) {
        for ($bx = 0; $bx -lt $Size; $bx++) {
            $first = $Bitmap.GetPixel($bx * $Scale, $by * $Scale).ToArgb()
            for ($dy = 0; $dy -lt $Scale; $dy++) {
                for ($dx = 0; $dx -lt $Scale; $dx++) {
                    if ($Bitmap.GetPixel($bx * $Scale + $dx, $by * $Scale + $dy).ToArgb() -ne $first) {
                        throw "$Source is hand art: the ${Scale}x${Scale} block at ($bx,$by) is not uniform, refusing to resample"
                    }
                }
            }
        }
    }
}

function Convert-Hex {
    param([string] $Hex)
    return @(
        [Convert]::ToInt32($Hex.Substring(0, 2), 16),
        [Convert]::ToInt32($Hex.Substring(2, 2), 16),
        [Convert]::ToInt32($Hex.Substring(4, 2), 16))
}

function Mix-Channel {
    param([int] $From, [int] $To, [double] $T)
    $value = [int][math]::Round($From + (($To - $From) * $T))
    if ($value -lt 0) { return 0 }
    if ($value -gt 255) { return 255 }
    return $value
}

function Get-RampColour {
    param([object[]] $Ramp, [double] $T)
    if ($T -lt 0) { $T = 0 }
    if ($T -gt 1) { $T = 1 }
    $pos = $T * ($Ramp.Count - 1)
    $low = [int][math]::Floor($pos)
    $high = [math]::Min($Ramp.Count - 1, $low + 1)
    $frac = $pos - $low
    return @(
        (Mix-Channel $Ramp[$low][0] $Ramp[$high][0] $frac),
        (Mix-Channel $Ramp[$low][1] $Ramp[$high][1] $frac),
        (Mix-Channel $Ramp[$low][2] $Ramp[$high][2] $frac))
}

# Composites the masked layers the way GregTech's item renderer does: layer0 tinted with the
# primary colour, layer1 with the secondary, and the overlay layers untinted (getLayerARGB
# answers -1 past the last colour, which the renderer treats as white).
function New-IngotTexture {
    param([string[]] $Masks, [string] $Primary, [string] $Secondary)
    Add-Type -AssemblyName System.Drawing
    $primaryRgb = Convert-Hex $Primary
    $secondaryRgb = Convert-Hex $Secondary
    $canvas = [System.Drawing.Bitmap]::new($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $layer = 0
    foreach ($maskPath in $Masks) {
        $mask = Read-Bitmap $maskPath
        try {
            for ($y = 0; $y -lt $Size; $y++) {
                for ($x = 0; $x -lt $Size; $x++) {
                    $src = $mask.GetPixel($x, $y)
                    if ($src.A -eq 0) { continue }
                    $tint = if ($layer -eq 0) { $primaryRgb } elseif ($layer -eq 1) { $secondaryRgb } else { @(255, 255, 255) }
                    $r = [int][math]::Round($src.R * $tint[0] / 255.0)
                    $g = [int][math]::Round($src.G * $tint[1] / 255.0)
                    $b = [int][math]::Round($src.B * $tint[2] / 255.0)
                    $sr = $src.A / 255.0
                    $dst = $canvas.GetPixel($x, $y)
                    $da = $dst.A / 255.0
                    $outA = $sr + ($da * (1.0 - $sr))
                    if ($outA -le 0.0) { continue }
                    $outR = (($r * $sr) + ($dst.R * $da * (1.0 - $sr))) / $outA
                    $outG = (($g * $sr) + ($dst.G * $da * (1.0 - $sr))) / $outA
                    $outB = (($b * $sr) + ($dst.B * $da * (1.0 - $sr))) / $outA
                    $canvas.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(
                        [int][math]::Round($outA * 255),
                        [int][math]::Round([math]::Min(255, $outR)),
                        [int][math]::Round([math]::Min(255, $outG)),
                        [int][math]::Round([math]::Min(255, $outB))))
                }
            }
        } finally { $mask.Dispose() }
        $layer++
    }
    return $canvas
}

function Get-Stats {
    param([System.Drawing.Bitmap] $Bitmap)
    $opaque = 0
    $tones = @{}
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $p = $Bitmap.GetPixel($x, $y)
            if ($p.A -eq 255) { $opaque++ }
            if ($p.A -gt 0) { $tones['{0},{1},{2},{3}' -f $p.R, $p.G, $p.B, $p.A] = 1 }
        }
    }
    return @{ Opaque = $opaque; Tones = $tones.Count }
}

# The masks composited with no tint at all: a greyscale shape whose luminance is the only thing the
# ramps below need to key off.
function Get-WhiteComposite {
    param([string[]] $Masks)
    $canvas = [System.Drawing.Bitmap]::new($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    foreach ($maskPath in $Masks) {
        $mask = Read-Bitmap $maskPath
        try {
            for ($y = 0; $y -lt $Size; $y++) {
                for ($x = 0; $x -lt $Size; $x++) {
                    $src = $mask.GetPixel($x, $y)
                    if ($src.A -eq 0) { continue }
                    $sr = $src.A / 255.0
                    $dst = $canvas.GetPixel($x, $y)
                    $da = $dst.A / 255.0
                    $outA = $sr + ($da * (1.0 - $sr))
                    if ($outA -le 0.0) { continue }
                    $outR = (($src.R * $sr) + ($dst.R * $da * (1.0 - $sr))) / $outA
                    $outG = (($src.G * $sr) + ($dst.G * $da * (1.0 - $sr))) / $outA
                    $outB = (($src.B * $sr) + ($dst.B * $da * (1.0 - $sr))) / $outA
                    $canvas.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(
                        [int][math]::Round($outA * 255),
                        [int][math]::Round([math]::Min(255, $outR)),
                        [int][math]::Round([math]::Min(255, $outG)),
                        [int][math]::Round([math]::Min(255, $outB))))
                }
            }
        } finally { $mask.Dispose() }
    }
    return $canvas
}

# Sorted, de-duplicated tones of a bitmap, resampled to $Count steps: the "palette" of that art.
function Get-RampFromBitmap {
    param([System.Drawing.Bitmap] $Bitmap, [int] $Count = 8, [scriptblock] $Filter)
    $samples = @()
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            if ($Filter -and -not (& $Filter $x $y)) { continue }
            $p = $Bitmap.GetPixel($x, $y)
            if ($p.A -lt 128) { continue }
            $lum = (0.299 * $p.R) + (0.587 * $p.G) + (0.114 * $p.B)
            $samples += [pscustomobject]@{ R = $p.R; G = $p.G; B = $p.B; Lum = $lum }
        }
    }
    if (-not $samples) { throw "no opaque pixel to build a ramp from" }
    $unique = @()
    $seen = @{}
    foreach ($sample in ($samples | Sort-Object -Property Lum)) {
        $key = '{0},{1},{2}' -f $sample.R, $sample.G, $sample.B
        if ($seen.ContainsKey($key)) { continue }
        $seen[$key] = $true
        $unique += $sample
    }
    $ramp = @()
    for ($i = 0; $i -lt $Count; $i++) {
        $pos = 0.0
        if ($Count -gt 1) { $pos = $i / ($Count - 1.0) }
        $index = [int][math]::Round($pos * ($unique.Count - 1))
        $tone = $unique[$index]
        $ramp += ,@($tone.R, $tone.G, $tone.B)
    }
    return ,$ramp
}

function Get-RampFromTexture {
    param([string] $Path, [int] $Count = 8)
    $bitmap = Read-Bitmap $Path
    try { return ,(Get-RampFromBitmap $bitmap $Count $null) } finally { $bitmap.Dispose() }
}

# Element-wise weighted blend, used to express "this ingot is 8 parts uranium and 1 part plutonium".
function Mix-Ramp {
    param([object[]] $A, [object[]] $B, [double] $WeightB, [double] $WeightA = 1.0)
    $total = $WeightA + $WeightB
    $ramp = @()
    for ($i = 0; $i -lt $A.Count; $i++) {
        $ra = $A[$i]
        $rb = $B[$i]
        $ramp += ,@(
            [int][math]::Round((($ra[0] * $WeightA) + ($rb[0] * $WeightB)) / $total),
            [int][math]::Round((($ra[1] * $WeightA) + ($rb[1] * $WeightB)) / $total),
            [int][math]::Round((($ra[2] * $WeightA) + ($rb[2] * $WeightB)) / $total))
    }
    return ,$ramp
}

# Maps the greyscale white model onto a ramp by luminance, keeping every alpha value.
function New-RampTexture {
    param([System.Drawing.Bitmap] $White, [object[]] $Ramp)
    $min = 255.0
    $max = 0.0
    for ($y = 0; $y -lt $White.Height; $y++) {
        for ($x = 0; $x -lt $White.Width; $x++) {
            $p = $White.GetPixel($x, $y)
            if ($p.A -eq 0) { continue }
            $lum = (0.299 * $p.R) + (0.587 * $p.G) + (0.114 * $p.B)
            if ($lum -lt $min) { $min = $lum }
            if ($lum -gt $max) { $max = $lum }
        }
    }
    $out = [System.Drawing.Bitmap]::new($White.Width, $White.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $span = $max - $min
    for ($y = 0; $y -lt $White.Height; $y++) {
        for ($x = 0; $x -lt $White.Width; $x++) {
            $p = $White.GetPixel($x, $y)
            if ($p.A -eq 0) { continue }
            $lum = (0.299 * $p.R) + (0.587 * $p.G) + (0.114 * $p.B)
            $t = if ($span -gt 0.001) { ($lum - $min) / $span } else { 0.5 }
            $colour = Get-RampColour $Ramp $t
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($p.A, $colour[0], $colour[1], $colour[2]))
        }
    }
    return $out
}

# Reads a GregTech ingot render and turns it into a ramp, so a re-coloured ingot speaks the same
# colour language as the ones we sampled straight from GregTech.
function Get-RampFromGtIngot {
    param([string] $Material, [int] $Count = 8)
    $render = Join-Path $GtDump ($Material + '_ingot.png')
    if (-not (Test-Path -LiteralPath $render)) { throw "GregTech has no ingot render for '$Material'" }
    $bitmap = Read-Bitmap $render
    try {
        $sampled = [System.Drawing.Bitmap]::new($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        try {
            for ($y = 0; $y -lt $Size; $y++) {
                for ($x = 0; $x -lt $Size; $x++) { $sampled.SetPixel($x, $y, $bitmap.GetPixel($x * $Scale, $y * $Scale)) }
            }
            return ,(Get-RampFromBitmap $sampled $Count $null)
        } finally { $sampled.Dispose() }
    } finally { $bitmap.Dispose() }
}


# ---------------------------------------------------------------- planning

$materials = Get-MaterialTable
$items = Get-MiIngots
if ($Name) { $items = @($items | Where-Object { $Name -contains $_ }) }

# Ingots whose colour is not a single GregTech material: either a blend of several, or a palette
# lifted from a casing. Everything here keeps GregTech's ingot shape and swaps only the colours.
$RampOverrides = @{
    # Blastproof alloy has no GregTech material of its own; its colour is the one the casing already
    # speaks, so the ingot borrows that ramp verbatim.
    'blastproof_alloy_ingot' = @{ Source = 'texture'; IconSet = 'metallic'; Value = (Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/block/blastproof_casing.png') }
    # Reactor fuels: MI defines them as mixtures, so the colour is the weighted blend of the parts'
    # GregTech ramps (6 U238 + 3 U235 -> 2:1, 8 U238 + 1 U235 -> 8:1, natural uranium -> 99:1).
    'uranium_ingot'          = @{ Source = 'mix'; IconSet = 'metallic'; Parts = @(@('uranium_238', 99), @('uranium_235', 1)) }
    'he_uranium_ingot'       = @{ Source = 'mix'; IconSet = 'metallic'; Parts = @(@('uranium_238', 2), @('uranium_235', 1)) }
    'le_uranium_ingot'       = @{ Source = 'mix'; IconSet = 'metallic'; Parts = @(@('uranium_238', 8), @('uranium_235', 1)) }
    'he_mox_ingot'           = @{ Source = 'mix'; IconSet = 'metallic'; Parts = @(@('uranium_238', 2), @('plutonium_239', 1)) }
    'le_mox_ingot'           = @{ Source = 'mix'; IconSet = 'metallic'; Parts = @(@('uranium_238', 8), @('plutonium_239', 1)) }
}

$plans = @()
foreach ($item in $items) {
    $material = Split-IngotId $item

    if ($Kind -eq 'plain' -and $RampOverrides.ContainsKey($item)) {
        $sets = $RampOverrides[$item].IconSet
        $masks = Get-MaskPaths $sets
        if (-not $masks) { throw "the $sets icon set has no $($KindSpec.Masks[0])" }
        $plans += [pscustomobject]@{
            Item = $item; Material = $material; Key = '<ramp>'; Mode = 'ramp'
            Reason = ''; IconSet = $masks.IconSet; Render = $null; Mask = $masks
            Primary = $null; Secondary = $null; Override = $RampOverrides[$item]
        }
        continue
    }

    $key = Get-MaterialKey $materials $material
    $render = if ($key) { Join-Path $GtDump ($KindSpec.RenderPrefix + $key + '_ingot.png') } else { $null }
    $mode = 'keep'
    $reason = ''
    $iconSet = 'dull'
    if (-not $key) {
        $reason = "material '$material' does not exist in GregTech"
    } elseif ($render -and (Test-Path -LiteralPath $render)) {
        $mode = 'gt'
    } else {
        $iconSet = $materials[$key].IconSet
        $mask = Get-MaskPaths $iconSet
        if (-not $mask) {
            $reason = "no $($KindSpec.Masks[0]) under icon set '$iconSet' (or its parents)"
        } elseif (-not $materials[$key].Primary) {
            $reason = "GregTech's '$key' declares no colour"
        } else {
            $mode = 'tint'
            $iconSet = $mask.IconSet
        }
    }
    $plans += [pscustomobject]@{
        Item = $item; Material = $material; Key = $key; Mode = $mode
        Reason = $reason; IconSet = $iconSet; Render = $render
        Mask = $(if ($mode -eq 'tint') { Get-MaskPaths $iconSet } else { $null })
        Primary = $(if ($key) { $materials[$key].Primary } else { $null })
        Secondary = $(if ($key) { $materials[$key].Secondary } else { $null })
        Override = $null
    }
}

if ($Discover) {
    'materials parsed : {0}' -f $materials.Count
    'MI {0} items    : {1}' -f $KindSpec.Label, $items.Count
    '  gt   : {0}' -f (@($plans | Where-Object { $_.Mode -eq 'gt' }).Count)
    '  tint : {0}' -f (@($plans | Where-Object { $_.Mode -eq 'tint' }).Count)
    '  ramp : {0}' -f (@($plans | Where-Object { $_.Mode -eq 'ramp' }).Count)
    '  keep : {0}' -f (@($plans | Where-Object { $_.Mode -eq 'keep' }).Count)
    foreach ($plan in $plans) {
        '  {0,-30} {1,-5} {2}' -f $plan.Item, $plan.Mode, $(if ($plan.Mode -eq 'keep') { $plan.Reason } else { "$($plan.Key) [$($plan.IconSet)]" })
    }
    return
}

if (-not $All -and -not $Name) {
    $pending = if ($Kind -eq 'hot') { @('titanium_hot_ingot') } else { @('steel_ingot') }
    $plans = @($plans | Where-Object { $pending -contains $_.Item })
    if (-not $plans) { throw "nothing matched the review batch; pass -All or -Name" }
}

# ---------------------------------------------------------------- write

$done = 0
$skipped = 0
foreach ($plan in $plans) {
    if ($plan.Mode -eq 'keep') {
        ' == {0} : keep MI art -- {1}' -f $plan.Item, $plan.Reason
        $skipped++
        continue
    }
    $target = Join-Path $PackItemDir ($plan.Item + '.png')
    $relative = 'modern_industrialization/textures/item/' + $plan.Item + '.png'
    if ($WhatIf) {
        ' ?? {0} : {1}' -f $plan.Item, $plan.Mode
        continue
    }
    Backup-File $target $relative
    $bitmap = $null
    if ($plan.Mode -eq 'gt') {
        $render = Read-Bitmap $plan.Render
        try {
            Test-CleanUpscale $render $plan.Render
            $bitmap = [System.Drawing.Bitmap]::new($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            for ($y = 0; $y -lt $Size; $y++) {
                for ($x = 0; $x -lt $Size; $x++) { $bitmap.SetPixel($x, $y, $render.GetPixel($x * $Scale, $y * $Scale)) }
            }
        } finally { $render.Dispose() }
    } elseif ($plan.Mode -eq 'ramp') {
        $override = $plan.Override
        $ramp = $null
        if ($override.Source -eq 'texture') {
            $ramp = Get-RampFromTexture $override.Value $RampSteps
        } else {
            $parts = @($override.Parts)
            $ramp = Get-RampFromGtIngot $parts[0][0] $RampSteps
            for ($i = 1; $i -lt $parts.Count; $i++) {
                $other = Get-RampFromGtIngot $parts[$i][0] $RampSteps
                $ramp = Mix-Ramp $ramp $other ([double] $parts[$i][1]) ([double] $parts[0][1])
            }
        }
        $white = Get-WhiteComposite $plan.Mask.Paths
        try { $bitmap = New-RampTexture $white $ramp } finally { $white.Dispose() }
    } else {
        $bitmap = New-IngotTexture $plan.Mask.Paths $plan.Primary $plan.Secondary
    }
    try {
        Save-Bitmap $bitmap ($target)
        $written = Get-Item -LiteralPath $target
        $check = Read-Bitmap $target
        try { $stats = Get-Stats $check } finally { $check.Dispose() }
        if ($stats.Opaque -lt $KindSpec.MinOpaque) { throw "$($plan.Item) only has $($stats.Opaque) opaque pixel(s)" }
        $md5 = (Get-FileHash -LiteralPath $target -Algorithm MD5).Hash
        ' {0,-30} {1,4} B  {2}  {3,3} px, {4,2} tone(s)  {5}' -f $plan.Item, $written.Length, $md5, $stats.Opaque, $stats.Tones, $plan.Mode
        $done++
    } finally { $bitmap.Dispose() }
}

if ($WhatIf) { 'WHATIF: nothing written'; return }
'{0} DONE: {1} {2}(s) rebuilt, {3} kept on MI art' -f $KindSpec.Label.ToUpperInvariant(), $done, $KindSpec.Label, $skipped
