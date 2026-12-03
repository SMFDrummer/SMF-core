<#
    Rods: Modern Industrialization's <material>_rod (18 of them, two of which are magnetised).

    GregTech's rod is three layers at most, and each icon set stitches its own combination
    (assets/gtceu/models/item/material_sets/<set>/rod.json in the jar):

        dull       layer0 dull/rod       layer1 dull/rod_secondary
        metallic   layer0 metallic/rod   layer1 metallic/rod_secondary
        shiny      layer0 shiny/rod      layer1 shiny/rod_secondary      layer2 shiny/rod_overlay
        bright     parent shiny,         layer2 overridden to bright/rod_overlay
        magnetic   parent metallic,      layer2 = magnetic/magnetic_overlay

    The magnet mark lives in magnetic/magnetic_overlay.png: a 16x16 stamp with 20 opaque pixels in
    5 colours. getLayerARGB(2) is out of range for a one-colour material, i.e. -1, so that layer is
    never tinted -- the mark keeps its own red/grey.

    Four ways to build one:

        gt         a 128x128 <material>_rod.png render exists in the dump (clean 8x, sampled).
        gtMag      a 128x128 magnetic_<material>_rod.png render exists (already carries the mark).
        tint       no render: the icon set's masks tinted with the material's two colours.
        tintMag    no magnetic render: the tinted rod plus the magnetic overlay stamped on top.
        blend      Modern Industrialization only alloys (HEU / LEU / HEmox / LEmox). Metallic masks,
                   tinted with a colour pair averaged from the ingredients in MI's own ratio.

    Usage:
        powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-rods.ps1 -List
        ... -Name steel_rod_magnetic -WhatIf
        ... (no -Name: every rod)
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
$BackupRoot = Join-Path $env:TEMP 'rods-before'

. (Join-Path $PSScriptRoot 'material-alias.ps1')

# Which file backs each layer, copied from the models rather than guessed from a parent chain.
$LayerPlan = @{
    'dull'     = @(@('dull', 'rod.png'), @('dull', 'rod_secondary.png'))
    'metallic' = @(@('metallic', 'rod.png'), @('metallic', 'rod_secondary.png'))
    'shiny'    = @(@('shiny', 'rod.png'), @('shiny', 'rod_secondary.png'), @('shiny', 'rod_overlay.png'))
    'bright'   = @(@('shiny', 'rod.png'), @('shiny', 'rod_secondary.png'), @('bright', 'rod_overlay.png'))
    'magnetic' = @(@('metallic', 'rod.png'), @('metallic', 'rod_secondary.png'))
}
$MagneticOverlay = @('magnetic', 'magnetic_overlay.png')

$Table = [ordered]@{
    'aluminum_rod'               = @{ Material = 'aluminum' }
    'bronze_rod'                 = @{ Material = 'bronze' }
    'cadmium_rod'                = @{ Material = 'cadmium' }
    'copper_rod'                 = @{ Material = 'copper' }
    'gold_rod'                   = @{ Material = 'gold' }
    'he_mox_rod'                 = @{ Material = 'he_mox';     Mode = 'blend'; Parts = @(@('uranium_238', 2), @('plutonium', 1)) }
    'he_uranium_rod'             = @{ Material = 'he_uranium'; Mode = 'blend'; Parts = @(@('uranium_238', 2), @('uranium_235', 1)) }
    'invar_rod'                  = @{ Material = 'invar' }
    'iron_rod'                   = @{ Material = 'iron' }
    'le_mox_rod'                 = @{ Material = 'le_mox';     Mode = 'blend'; Parts = @(@('uranium_238', 8), @('plutonium', 1)) }
    'le_uranium_rod'             = @{ Material = 'le_uranium'; Mode = 'blend'; Parts = @(@('uranium_238', 8), @('uranium_235', 1)) }
    'stainless_steel_rod'        = @{ Material = 'stainless_steel' }
    'stainless_steel_rod_magnetic' = @{ Material = 'stainless_steel'; Magnetic = $true }
    'steel_rod'                  = @{ Material = 'steel' }
    'steel_rod_magnetic'         = @{ Material = 'steel';        Magnetic = $true }
    'tin_rod'                    = @{ Material = 'tin' }
    'titanium_rod'               = @{ Material = 'titanium' }
    'uranium_rod'                = @{ Material = 'uranium';   Mode = 'blend'; Parts = @(@('uranium_238', 99), @('uranium_235', 1)) }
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
    $scratch = Join-Path $env:TEMP ('rod-' + [guid]::NewGuid().ToString('N') + '.png')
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

function Mix-Colour {
    param([object[]] $Colours, [int[]] $Weights)
    $total = 0.0
    foreach ($w in $Weights) { $total += $w }
    $out = @(0, 0, 0)
    for ($channel = 0; $channel -lt 3; $channel++) {
        $sum = 0.0
        for ($i = 0; $i -lt $Colours.Count; $i++) { $sum += $Colours[$i][$channel] * ($Weights[$i] / $total) }
        $out[$channel] = [int][math]::Round($sum)
    }
    return $out
}

function Add-Layer {
    # Composites one mask onto $Target, tinted if a tint is supplied (vanilla: texture x tint / 255).
    param([System.Drawing.Bitmap] $Target, [System.Drawing.Bitmap] $Mask, $Tint)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $source = $Mask.GetPixel($x, $y)
            if ($source.A -eq 0) { continue }
            $red = $source.R; $green = $source.G; $blue = $source.B
            if ($null -ne $Tint) {
                $red   = [int][math]::Min(255, [math]::Round($source.R * $Tint[0] / 255.0))
                $green = [int][math]::Min(255, [math]::Round($source.G * $Tint[1] / 255.0))
                $blue  = [int][math]::Min(255, [math]::Round($source.B * $Tint[2] / 255.0))
            }
            $under = $Target.GetPixel($x, $y)
            $alpha = $source.A / 255.0
            $newAlpha = $alpha + ($under.A / 255.0) * (1 - $alpha)
            if ($newAlpha -le 0) { continue }
            $mix = {
                param($top, $bottom)
                [int][math]::Round(($top * $alpha + $bottom * ($under.A / 255.0) * (1 - $alpha)) / $newAlpha)
            }
            $Target.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(
                [int][math]::Round($newAlpha * 255),
                (& $mix $red $under.R), (& $mix $green $under.G), (& $mix $blue $under.B)))
        }
    }
}

function Get-TintedRod {
    param([string] $IconSet, [int[]] $Primary, [int[]] $Secondary, [bool] $Magnetic)
    $plan = $LayerPlan[$IconSet]
    if (-not $plan) { throw "no rod layer plan for icon set '$IconSet'" }
    $out = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $tints = @($Primary, $Secondary, @(255, 255, 255))
    for ($layer = 0; $layer -lt $plan.Count; $layer++) {
        $path = Join-Path (Join-Path $GtMasks $plan[$layer][0]) $plan[$layer][1]
        if (-not (Test-Path -LiteralPath $path)) { throw "missing mask $path" }
        $mask = Read-Bitmap $path
        try {
            if ($mask.Width -ne 16 -or $mask.Height -ne 16) {
                throw "$path is $($mask.Width)x$($mask.Height); a 16xN animation cannot be flattened into one item"
            }
            Add-Layer $out $mask $tints[$layer]
        }
        finally { $mask.Dispose() }
    }
    if ($Magnetic) {
        $mark = Read-Bitmap (Join-Path (Join-Path $GtMasks $MagneticOverlay[0]) $MagneticOverlay[1])
        try { Add-Layer $out $mark $null }   # untinted: the mark keeps its own colours
        finally { $mark.Dispose() }
    }
    return $out
}

# ---- plan ----

$plan = @()
foreach ($id in $Table.Keys) {
    $spec = $Table[$id]
    if ($Name -and ($Name -notcontains $id)) { continue }
    $key = Get-MaterialKey $Materials $spec.Material
    $magnetic = [bool]$spec.Magnetic
    $iconSet = if ($key) { $Materials[$key].IconSet } else { 'metallic' }
    $render = $null
    if ($key) {
        $render = if ($magnetic) { Join-Path $GtDump ('magnetic_' + $key + '_rod.png') }
                  else           { Join-Path $GtDump ($key + '_rod.png') }
    }
    if (-not $magnetic -and $key -and -not $spec.ContainsKey('Mode')) {
        # a plain rod still falls back to a magnetic render? no -- only look at the plain one.
    }
    $hasRender = $render -and (Test-Path -LiteralPath $render)
    $plainPorted = Join-Path $PackItems ($spec.Material + '_rod.png')
    if ($hasRender) { $mode = if ($magnetic) { 'gtMag' } else { 'gt' } }
    elseif ($spec.ContainsKey('Mode')) { $mode = 'blend' }
    elseif ($magnetic -and (Test-Path -LiteralPath $plainPorted)) { $mode = 'stampMag' }
    elseif ($key) { $mode = if ($magnetic) { 'tintMag' } else { 'tint' } }
    else { $mode = 'skip' }
    $plan += [pscustomobject]@{
        Id = $id; Material = $spec.Material; GtId = $key; Mode = $mode
        IconSet = $iconSet; Render = $render; Magnetic = $magnetic
        Parts = if ($spec.ContainsKey('Parts')) { $spec.Parts } else { $null }
    }
}

$order = @{ 'gt' = 0; 'gtMag' = 1; 'stampMag' = 2; 'tint' = 3; 'tintMag' = 4; 'blend' = 5; 'skip' = 6 }
$plan = @($plan | Sort-Object -Property @{ Expression = { $order[$_.Mode] } })

if ($List) {
    Write-Host ''
    Write-Host ("materials parsed : {0}" -f $Materials.Count)
    Write-Host ("rods             : {0}" -f $plan.Count)
    Write-Host ''
    foreach ($entry in $plan) {
        Write-Host ("   {0,-30} {1,-7} {2,-16} {3}" -f $entry.Id, $entry.Mode,
            $(if ($entry.GtId) { $entry.GtId } else { '-' }), $entry.IconSet)
    }
    Write-Host ''
    Write-Host ("   gt {0} / gtMag {1} / tint {2} / tintMag {3} / blend {4}" -f
        @($plan | Where-Object { $_.Mode -eq 'gt' }).Count,
        @($plan | Where-Object { $_.Mode -eq 'gtMag' }).Count,
        @($plan | Where-Object { $_.Mode -eq 'tint' }).Count,
        @($plan | Where-Object { $_.Mode -eq 'tintMag' }).Count,
        @($plan | Where-Object { $_.Mode -eq 'blend' }).Count)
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
        { $_ -in @('gt', 'gtMag') } {
            Assert-Clean8x $entry.Render
            $bitmap = Get-SampledRender $entry.Render
            $note = [System.IO.Path]::GetFileNameWithoutExtension($entry.Render)
        }
        { $_ -in @('tint', 'tintMag') } {
            $primary = Convert-HexToBytes $Materials[$entry.GtId].Primary
            $secondaryHex = $Materials[$entry.GtId].Secondary
            if (-not $secondaryHex) { $secondaryHex = $Materials[$entry.GtId].Primary }
            $secondary = Convert-HexToBytes $secondaryHex
            $bitmap = Get-TintedRod $entry.IconSet $primary $secondary $entry.Magnetic
            $note = ('#{0:X2}{1:X2}{2:X2} / #{3:X2}{4:X2}{5:X2}{6}' -f $primary[0], $primary[1], $primary[2],
                $secondary[0], $secondary[1], $secondary[2], $(if ($entry.Magnetic) { ' + magnet' } else { '' }))
        }
        'stampMag' {
            # Reuse the already ported plain rod so the pair differs by the mark and nothing else: a
            # mask-built twin would carry its own shading and drift away from the sampled one.
            $plain = Join-Path $PackItems ($entry.Material + '_rod.png')
            $base = Read-Bitmap $plain
            try {
                $bitmap = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
                for ($y = 0; $y -lt 16; $y++) {
                    for ($x = 0; $x -lt 16; $x++) { $bitmap.SetPixel($x, $y, $base.GetPixel($x, $y)) }
                }
            }
            finally { $base.Dispose() }
            $mark = Read-Bitmap (Join-Path (Join-Path $GtMasks $MagneticOverlay[0]) $MagneticOverlay[1])
            try { Add-Layer $bitmap $mark $null }
            finally { $mark.Dispose() }
            $note = [System.IO.Path]::GetFileName($plain) + ' + magnet'
        }
        'blend' {
            $colours = @(); $secondaries = @(); $weights = @()
            $missing = $false
            foreach ($part in $entry.Parts) {
                $partKey = Get-MaterialKey $Materials $part[0]
                if (-not $partKey) { $errors += "$($entry.Id): no GregTech material '$($part[0])'"; $missing = $true; continue }
                $colours   += ,(Convert-HexToBytes $Materials[$partKey].Primary)
                $secondaryHex = $Materials[$partKey].Secondary
                if (-not $secondaryHex) { $secondaryHex = $Materials[$partKey].Primary }
                $secondaries += ,(Convert-HexToBytes $secondaryHex)
                $weights   += [int]$part[1]
            }
            if ($missing) { continue }
            $primary = Mix-Colour $colours $weights
            $secondary = Mix-Colour $secondaries $weights
            $bitmap = Get-TintedRod 'metallic' $primary $secondary $entry.Magnetic
            $note = ('blend ' + (($entry.Parts | ForEach-Object { '{0}x{1}' -f $_[1], $_[0] }) -join ' + '))
        }
    }
    if (-not $bitmap) { continue }

    $opaque = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) { if ($bitmap.GetPixel($x, $y).A -ge 128) { $opaque++ } }
    }
    if ($opaque -lt 20) { $errors += "$($entry.Id): only $opaque opaque pixel(s)" }

    if ($WhatIf) {
        $scratch = Join-Path $env:TEMP ('rod-dry-' + $entry.Id + '.png')
        $bitmap.Save($scratch, [System.Drawing.Imaging.ImageFormat]::Png)
        $bytes = (Get-Item $scratch).Length
        Remove-Item -LiteralPath $scratch -Force
        Write-Host ("   {0,-30} would write {1,5} B  {2,2} px  {3,-7} {4}" -f $entry.Id, $bytes, $opaque, $entry.Mode, $note)
    } else {
        Backup-File $target ('modern_industrialization/textures/item/' + $entry.Id + '.png')
        Save-Bitmap $bitmap $target
        $written++
        Write-Host ("   {0,-30} {1,5} B  {2,2} px  {3,-7} {4}" -f $entry.Id, (Get-Item $target).Length, $opaque, $entry.Mode, $note)
    }
    $bitmap.Dispose()
}

Write-Host ''
if ($errors.Count -gt 0) {
    foreach ($line in $errors) { Write-Host "  ERROR $line" -ForegroundColor Red }
    Write-Host 'ROD PORT FAILED'
    exit 1
}
if ($WhatIf) {
    Write-Host 'ROD PORT DRY RUN: nothing written'
} else {
    Write-Host ("ROD PORT DONE: {0} rod(s) rebuilt from GregTech's rod" -f $written)
}
