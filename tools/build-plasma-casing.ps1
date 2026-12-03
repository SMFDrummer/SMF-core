#requires -Version 5.1
<#
.SYNOPSIS
Rebuilds modern_industrialization:plasma_handling_iridium_machine_casing from GregTech's
high_power_casing, in two states.

  active=false  the casing body is recoloured to GregTech's iridium colour, the blue/cyan
                conduit pattern in the middle is left exactly as GregTech drew it.
  active=true   same body, but the conduit pattern cycles through the five colours of MI's
                own quantum_machine_hull, so the pattern breathes red -> coral -> cyan ->
                blue -> violet while the plasma turbine runs.

The pattern is found by colour, not by position: GregTech's three conduit tones are the only
pixels whose blue channel sits 40+ above their red channel (175,233,255 / 173,213,255 /
177,253,255). Every other tone in the texture is a warm or neutral grey (B - R <= 10), so the
split is exact and cannot drift when the texture changes.

Both states are emitted as smfcore:gt_ctm models. The active sheets are vertical strips, which
the gt_ctm loader samples by frame (it divides cell coordinates by the sprite's frame width).

Every source is pinned by MD5; the script refuses to run if GregTech or MI changed one.
.PARAMETER Name
Unused placeholder so the build driver can pass -Name without breaking.
.PARAMETER WhatIf
Print the plan without touching the pack.
#>
param(
    [string]$Name,
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$RepoRoot   = Split-Path -Parent $PSScriptRoot
$PackRoot   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$Assets     = Join-Path $PackRoot 'assets/modern_industrialization'
$ModelDir   = Join-Path $Assets 'models/block'
$ItemDir    = Join-Path $Assets 'models/item'
$McDir      = Join-Path $Assets 'models/machine_casing'
$BsDir      = Join-Path $Assets 'blockstates'
$TexDir     = Join-Path $Assets 'textures/block'
$BackupRoot = Join-Path $env:TEMP 'plasma-casing-before/pack'
$Utf8       = New-Object System.Text.UTF8Encoding($false)

$GtTex     = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/block'
$SrcBase   = Join-Path $GtTex 'casings/hpca/high_power_casing.png'
$SrcSheet  = Join-Path $GtTex 'casings/hpca/high_power_casing_ctm.png'
$MiTex     = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/main/resources/assets/modern_industrialization/textures/block'
$SrcHull   = Join-Path $MiTex 'quantum_machine_hull.png'
$HullMc    = "$SrcHull.mcmeta"

$Id     = 'plasma_handling_iridium_machine_casing'
$Active = "${Id}_active"

# GregTech iridium, ElementMaterials.java: .color(0x99fede)
$IriR = 0x99
$IriG = 0xFE
$IriB = 0xDE

$Sources = [ordered]@{
    'high_power_casing'      = @{ Path = $SrcBase;  Md5 = 'AFA3EB94DE7ECA2B5B63565796D1EE37'; Width = 16; Height = 16 }
    'high_power_casing_ctm'  = @{ Path = $SrcSheet; Md5 = '6DE189C268875E2C4AFBD086D733C486'; Width = 32; Height = 32 }
    'quantum_machine_hull'   = @{ Path = $SrcHull;  Md5 = '9A227C68437B9D9F15181B74FC031D17'; Width = 16; Height = 80 }
    'quantum_machine_hull.mcmeta' = @{ Path = $HullMc; Md5 = '7BBAFECCADA276B15635ABABE9BB92B9'; Width = 0; Height = 0 }
}

function Assert-Source {
    param([string]$Key)
    $spec = $Sources[$Key]
    if (-not (Test-Path $spec.Path)) { throw "missing GregTech source: $($spec.Path)" }
    $md5 = (Get-FileHash $spec.Path -Algorithm MD5).Hash
    if ($md5 -ne $spec.Md5) { throw "source changed: $Key  expected $($spec.Md5)  found $md5" }
    if ($spec.Width -gt 0) {
        $bmp = [System.Drawing.Bitmap]::FromFile($spec.Path)
        try {
            if ($bmp.Width -ne $spec.Width -or $bmp.Height -ne $spec.Height) {
                throw "source $Key is $($bmp.Width)x$($bmp.Height), expected $($spec.Width)x$($spec.Height)"
            }
        } finally { $bmp.Dispose() }
    }
    return $spec.Path
}

function Backup-File {
    param([string]$Path, [string]$Rel)
    if (-not (Test-Path $Path)) { return }
    $dest = Join-Path $BackupRoot $Rel
    if (Test-Path $dest) { return }   # keep the very first copy only
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -Path $Path -Destination $dest -Force
}

function Get-Lum {
    param([System.Drawing.Color]$C)
    return 0.2126 * $C.R + 0.7152 * $C.G + 0.0722 * $C.B
}

# The conduit pattern is the only strongly blue-shifted content in the texture.
function Test-Pattern {
    param([System.Drawing.Color]$C)
    return (($C.B - $C.R) -ge 40)
}

# Luminance window of the body tones only, so recolouring cannot be skewed by the pattern.
function Get-ShellRange {
    param([System.Drawing.Bitmap]$Bmp)
    $lo = 999.0; $hi = -1.0
    for ($y = 0; $y -lt $Bmp.Height; $y++) {
        for ($x = 0; $x -lt $Bmp.Width; $x++) {
            $c = $Bmp.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            if (Test-Pattern $c) { continue }
            $l = Get-Lum $c
            if ($l -lt $lo) { $lo = $l }
            if ($l -gt $hi) { $hi = $l }
        }
    }
    if ($hi -le $lo) { $hi = $lo + 1.0 }
    return @($lo, $hi)
}

function Get-PatternRange {
    param([System.Drawing.Bitmap]$Bmp)
    $lo = 999.0; $hi = -1.0
    for ($y = 0; $y -lt $Bmp.Height; $y++) {
        for ($x = 0; $x -lt $Bmp.Width; $x++) {
            $c = $Bmp.GetPixel($x, $y)
            if ($c.A -eq 0 -or -not (Test-Pattern $c)) { continue }
            $l = Get-Lum $c
            if ($l -lt $lo) { $lo = $l }
            if ($l -gt $hi) { $hi = $l }
        }
    }
    if ($hi -le $lo) { $hi = $lo + 1.0 }
    return @($lo, $hi)
}

# One frame of a face. $Tint = $null keeps the conduit colours as GregTech drew them.
function New-Face {
    param([System.Drawing.Bitmap]$Source, [double]$ShellLo, [double]$ShellHi,
          [double]$PatLo, [double]$PatHi, $Tint)
    $bmp = New-Object System.Drawing.Bitmap($Source.Width, $Source.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $Source.Height; $y++) {
        for ($x = 0; $x -lt $Source.Width; $x++) {
            $c = $Source.GetPixel($x, $y)
            if ($c.A -eq 0) { $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
            $l = Get-Lum $c
            if (Test-Pattern $c) {
                if ($null -eq $Tint) {
                    $bmp.SetPixel($x, $y, $c)
                } else {
                    # Conduit structure survives, hue follows the animation frame. The band is
                    # kept near the top of the tint (0.80..1.00) so the conduits stay brighter
                    # than the body highlights instead of reading as a dark hole.
                    $t = ($l - $PatLo) / ($PatHi - $PatLo)
                    $s = 0.80 + 0.20 * $t
                    $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A,
                        [int][math]::Min(255, [math]::Round($Tint.R * $s)),
                        [int][math]::Min(255, [math]::Round($Tint.G * $s)),
                        [int][math]::Min(255, [math]::Round($Tint.B * $s))))
                }
            } else {
                $t = ($l - $ShellLo) / ($ShellHi - $ShellLo)
                $s = 0.40 + 0.60 * $t
                $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A,
                    [int][math]::Min(255, [math]::Round($IriR * $s)),
                    [int][math]::Min(255, [math]::Round($IriG * $s)),
                    [int][math]::Min(255, [math]::Round($IriB * $s))))
            }
        }
    }
    return $bmp
}

function New-Strip {
    param([System.Drawing.Bitmap[]]$Faces)
    $w = $Faces[0].Width
    $h = $Faces[0].Height * $Faces.Count
    $strip = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($f = 0; $f -lt $Faces.Count; $f++) {
        for ($y = 0; $y -lt $Faces[$f].Height; $y++) {
            for ($x = 0; $x -lt $w; $x++) {
                $strip.SetPixel($x, ($f * $Faces[$f].Height) + $y, $Faces[$f].GetPixel($x, $y))
            }
        }
    }
    return $strip
}

function Get-PaletteTints {
    param([string]$Path)
    $bmp = [System.Drawing.Bitmap]::FromFile((Resolve-Path $Path).Path)
    try {
        $frames = [int]($bmp.Height / 16)
        $tints = @()
        for ($f = 0; $f -lt $frames; $f++) {
            $counts = @{}
            for ($y = 0; $y -lt 16; $y++) {
                for ($x = 0; $x -lt 16; $x++) {
                    $c = $bmp.GetPixel($x, ($f * 16) + $y)
                    if ($c.A -eq 0) { continue }
                    $k = '{0},{1},{2}' -f $c.R, $c.G, $c.B
                    if ($counts.ContainsKey($k)) { $counts[$k]++ } else { $counts[$k] = 1 }
                }
            }
            $best = $null; $bestN = -1
            foreach ($k in $counts.Keys) { if ($counts[$k] -gt $bestN) { $bestN = $counts[$k]; $best = $k } }
            $p = $best.Split(',')
            $r = [int]$p[0]; $g = [int]$p[1]; $b = [int]$p[2]
            $maxCh = @($r, $g, $b) | Measure-Object -Maximum
            $scale = 255.0 / $maxCh.Maximum
            $tints += @{
                R = [int][math]::Min(255, [math]::Round($r * $scale))
                G = [int][math]::Min(255, [math]::Round($g * $scale))
                B = [int][math]::Min(255, [math]::Round($b * $scale))
            }
        }
        return ,$tints
    } finally { $bmp.Dispose() }
}

function Save-Png {
    param([System.Drawing.Bitmap]$Bmp, [string]$Path)
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $tmp = Join-Path $env:TEMP ("smfcore-" + [guid]::NewGuid().ToString('N') + ".png")
    $Bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    Move-Item -Path $tmp -Destination $Path -Force
}

function New-CtmModel {
    param([string]$Base, [string]$Sheet, [switch]$WithActive)
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('{')
    [void]$sb.AppendLine('  "parent": "minecraft:block/block",')
    [void]$sb.AppendLine('  "loader": "smfcore:gt_ctm",')
    [void]$sb.AppendLine('  "textures": {')
    [void]$sb.AppendLine(('    "all": "modern_industrialization:block/{0}",' -f $Base))
    [void]$sb.AppendLine(('    "particle": "modern_industrialization:block/{0}",' -f $Base))
    if ($WithActive) {
        [void]$sb.AppendLine(('    "ctm": "modern_industrialization:block/{0}",' -f $Sheet))
        [void]$sb.AppendLine(('    "active": "modern_industrialization:block/{0}",' -f $Active))
        [void]$sb.AppendLine(('    "active_ctm": "modern_industrialization:block/{0}"' -f "${Active}_ctm"))
    } else {
        [void]$sb.AppendLine(('    "ctm": "modern_industrialization:block/{0}"' -f $Sheet))
    }
    [void]$sb.AppendLine('  }')
    [void]$sb.AppendLine('}')
    return $sb.ToString()
}

function New-Blockstate {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('{')
    [void]$sb.AppendLine('  "variants": {')
    [void]$sb.AppendLine(('    "active=false": {{ "model": "modern_industrialization:block/{0}" }},' -f $Id))
    [void]$sb.AppendLine(('    "active=true":  {{ "model": "modern_industrialization:block/{0}" }}' -f $Active))
    [void]$sb.AppendLine('  }')
    [void]$sb.AppendLine('}')
    return $sb.ToString()
}

function New-ItemModel {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('{')
    [void]$sb.AppendLine('  "parent": "minecraft:block/cube_all",')
    [void]$sb.AppendLine('  "textures": {')
    [void]$sb.AppendLine(('    "all": "modern_industrialization:block/{0}"' -f $Id))
    [void]$sb.AppendLine('  }')
    [void]$sb.AppendLine('}')
    return $sb.ToString()
}

# ---------------------------------------------------------------------------
# Sources
# ---------------------------------------------------------------------------
$basePath  = Assert-Source 'high_power_casing'
$sheetPath = Assert-Source 'high_power_casing_ctm'
$hullPath  = Assert-Source 'quantum_machine_hull'
$hullMc    = Assert-Source 'quantum_machine_hull.mcmeta'
$tints     = Get-PaletteTints $hullPath

Write-Host ("sources verified: casing {0}x{1}, sheet {2}x{3}, hull {4} frame(s)" -f 16, 16, 32, 32, $tints.Count)

$bmpBase  = [System.Drawing.Bitmap]::FromFile((Resolve-Path $basePath).Path)
$bmpSheet = [System.Drawing.Bitmap]::FromFile((Resolve-Path $sheetPath).Path)

$shellBase  = Get-ShellRange   $bmpBase
$shellSheet = Get-ShellRange   $bmpSheet
$patBase    = Get-PatternRange $bmpBase
$patSheet   = Get-PatternRange $bmpSheet

# Classification mask, taken from GregTech's own pixels. The verification below must use
# this, not the recoloured output: the iridium body is itself blue-shifted, so testing the
# output with Test-Pattern would label every body pixel a conduit.
$patMask = @{}
for ($y = 0; $y -lt $bmpBase.Height; $y++) {
    for ($x = 0; $x -lt $bmpBase.Width; $x++) {
        if (Test-Pattern $bmpBase.GetPixel($x, $y)) { $patMask["$x,$y"] = $true }
    }
}
Write-Host ("conduit mask: {0} of {1} pixel(s)" -f $patMask.Count, ($bmpBase.Width * $bmpBase.Height))
Write-Host ("body lum   : base {0:N1}..{1:N1}   sheet {2:N1}..{3:N1}" -f $shellBase[0], $shellBase[1], $shellSheet[0], $shellSheet[1])
Write-Host ("pattern lum: base {0:N1}..{1:N1}   sheet {2:N1}..{3:N1}" -f $patBase[0], $patBase[1], $patSheet[0], $patSheet[1])

$paths = @{
    Bs      = Join-Path $BsDir  "$Id.json"
    Model   = Join-Path $ModelDir "$Id.json"
    ModelA  = Join-Path $ModelDir "$Active.json"
    Item    = Join-Path $ItemDir "$Id.json"
    Mc      = Join-Path $McDir  "$Id.json"
    Tex     = Join-Path $TexDir "$Id.png"
    TexCtm  = Join-Path $TexDir "${Id}_ctm.png"
    TexA    = Join-Path $TexDir "$Active.png"
    TexACtm = Join-Path $TexDir "${Active}_ctm.png"
    McA     = Join-Path $TexDir "$Active.png.mcmeta"
    McACtm  = Join-Path $TexDir "${Active}_ctm.png.mcmeta"
}

if ($WhatIf) {
    Write-Host "would write:"
    foreach ($k in $paths.Keys | Sort-Object) { Write-Host ("   {0,-8} {1}" -f $k, $paths[$k]) }
    $bmpBase.Dispose(); $bmpSheet.Dispose()
    Write-Host 'PLASMA CASING (dry run)'
    exit 0
}

foreach ($k in $paths.Keys | Sort-Object) { Backup-File -Path $paths[$k] -Rel ($paths[$k].Substring($Assets.Length + 1)) }

# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------
$staticBase  = New-Face $bmpBase  $shellBase[0]  $shellBase[1]  $patBase[0]  $patBase[1]  $null
$staticSheet = New-Face $bmpSheet $shellSheet[0] $shellSheet[1] $patSheet[0] $patSheet[1] $null
Save-Png $staticBase  $paths.Tex
Save-Png $staticSheet $paths.TexCtm

$framesBase = @()
$framesSheet = @()
foreach ($tint in $tints) {
    $framesBase  += New-Face $bmpBase  $shellBase[0]  $shellBase[1]  $patBase[0]  $patBase[1]  $tint
    $framesSheet += New-Face $bmpSheet $shellSheet[0] $shellSheet[1] $patSheet[0] $patSheet[1] $tint
}

$stripBase  = New-Strip $framesBase
$stripSheet = New-Strip $framesSheet
Save-Png $stripBase  $paths.TexA
Save-Png $stripSheet $paths.TexACtm

Copy-Item -Path $hullMc -Destination $paths.McA    -Force
Copy-Item -Path $hullMc -Destination $paths.McACtm -Force

[System.IO.File]::WriteAllText($paths.Bs,     (New-Blockstate),                        $Utf8)
[System.IO.File]::WriteAllText($paths.Model,  (New-CtmModel $Id     "${Id}_ctm"),      $Utf8)
[System.IO.File]::WriteAllText($paths.ModelA, (New-CtmModel $Active "${Active}_ctm"),  $Utf8)
[System.IO.File]::WriteAllText($paths.Item,   (New-ItemModel),                         $Utf8)
# The machine-casing copy is the one machines and hatches actually load; it carries the active pair so
# that a running multiblock switches its shell without any block state change.
[System.IO.File]::WriteAllText($paths.Mc,     (New-CtmModel $Id "${Id}_ctm" -WithActive), $Utf8)

$bmpBase.Dispose(); $bmpSheet.Dispose()
foreach ($f in $framesBase) { $f.Dispose() }
foreach ($f in $framesSheet) { $f.Dispose() }
$staticBase.Dispose(); $staticSheet.Dispose()
$stripBase.Dispose(); $stripSheet.Dispose()

Write-Host ("   {0,-6} {1}" -f 'base',  "$((Get-Item $paths.Tex).Length) B  16x16")
Write-Host ("   {0,-6} {1}" -f 'ctm',   "$((Get-Item $paths.TexCtm).Length) B  32x32")
Write-Host ("   {0,-6} {1}" -f 'active', "$((Get-Item $paths.TexA).Length) B  16x80")
Write-Host ("   {0,-6} {1}" -f 'ctm a', "$((Get-Item $paths.TexACtm).Length) B  32x160")
Write-Host ("   tints : " + (($tints | ForEach-Object { "($($_.R),$($_.G),$($_.B))" }) -join ' '))

# ---------------------------------------------------------------------------
# Verify
# ---------------------------------------------------------------------------
$errors = New-Object System.Collections.Generic.List[string]

$bs = Get-Content $paths.Bs -Raw
if ($bs -notmatch '"active=false"') { $errors.Add('blockstate is missing the active=false variant') }
if ($bs -notmatch '"active=true"')  { $errors.Add('blockstate is missing the active=true variant') }
if ($bs -match 'athena')            { $errors.Add('blockstate still mentions athena') }

$mA = Get-Content $paths.ModelA -Raw
if ($mA -notmatch [regex]::Escape("modern_industrialization:block/${Active}_ctm")) { $errors.Add('active model does not sample the animated sheet') }

$mc = Get-Content $paths.Mc -Raw
if ($mc -notmatch '"active"') { $errors.Add('the machine-casing model has no "active" texture entry') }
if ($mc -notmatch '"active_ctm"') { $errors.Add('the machine-casing model has no "active_ctm" sheet entry') }
if ($mc -match 'gtceu:') { $errors.Add('the machine-casing model points at a gtceu: texture') }

$mb = [System.Drawing.Bitmap]::FromFile($paths.Tex)
try {
    if ($mb.Width -ne 16 -or $mb.Height -ne 16) { $errors.Add("static texture is $($mb.Width)x$($mb.Height), expected 16x16") }
} finally { $mb.Dispose() }

$ma = [System.Drawing.Bitmap]::FromFile($paths.TexA)
try {
    if ($ma.Width -ne 16 -or $ma.Height -ne (16 * $tints.Count)) {
        $errors.Add("active texture is $($ma.Width)x$($ma.Height), expected 16x$((16 * $tints.Count))") }
    # the body must be identical in every frame, only the conduits may move
    $bodyDiff = 0; $patDiff = 0
    for ($f = 1; $f -lt $tints.Count; $f++) {
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $a = $ma.GetPixel($x, $y)
                $b = $ma.GetPixel($x, ($f * 16) + $y)
                if ($a.ToArgb() -eq $b.ToArgb()) { continue }
                if ($patMask.ContainsKey("$x,$y")) { $patDiff += 1 } else { $bodyDiff += 1 } } } }
    if ($bodyDiff -ne 0) { $errors.Add("the casing body changes across frames (${bodyDiff} pixel(s))") }
    if ($patDiff -lt 20) { $errors.Add("the conduit pattern does not animate (${patDiff} pixel(s))") }
} finally { $ma.Dispose() }

$mcHash = (Get-FileHash $paths.McA -Algorithm MD5).Hash
if ($mcHash -ne (Get-FileHash $hullMc -Algorithm MD5).Hash) { $errors.Add('active metadata is not MI hull metadata') }

if ($errors.Count -gt 0) {
    Write-Host ''
    Write-Host 'PLASMA CASING FAILED'
    foreach ($e in $errors) { Write-Host "   ! $e" }
    exit 1
}

Write-Host ''
Write-Host ("PLASMA CASING DONE: body in GregTech iridium, {0} conduit frame(s)" -f $tints.Count)
