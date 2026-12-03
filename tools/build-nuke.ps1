<#
    GregTech's radioactive hazard sign, mounted on the nuclear alloy pipe casing.

    The nuke is a plain cube_bottom_top, so it takes three faces: `side` (drawn on
    all four sides), `top` and `bottom`.  Modern Industrialization's own model
    already names them, so nothing about the model is touched here - only pixels.

    The sign
    --------
    gtceu:radioactive_hazard_sign_block is a full 16x16 painted plate
    (casings/signs/machine_casing_radioactivehazard.png, 592 B, 17 tones).  Its
    artwork is a blocky radiation trefoil in six amber tones (228,181,44 ...
    134,105,45, 74 px in total) sitting on a grey plate.  Only the trefoil is
    lifted out: a pixel counts as sign when it is clearly warm (R > B + 30 and
    R > 120), which separates the amber from every grey on the plate without
    touching the trefoil's anti-aliased edges.

    The casing
    ----------
    The plate behind the sign is not GregTech's grey - the nuke should look like
    the nuclear alloy pipe casing it is named after, so the background is that
    casing texture verbatim (textures/block/pipe_casing/nuclear_alloy_all.png,
    produced by build-vent-pipe-casing.ps1).  Only the 74 trefoil pixels are
    overwritten; every other pixel is the casing's own, which keeps the panel
    relief, the rivets and the frame identical to the pipes next to it.

    The lid
    -------
    Modern Industrialization's nuke_top / nuke_bottom are TNT lids, which read as
    a completely different block next to the casing.  Both are replaced by the
    same casing face with its middle hollowed out:

        rows/cols 0..1 and 14..15   the casing's riveted frame, verbatim
        row/col 2                   one pixel of shadow at the top-left of the opening
        row/col 13                  one pixel of catch-light at the bottom-right
        3..12                       a 2x2 mesh alternating the casing's two darkest tones

    Three of the casing's own nine tones are reused, so the lid cannot drift away
    from the shell.  No connection texture is involved: the nuke model is a plain
    cube_bottom_top, so both lids are ordinary 16x16 faces.

    Usage:
      powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-nuke.ps1 [-WhatIf]
#>

param(
    [switch] $WhatIf
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$RepoRoot = Split-Path $PSScriptRoot -Parent
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$MiAssets = Join-Path $PackRoot 'assets/modern_industrialization'
$BackupRoot = Join-Path $env:TEMP 'nuke-face-before/pack'

$CasingRel  = 'textures/block/pipe_casing/nuclear_alloy_all.png'
$CasingMd5  = '9A5E706738336533D385CEAE0C554DE7'
$CasingSize = 335

$SignPath = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/casings/signs/machine_casing_radioactivehazard.png'
$SignMd5  = '06E1F1C6BE5B5AEEB33C0F8202390871'
$SignSize = 592

# Amber on grey: the sign is warm, the plate never is (its darkest tone is 49,45,41,
# i.e. R - B = 8).  Both thresholds sit far from either side, so no plate pixel is
# ever mistaken for the trefoil.
$SignMinRed   = 120
$SignMinWarm  = 30

function Assert-File {
    param([string] $Path, [string] $ExpectedMd5, [long] $ExpectedSize)
    if (-not (Test-Path -LiteralPath $Path)) { throw "missing source: $Path" }
    $size = (Get-Item -LiteralPath $Path).Length
    if ($size -ne $ExpectedSize) { throw "$Path is $size bytes, expected $ExpectedSize" }
    $md5 = (Get-FileHash -LiteralPath $Path -Algorithm MD5).Hash
    if ($md5 -ne $ExpectedMd5) { throw "$Path MD5 is $md5, expected $ExpectedMd5" }
}

function Backup-File {
    param([string] $Path)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $rel = $Path.Substring($PackRoot.Length).TrimStart('\', '/')
    $dest = Join-Path $BackupRoot $rel
    if (Test-Path -LiteralPath $dest) { return }
    $dir = Split-Path $dest -Parent
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $dest
}

function Save-Png {
    param($Bitmap, [string] $Path)
    $tmp = Join-Path $env:TEMP ('nuke-' + [guid]::NewGuid().ToString('N') + '.png')
    $Bitmap.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    Copy-Item -LiteralPath $tmp -Destination $Path -Force
    Remove-Item -LiteralPath $tmp -Force
}

function Get-ToneList {
    param($Bitmap)
    $seen = @{}
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $seen['{0},{1},{2}' -f $c.R, $c.G, $c.B] = 1
        }
    }
    $list = @()
    foreach ($key in $seen.Keys) {
        $p = $key.Split(',')
        $list += [pscustomobject]@{ R = [int]$p[0]; G = [int]$p[1]; B = [int]$p[2]
                                    Lum = (0.299 * [int]$p[0] + 0.587 * [int]$p[1] + 0.114 * [int]$p[2]) }
    }
    return @($list | Sort-Object -Property Lum)
}

function Get-Opaque {
    param($Bitmap, [int] $X, [int] $Y)
    $c = $Bitmap.GetPixel($X, $Y)
    return [System.Drawing.Color]::FromArgb(255, $c.R, $c.G, $c.B)
}

function Test-SignPixel {
    param($Pixel)
    return (($Pixel.R -gt ($Pixel.B + $SignMinWarm)) -and ($Pixel.R -gt $SignMinRed))
}

Add-Type -AssemblyName System.Drawing

$casingPath = Join-Path $MiAssets $CasingRel
Assert-File $casingPath $CasingMd5 $CasingSize
Assert-File $SignPath $SignMd5 $SignSize

$bmpCasing = [System.Drawing.Bitmap]::FromFile($casingPath)
$bmpSign   = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $SignPath).Path)

if ($bmpCasing.Width -ne 16 -or $bmpCasing.Height -ne 16) { throw "casing is $($bmpCasing.Width)x$($bmpCasing.Height), expected 16x16" }
if ($bmpSign.Width -ne 16 -or $bmpSign.Height -ne 16) { throw "sign is $($bmpSign.Width)x$($bmpSign.Height), expected 16x16" }

# Count the trefoil once, so the report can say how much of the face is sign.
$signPixels = 0
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        if (Test-SignPixel $bmpSign.GetPixel($x, $y)) { $signPixels++ }
    }
}

Write-Host ('== nuke : {0} sign pixel(s) from the hazard plate onto the nuclear alloy pipe casing' -f $signPixels) -ForegroundColor Cyan

if ($WhatIf) {
    Write-Host "   would write textures/block/nuke.png (casing + trefoil)"
    Write-Host "   would write textures/block/nuke_top.png and nuke_bottom.png (casing frame + hollowed lid)"
    Write-Host "   would write models/block/nuke.json (top/bottom -> nuke_top / nuke_bottom, not vanilla tnt)"
    $bmpCasing.Dispose()
    $bmpSign.Dispose()
    Write-Host 'NUKE FACE (dry run)' -ForegroundColor Yellow
    exit 0
}

# The side face: casing everywhere, trefoil on top.
$bmpSide = New-Object System.Drawing.Bitmap(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $base = $bmpCasing.GetPixel($x, $y)
        $over = $bmpSign.GetPixel($x, $y)
        if (Test-SignPixel $over) {
            $bmpSide.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $over.R, $over.G, $over.B))
        } else {
            $bmpSide.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $base.R, $base.G, $base.B))
        }
    }
}

$sideOut  = Join-Path $MiAssets 'textures/block/nuke.png'
$topOut   = Join-Path $MiAssets 'textures/block/nuke_top.png'
$botOut   = Join-Path $MiAssets 'textures/block/nuke_bottom.png'
$modelOut = Join-Path $MiAssets 'models/block/nuke.json'

# Why the pack has to ship the model as well
# ------------------------------------------
# The sources tree under .refer points nuke's top/bottom at modern_industrialization:block/nuke_top
# and nuke_bottom, but the 2.5.6 jar that actually runs still has
#
#     "top": "minecraft:block/tnt_top", "bottom": "minecraft:block/tnt_bottom"
#
# so replacing nuke_top / nuke_bottom alone changes nothing - those two files are never sampled and
# the block keeps vanilla TNT lids.  Shipping models/block/nuke.json is the whole fix: it is a plain
# cube_bottom_top, so it also drives the item model, and it is what makes any of the three textures
# below reachable.
$modelJson = @'
{
  "parent": "minecraft:block/cube_bottom_top",
  "textures": {
    "top": "modern_industrialization:block/nuke_top",
    "bottom": "modern_industrialization:block/nuke_bottom",
    "side": "modern_industrialization:block/nuke"
  }
}
'@

foreach ($p in @($sideOut, $topOut, $botOut, $modelOut)) {
    Backup-File $p
    $dir = Split-Path $p -Parent
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
}

# The lid: the same casing face with its middle hollowed out.
#   band 0..1 / 14..15  the casing's riveted frame, untouched
#   rim  2 / 13         1 px shadow at the top-left of the opening, 1 px catch-light at the bottom-right
#   floor 3..12         fine 2x2 mesh of the casing's two darkest tones, so the cavity reads as depth
# Everything is taken from the casing's own nine tones - the lid cannot drift from the shell.
$tones = Get-ToneList $bmpCasing
if ($tones.Count -lt 4) { throw "casing has only $($tones.Count) tone(s); the lid needs at least 4" }
$toneShadow = $tones[0]
$toneFloor  = $tones[1]
$toneLight  = $tones[3]

$bmpLid = New-Object System.Drawing.Bitmap(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        if ($x -lt 2 -or $x -gt 13 -or $y -lt 2 -or $y -gt 13) {
            $bmpLid.SetPixel($x, $y, (Get-Opaque $bmpCasing $x $y))
            continue
        }
        if ($x -eq 2 -or $y -eq 2) {
            $bmpLid.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $toneShadow.R, $toneShadow.G, $toneShadow.B))
            continue
        }
        if ($x -eq 13 -or $y -eq 13) {
            $bmpLid.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $toneLight.R, $toneLight.G, $toneLight.B))
            continue
        }
        $cell = ([math]::Floor($x / 2) + [math]::Floor($y / 2)) % 2
        $tone = if ($cell -eq 0) { $toneShadow } else { $toneFloor }
        $bmpLid.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $tone.R, $tone.G, $tone.B))
    }
}

Save-Png $bmpSide $sideOut
Save-Png $bmpLid  $topOut
Save-Png $bmpLid  $botOut
[System.IO.File]::WriteAllText($modelOut, $modelJson, (New-Object System.Text.UTF8Encoding($false)))
$bmpSide.Dispose()
$bmpLid.Dispose()

# ---- verification -------------------------------------------------------------------
$errors = New-Object System.Collections.Generic.List[string]

$side = [System.Drawing.Bitmap]::FromFile($sideOut)
$top  = [System.Drawing.Bitmap]::FromFile($topOut)
$bot  = [System.Drawing.Bitmap]::FromFile($botOut)

if ($side.Width -ne 16 -or $side.Height -ne 16) { $errors.Add("side is $($side.Width)x$($side.Height)") }

$lit = 0
$wrongBase = 0
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $out = $side.GetPixel($x, $y)
        $over = $bmpSign.GetPixel($x, $y)
        $base = $bmpCasing.GetPixel($x, $y)
        if ($out.A -ne 255) { $errors.Add("side ($x,$y) is not opaque") }
        if (Test-SignPixel $over) {
            if ($out.ToArgb() -ne [System.Drawing.Color]::FromArgb(255, $over.R, $over.G, $over.B).ToArgb()) {
                $errors.Add("side ($x,$y) does not carry the sign colour")
            }
            $lit++
        } elseif ($out.ToArgb() -ne [System.Drawing.Color]::FromArgb(255, $base.R, $base.G, $base.B).ToArgb()) {
            $wrongBase++
        }
    }
}
if ($lit -ne $signPixels) { $errors.Add("side carries $lit sign pixel(s), expected $signPixels") }
if ($wrongBase -ne 0) { $errors.Add("$wrongBase pixel(s) were changed outside the sign") }

$frameKept = 0
$cavityTones = @{}
foreach ($pair in @(@('top', $top), @('bottom', $bot))) {
    $name = $pair[0]
    $bmp = $pair[1]
    if ($bmp.Width -ne 16 -or $bmp.Height -ne 16) { $errors.Add("$name is $($bmp.Width)x$($bmp.Height)") }
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $out = $bmp.GetPixel($x, $y)
            if ($out.A -ne 255) { $errors.Add("$name ($x,$y) is not opaque") }
            if ($x -lt 2 -or $x -gt 13 -or $y -lt 2 -or $y -gt 13) {
                if ($out.ToArgb() -ne (Get-Opaque $bmpCasing $x $y).ToArgb()) {
                    $errors.Add("$name frame differs from the casing at ($x,$y)")
                }
                if ($name -eq 'top') { $frameKept++ }
            } else {
                $cavityTones['{0},{1},{2}' -f $out.R, $out.G, $out.B] = 1
            }
        }
    }
}
if ($frameKept -ne 112) { $errors.Add("lid frame keeps $frameKept pixel(s), expected the 112 of the 2 px band (256 - 12x12)") }
# Three tones only: the shadow rim, the catch-light rim, and the two mesh tones (shadow is shared).
if ($cavityTones.Count -ne 3) {
    $errors.Add("lid cavity uses $($cavityTones.Count) colour(s), expected 3 (rim shadow, rim light, mesh)")
}
foreach ($key in $cavityTones.Keys) {
    $allowed = @(('{0},{1},{2}' -f $toneShadow.R, $toneShadow.G, $toneShadow.B),
                 ('{0},{1},{2}' -f $toneFloor.R, $toneFloor.G, $toneFloor.B),
                 ('{0},{1},{2}' -f $toneLight.R, $toneLight.G, $toneLight.B))
    if ($allowed -notcontains $key) { $errors.Add("lid cavity uses $key, which is not one of the casing's own tones") }
}

$side.Dispose(); $top.Dispose(); $bot.Dispose()
$bmpCasing.Dispose(); $bmpSign.Dispose()

# The model is what decides whether any of the three textures is ever sampled, so check it too:
# if this file kept GregTech-free tnt textures the block would silently fall back to vanilla TNT lids.
if (-not (Test-Path -LiteralPath $modelOut)) {
    $errors.Add('models/block/nuke.json was not written')
} else {
    $modelText = Get-Content -LiteralPath $modelOut -Raw
    foreach ($needle in @('cube_bottom_top', 'modern_industrialization:block/nuke_top',
                          'modern_industrialization:block/nuke_bottom', 'modern_industrialization:block/nuke')) {
        if ($modelText -notmatch [regex]::Escape($needle)) { $errors.Add("model is missing `"$needle`"") }
    }
    if ($modelText -match 'tnt_top|tnt_bottom') {
        $errors.Add('model still points the lids at vanilla tnt textures')
    }
}

if ($errors.Count -gt 0) {
    Write-Host "NUKE FACE FAILED ($($errors.Count) problem(s)):" -ForegroundColor Red
    $errors | Select-Object -First 10 | ForEach-Object { Write-Host "   $_" -ForegroundColor Red }
    exit 1
}

Write-Host ('   side   : 16x16, {0} sign pixel(s), {1} casing pixel(s) untouched' -f $lit, (256 - $lit)) -ForegroundColor Gray
Write-Host ('   lid    : {0} frame pixel(s) kept, cavity hollowed to 3 casing tone(s)' -f $frameKept) -ForegroundColor Gray
Write-Host 'NUKE FACE DONE: radioactive sign on the nuclear alloy casing, hollowed lid on top and bottom' -ForegroundColor Green
