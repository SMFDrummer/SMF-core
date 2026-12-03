<#
    Rings: Modern Industrialization's <material>_ring, rebuilt from GregTech's ring.

    GregTech's ring is three layers, and the icon sets override pieces of each other rather than
    redefining the whole model (assets/gtceu/models/item/material_sets/<set>/ring.json in the jar):

        dull        layer0 dull/ring            layer1 dull/ring_secondary    layer2 dull/ring_overlay
        shiny       layer0 shiny/ring           layer1 shiny/ring_secondary   layer2 dull/ring_overlay
        metallic    parent dull,                layer2 overridden to shiny/ring_overlay
        bright      parent shiny,               layer2 overridden to bright/ring_overlay

    That is why a metallic material like invar keeps the dull body shape but picks up the shiny
    highlight: the layer files do not follow one parent chain, they are stitched per layer.

    Two ways to build one:

        gt    a 128x128 <material>_ring.png render exists in the dump. Verified to be an exact 8x
              nearest-neighbour upscale, then sampled -> pixel-identical to the game.
        tint  no render. The three masks above, tinted with the material's primary and secondary
              colour; the overlay layer is out of getLayerARGB's range, so it stays white.

    Usage:
        powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-rings.ps1 -List
        ... -Name invar_ring -WhatIf
        ... (no -Name: every ring)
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
$GtMatDir   = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials'
$PackRoot   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$PackItems  = Join-Path $PackRoot 'assets/modern_industrialization/textures/item'
$BackupRoot = Join-Path $env:TEMP 'rings-before'

. (Join-Path $PSScriptRoot 'material-alias.ps1')

# Per icon set, which file backs each layer — copied from the models in the jar, not guessed.
$LayerPlan = @{
    'dull'     = @(@('dull', 'ring.png'), @('dull', 'ring_secondary.png'), @('dull', 'ring_overlay.png'))
    'shiny'    = @(@('shiny', 'ring.png'), @('shiny', 'ring_secondary.png'), @('dull', 'ring_overlay.png'))
    'metallic' = @(@('dull', 'ring.png'), @('dull', 'ring_secondary.png'), @('shiny', 'ring_overlay.png'))
    'bright'   = @(@('shiny', 'ring.png'), @('shiny', 'ring_secondary.png'), @('bright', 'ring_overlay.png'))
}

$Table = [ordered]@{
    'aluminum_ring'        = @{ Material = 'aluminum' }
    'bronze_ring'          = @{ Material = 'bronze' }
    'copper_ring'          = @{ Material = 'copper' }
    'gold_ring'            = @{ Material = 'gold' }
    'invar_ring'           = @{ Material = 'invar' }
    'iron_ring'            = @{ Material = 'iron' }
    'stainless_steel_ring' = @{ Material = 'stainless_steel' }
    'steel_ring'           = @{ Material = 'steel' }
    'tin_ring'             = @{ Material = 'tin' }
    'titanium_ring'        = @{ Material = 'titanium' }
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
            $table[$id] = @{ Primary = $primary; Secondary = $secondary; IconSet = Get-MaterialIconSet $body }
        }
    }
    return $table
}

$Materials = Get-MaterialTable

function Read-Bitmap {
    param([string] $Path)
    return [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)
}

function Save-Bitmap {
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path)
    $scratch = Join-Path $env:TEMP ('ring-' + [guid]::NewGuid().ToString('N') + '.png')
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

function Convert-HexToBytes {
    param([string] $Hex)
    if ([string]::IsNullOrEmpty($Hex)) { return @(255, 255, 255) }
    return @(
        [Convert]::ToInt32($Hex.Substring(0, 2), 16),
        [Convert]::ToInt32($Hex.Substring(2, 2), 16),
        [Convert]::ToInt32($Hex.Substring(4, 2), 16)
    )
}

function Get-TintedRing {
    # layer0 x primary, layer1 x secondary, layer2 untinted (getLayerARGB(2) is out of range -> -1).
    param([string] $IconSet, [int[]] $Primary, [int[]] $Secondary)
    $plan = $LayerPlan[$IconSet]
    if (-not $plan) { throw "no ring layer plan for icon set '$IconSet'" }
    $out = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $tints = @($Primary, $Secondary, @(255, 255, 255))
    for ($layer = 0; $layer -lt 3; $layer++) {
        $path = Join-Path (Join-Path $GtMasks $plan[$layer][0]) $plan[$layer][1]
        if (-not (Test-Path -LiteralPath $path)) { throw "missing mask $path" }
        $bitmap = Read-Bitmap $path
        try {
            if ($bitmap.Width -ne 16 -or $bitmap.Height -ne 16) {
                throw "$path is $($bitmap.Width)x$($bitmap.Height); a 16xN animation cannot be flattened into a single item"
            }
            $tint = $tints[$layer]
            for ($y = 0; $y -lt 16; $y++) {
                for ($x = 0; $x -lt 16; $x++) {
                    $source = $bitmap.GetPixel($x, $y)
                    if ($source.A -eq 0) { continue }
                    $under = $out.GetPixel($x, $y)
                    $alpha = $source.A / 255.0
                    $newAlpha = $alpha + ($under.A / 255.0) * (1 - $alpha)
                    if ($newAlpha -le 0) { continue }
                    # vanilla multiplies the texture RGB by the tint; alpha survives untouched.
                    $red   = [int][math]::Min(255, [math]::Round($source.R * $tint[0] / 255.0))
                    $green = [int][math]::Min(255, [math]::Round($source.G * $tint[1] / 255.0))
                    $blue  = [int][math]::Min(255, [math]::Round($source.B * $tint[2] / 255.0))
                    $mix = {
                        param($top, $bottom)
                        [int][math]::Round(($top * $alpha + $bottom * ($under.A / 255.0) * (1 - $alpha)) / $newAlpha)
                    }
                    $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(
                        [int][math]::Round($newAlpha * 255),
                        (& $mix $red $under.R), (& $mix $green $under.G), (& $mix $blue $under.B)))
                }
            }
        }
        finally { $bitmap.Dispose() }
    }
    return $out
}

# ---- plan ----

$plan = @()
foreach ($id in $Table.Keys) {
    $spec = $Table[$id]
    if ($Name -and ($Name -notcontains $id)) { continue }
    $key = Get-MaterialKey $Materials $spec.Material
    $render = if ($key) { Join-Path $GtDump ($key + '_ring.png') } else { $null }
    $hasRender = $render -and (Test-Path -LiteralPath $render)
    $iconSet = if ($key) { $Materials[$key].IconSet } else { 'dull' }
    $mode = if ($hasRender) { 'gt' } elseif ($key) { 'tint' } else { 'skip' }
    $plan += [pscustomobject]@{
        Id = $id; Material = $spec.Material; GtId = $key; Mode = $mode
        IconSet = $iconSet; Render = $render
    }
}

# The dump render wins whenever it exists; the tinted ones are independent, so order is free.
$plan = @(@($plan | Where-Object { $_.Mode -eq 'gt' }) + @($plan | Where-Object { $_.Mode -ne 'gt' }))

if ($List) {
    Write-Host ''
    Write-Host ("materials parsed : {0}" -f $Materials.Count)
    Write-Host ("rings            : {0}" -f $plan.Count)
    Write-Host ''
    foreach ($entry in $plan) {
        $hint = if ($entry.GtId) { $Materials[$entry.GtId].Primary } else { '-' }
        $sec  = if ($entry.GtId -and $Materials[$entry.GtId].Secondary) { $Materials[$entry.GtId].Secondary } else { '(same)' }
        Write-Host ("   {0,-22} {1,-4} {2,-16} {3,-7} {4} / {5}" -f $entry.Id, $entry.Mode,
            $(if ($entry.GtId) { $entry.GtId } else { '-' }), $entry.IconSet, $hint, $sec)
    }
    Write-Host ''
    Write-Host ("   gt {0} / tint {1} / skip {2}" -f
        @($plan | Where-Object { $_.Mode -eq 'gt' }).Count,
        @($plan | Where-Object { $_.Mode -eq 'tint' }).Count,
        @($plan | Where-Object { $_.Mode -eq 'skip' }).Count)
    exit 0
}

# ---- build ----

$written = 0
$errors = @()
foreach ($entry in $plan) {
    if ($entry.Mode -eq 'skip') {
        Write-Host ("   {0,-22} kept on MI art (no GregTech counterpart)" -f $entry.Id)
        continue
    }
    $target = Join-Path $PackItems ($entry.Id + '.png')
    $bitmap = $null
    $note = ''

    switch ($entry.Mode) {
        'gt' {
            Assert-Clean8x $entry.Render
            $bitmap = Get-SampledRender $entry.Render
            $note = $entry.GtId
        }
        'tint' {
            $primary = Convert-HexToBytes $Materials[$entry.GtId].Primary
            $secondaryHex = $Materials[$entry.GtId].Secondary
            if (-not $secondaryHex) { $secondaryHex = $Materials[$entry.GtId].Primary }
            $secondary = Convert-HexToBytes $secondaryHex
            $bitmap = Get-TintedRing $entry.IconSet $primary $secondary
            $note = ('#{0:X2}{1:X2}{2:X2} / #{3:X2}{4:X2}{5:X2}' -f $primary[0], $primary[1], $primary[2], $secondary[0], $secondary[1], $secondary[2])
        }
    }
    if (-not $bitmap) { continue }

    $opaque = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) { if ($bitmap.GetPixel($x, $y).A -ge 128) { $opaque++ } }
    }
    if ($opaque -lt 20) { $errors += "$($entry.Id): only $opaque opaque pixel(s)" }

    if ($WhatIf) {
        $scratch = Join-Path $env:TEMP ('ring-dry-' + $entry.Id + '.png')
        $bitmap.Save($scratch, [System.Drawing.Imaging.ImageFormat]::Png)
        $bytes = (Get-Item $scratch).Length
        Remove-Item -LiteralPath $scratch -Force
        Write-Host ("   {0,-22} would write {1,5} B  {2,2} px  {3,-4} {4}" -f $entry.Id, $bytes, $opaque, $entry.Mode, $note)
    } else {
        Backup-File $target ('modern_industrialization/textures/item/' + $entry.Id + '.png')
        Save-Bitmap $bitmap $target
        $written++
        Write-Host ("   {0,-22} {1,5} B  {2,2} px  {3,-4} {4}" -f $entry.Id, (Get-Item $target).Length, $opaque, $entry.Mode, $note)
    }
    $bitmap.Dispose()
}

Write-Host ''
if ($errors.Count -gt 0) {
    foreach ($line in $errors) { Write-Host "  ERROR $line" -ForegroundColor Red }
    Write-Host 'RING PORT FAILED'
    exit 1
}
if ($WhatIf) {
    Write-Host 'RING PORT DRY RUN: nothing written'
} else {
    Write-Host ("RING PORT DONE: {0} ring(s) rebuilt from GregTech's ring" -f $written)
}
