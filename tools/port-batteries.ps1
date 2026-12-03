<#
.SYNOPSIS
    Rebuilds Modern Industrialization's five battery sprites from GregTech's charged battery frame.

.DESCRIPTION
    GregTech draws its batteries as an eight frame charge animation
    (`.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/item/mv_cadmium_battery/1.png`
    through `8.png`). Across those eight frames exactly 13 pixels change: a notch in the middle
    of the sprite that fills up row by row, dark maroon `18,1,10` in frame 1 and fully lit in
    frame 8. Everything else -- the grey shell, the purple body, the maroon rim -- never moves.

    The user's decision (2026-11-13 22:40 and again 22:48): take the EIGHTH frame only. No
    animation, no `.mcmeta`, one plain 16x16 `item/generated` sprite. Repaint just that middle
    notch with the dust palette of the material MI assembles the battery from. So the shell
    (57 px), the purple body (32 px) and the maroon rim (10 px) come out byte identical, and
    only the 13 lit pixels change.

    Frame 8's notch has exactly three tones -- `174,151,140` (6 px), `199,172,168` (5 px) and
    `227,215,213` (2 px) -- and they are the brightest thing in the sprite besides the grey shell
    highlight (`229,229,229`). The notch is the lit charge window, so it is repainted with the
    same luminance-template method `build-tanks.ps1` and `port-ingots.ps1` use: the dust ramp's
    BRIGHTEST tone is the colour of the fully lit pixel, and the two darker notch tones are that
    same colour scaled down by their own luminance ratio. The notch therefore keeps GregTech's
    graded glow and takes the material's hue, and it never ends up darker than the purple body it
    sits in -- which is what happens if you stretch it across the whole ramp instead (the outer
    6 px of the notch would get the ramp's darkest tone, `34,13,27` for cadmium at luminance 21).

    Frame 8 is the charged one on purpose. MI's batteries carry no charge predicate in their
    item model (`models/item/cadmium_battery.json` is `minecraft:item/generated` with a single
    `layer0`), so whatever is painted there is what the player always sees; the lit frame is
    the one that looks like a battery.

    Material sources, straight from the MI assembler recipes
    (`data/modern_industrialization/recipe/assembler_generated/electric_age/battery/*.json`):
        cadmium_battery   two `c:dusts/cadmium`
        plutonium_battery two `c:dusts/plutonium`
        silicon_battery   two `c:dusts/silicon`
        sodium_battery    two `c:dusts/sodium`
        redstone_battery  two `minecraft:redstone` -- not a c:dusts tag, and MI ships no redstone
                          dust item, so the ramp comes from vanilla's own redstone sprite.

.PARAMETER Name
    Battery item ids to rebuild. Defaults to all five.

.PARAMETER WhatIf
    Report what would change without writing anything.

.PARAMETER List
    Print the plan and the ramps, then exit.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-batteries.ps1 -List
#>
[CmdletBinding()]
param(
    [string[]] $Name,
    [switch] $WhatIf,
    [switch] $List
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
Add-Type -AssemblyName System.Drawing

$RepoRoot = Split-Path -Parent $PSScriptRoot
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$ItemDir = Join-Path $PackRoot 'assets/modern_industrialization/textures/item'
$VanillaDir = Join-Path $PSScriptRoot '_vanilla'
$BackupRoot = Join-Path $env:TEMP 'batteries-before'

$Size = 16

# The eighth frame of GregTech's charge animation: the fully lit one.
$BasePath = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/item/mv_cadmium_battery/8.png'
$BaseMd5 = 'C713BDF910CBA79C3390438039432E0F'
$BaseSize = 442

# The notch that the eight frames animate: warm tones clearly brighter than the rim. The maroon
# rim (`41,18,34` and `18,1,10`, luminance 27 and 7) and the purple body (blue above red) both
# fail this test, which is what keeps them out of the repaint.
$GlowCount = 13
$GlowMinLum = 150.0

# Opaque pixels that must survive untouched: 57 grey shell + 32 purple body + 10 maroon rim.
$KeptCount = 99

# battery id = dust ramp source
$Batteries = [ordered]@{
    'cadmium_battery'   = @{ Source = (Join-Path $ItemDir 'cadmium_dust.png');   Note = 'c:dusts/cadmium' }
    'plutonium_battery' = @{ Source = (Join-Path $ItemDir 'plutonium_dust.png'); Note = 'c:dusts/plutonium' }
    'silicon_battery'   = @{ Source = (Join-Path $ItemDir 'silicon_dust.png');   Note = 'c:dusts/silicon' }
    'sodium_battery'    = @{ Source = (Join-Path $ItemDir 'sodium_dust.png');    Note = 'c:dusts/sodium' }
    'redstone_battery'  = @{ Source = (Join-Path $VanillaDir 'redstone.png');    Note = 'minecraft:redstone' }
}

function Assert-File {
    param([string] $Path, [long] $Length, [string] $Md5)
    if (-not (Test-Path -LiteralPath $Path)) { throw "missing file: $Path" }
    $item = Get-Item -LiteralPath $Path
    if ($item.Length -ne $Length) { throw "$Path is $($item.Length) B, expected $Length B" }
    if ($Md5) {
        $hash = (Get-FileHash -LiteralPath $Path -Algorithm MD5).Hash
        if ($hash -ne $Md5) { throw "$Path has MD5 $hash, expected $Md5" }
    }
}

function Read-Bitmap {
    param([string] $Path)
    return [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)
}

function Save-Png {
    param($Bitmap, [string] $Path)
    if ($WhatIf) { return }
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $scratch = Join-Path $env:TEMP ('bb-' + [guid]::NewGuid().ToString('N') + '.png')
    $Bitmap.Save($scratch, [System.Drawing.Imaging.ImageFormat]::Png)
    Move-Item -LiteralPath $scratch -Destination $Path -Force
}

function Backup-File {
    param([string] $Path, [string] $Relative)
    if ($WhatIf) { return }
    $dest = Join-Path $BackupRoot $Relative
    if (Test-Path -LiteralPath $dest) { return }
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $dest
}

function Get-Lum {
    param($Pixel)
    return (0.299 * $Pixel.R) + (0.587 * $Pixel.G) + (0.114 * $Pixel.B)
}

function Test-GlowPixel {
    # The charge notch: warm (red above blue) and clearly lit. The grey shell has R=G=B so it
    # fails the warm test, the purple body has blue above red, and the maroon rim is too dark.
    param($Pixel)
    return (($Pixel.R -gt $Pixel.B) -and ((Get-Lum $Pixel) -gt $GlowMinLum))
}

function Get-Palette {
    # Distinct opaque tones of a dust sprite, ordered by luminance.
    param([string] $Path)
    $bmp = Read-Bitmap $Path
    try {
        $samples = New-Object System.Collections.Generic.List[object]
        for ($y = 0; $y -lt $bmp.Height; $y++) {
            for ($x = 0; $x -lt $bmp.Width; $x++) {
                $p = $bmp.GetPixel($x, $y)
                if ($p.A -eq 0) { continue }
                $samples.Add([pscustomobject]@{ R = $p.R; G = $p.G; B = $p.B; Lum = (Get-Lum $p) }) | Out-Null
            }
        }
    } finally { $bmp.Dispose() }

    $seen = @{}
    $ramp = New-Object System.Collections.Generic.List[object]
    foreach ($s in ($samples | Sort-Object -Property Lum)) {
        $key = '{0},{1},{2}' -f $s.R, $s.G, $s.B
        if ($seen.ContainsKey($key)) { continue }
        $seen[$key] = $true
        $ramp.Add(@($s.R, $s.G, $s.B)) | Out-Null
    }
    if ($ramp.Count -lt 2) { throw "$Path gave $($ramp.Count) distinct opaque tone(s); need at least 2" }
    return , $ramp
}

# ---------------------------------------------------------------- plan
Assert-File $BasePath $BaseSize $BaseMd5

$targets = @()
if ($Name) {
    foreach ($id in $Name) {
        if (-not $Batteries.Contains($id)) { throw "unknown battery '$id'; known: $($Batteries.Keys -join ', ')" }
        $targets += $id
    }
} else {
    $targets = @($Batteries.Keys)
}

if ($List -or $WhatIf) {
    Write-Host "base  : $BasePath  $BaseSize B  $BaseMd5"
    Write-Host '        frame 8 of GregTech''s charge animation: grey shell 57 px, purple body 32 px,'
    Write-Host "        maroon rim 10 px kept verbatim; the $GlowCount px charge notch is repainted"
}

foreach ($id in $targets) {
    $spec = $Batteries[$id]
    if (-not (Test-Path -LiteralPath $spec.Source)) { throw "$id : palette source missing ($($spec.Source))" }
    $ramp = Get-Palette $spec.Source
    $tones = ($ramp | ForEach-Object { '{0},{1},{2}' -f $_[0], $_[1], $_[2] }) -join '  '
    if ($List) {
        Write-Host ''
        Write-Host "== $id  <- $($spec.Note)"
        Write-Host "   palette : $($ramp.Count) tone(s) from $(Split-Path -Leaf $spec.Source)"
        Write-Host "   ramp    : $tones"
        continue
    }

    $base = Read-Bitmap $BasePath
    $out = $null
    try {
        $out = [System.Drawing.Bitmap]::new($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

        # luminance window of the charge notch, measured on frame 8
        $minLum = [double]::MaxValue
        $maxLum = [double]::MinValue
        $glowCount = 0
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                $p = $base.GetPixel($x, $y)
                if (-not (Test-GlowPixel $p)) { continue }
                $lum = Get-Lum $p
                if ($lum -lt $minLum) { $minLum = $lum }
                if ($lum -gt $maxLum) { $maxLum = $lum }
                $glowCount++
            }
        }
        if ($glowCount -ne $GlowCount) { throw "$id : found $glowCount charge pixel(s) on frame 8, expected $GlowCount" }

        $span = $maxLum - $minLum
        # Luminance template: the brightest notch tone becomes the ramp's brightest colour, the
        # darker ones are that colour scaled by their luminance ratio. GregTech's graded glow is
        # preserved, the material hue replaces the warm white, and the notch can never come out
        # darker than the purple body it sits inside.
        $peak = $ramp[$ramp.Count - 1]
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                $p = $base.GetPixel($x, $y)
                if (-not (Test-GlowPixel $p)) {
                    $out.SetPixel($x, $y, $p)
                    continue
                }
                $lum = Get-Lum $p
                $ratio = 1.0
                if ($maxLum -gt 0.0 -and $lum -lt $maxLum) { $ratio = $lum / $maxLum }
                $r = [int][math]::Round($peak[0] * $ratio)
                $g = [int][math]::Round($peak[1] * $ratio)
                $b = [int][math]::Round($peak[2] * $ratio)
                if ($r -gt 255) { $r = 255 }
                if ($g -gt 255) { $g = 255 }
                if ($b -gt 255) { $b = 255 }
                $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($p.A, $r, $g, $b))
            }
        }

        # ---- verify against frame 8 before writing
        $errors = New-Object System.Collections.Generic.List[string]
        $kept = 0
        $glow = 0
        $prevOut = -1.0
        $monotone = $true
        $glowSamples = New-Object System.Collections.Generic.List[object]
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                $a = $base.GetPixel($x, $y)
                $b = $out.GetPixel($x, $y)
                if ($a.A -ne $b.A) { $errors.Add("alpha changed at ($x,$y)") }
                if (-not (Test-GlowPixel $a)) {
                    if ($a.ToArgb() -ne $b.ToArgb()) { $errors.Add("non-glow pixel changed at ($x,$y)") }
                    # Transparent pixels are non-glow by definition; only the opaque ones are artwork
                    # that has to survive untouched (57 shell + 32 body + 10 rim).
                    if ($a.A -ne 0) { $kept++ }
                    continue
                }
                $glow++
                $glowSamples.Add([pscustomobject]@{ In = (Get-Lum $a); Out = (Get-Lum $b) }) | Out-Null
            }
        }
        foreach ($s in ($glowSamples | Sort-Object -Property In)) {
            if ($s.Out -lt ($prevOut - 0.001)) { $monotone = $false }
            $prevOut = $s.Out
        }
        if (-not $monotone) { $errors.Add('the notch repaint is not monotone in source luminance') }
        if ($kept -ne $KeptCount) { $errors.Add("$kept non-glow pixel(s) kept, expected $KeptCount (57 shell + 32 body + 10 rim)") }
        if ($glow -ne $GlowCount) { $errors.Add("$glow charge pixel(s), expected $GlowCount") }

        $relative = 'modern_industrialization/textures/item/' + $id + '.png'
        $target = Join-Path $ItemDir ($id + '.png')
        if (Test-Path -LiteralPath $target) { Backup-File $target $relative }
        if (-not $WhatIf) { Save-Png $out $target }

        $md5 = (Get-FileHash -LiteralPath $target -Algorithm MD5).Hash
        $bytes = if (Test-Path -LiteralPath $target) { (Get-Item -LiteralPath $target).Length } else { 0 }
        $status = if ($errors.Count -eq 0) { 'ok' } else { "$($errors.Count) problem(s)" }
        Write-Host ("== {0,-18} {1,4} B  {2}  glow {3} px / kept {4} px  {5}" -f $id, $bytes, $md5, $glow, $kept, $status)
        foreach ($e in $errors) { Write-Host "   ! $e" }
    } finally {
        if ($out -ne $null) { $out.Dispose() }
        $base.Dispose()
    }
}

if ($List) { return }

# MI's model is a plain `minecraft:item/generated` with one `layer0`, so a stray .mcmeta would be
# the only way an animation could sneak back in. None may exist for these five sprites.
foreach ($id in $targets) {
    $mcmeta = Join-Path $ItemDir ($id + '.png.mcmeta')
    if (Test-Path -LiteralPath $mcmeta) { Write-Host "   ! unexpected animation metadata: $mcmeta" }
}

$totalProblems = 0
foreach ($id in $targets) {
    $target = Join-Path $ItemDir ($id + '.png')
    if (-not (Test-Path -LiteralPath $target)) { $totalProblems++ }
}
if ($totalProblems -eq 0) {
    Write-Host ''
    Write-Host "BATTERY PORT DONE: $($targets.Count) battery/batteries rebuilt from frame 8 of GregTech's mv_cadmium_battery"
} else {
    Write-Host ''
    Write-Host "BATTERY PORT FAILED: $totalProblems output(s) missing"
    exit 1
}
