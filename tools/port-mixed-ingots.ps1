<#
.SYNOPSIS
    Builds Modern Industrialization's three-layer "mixed ingot" sprites from a white model taken
    from Modern Industrialization's own art, coloured band by band.

.DESCRIPTION
    MI's mixed ingots (`mixed_ingot_blastproof`, `mixed_ingot_iridium`) are a stack of three slabs,
    so neither GregTech's single ingot nor the double-ingot white model fits. The white model is
    derived from MI's own `mixed_ingot_blastproof` sprite, which is the authoritative shape:

        band 0  y 0..8    the top slab, seen almost face on
        band 1  y 9..13   the middle slab, only its front face shows
        band 2  y 14..15  the bottom slab, a sliver of shadow

    Those boundaries come from the art: rows 0-8 are warm, 9-13 go bright grey, 14-15 fall back to
    a dark warm sliver. Within each band the luminance is re-normalised, which is what makes one
    white model usable for any set of three colours.

    Colour sources:
      mixed_ingot_blastproof  tungsten - titanium - stainless steel (the alloy MI mixes)
      mixed_ingot_iridium     blastproof casing - iridium - blastproof casing

.PARAMETER Name
    Only rebuild these items.

.PARAMETER WhatIf
    Report what would be written without touching the pack.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools/port-mixed-ingots.ps1 -WhatIf
#>
[CmdletBinding()]
param(
    [string[]] $Name,

    [switch] $WhatIf
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path $PSScriptRoot -Parent

$PackRoot   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization'
$PackItem   = Join-Path $PackRoot 'textures/item'
$PackBlock  = Join-Path $PackRoot 'textures/block'
$Size       = 16
$RampSteps  = 8

# The ingot is drawn as a skewed stack, so its slabs are separated by lines that run diagonally,
# Along u = x + 3y the art falls into three runs: the top ingots own face pair ends at 39,
# the magenta middle slab occupies 40..46, and the grey bottom slab owns everything from 47.
# are the seams. Anything below 28 is the top slab, 28..39 the middle one, 40 and up the bottom.
$SlabWeight = 3
$Slabs = @(
    @{ Min = -1000; Max = 39 },
    @{ Min = 40;    Max = 46 },
    @{ Min = 47;    Max = 1000 }
)

function Get-SlabIndex {
    param([int] $X, [int] $Y)
    $u = $X + ($SlabWeight * $Y)
    for ($i = 0; $i -lt $Slabs.Count; $i++) {
        if ($u -ge $Slabs[$i].Min -and $u -le $Slabs[$i].Max) { return $i }
    }
    return ($Slabs.Count - 1)
}

$Table = [ordered]@{
    'mixed_ingot_blastproof' = @(
        @{ Kind = 'item'; Name = 'tungsten_ingot' },
        @{ Kind = 'item'; Name = 'titanium_ingot' },
        @{ Kind = 'item'; Name = 'stainless_steel_ingot' }
    )
    'mixed_ingot_iridium' = @(
        @{ Kind = 'block'; Name = 'blastproof_casing' },
        @{ Kind = 'item';  Name = 'iridium_ingot' },
        @{ Kind = 'block'; Name = 'blastproof_casing' }
    )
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
    $scratch = Join-Path $env:TEMP ('mixed-' + [System.IO.Path]::GetFileName($Path))
    if (Test-Path -LiteralPath $scratch) { Remove-Item -LiteralPath $scratch -Force }
    $Bitmap.Save($scratch, [System.Drawing.Imaging.ImageFormat]::Png)
    Move-Item -LiteralPath $scratch -Destination $Path -Force
}

function Backup-File {
    param([string] $Path, [string] $Relative)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $target = Join-Path (Join-Path $env:TEMP 'mixed-ingots-before') $Relative
    if (Test-Path -LiteralPath $target) { return }
    $folder = Split-Path $target -Parent
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $target -Force
}

function Expand-MiTextures {
    param([string[]] $Items)
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $roots = @()
    if ($env:GRADLE_USER_HOME) { $roots += $env:GRADLE_USER_HOME }
    $roots += 'D:\.env\.gradle'
    $roots += (Join-Path $env:USERPROFILE '.gradle')
    $jar = $null
    foreach ($root in ($roots | Select-Object -Unique)) {
        $modules = Join-Path $root 'caches/modules-2/files-2.1/aztech/Modern-Industrialization'
        if (-not (Test-Path -LiteralPath $modules)) { continue }
        $candidate = Get-ChildItem -LiteralPath $modules -Recurse -Filter 'Modern-Industrialization-*.jar' -File |
            Where-Object { $_.Name -notlike '*-sources.jar' } |
            Sort-Object -Property Length -Descending | Select-Object -First 1
        if ($candidate) { $jar = $candidate.FullName; break }
    }
    if (-not $jar) { throw "Modern Industrialization's jar was not found under any gradle cache" }
    $scratch = Join-Path $env:TEMP 'mi-mixed-ingots'
    if (Test-Path -LiteralPath $scratch) { Remove-Item -LiteralPath $scratch -Recurse -Force }
    New-Item -ItemType Directory -Path $scratch -Force | Out-Null
    $zip = [System.IO.Compression.ZipFile]::OpenRead($jar)
    try {
        $paths = @()
        foreach ($item in $Items) {
            $entry = $zip.Entries | Where-Object { $_.FullName -eq "assets/modern_industrialization/textures/item/$item.png" }
            if (-not $entry) { throw "$item is not inside $([System.IO.Path]::GetFileName($jar))" }
            $out = Join-Path $scratch ($item + '.png')
            [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $out, $true)
            $paths += $out
        }
    } finally { $zip.Dispose() }
    return @($paths)
}

function Get-Ramp {
    param([string] $Path, [int] $Count)
    $bitmap = Read-Bitmap $Path
    try {
        $samples = @()
        for ($y = 0; $y -lt $bitmap.Height; $y++) {
            for ($x = 0; $x -lt $bitmap.Width; $x++) {
                $p = $bitmap.GetPixel($x, $y)
                if ($p.A -lt 128) { continue }
                $lum = (0.299 * $p.R) + (0.587 * $p.G) + (0.114 * $p.B)
                $samples += [pscustomobject]@{ R = $p.R; G = $p.G; B = $p.B; Lum = $lum }
            }
        }
        if (-not $samples) { throw "no opaque pixel in $Path" }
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
            $ramp += ,@($unique[$index].R, $unique[$index].G, $unique[$index].B)
        }
        return ,$ramp
    } finally { $bitmap.Dispose() }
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

# Turns MI's mixed ingot art into a greyscale white model: same alpha, and the luminance is
# re-normalised inside each slab (the diagonal bands, see Get-SlabIndex) so all three use the full
# 0..1 range. The slabs' mean luminances come back too, so the painted result can keep the art's
# own light: the top slab's face stays the bright one and the middle one stays shadowed.
function New-WhiteModel {
    param([System.Drawing.Bitmap] $Art)
    $min = @(255.0, 255.0, 255.0)
    $max = @(0.0, 0.0, 0.0)
    $sum = @(0.0, 0.0, 0.0)
    $count = @(0, 0, 0)
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $p = $Art.GetPixel($x, $y)
            if ($p.A -eq 0) { continue }
            $b = Get-SlabIndex $x $y
            $lum = (0.299 * $p.R) + (0.587 * $p.G) + (0.114 * $p.B)
            if ($lum -lt $min[$b]) { $min[$b] = $lum }
            if ($lum -gt $max[$b]) { $max[$b] = $lum }
            $sum[$b] += $lum
            $count[$b]++
        }
    }
    $means = @()
    for ($b = 0; $b -lt $Slabs.Count; $b++) {
        $means += $(if ($count[$b] -gt 0) { $sum[$b] / $count[$b] } else { 0.0 })
    }
    # One ramp for the whole sprite on purpose: MI's art already carries the 3D shading, and
    # stretching each slab on its own flattens the middle wedge into a uniform strip. With a single
    # global range every slab keeps its lit face and its shadowed side, which is what makes the
    # three read as stacked ingots rather than as three painted bands.
    $globalMin = ($min | Measure-Object -Minimum).Minimum
    $globalMax = ($max | Measure-Object -Maximum).Maximum
    $white = [System.Drawing.Bitmap]::new($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $p = $Art.GetPixel($x, $y)
            if ($p.A -eq 0) { continue }
            $span = $globalMax - $globalMin
            $lum = (0.299 * $p.R) + (0.587 * $p.G) + (0.114 * $p.B)
            $t = if ($span -gt 0.001) { ($lum - $globalMin) / $span } else { 0.5 }
            $grey = [int][math]::Round($t * 255)
            $white.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($p.A, $grey, $grey, $grey))
        }
    }
    return @{ Bitmap = $white; Means = $means }
}

# Colours the white model slab by slab: slab k uses ramp k. Each slab is painted across the full
# ramp, then scaled so its mean brightness matches what MI's art had there -- that keeps the stack
# reading as three stacked slabs instead of three equally bright ones.
function New-MixedIngot {
    param([System.Drawing.Bitmap] $White, [object[]] $Ramps, [double[]] $Means)
    $out = [System.Drawing.Bitmap]::new($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($b = 0; $b -lt $Slabs.Count; $b++) {
        $ramp = $Ramps[$b]
        $painted = @{}
        $sum = 0.0
        $count = 0
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                if ((Get-SlabIndex $x $y) -ne $b) { continue }
                $p = $White.GetPixel($x, $y)
                if ($p.A -eq 0) { continue }
                $colour = Get-RampColour $ramp ($p.R / 255.0)
                $painted["$x,$y"] = $colour
                $sum += (0.299 * $colour[0]) + (0.587 * $colour[1]) + (0.114 * $colour[2])
                $count++
            }
        }
        $scale = 1.0
        if ($count -gt 0 -and $sum -gt 0.01) {
            $scale = [math]::Min(1.8, [math]::Max(0.2, ($Means[$b] * $count) / $sum))
        }
        foreach ($key in $painted.Keys) {
            $parts = $key -split ','
            $x = [int] $parts[0]
            $y = [int] $parts[1]
            $colour = $painted[$key]
            $alpha = $White.GetPixel($x, $y).A
            $r = [math]::Min(255, [int][math]::Round($colour[0] * $scale))
            $g = [math]::Min(255, [int][math]::Round($colour[1] * $scale))
            $bl = [math]::Min(255, [int][math]::Round($colour[2] * $scale))
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($alpha, $r, $g, $bl))
        }
    }
    return $out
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

# ---------------------------------------------------------------- run

$items = @($Table.Keys)
if ($Name) { $items = @($items | Where-Object { $Name -contains $_ }) }
if (-not $items) { throw "nothing matched -Name" }

$art = @{}
foreach ($path in (Expand-MiTextures $items)) { $art[[System.IO.Path]::GetFileNameWithoutExtension($path)] = $path }

$white = $null
$bandMeans = $null
$written = 0
foreach ($item in $items) {
    if (-not $white) {
        $source = Read-Bitmap $art['mixed_ingot_blastproof']
        try {
            $model = New-WhiteModel $source
            $white = $model.Bitmap
            $bandMeans = $model.Means
        } finally { $source.Dispose() }
    }
    $ramps = @()
    foreach ($band in $Table[$item]) {
        $path = if ($band.Kind -eq 'item') { Join-Path $PackItem ($band.Name + '.png') } else { Join-Path $PackBlock ($band.Name + '.png') }
        if (-not (Test-Path -LiteralPath $path)) { throw "missing colour source: $path" }
        $ramps += ,(Get-Ramp $path $RampSteps)
    }
    $target = Join-Path $PackItem ($item + '.png')
    if ($WhatIf) {
        ' ?? {0} : {1} + {2} + {3}' -f $item, $Table[$item][0].Name, $Table[$item][1].Name, $Table[$item][2].Name
        continue
    }
    Backup-File $target ('modern_industrialization/textures/item/' + $item + '.png')
    $bitmap = New-MixedIngot $white $ramps $bandMeans
    try {
        Save-Bitmap $bitmap $target
        $stats = Get-Stats $bitmap
        $md5 = (Get-FileHash -LiteralPath $target -Algorithm MD5).Hash
        ' {0,-24} {1,4} B  {2}  {3,3} px, {4,2} tone(s)  {5} / {6} / {7}' -f $item,
            (Get-Item -LiteralPath $target).Length, $md5, $stats.Opaque, $stats.Tones,
            $Table[$item][0].Name, $Table[$item][1].Name, $Table[$item][2].Name
        $written++
    } finally { $bitmap.Dispose() }
}
if ($white) { $white.Dispose() }
if ($WhatIf) { 'WHATIF: nothing written'; return }
'MIXED INGOT DONE: {0} ingot(s) rebuilt' -f $written