<#
.SYNOPSIS
    Rebuilds Modern Industrialization's hand drills from its own art.

.DESCRIPTION
    GregTech has no hand drill, so there is nothing to copy outright. What it does have is a
    drill *head* per material, and those heads already live in the pack (port-drill-heads.ps1).
    This tool therefore keeps Modern Industrialization's silhouette and does two things to it:

      1. mirrors the sprite left to right, so the bit points up-left instead of up-right;
      2. takes the bit (the coated lobe at the tip) as a white model and recolours it with the
         palette of the matching `<material>_drill_head` sprite, leaving the shank in Modern
         Industrialization's own greys.

    The bit is identified geometrically: all seven original sprites share one alpha mask, and
    every coloured pixel of the six coated ones lies inside a single 69 px lobe, so the union of
    "chroma > 25" across the seven is exactly that lobe. `steel_drill` has no coated lobe at all
    (its whole sprite is neutral grey), which is why the mask cannot be derived from a single
    sprite -- but the union still finds it.

    Source art comes out of the Modern Industrialization jar under the Gradle cache, because the
    copy in `.refer` is a different, redrawn set.

.PARAMETER Name
    Base material names to rebuild (`aluminum`, `bronze`, ...). Omit to use the whole table.

.PARAMETER WhatIf
    Report what would be written, without touching the pack.

.PARAMETER List
    Print the table and each drill's bit/shank pixel counts, then exit.

.NOTES
    Depends on port-drill-heads.ps1 having written the `*_drill_head.png` sprites the bit takes
    its colours from, so it must run after that tool in build-gt-pack.ps1's [post] list.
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
Add-Type -AssemblyName System.IO.Compression.FileSystem

$RepoRoot    = Split-Path -Parent $PSScriptRoot
$PackRoot    = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$PackItemDir = Join-Path $PackRoot 'assets/modern_industrialization/textures/item'
$BackupRoot  = Join-Path $env:TEMP 'drills-before'

$Size = 16

# Every drill Modern Industrialization ships, minus the two mining drills (those are a separate
# design and were explicitly left out). Each entry maps the item onto the head sprite that
# supplies its bit colours.
$Table = [ordered]@{
    'aluminum'        = 'aluminum_drill'
    'bronze'          = 'bronze_drill'
    'copper'          = 'copper_drill'
    'gold'            = 'gold_drill'
    'stainless_steel' = 'stainless_steel_drill'
    'steel'           = 'steel_drill'
    'titanium'        = 'titanium_drill'
}

function Resolve-ModJar {
    # The Gradle cache moved once already (D:\.env\gradle -> D:\.env\.gradle), so probe every
    # plausible root rather than hard-coding one.
    $roots = @()
    if ($env:GRADLE_USER_HOME) { $roots += $env:GRADLE_USER_HOME }
    $roots += 'D:\.env\.gradle'
    $roots += (Join-Path $env:USERPROFILE '.gradle')

    foreach ($root in ($roots | Select-Object -Unique)) {
        $modules = Join-Path $root 'caches/modules-2/files-2.1/aztech/Modern-Industrialization'
        if (-not (Test-Path -LiteralPath $modules)) { continue }
        $jar = Get-ChildItem -LiteralPath $modules -Recurse -Filter 'Modern-Industrialization-*.jar' -File |
            Where-Object { $_.Name -notlike '*-sources.jar' } |
            Sort-Object -Property Length -Descending |
            Select-Object -First 1
        if ($jar) { return $jar.FullName }
    }
    throw "Modern Industrialization's jar was not found under any gradle cache ($($roots -join ', '))"
}

function Expand-MiDrillTextures {
    param([string] $Jar)

    $scratch = Join-Path $env:TEMP 'mi-drills'
    if (Test-Path -LiteralPath $scratch) { Remove-Item -LiteralPath $scratch -Recurse -Force }
    New-Item -ItemType Directory -Path $scratch -Force | Out-Null

    $zip = [System.IO.Compression.ZipFile]::OpenRead($Jar)
    try {
        $paths = @()
        $entries = @($zip.Entries | Where-Object {
            $_.FullName -match '^assets/modern_industrialization/textures/item/[a-z0-9_]+_drill\.png$' -and
            $_.FullName -notmatch 'mining_drill' })
        foreach ($entry in $entries) {
            $out = Join-Path $scratch (Split-Path $entry.FullName -Leaf)
            [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $out, $true)
            $paths += $out
        }
    } finally {
        $zip.Dispose()
    }
    return @($paths | Sort-Object)
}

function Get-Palette {
    # Unique opaque colours of a sprite, darkest first.
    param([string] $Path)

    $bmp = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)
    try {
        $seen = @{}
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                $p = $bmp.GetPixel($x, $y)
                if ($p.A -lt 128) { continue }
                $seen["$($p.R),$($p.G),$($p.B)"] = [pscustomobject]@{
                    R = [int]$p.R; G = [int]$p.G; B = [int]$p.B
                    Lum = 0.299 * $p.R + 0.587 * $p.G + 0.114 * $p.B
                }
            }
        }
    } finally {
        $bmp.Dispose()
    }
    return @($seen.Values | Sort-Object -Property Lum)
}

function Get-RampColour {
    # Linear interpolation along a palette, t = 0 -> darkest, t = 1 -> lightest.
    param([object[]] $Palette, [double] $T)

    $n = $Palette.Count
    if ($n -eq 1) { return $Palette[0] }
    $t2 = [math]::Max(0.0, [math]::Min(1.0, $T))
    $pos = $t2 * ($n - 1)
    $i0 = [int][math]::Floor($pos)
    $i1 = [math]::Min($i0 + 1, $n - 1)
    $f = $pos - $i0
    $a = $Palette[$i0]; $b = $Palette[$i1]
    return [pscustomobject]@{
        R = [int][math]::Round($a.R + ($b.R - $a.R) * $f)
        G = [int][math]::Round($a.G + ($b.G - $a.G) * $f)
        B = [int][math]::Round($a.B + ($b.B - $a.B) * $f)
    }
}

function Save-Bitmap {
    # GDI+ keeps the file handle open, so write to %TEMP% first and move over the original.
    param([System.Drawing.Bitmap] $Bitmap, [string] $Destination)

    $scratch = Join-Path $env:TEMP ("drill-" + [System.IO.Path]::GetFileName($Destination))
    if (Test-Path -LiteralPath $scratch) { Remove-Item -LiteralPath $scratch -Force }
    $Bitmap.Save($scratch, [System.Drawing.Imaging.ImageFormat]::Png)
    $parent = Split-Path -Parent $Destination
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    Move-Item -LiteralPath $scratch -Destination $Destination -Force
}

function Backup-File {
    param([string] $Path, [string] $Relative)

    if (-not (Test-Path -LiteralPath $Path)) { return }
    $target = Join-Path $BackupRoot $Relative
    if (Test-Path -LiteralPath $target) { return }     # keep the first copy, never the newest
    $parent = Split-Path -Parent $target
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $target -Force
}

function Get-Lum {
    param($Pixel)
    return 0.299 * $Pixel.R + 0.587 * $Pixel.G + 0.114 * $Pixel.B
}

# --- source art ------------------------------------------------------------------------------

$modJar = Resolve-ModJar
$sources = @(Expand-MiDrillTextures $modJar)
Write-Host ("Modern Industrialization jar : " + (Split-Path -Leaf $modJar))
Write-Host ("drill sprites extracted      : {0}" -f $sources.Count)

$sourceByMaterial = @{}
foreach ($path in $sources) {
    $stem = [System.IO.Path]::GetFileNameWithoutExtension($path)
    if ($stem -notmatch '^(.*)_drill$') { continue }
    $sourceByMaterial[$Matches[1]] = $path
}

# --- the drill-bit mask ------------------------------------------------------------------------
# All seven sprites share one alpha mask; the coated lobe at the tip is a single connected
# region, and its union across the coloured sprites is exactly that lobe. Recomputing it here
# instead of hard-coding 69 coordinates keeps the tool working if the art is ever redrawn.

$bitMask = [int[,]]::new($Size, $Size)
foreach ($path in $sources) {
    $bmp = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $path).Path)
    try {
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                $p = $bmp.GetPixel($x, $y)
                if ($p.A -eq 0) { continue }
                $mx = [math]::Max($p.R, [math]::Max($p.G, $p.B))
                $mn = [math]::Min($p.R, [math]::Min($p.G, $p.B))
                if (($mx - $mn) -gt 25) { $bitMask[$x, $y] = 1 }
            }
        }
    } finally {
        $bmp.Dispose()
    }
}

$bitCount = 0
for ($y = 0; $y -lt $Size; $y++) {
    for ($x = 0; $x -lt $Size; $x++) {
        if ($bitMask[$x, $y] -eq 1) { $bitCount++ }
    }
}
if ($bitCount -lt 40 -or $bitCount -gt 90) {
    throw "the drill-bit mask came out at $bitCount pixel(s); the sprites must have changed shape"
}

# The mask describes the original, tip-right sprite. The rebuilt sprite is mirrored, so the mask
# has to be mirrored with it -- otherwise the bit region would end up on the bare shank.
$bitMaskM = [int[,]]::new($Size, $Size)
for ($y = 0; $y -lt $Size; $y++) {
    for ($x = 0; $x -lt $Size; $x++) {
        $bitMaskM[$x, $y] = $bitMask[($Size - 1 - $x), $y]
    }
}

# --- table report ------------------------------------------------------------------------------

if ($List -or $WhatIf) {
    Write-Host ''
    Write-Host ("drill-bit mask : {0} px (union of chroma > 25 across {1} sprites)" -f $bitCount, $sources.Count)
    foreach ($material in $Table.Keys) {
        if (-not $sourceByMaterial.ContainsKey($material)) {
            Write-Host ("  {0,-16} MISSING from the jar" -f $material)
            continue
        }
        $head = Join-Path $PackItemDir ($material + '_drill_head.png')
        $headState = if (Test-Path -LiteralPath $head) { 'head ok' } else { 'head MISSING' }
        $bmp = [System.Drawing.Bitmap]::FromFile($sourceByMaterial[$material])
        try {
            $opaque = 0
            for ($y = 0; $y -lt $Size; $y++) {
                for ($x = 0; $x -lt $Size; $x++) {
                    if ($bmp.GetPixel($x, $y).A -gt 0) { $opaque++ }
                }
            }
        } finally {
            $bmp.Dispose()
        }
        Write-Host ("  {0,-16} {1,-14} {2,3} bit + {3,3} shank, {4}" -f `
            $material, ($material + '_drill'), $bitCount, ($opaque - $bitCount), $headState)
    }
    Write-Host ''
}

if ($List) { return }

# --- rebuild -----------------------------------------------------------------------------------

$targets = @(if ($Name) { @($Name) } else { @($Table.Keys) })

$written = 0
$errors = @()

foreach ($material in $targets) {
    $drillName = if ($Table.Contains($material)) { $Table[$material] } else { $material + '_drill' }
    if (-not $sourceByMaterial.ContainsKey($material)) {
        $errors += "== $drillName : no such sprite in the Modern Industrialization jar"
        continue
    }

    $headPath = Join-Path $PackItemDir ($material + '_drill_head.png')
    if (-not (Test-Path -LiteralPath $headPath)) {
        $errors += "== $drillName : the head sprite $material`_drill_head.png is missing from the pack"
        continue
    }
    $palette = @(Get-Palette $headPath)
    if ($palette.Count -lt 4) {
        $errors += ("== {0} : the head sprite only carries {1} tone(s), too few to shade a bit" -f $drillName, $palette.Count)
        continue
    }

    $source = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $sourceByMaterial[$material]).Path)
    try {
        # Mirroring: the original points up-right, the result points up-left.
        $mirrored = [System.Drawing.Bitmap]::new($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $lums = @()
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                $flipped = $Size - 1 - $x
                $p = $source.GetPixel($flipped, $y)
                $mirrored.SetPixel($x, $y, $p)
                if ($bitMaskM[$x, $y] -eq 1 -and $p.A -gt 0) { $lums += (Get-Lum $p) }
            }
        }

        $lo = ($lums | Measure-Object -Minimum).Minimum
        $hi = ($lums | Measure-Object -Maximum).Maximum
        if ($hi -le $lo) { $hi = $lo + 1.0 }

        $output = [System.Drawing.Bitmap]::new($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $bitPixels = 0
        $shankPixels = 0
        $tones = @{}
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                $p = $mirrored.GetPixel($x, $y)
                if ($p.A -eq 0) {
                    $output.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                    continue
                }
                if ($bitMaskM[$x, $y] -ne 1) {
                    # The shank keeps Modern Industrialization's own greys, mirrored but untouched.
                    $output.SetPixel($x, $y, $p)
                    $shankPixels++
                    continue
                }
                $t = ((Get-Lum $p) - $lo) / ($hi - $lo)
                $c = Get-RampColour $palette $t
                $output.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$p.A, $c.R, $c.G, $c.B))
                $bitPixels++
                $tones["$($c.R),$($c.G),$($c.B)"] = 1
            }
        }

        $destination = Join-Path $PackItemDir ($drillName + '.png')
        $relative = 'modern_industrialization/textures/item/' + $drillName + '.png'

        if ($WhatIf) {
            Save-Bitmap $output (Join-Path $env:TEMP ('whatif-' + $drillName + '.png'))
            $probe = Join-Path $env:TEMP ('whatif-' + $drillName + '.png')
            $sizeBytes = (Get-Item -LiteralPath $probe).Length
            $md5 = (Get-FileHash -LiteralPath $probe -Algorithm MD5).Hash
            Remove-Item -LiteralPath $probe -Force
            Write-Host ("  would write {0,-28} {1,5} B  {2}  {3} bit / {4} shank, {5} tone(s)" -f `
                ($drillName + '.png'), $sizeBytes, $md5, $bitPixels, $shankPixels, $tones.Count)
            $output.Dispose(); $mirrored.Dispose()
            continue
        }

        Backup-File -Path $destination -Relative $relative
        Save-Bitmap $output $destination
        $output.Dispose()

        # Verification 1: the alpha mask must be the mirrored original, pixel for pixel.
        # Verification 2: shank pixels must still equal the mirrored source; bit pixels must be
        # palette colours (every one of them came out of Get-RampColour).
        $check = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $destination).Path)
        try {
            $alphaDrift = 0
            $shankDrift = 0
            $bitOffPalette = 0
            $paletteIndex = @{}
            foreach ($c in $palette) { $paletteIndex["$($c.R),$($c.G),$($c.B)"] = 1 }
            for ($y = 0; $y -lt $Size; $y++) {
                for ($x = 0; $x -lt $Size; $x++) {
                    $got = $check.GetPixel($x, $y)
                    $want = $mirrored.GetPixel($x, $y)
                    if ($got.A -ne $want.A) { $alphaDrift++ }
                    if ($bitMaskM[$x, $y] -eq 1) {
                        if ($got.A -gt 0) {
                            $key = "$($got.R),$($got.G),$($got.B)"
                            $inRange = $false
                            foreach ($c in $palette) {
                                if ($c.R -eq $got.R -and $c.G -eq $got.G -and $c.B -eq $got.B) { $inRange = $true; break }
                            }
                            if (-not $inRange) {
                                # Interpolated values are legitimate, but every one must lie inside
                                # the palette's luminance span.
                                $l = Get-Lum $got
                                $plo = 0.299 * $palette[0].R + 0.587 * $palette[0].G + 0.114 * $palette[0].B
                                $phi = 0.299 * $palette[$palette.Count - 1].R + 0.587 * $palette[$palette.Count - 1].G + 0.114 * $palette[$palette.Count - 1].B
                                if ($l -lt $plo - 1.0 -or $l -gt $phi + 1.0) { $bitOffPalette++ }
                            }
                        }
                    } elseif ($got.ToArgb() -ne $want.ToArgb()) {
                        $shankDrift++
                    }
                }
            }
        } finally {
            $check.Dispose()
        }
        $mirrored.Dispose()

        $finalSize = (Get-Item -LiteralPath $destination).Length
        $finalMd5 = (Get-FileHash -LiteralPath $destination -Algorithm MD5).Hash
        Write-Host ("  {0,-28} {1,4} B  {2}  {3,2} bit / {4,2} shank, {5} tone(s)" -f `
            ($drillName + '.png'), $finalSize, $finalMd5, $bitPixels, $shankPixels, $tones.Count)

        if ($alphaDrift -ne 0) { $errors += "== $drillName : alpha mask drifted on $alphaDrift pixel(s)" }
        if ($shankDrift -ne 0) { $errors += "== $drillName : the shank changed on $shankDrift pixel(s)" }
        if ($bitOffPalette -ne 0) { $errors += "== $drillName : $bitOffPalette bit pixel(s) fell outside the head palette" }
        if ($bitPixels -ne $bitCount) { $errors += "== $drillName : painted $bitPixels bit pixel(s), expected $bitCount" }
        if ($tones.Count -lt 4) { $errors += "== $drillName : only $($tones.Count) tone(s) on the bit" }

        $written++
    } finally {
        $source.Dispose()
    }
}

if ($WhatIf) {
    Write-Host ''
    Write-Host "DRILL WHATIF: $($targets.Count) drill(s) examined, nothing written"
    return
}

if ($errors.Count -gt 0) {
    Write-Host ''
    $errors | ForEach-Object { Write-Host $_ }
    throw "DRILL PORT FAILED with $($errors.Count) error(s)"
}

Write-Host ("DRILL PORT DONE: {0} drill(s) mirrored and re-bitted" -f $written)
