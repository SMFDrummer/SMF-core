<#
.SYNOPSIS
    Ports GregTech's bucket sprite onto Modern Industrialization's 72 fluid buckets.

.DESCRIPTION
    Modern Industrialization ships 72 fluid buckets and every one of them is missing from this
    resource pack. GregTech, meanwhile, draws 434 of them -- all at 128x128 and all a clean 8x
    upscale of a 16x16 sprite, so they down-sample losslessly.

    The two sets are geometrically the same drawing. Measured 2026-11-14:

      * both sides use exactly two alpha masks, and the two masks are cell-for-cell identical:
        GregTech's 83 bucket group == MI's 18 bucket group (liquid band low, y6..y12)
        GregTech's 351 bucket group == MI's 54 bucket group (liquid band high, y3..y5)
      * every bucket, on both sides, is 146 opaque pixels = 118 body + 28 liquid
      * GregTech's 118 body cells carry the SAME tone in all 83 (resp. all 351) buckets, i.e. one
        fixed body per mask, with the grey ladder 52 / 113 / 148 / 166 / 213 / 252
      * MI's body is a different paint (0 of 4152 same-name cells share a single RGB) on the same
        luminance skeleton -- the ladder there is 53 / 114 / 150 / 168 / 216 / 255, plus 120 and 152
        where the liquid band bleeds into the body. Its GAS group is drawn mirrored.

    So the body is NOT portable art: it is each mod's own shading of the same silhouette. What IS
    portable, and what this script transplants, is the LIQUID: GregTech's 28-cell liquid shape --
    including four cells MI never paints (`5,6 5,8 5,9 6,9` low, `9,6 10,6 10,7 10,9` high), which
    is GregTech's drop running down the inside wall. MI paints only 24 of those cells; the other
    four are plain body grey.

    Per bucket:
      1. take MI's own sprite as the canvas, untouched
      2. decide the mask from the canvas's own alpha, so MI's own grouping drives the template
      3. find the brightest NON-GREY pixel inside the 28 liquid cells -- that is the fluid's colour
         (steam, high pressure steam, synthetic oil and synthetic rubber are pure grey, and fall
         back to the brightest liquid cell)
      4. paint all 28 liquid cells with that colour scaled by GregTech's per-cell relative
         luminance, taken as the mean over every GregTech bucket of that mask, each normalised by
         its own brightest liquid cell. That average is the white model: it carries GregTech's
         shading and none of any particular fluid's hue.

    The result keeps MI's body byte for byte and gives it GregTech's liquid, which is the only part
    of the two drawings that actually differs. `-UseGtBody` swaps the body for GregTech's as well
    (visually a 1..3 step brightening plus a horizontal flip of the 18-bucket gas group) -- provided
    for comparison, not the default.

    Nothing here invents a colour: the hue of every bucket is measured off Modern
    Industrialization's own sprite of that same fluid, so neighbouring fluids stay in one family.

.PARAMETER Name
    Bucket item ids to port (without the `_bucket` suffix). Defaults to all 72.

.PARAMETER UseGtBody
    Take the 118 body cells from GregTech too. Off by default: MI's body is its own art.

.PARAMETER WhatIf
    Report what would change without writing anything.

.PARAMETER List
    Print the plan and the measured colour of each fluid, then exit.

.PARAMETER Restore
    Put Modern Industrialization's own bucket sprites back (byte for byte from the jar) and exit.
    The jar rather than the backup directory is the source of truth: a bucket that existed in the
    pack before this script ever ran is, by definition, the jar's file.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-buckets.ps1 -List

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-buckets.ps1 -Name steam,diesel
#>
[CmdletBinding()]
param(
    [string[]] $Name,
    [switch] $UseGtBody,
    [switch] $Restore,
    [switch] $WhatIf,
    [switch] $List
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$RepoRoot = Split-Path -Parent $PSScriptRoot
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$ItemDir = Join-Path $PackRoot 'assets/modern_industrialization/textures/item'
$BackupRoot = Join-Path $env:TEMP 'port-buckets-before'
$GtDir = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'

$Size = 16
$OpaqueCount = 146
$BodyCount = 118
$LiquidCount = 28

# GregTech's two masks, identified by one representative sprite each. The MD5s pin the exact files
# the white model below was measured from -- if the dump is ever re-cut, this fails loudly instead
# of silently repainting 72 sprites from a different template.
$GasTemplateName = 'steam_bucket.png'
$GasTemplateMd5 = '88A28975C2E212721164BA5E0E4B6315'
$FluidTemplateName = 'sulfuric_acid_bucket.png'
$FluidTemplateMd5 = '0A85CE51D9977875645891C921F8E423'

# GregTech's 28 liquid cells per mask, measured off the dump on 2026-11-14. Low band first (the
# 83-bucket gas mask) then the high band (the 351-bucket fluid mask). The four cells MI never
# paints are 5,6 5,8 5,9 6,9 and 9,6 10,6 10,7 10,9; they are GregTech's wall drop.
$LowLiquid = @(
    '5,6', '5,8', '5,9', '6,9', '5,10', '6,10', '7,10', '8,10', '9,10', '10,10',
    '3,11', '4,11', '5,11', '6,11', '7,11', '8,11', '9,11', '10,11', '11,11', '12,11',
    '4,12', '5,12', '6,12', '7,12', '8,12', '9,12', '10,12', '11,12'
)
$HighLiquid = @(
    '4,3', '5,3', '6,3', '7,3', '8,3', '9,3', '10,3', '11,3',
    '3,4', '4,4', '5,4', '6,4', '7,4', '8,4', '9,4', '10,4', '11,4', '12,4',
    '5,5', '6,5', '7,5', '8,5', '9,5', '10,5',
    '9,6', '10,6', '10,7', '10,9'
)

# White model: mean relative luminance of each liquid cell over every GregTech bucket of the mask,
# each bucket normalised by its own brightest liquid cell. Measured 2026-11-14.
$LowModel = @{
    '5,6' = 0.9252; '5,8' = 0.9259; '5,9' = 0.8023; '6,9' = 0.8021; '5,10' = 0.9261
    '6,10' = 0.9251; '7,10' = 0.8874; '8,10' = 0.8895; '9,10' = 0.8668; '10,10' = 0.8650
    '3,11' = 0.8870; '4,11' = 0.9248; '5,11' = 0.9244; '6,11' = 0.9248; '7,11' = 0.9265
    '8,11' = 0.8891; '9,11' = 0.8645; '10,11' = 0.8635; '11,11' = 0.8651; '12,11' = 0.8877
    '4,12' = 0.9960; '5,12' = 0.9248; '6,12' = 0.9251; '7,12' = 0.9269; '8,12' = 0.8878
    '9,12' = 0.8874; '10,12' = 0.8858; '11,12' = 0.9262
}
$HighModel = @{
    '4,3' = 0.9899; '5,3' = 0.8437; '6,3' = 0.8475; '7,3' = 0.8804; '8,3' = 0.9091
    '9,3' = 0.8676; '10,3' = 0.8622; '11,3' = 0.9023; '3,4' = 0.8959; '4,4' = 0.8629
    '5,4' = 0.8256; '6,4' = 0.8719; '7,4' = 0.9009; '8,4' = 0.9117; '9,4' = 0.8667
    '10,4' = 0.8630; '11,4' = 0.8638; '12,4' = 0.8843; '5,5' = 0.8279; '6,5' = 0.8795
    '7,5' = 0.9614; '8,5' = 0.8437; '9,5' = 0.8638; '10,5' = 0.8660; '9,6' = 0.7831
    '10,6' = 0.7828; '10,7' = 0.8738; '10,9' = 0.8639
}

function Resolve-MiJar {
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
    throw 'Modern Industrialization''s jar was not found under any gradle cache.'
}

function Assert-Clean8x {
    # GregTech's bucket renders are 8x integer upscales. Sampling (x*8, y*8) is only lossless when
    # every 8x8 block is internally flat, so that is checked rather than assumed.
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path)
    if (($Bitmap.Width % 16) -ne 0 -or ($Bitmap.Height % 16) -ne 0) {
        throw "$Path is $($Bitmap.Width)x$($Bitmap.Height), not a multiple of 16"
    }
    $scale = $Bitmap.Width / 16
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $anchor = $Bitmap.GetPixel([int]([math]::Floor($x / $scale)) * $scale, [int]([math]::Floor($y / $scale)) * $scale)
            if ($Bitmap.GetPixel($x, $y).ToArgb() -ne $anchor.ToArgb()) {
                throw "$Path is not a clean $($scale)x upscale (differs at ${x},${y})"
            }
        }
    }
}

function Get-SampledRender {
    param([System.Drawing.Bitmap] $Bitmap)
    $scale = $Bitmap.Width / 16
    $cells = New-Object 'int[,]' 16, 16
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $cells[$x, $y] = $Bitmap.GetPixel($x * $scale, $y * $scale).ToArgb()
        }
    }
    return , $cells
}

function Get-Cell { param($Cells, [int] $X, [int] $Y) $raw = $Cells[$X, $Y]; return [System.Drawing.Color]::FromArgb($raw) }

function Get-Lum { param($Pixel) return (0.299 * $Pixel.R) + (0.587 * $Pixel.G) + (0.114 * $Pixel.B) }

function Test-Grey { param($Pixel) return ($Pixel.R -eq $Pixel.G) -and ($Pixel.G -eq $Pixel.B) }

function Split-Cell { param([string] $Cell) $p = $Cell -split ','; return @([int]$p[0], [int]$p[1]) }

function Save-Png {
    param($Bitmap, [string] $Path)
    # -List is a report and must not touch the pack either, same as -WhatIf.
    if ($WhatIf -or $List) { return }
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $scratch = Join-Path $env:TEMP ('bk-' + [guid]::NewGuid().ToString('N') + '.png')
    $Bitmap.Save($scratch, [System.Drawing.Imaging.ImageFormat]::Png)
    Move-Item -LiteralPath $scratch -Destination $Path -Force
}

function Backup-File {
    param([string] $Path, [string] $Relative)
    if ($WhatIf -or $List) { return }
    $dest = Join-Path $BackupRoot $Relative
    if (Test-Path -LiteralPath $dest) { return }
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $dest
}

# ------------------------------------------------------------------------------- templates
$gasPath = Join-Path $GtDir $GasTemplateName
$fluidPath = Join-Path $GtDir $FluidTemplateName
foreach ($pair in @(@($gasPath, $GasTemplateMd5), @($fluidPath, $FluidTemplateMd5))) {
    if (-not (Test-Path -LiteralPath $pair[0])) { throw "missing GregTech template: $($pair[0])" }
    $hash = (Get-FileHash -LiteralPath $pair[0] -Algorithm MD5).Hash
    if ($hash -ne $pair[1]) { throw "$($pair[0]) has MD5 $hash, expected $($pair[1])" }
}

$templates = @{}
foreach ($spec in @(@('low', $gasPath, $LowLiquid, $LowModel), @('high', $fluidPath, $HighLiquid, $HighModel))) {
    $bmp = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $spec[1]).Path)
    try {
        Assert-Clean8x $bmp $spec[1]
        $cells = Get-SampledRender $bmp
    } finally { $bmp.Dispose() }
    $alpha = New-Object 'bool[,]' 16, 16
    $opaque = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            if ((Get-Cell $cells $x $y).A -gt 0) { $alpha[$x, $y] = $true; $opaque++ }
        }
    }
    if ($opaque -ne $OpaqueCount) { throw "$($spec[1]) has $opaque opaque pixel(s), expected $OpaqueCount" }
    $model = $spec[3]
    $peak = 0.0
    foreach ($c in $spec[2]) { if ($model[$c] -gt $peak) { $peak = $model[$c] } }
    $templates[$spec[0]] = @{ Cells = $cells; Alpha = $alpha; Liquid = $spec[2]; Model = $model; Peak = $peak }
}
Write-Verbose ("templates ready: low peak {0}, high peak {1}" -f $templates['low'].Peak, $templates['high'].Peak)

function Get-MaskKey {
    # Which of GregTech's two templates this alpha mask belongs to.
    param([bool[,]] $Alpha)
    $low = $templates['low'].Alpha
    $high = $templates['high'].Alpha
    $isLow = $true
    $isHigh = $true
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            if ($Alpha[$x, $y] -ne $low[$x, $y]) { $isLow = $false }
            if ($Alpha[$x, $y] -ne $high[$x, $y]) { $isHigh = $false }
        }
    }
    if ($isLow) { return 'low' }
    if ($isHigh) { return 'high' }
    return $null
}

# ------------------------------------------------------------------------------- input
$jar = Resolve-MiJar
$sources = [ordered]@{}
$rawBytes = @{}
$zip = [System.IO.Compression.ZipFile]::OpenRead($jar)
try {
    foreach ($entry in ($zip.Entries | Where-Object { $_.FullName -like 'assets/modern_industrialization/textures/item/*_bucket.png' })) {
        $id = [System.IO.Path]::GetFileNameWithoutExtension($entry.FullName)
        if ($id -notlike '*_bucket') { continue }
        $stream = $entry.Open()
        try {
            $copy = New-Object System.IO.MemoryStream
            $stream.CopyTo($copy)
            $bytes = $copy.ToArray()
            $copy.Dispose()
            $copy = New-Object System.IO.MemoryStream(, $bytes)
            $bmp = [System.Drawing.Bitmap]::new($copy)
            try {
                if ($bmp.Width -ne $Size -or $bmp.Height -ne $Size) {
                    throw "$id : MI sprite is $($bmp.Width)x$($bmp.Height), expected ${Size}x${Size}"
                }
                $cells = New-Object 'int[,]' 16, 16
                for ($y = 0; $y -lt 16; $y++) { for ($x = 0; $x -lt $Size; $x++) { $cells[$x, $y] = $bmp.GetPixel($x, $y).ToArgb() } }
            } finally { $bmp.Dispose(); $copy.Dispose() }
        } finally { $stream.Dispose() }
        $sources[$id] = $cells
        $rawBytes[$id] = $bytes
    }
} finally { $zip.Dispose() }

if ($sources.Count -ne 72) { throw "found $($sources.Count) MI bucket sprites in the jar, expected 72" }

$targets = @()
if ($Name) {
    foreach ($id in $Name) {
        $full = if ($id -like '*_bucket') { $id } else { $id + '_bucket' }
        if (-not $sources.Contains($full)) { throw "unknown bucket '$id'" }
        $targets += $full
    }
} else {
    $targets = @($sources.Keys)
}

# ------------------------------------------------------------------------------- plan
if ($Restore) {
    # Modern Industrialization's own sprite is the jar's file, byte for byte. Nothing to derive.
    $restored = 0
    foreach ($id in $targets) {
        $relative = 'modern_industrialization/textures/item/' + $id + '.png'
        $target = Join-Path $ItemDir ($id + '.png')
        if ($WhatIf) { Write-Host "  would restore $relative"; $restored++; continue }
        $scratch = Join-Path $env:TEMP ('bk-restore-' + [guid]::NewGuid().ToString('N') + '.png')
        [System.IO.File]::WriteAllBytes($scratch, $rawBytes[$id])
        Move-Item -LiteralPath $scratch -Destination $target -Force
        $restored++
    }
    Write-Host ("BUCKET RESTORE DONE: {0} sprite(s) put back to Modern Industrialization's own art" -f $restored)
    return
}

if ($List -or $WhatIf) {
    Write-Host "sources : $jar"
    Write-Host "pack    : $ItemDir"
    Write-Host ("targets : {0} bucket(s){1}" -f $targets.Count, $(if ($UseGtBody) { '  body = GregTech' } else { '  body = MI (default)' }))
    Write-Host ''
    Write-Host '  bucket                                       mask   fluid colour'
}

# ------------------------------------------------------------------------------- port
$done = 0
$problems = 0
foreach ($id in $targets) {
    $src = $sources[$id]
    $alpha = New-Object 'bool[,]' 16, 16
    $opaque = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            if ((Get-Cell $src $x $y).A -gt 0) { $alpha[$x, $y] = $true; $opaque++ }
        }
    }
    if ($opaque -ne $OpaqueCount) { throw "$id : MI sprite has $opaque opaque pixel(s), expected $OpaqueCount" }
    $maskKey = Get-MaskKey $alpha
    if (-not $maskKey) { throw "$id : its alpha mask is neither of GregTech's two bucket masks" }
    $tpl = $templates[$maskKey]

    # The fluid's colour: brightest non-grey pixel inside the liquid cells. Steam, high pressure
    # steam, synthetic oil and synthetic rubber are grey all the way through and fall back to the
    # brightest liquid cell, which keeps them looking like the grey-white fluids they are.
    $peakColour = $null
    $peakLum = -1.0
    $greyPeak = $null
    $greyLum = -1.0
    foreach ($cell in $tpl.Liquid) {
        $xy = Split-Cell $cell
        $px = Get-Cell $src $xy[0] $xy[1]
        if ($px.A -eq 0) { continue }
        $lum = Get-Lum $px
        if (-not (Test-Grey $px)) { if ($lum -gt $peakLum) { $peakLum = $lum; $peakColour = $px } }
        if ($lum -gt $greyLum) { $greyLum = $lum; $greyPeak = $px }
    }
    if (-not $peakColour) { $peakColour = $greyPeak }
    if (-not $peakColour) { throw "$id : no opaque pixel inside the 28 liquid cells" }

    $out = [System.Drawing.Bitmap]::new($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    try {
        $painted = 0
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $cell = "$x,$y"
                if ($tpl.Model.ContainsKey($cell)) {
                    $ratio = $tpl.Model[$cell] / $tpl.Peak
                    $r = [int][math]::Round($peakColour.R * $ratio)
                    $gg = [int][math]::Round($peakColour.G * $ratio)
                    $b = [int][math]::Round($peakColour.B * $ratio)
                    if ($r -gt 255) { $r = 255 }
                    if ($gg -gt 255) { $gg = 255 }
                    if ($b -gt 255) { $b = 255 }
                    $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $r, $gg, $b))
                    $painted++
                    continue
                }
                if ($UseGtBody) {
                    $raw = $tpl.Cells[$x, $y]
                    $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($raw))
                } else {
                    $out.SetPixel($x, $y, (Get-Cell $src $x $y))
                }
            }
        }

        # ---- verify before writing
        $errors = New-Object System.Collections.Generic.List[string]
        $kept = 0
        $liq = 0
        $opaqueOut = 0
        $greyLiquid = 0
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $a = Get-Cell $src $x $y
                $b = $out.GetPixel($x, $y)
                if ($a.A -ne $b.A) { $errors.Add("alpha changed at ($x,$y)") }
                if ($b.A -ne 0) { $opaqueOut++ }
                $cell = "$x,$y"
                if ($tpl.Model.ContainsKey($cell)) {
                    $liq++
                    if ((Test-Grey $b) -and (-not (Test-Grey $peakColour))) { $greyLiquid++ }
                    continue
                }
                if (-not $UseGtBody) {
                    if ($a.ToArgb() -ne $b.ToArgb()) { $errors.Add("body pixel changed at ($x,$y)") }
                    if ($a.A -ne 0) { $kept++ }
                } else {
                    $raw = $tpl.Cells[$x, $y]
                    if ($b.ToArgb() -ne [System.Drawing.Color]::FromArgb($raw).ToArgb()) { $errors.Add("body pixel is not GregTech's at ($x,$y)") }
                }
            }
        }
        if ($opaqueOut -ne $OpaqueCount) { $errors.Add("$opaqueOut opaque pixel(s) written, expected $OpaqueCount") }
        if ($liq -ne $LiquidCount) { $errors.Add("$liq liquid cell(s) painted, expected $LiquidCount") }
        if ($greyLiquid -gt 0) { $errors.Add("$greyLiquid liquid cell(s) came out grey although the fluid is coloured") }
        if (-not $UseGtBody) {
            if ($kept -ne $BodyCount) { $errors.Add("$kept body pixel(s) kept, expected $BodyCount") }
        }

        $relative = 'modern_industrialization/textures/item/' + $id + '.png'
        $target = Join-Path $ItemDir ($id + '.png')
        if (Test-Path -LiteralPath $target) { Backup-File $target $relative }
        if (-not $WhatIf) { Save-Png $out $target }

        if ($List -or $WhatIf) {
            Write-Host ('  {0,-44} {1,-5} {2,3},{3,3},{4,3}  {5}' -f $id, $maskKey, $peakColour.R, $peakColour.G, $peakColour.B, $(if (Test-Grey $peakColour) { 'grey fluid' } else { 'hue taken from MI' }))
        }
        if ($errors.Count -gt 0) {
            $problems++
            Write-Host ("== {0,-40} {1} problem(s)" -f $id, $errors.Count)
            foreach ($e in $errors) { Write-Host "   ! $e" }
        }
        $done++
    } finally { $out.Dispose() }
}

if ($List) { return }

Write-Host ''
if ($problems -eq 0) {
    Write-Host ("BUCKET PORT DONE: {0} bucket(s) repainted with GregTech's 28-cell liquid shape{1}" -f $done, $(if ($UseGtBody) { ', on GregTech''s body' } else { ', on modern_industrialization''s own body' }))
} else {
    Write-Host "BUCKET PORT FAILED: $problems of $done sprite(s) did not verify"
    exit 1
}
