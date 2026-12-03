<#
    Nuggets: Modern Industrialization's <material>_nugget, rebuilt from GregTech's nugget.

    GregTech does not have one nugget shape -- each icon set carries its own, and the model stacks two
    or three layers:

        metallic / dull      layer0 nugget (primary)   layer1 nugget_secondary (secondary)
        shiny                the same plus layer2 nugget_overlay (untinted, out of range -> white)
        bright               parent shiny, layer2 swapped for bright/nugget_overlay
        radioactive          parent metallic, layer1 swapped for radioactive/nugget_secondary
                             (that one is a 16xN animation sheet)

    So the shape is not a choice we make: it comes from the material's own icon set. Two ways to get it:

        gt   a 128x128 <material>_nugget.png render exists in the dump. Verified to be an exact 8x
             nearest-neighbour upscale block by block, then sampled -> pixel-identical to the game.
        mix  Modern Industrialization only alloys (uranium / HEU / LEU / HEmox / LEmox). Same metallic
             white model, but the ramp is blended from the already ported nuggets in MI's own ratios:
             uranium 99 U238 : 1 U235, he_uranium 2:1, le_uranium 8:1,
             he_mox 2 U238 : 1 Pu, le_mox 8 U238 : 1 Pu.

    Usage:
        powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-nuggets.ps1 -List
        ... -Name steel_nugget -WhatIf
        ... (no -Name: every nugget)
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
$BackupRoot = Join-Path $env:TEMP 'nuggets-before'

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
            $table[$id] = @{ Primary = $primary; Secondary = $secondary; IconSet = Get-MaterialIconSet $body }
        }
    }
    return $table
}

$Materials = Get-MaterialTable

# MI's five uranium-family nuggets have no GregTech material, so they borrow the metallic white model and
# a ramp blended in MI's own ratio -- the same recipe the ingots use, so the two items agree.
$Table = [ordered]@{
    'aluminum_nugget'         = @{ Material = 'aluminum' }
    'annealed_copper_nugget'  = @{ Material = 'annealed_copper' }
    'antimony_nugget'         = @{ Material = 'antimony' }
    'battery_alloy_nugget'    = @{ Material = 'battery_alloy' }
    'beryllium_nugget'        = @{ Material = 'beryllium' }
    'bronze_nugget'           = @{ Material = 'bronze' }
    'chromium_nugget'         = @{ Material = 'chromium' }
    'copper_nugget'           = @{ Material = 'copper' }
    'cupronickel_nugget'      = @{ Material = 'cupronickel' }
    'electrum_nugget'         = @{ Material = 'electrum' }
    'he_mox_nugget'           = @{ Material = 'he_mox';       Mode = 'mix'; Parts = @(@('uranium_238', 2), @('plutonium', 1)) }
    'he_uranium_nugget'       = @{ Material = 'he_uranium';   Mode = 'mix'; Parts = @(@('uranium_238', 2), @('uranium_235', 1)) }
    'invar_nugget'            = @{ Material = 'invar' }
    'iridium_nugget'          = @{ Material = 'iridium' }
    'kanthal_nugget'          = @{ Material = 'kanthal' }
    'le_mox_nugget'           = @{ Material = 'le_mox';       Mode = 'mix'; Parts = @(@('uranium_238', 8), @('plutonium', 1)) }
    'le_uranium_nugget'       = @{ Material = 'le_uranium';   Mode = 'mix'; Parts = @(@('uranium_238', 8), @('uranium_235', 1)) }
    'lead_nugget'             = @{ Material = 'lead' }
    'nickel_nugget'           = @{ Material = 'nickel' }
    'platinum_nugget'         = @{ Material = 'platinum' }
    'plutonium_nugget'        = @{ Material = 'plutonium' }
    'silicon_nugget'          = @{ Material = 'silicon' }
    'silver_nugget'           = @{ Material = 'silver' }
    'stainless_steel_nugget'  = @{ Material = 'stainless_steel' }
    'steel_nugget'            = @{ Material = 'steel' }
    'superconductor_nugget'   = @{ Material = 'superconductor' }
    'tin_nugget'              = @{ Material = 'tin' }
    'titanium_nugget'         = @{ Material = 'titanium' }
    'tungsten_nugget'         = @{ Material = 'tungsten' }
    'uranium_235_nugget'      = @{ Material = 'uranium_235' }
    'uranium_238_nugget'      = @{ Material = 'uranium_238' }
    'uranium_nugget'          = @{ Material = 'uranium';      Mode = 'mix'; Parts = @(@('uranium_238', 99), @('uranium_235', 1)) }
}

function Read-Bitmap {
    param([string] $Path)
    return [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)
}

function Save-Bitmap {
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path)
    $scratch = Join-Path $env:TEMP ('nugget-' + [guid]::NewGuid().ToString('N') + '.png')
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

function Get-WhiteNugget {
    # layer0 and layer1 both painted white, composited bottom-up: that is the shape without any colour.
    param([string] $IconSet)
    $out = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    foreach ($file in @('nugget.png', 'nugget_secondary.png')) {
        $bitmap = Read-Bitmap (Get-MaskPath $IconSet $file)
        try {
            for ($y = 0; $y -lt 16; $y++) {
                for ($x = 0; $x -lt 16; $x++) {
                    $source = $bitmap.GetPixel($x, $y)
                    if ($source.A -eq 0) { continue }
                    $under = $out.GetPixel($x, $y)
                    $alpha = $source.A / 255.0
                    $newAlpha = $alpha + ($under.A / 255.0) * (1 - $alpha)
                    if ($newAlpha -le 0) { continue }
                    $mix = { param($top, $bottom) [int][math]::Round(($top * $alpha + $bottom * ($under.A / 255.0) * (1 - $alpha)) / $newAlpha) }
                    $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(
                        [int][math]::Round($newAlpha * 255), (& $mix $source.R $under.R), (& $mix $source.G $under.G), (& $mix $source.B $under.B)))
                }
            }
        }
        finally { $bitmap.Dispose() }
    }
    return $out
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

function Mix-Ramp {
    param([object[]] $Ramps, [int[]] $Weights)
    $total = 0.0
    foreach ($weight in $Weights) { $total += $weight }
    $mixed = @()
    for ($i = 0; $i -lt 8; $i++) {
        $r = 0.0; $g = 0.0; $b = 0.0
        for ($j = 0; $j -lt $Ramps.Count; $j++) {
            $factor = $Weights[$j] / $total
            $r += $Ramps[$j][$i][0] * $factor
            $g += $Ramps[$j][$i][1] * $factor
            $b += $Ramps[$j][$i][2] * $factor
        }
        $mixed += ,@([int][math]::Round($r), [int][math]::Round($g), [int][math]::Round($b))
    }
    return ,$mixed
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

function Get-RampedNugget {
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

# ---- plan ----

$plan = @()
foreach ($id in $Table.Keys) {
    $spec = $Table[$id]
    if ($Name -and ($Name -notcontains $id)) { continue }
    $material = $spec.Material
    $key = Get-MaterialKey $Materials $material
    $gtId = if ($key) { $key } else { $null }
    $mode = if ($spec.ContainsKey('Mode')) { $spec.Mode } else { 'gt' }
    $render = if ($gtId) { Join-Path $GtDump ($gtId + '_nugget.png') } else { $null }
    if ($mode -eq 'gt' -and -not ($render -and (Test-Path -LiteralPath $render))) { $mode = 'skip' }
    $iconSet = if ($gtId) { $Materials[$gtId].IconSet } else { 'metallic' }
    $plan += [pscustomobject]@{
        Id = $id; Material = $material; GtId = $gtId; Mode = $mode
        IconSet = $iconSet; Render = $render
        Parts = if ($spec.ContainsKey('Parts')) { $spec.Parts } else { $null }
    }
}

# The blended nuggets read their ramps out of the already ported ones, so every direct render has to be
# on disk before the first blend runs. Sorting by mode keeps that true no matter how the table is ordered.
$plan = @(@($plan | Where-Object { $_.Mode -eq 'gt' }) + @($plan | Where-Object { $_.Mode -ne 'gt' }))

if ($List) {
    Write-Host ''
    Write-Host ("materials parsed : {0}" -f $Materials.Count)
    Write-Host ("nuggets          : {0}" -f $plan.Count)
    Write-Host ''
    foreach ($entry in $plan) {
        Write-Host ("   {0,-26} {1,-4} {2,-16} {3}" -f $entry.Id, $entry.Mode,
            $(if ($entry.GtId) { $entry.GtId } else { '-' }), $entry.IconSet)
    }
    Write-Host ''
    Write-Host ("   gt {0} / mix {1} / skip {2}" -f
        @($plan | Where-Object { $_.Mode -eq 'gt' }).Count,
        @($plan | Where-Object { $_.Mode -eq 'mix' }).Count,
        @($plan | Where-Object { $_.Mode -eq 'skip' }).Count)
    exit 0
}

# ---- build ----

$written = 0
$errors = @()
foreach ($entry in $plan) {
    if ($entry.Mode -eq 'skip') {
        Write-Host ("   {0,-26} kept on MI art (no GregTech nugget render)" -f $entry.Id)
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
        'mix' {
            $ramps = @()
            $weights = @()
            foreach ($part in $entry.Parts) {
                $partFile = Join-Path $PackItems ($part[0] + '_nugget.png')
                if (-not (Test-Path -LiteralPath $partFile)) {
                    $errors += "$($entry.Id): $($part[0])_nugget.png is not in the pack yet"
                    continue
                }
                $ramps += ,(Get-RampFromTexture $partFile)
                $weights += [int]$part[1]
            }
            if ($ramps.Count -ne $entry.Parts.Count) { continue }
            $ramp = Mix-Ramp $ramps $weights
            $white = Get-WhiteNugget 'metallic'
            try { $bitmap = Get-RampedNugget $white $ramp }
            finally { $white.Dispose() }
            $note = 'mix ' + (($entry.Parts | ForEach-Object { '{0}x{1}' -f $_[1], $_[0] }) -join ' + ')
        }
    }
    if (-not $bitmap) { continue }

    $opaque = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) { if ($bitmap.GetPixel($x, $y).A -ge 128) { $opaque++ } }
    }
    if ($opaque -lt 20) { $errors += "$($entry.Id): only $opaque opaque pixel(s)" }

    if ($WhatIf) {
        $scratch = Join-Path $env:TEMP ('nugget-dry-' + $entry.Id + '.png')
        $bitmap.Save($scratch, [System.Drawing.Imaging.ImageFormat]::Png)
        $bytes = (Get-Item $scratch).Length
        Remove-Item -LiteralPath $scratch -Force
        Write-Host ("   {0,-26} would write {1,5} B  {2,2} px  {3,-4} {4}" -f $entry.Id, $bytes, $opaque, $entry.Mode, $note)
    } else {
        Backup-File $target ('modern_industrialization/textures/item/' + $entry.Id + '.png')
        Save-Bitmap $bitmap $target
        $written++
        Write-Host ("   {0,-26} {1,5} B  {2,2} px  {3,-4} {4}" -f $entry.Id, (Get-Item $target).Length, $opaque, $entry.Mode, $note)
    }
    $bitmap.Dispose()
}

Write-Host ''
if ($errors.Count -gt 0) {
    foreach ($line in $errors) { Write-Host "  ERROR $line" -ForegroundColor Red }
    Write-Host 'NUGGET PORT FAILED'
    exit 1
}
if ($WhatIf) {
    Write-Host 'NUGGET PORT DRY RUN: nothing written'
} else {
    Write-Host ("NUGGET PORT DONE: {0} nugget(s) rebuilt from GregTech's nugget" -f $written)
}
