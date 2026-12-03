<#
.SYNOPSIS
    Recolours Modern Industrialization's `*_double_ingot` items with GregTech's ingot palettes.

.DESCRIPTION
    GregTech has no double ingot, so the shape has to come from Modern Industrialization itself, and
    it comes out of the mod jar: the `.refer` checkout holds a different, much larger repaint of the
    same items, so only the jar has the silhouette players actually see. All 25 of its double
    ingots share one outline, and their shading correlates 0.82-0.98 with each other, so a single
    white model is built by averaging each pixel's normalised luminance across the whole family:

        white(x,y) = 255 * mean over materials of ((lum - min) / (max - min))

    That keeps one consensus shading ramp without picking any single material's quirks, and the
    alpha is copied verbatim (the 25 masks are identical).

    Each item is then coloured with the palette of GregTech's own ingot for that material, falling
    back to its dust. GregTech ingots and dusts are tinted masks themselves, so a render's palette
    already IS the colour GregTech shows in game. Colouring happens by normalised luminance, so
    the white model's shape and shading survive untouched.

    A material GregTech never made (superconductor) has nothing to match against and keeps its
    Modern Industrialization art.

    Modern Industrialization's double ingot model is a plain single-layer
    `minecraft:item/generated`, so replacing the texture is the whole job - no model to touch.

.PARAMETER Name
    One or more Modern Industrialization item ids (without the namespace) to rebuild.

.PARAMETER WhatIf
    Report what would be written, write nothing.

.PARAMETER List
    Print the table with each item's resolved palette and exit.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-double-ingots.ps1 -List
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-double-ingots.ps1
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
# The white model comes out of the mod jar, not out of the `.refer` checkout: that checkout holds a
# much larger, differently painted set (25-28 KB per double ingot against 365-420 B inside the jar),
# so using it produced a silhouette that was not Modern Industrialization's. See Resolve-ModJar.
$BackupRoot = Join-Path $env:TEMP 'double-ingots-before/pack/modern_industrialization/textures/item'

$Refreshed = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$MaterialDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials'

# Spelling-only divergences (MI is American, GregTech is British/IUPAC) live in one shared table.
. (Join-Path $PSScriptRoot 'material-alias.ps1')

# Every `*_double_ingot` Modern Industrialization ships, MI material id -> GregTech material id.
$Table = [ordered]@{
    'aluminum_double_ingot'        = @{ Material = 'aluminum' }
    'annealed_copper_double_ingot' = @{ Material = 'annealed_copper' }
    'battery_alloy_double_ingot'   = @{ Material = 'battery_alloy' }
    'beryllium_double_ingot'       = @{ Material = 'beryllium' }
    'bronze_double_ingot'          = @{ Material = 'bronze' }
    'cadmium_double_ingot'         = @{ Material = 'cadmium' }
    'chromium_double_ingot'        = @{ Material = 'chromium' }
    'copper_double_ingot'          = @{ Material = 'copper' }
    'cupronickel_double_ingot'     = @{ Material = 'cupronickel' }
    'electrum_double_ingot'        = @{ Material = 'electrum' }
    'gold_double_ingot'            = @{ Material = 'gold' }
    'invar_double_ingot'           = @{ Material = 'invar' }
    'iron_double_ingot'            = @{ Material = 'iron' }
    'kanthal_double_ingot'         = @{ Material = 'kanthal' }
    'lead_double_ingot'            = @{ Material = 'lead' }
    'nickel_double_ingot'          = @{ Material = 'nickel' }
    'platinum_double_ingot'        = @{ Material = 'platinum' }
    'silicon_double_ingot'         = @{ Material = 'silicon' }
    'silver_double_ingot'          = @{ Material = 'silver' }
    'stainless_steel_double_ingot' = @{ Material = 'stainless_steel' }
    'steel_double_ingot'           = @{ Material = 'steel' }
    'superconductor_double_ingot'  = @{ Material = 'superconductor' }
    'tin_double_ingot'             = @{ Material = 'tin' }
    'titanium_double_ingot'        = @{ Material = 'titanium' }
    'tungsten_double_ingot'        = @{ Material = 'tungsten' }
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
    $hi = [int][math]::Min($lo + 1, $Ramp.Count - 1)
    $frac = $pos - $lo
    $a = $Ramp[$lo]
    $b = $Ramp[$hi]
    return @(
        [int][math]::Round($a[0] + ($b[0] - $a[0]) * $frac),
        [int][math]::Round($a[1] + ($b[1] - $a[1]) * $frac),
        [int][math]::Round($a[2] + ($b[2] - $a[2]) * $frac))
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

# ---------------------------------------------------------------- mod jar

# Modern Industrialization ships its original item art inside the mod jar. The `.refer` checkout of
# the same mod carries a different, much larger set, so anything that needs the ORIGINAL pixels has
# to read the jar. The gradle cache is the only place on this machine that has it.
function Resolve-ModJar {
    $roots = @()
    if ($env:GRADLE_USER_HOME) { $roots += $env:GRADLE_USER_HOME }
    $roots += 'D:\.env\.gradle'
    $roots += (Join-Path $env:USERPROFILE '.gradle')

    foreach ($root in ($roots | Select-Object -Unique)) {
        $modules = Join-Path $root 'caches/modules-2/files-2.1/aztech/Modern-Industrialization'
        if (-not (Test-Path -LiteralPath $modules)) { continue }
        $jar = Get-ChildItem -LiteralPath $modules -Recurse -Filter 'Modern-Industrialization-*.jar' -File |
            Where-Object { $_.Name -notlike '*-sources.jar' } |
            Sort-Object -Property Length -Descending | Select-Object -First 1
        if ($jar) { return $jar.FullName }
    }
    throw "Modern Industrialization's jar was not found under any gradle cache ($($roots -join ', '))"
}

# Pulls every `*_double_ingot.png` out of the jar into one scratch folder and returns the paths,
# sorted, so the averaging order stays identical between runs.
function Expand-MiDoubleIngotTextures {
    param([string] $Jar)

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $scratch = Join-Path $env:TEMP 'mi-double-ingots'
    if (Test-Path -LiteralPath $scratch) { Remove-Item -LiteralPath $scratch -Recurse -Force }
    New-Item -ItemType Directory -Path $scratch -Force | Out-Null

    $zip = [System.IO.Compression.ZipFile]::OpenRead($Jar)
    try {
        $paths = @()
        $entries = @($zip.Entries | Where-Object {
            $_.FullName -match '^assets/modern_industrialization/textures/item/[a-z0-9_]+_double_ingot\.png$'
        })
        foreach ($entry in $entries) {
            $out = Join-Path $scratch (Split-Path $entry.FullName -Leaf)
            [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $out, $true)
            $paths += $out
        }
    } finally { $zip.Dispose() }

    return @($paths | Sort-Object)
}

# ---------------------------------------------------------------- white model

# One shared silhouette and one consensus shading ramp, averaged over every double ingot the mod
# ships. Each pixel is normalised per material first, so a near-white material (silicon) and a
# very dark one (lead) weigh the same.
function New-WhiteModel {
    param([string[]] $Paths)

    $sum = New-Object 'double[,]' 16, 16
    $count = New-Object 'int[,]' 16, 16
    $alpha = New-Object 'int[,]' 16, 16

    foreach ($path in $Paths) {
        $b = Read-Bitmap $path
        $lum = New-Object 'double[,]' 16, 16
        $min = [double]::MaxValue
        $max = [double]::MinValue
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $p = $b.GetPixel($x, $y)
                if ($p.A -eq 0) { continue }
                $l = Get-Lum $p.R $p.G $p.B
                $lum[$x, $y] = $l
                if ($l -lt $min) { $min = $l }
                if ($l -gt $max) { $max = $l }
            }
        }
        $span = $max - $min
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $p = $b.GetPixel($x, $y)
                if ($p.A -eq 0) { continue }
                $t = if ($span -gt 0) { ($lum[$x, $y] - $min) / $span } else { 0.0 }
                $sum[$x, $y] += $t
                $count[$x, $y]++
                $alpha[$x, $y] = $p.A
            }
        }
        $b.Dispose()
    }

    $out = [System.Drawing.Bitmap]::new(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            if ($count[$x, $y] -eq 0) {
                $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                continue
            }
            $t = $sum[$x, $y] / $count[$x, $y]
            $v = [int][math]::Round($t * 255)
            # PowerShell would read `$alpha[$x, $y]` inside an argument list as two arguments, so
            # the two-dimensional lookup has to be taken out of the call first.
            $a = $alpha[$x, $y]
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($a, $v, $v, $v))
        }
    }
    return $out
}

# ---------------------------------------------------------------- palette

function Resolve-Palette {
    param([string] $Material, $Materials)

    if (-not $Material) { return @{ Mode = 'keep'; Detail = 'no GregTech material of that name' } }

    foreach ($kind in @('ingot', 'dust')) {
        $candidate = Join-Path $Refreshed "$($Material)_$kind.png"
        if (Test-Path -LiteralPath $candidate) {
            return @{ Mode = 'tint'; Palette = $candidate; Detail = "GregTech $kind palette" }
        }
    }

    $entry = $Materials[$Material]
    if ($entry -and $entry.Primary) {
        return @{ Mode = 'tint'; Material = $Material; Detail = 'material colours' }
    }

    return @{ Mode = 'keep'; Detail = 'no ingot, dust or colour' }
}

function Get-Ramp {
    param($Spec, $Materials)
    if ($Spec.ContainsKey('Palette')) {
        $src = Read-Bitmap $Spec.Palette
        $ramp = Get-Palette $src
        $src.Dispose()
        return , $ramp
    }
    $entry = $Materials[$Spec.Material]
    $dark = if ($entry.Secondary) { $entry.Secondary } else { $entry.Primary }
    $light = $entry.Primary
    $darkRgb = @([Convert]::ToInt32($dark.Substring(0, 2), 16), [Convert]::ToInt32($dark.Substring(2, 2), 16), [Convert]::ToInt32($dark.Substring(4, 2), 16))
    $lightRgb = @([Convert]::ToInt32($light.Substring(0, 2), 16), [Convert]::ToInt32($light.Substring(2, 2), 16), [Convert]::ToInt32($light.Substring(4, 2), 16))
    $ramp = @()
    for ($i = 0; $i -lt 8; $i++) {
        $t = $i / 7.0
        $ramp += , @(
            [int][math]::Round($darkRgb[0] + ($lightRgb[0] - $darkRgb[0]) * $t),
            [int][math]::Round($darkRgb[1] + ($lightRgb[1] - $darkRgb[1]) * $t),
            [int][math]::Round($darkRgb[2] + ($lightRgb[2] - $darkRgb[2]) * $t))
    }
    return , $ramp
}

function Build-Tinted {
    param($White, [object[]] $Ramp)

    $minLum = [double]::MaxValue
    $maxLum = [double]::MinValue
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $p = $White.GetPixel($x, $y)
            if ($p.A -eq 0) { continue }
            if ($p.R -lt $minLum) { $minLum = $p.R }
            if ($p.R -gt $maxLum) { $maxLum = $p.R }
        }
    }

    $out = [System.Drawing.Bitmap]::new(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $p = $White.GetPixel($x, $y)
            if ($p.A -eq 0) { $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
            $t = 0.0
            if ($maxLum -gt $minLum) { $t = ($p.R - $minLum) / ($maxLum - $minLum) }
            $c = Get-RampColour $Ramp $t
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($p.A, $c[0], $c[1], $c[2]))
        }
    }
    return $out
}

function Test-Output {
    param($Bitmap, [string] $Id, $White)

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
    # A double ingot is 199 opaque pixels; anything well under that means the shape went wrong.
    if ($opaque -lt 150) { $errors += "$Id : only $opaque opaque pixel(s); the double ingot shape looks wrong" }
    if ($tones.Count -lt 5) { $errors += "$Id : only $($tones.Count) colour(s); the shading collapsed" }

    $drift = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            if ($Bitmap.GetPixel($x, $y).A -ne $White.GetPixel($x, $y).A) { $drift++ }
        }
    }
    if ($drift -ne 0) { $errors += "$Id : $drift pixel(s) changed the alpha mask (shape altered)" }

    return @($errors)
}

# ---------------------------------------------------------------- main

$materials = Get-MaterialTable

$modJar = Resolve-ModJar
$whiteSources = @(Expand-MiDoubleIngotTextures $modJar)
if ($whiteSources.Count -eq 0) { throw "no double ingot art found inside $modJar" }

$white = New-WhiteModel $whiteSources

if ($List) {
    Write-Host ("  white model averaged from {0} texture(s) in {1}" -f $whiteSources.Count, (Split-Path $modJar -Leaf))
    foreach ($id in $Table.Keys) {
        $material = Get-MaterialKey $materials $Table[$id].Material
        $spec = Resolve-Palette $material $materials
        $label = if ($material) { $material } else { $Table[$id].Material }
        Write-Host ("  {0,-32} {1,-16} {2,-5} {3}" -f $id, $label, $spec.Mode, $spec.Detail)
    }
    $white.Dispose()
    return
}

$targets = @(if ($PSBoundParameters.ContainsKey('Name') -and @($Name).Count -gt 0) { @($Name) }
             else { @($Table.Keys) })

if (-not (Test-Path -LiteralPath $MiItemDir)) { throw "pack item folder missing: $MiItemDir" }

$written = 0
$kept = 0
$failures = 0
$modes = @{}

foreach ($id in $targets) {
    if (-not $Table.Contains($id)) { throw "not in the table: $id (run -List)" }
    $outPath = Join-Path $MiItemDir "$id.png"

    try {
        $key = Get-MaterialKey $materials $Table[$id].Material
        $spec = Resolve-Palette $key $materials

        if ($spec.Mode -eq 'keep') {
            Write-Host ("-- {0,-32} {1,-16} keep   {2}" -f $id, $Table[$id].Material, $spec.Detail)
            $kept++
            continue
        }

        $ramp = Get-Ramp $spec $materials
        $bitmap = Build-Tinted $white $ramp

        $errors = @(Test-Output $bitmap $id $white)
        if ($errors.Count -gt 0) {
            $bitmap.Dispose()
            foreach ($e in $errors) { Write-Host "   FAIL $e" -ForegroundColor Red }
            $failures++
            continue
        }

        $scratch = Join-Path $env:TEMP ("double-ingot-$id.png")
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
        Write-Host ("== {0,-32} {1,-16} {2,-5} {3,4} B  {4}  {5} tone(s)" -f $id, $key, $spec.Mode, $size, $md5, $tones.Count)
        $written++
    }
    catch {
        Write-Host "   FAIL $id : $($_.Exception.Message)" -ForegroundColor Red
        $failures++
    }
}

$white.Dispose()

Write-Host ''
if ($failures -gt 0) {
    Write-Host "DOUBLE INGOT PORT DONE with $failures failure(s); $written file(s) written, $kept kept" -ForegroundColor Red
    exit 1
}
$summary = ($modes.Keys | Sort-Object | ForEach-Object { "$($modes[$_]) $_" }) -join ', '
Write-Host ("DOUBLE INGOT PORT DONE: {0} ingot(s) recoloured ({1}), {2} kept on MI art" -f $written, $summary, $kept)
