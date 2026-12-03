param(
    [string]$Name,
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$RepoRoot   = Split-Path -Parent $PSScriptRoot
$PackRoot   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$AssetsRoot = Join-Path $PackRoot 'assets/modern_industrialization'
$ModelDir   = Join-Path $AssetsRoot 'models/block'
$TexDir     = Join-Path $AssetsRoot 'textures/block/barrel'
$BackupRoot = Join-Path $env:TEMP 'barrels-before/pack'
$Utf8       = New-Object System.Text.UTF8Encoding($false)

$GtTex      = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/block'
$DrumSide   = Join-Path $GtTex 'storage/drums/drum/side.png'
$DrumTop    = Join-Path $GtTex 'storage/drums/drum/top.png'
$DrumBottom = Join-Path $GtTex 'storage/drums/drum/bottom.png'
$TankSide   = Join-Path $GtTex 'casings/voltage/max/side.png'
$TankSideMc = "$TankSide.mcmeta"
$TankTop    = Join-Path $GtTex 'casings/voltage/max/top.png'
# MI's quantum machine hull is a five frame colour cycle; quantum_barrel follows it
# instead of a single GregTech material colour.
$HullTex    = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/main/resources/assets/modern_industrialization/textures/block/quantum_machine_hull.png'

# GregTech's metal drum is a plain 16x16x16 cube; its "drum" silhouette lives
# entirely in the grey template textures below. Every MI barrel therefore keeps
# MI's cube geometry and only swaps the texture set.
$Sources = [ordered]@{
    'drum/side'   = @{ Path = $DrumSide;   Md5 = '9BC8CD3F1F60B1AA6694A16A1EC397E2'; Width = 16; Height = 16 }
    'drum/top'    = @{ Path = $DrumTop;    Md5 = '1381CBF2542965E99EC8B41982982C8B'; Width = 16; Height = 16 }
    'drum/bottom' = @{ Path = $DrumBottom; Md5 = '9792687458FF57671DBFE1E0D3720902'; Width = 16; Height = 16 }
    'tank/side'   = @{ Path = $TankSide;   Md5 = '9E2E7A97D1B9B1C210E8F9EC81250DC5'; Width = 16; Height = 160 }
    'tank/side.mcmeta' = @{ Path = $TankSideMc; Md5 = 'FC8975BA341933192FFD1C92B847532D'; Width = 0; Height = 0 }
    'tank/top'    = @{ Path = $TankTop;    Md5 = '4F3679D9BEAC90CDB4E7B3B4719EEFE2'; Width = 16; Height = 16 }
    'hull'        = @{ Path = $HullTex;    Md5 = '9A227C68437B9D9F15181B74FC031D17'; Width = 16; Height = 80 }
    'hull.mcmeta' = @{ Path = "$HullTex.mcmeta"; Md5 = '7BBAFECCADA276B15635ABABE9BB92B9'; Width = 0; Height = 0 }
}

# Colour = GregTech's material primary colour (.color()). The tint is the same
# 40%..100% luminance stretch used by tools/build-tanks.ps1, so a barrel and a
# tank of the same material read as the same metal.
# Palette = follow an MI animation instead: quantum_barrel takes the five hull
# colours so it cycles with the quantum tank beside it.
# creative_barrel has no single colour: it borrows the creative tank palette.
$Table = [ordered]@{
    'iron_barrel'            = @{ Material = 'iron';            Colour = 0xEEEEEE }
    'bronze_barrel'          = @{ Material = 'bronze';          Colour = 0xFFC370 }
    'steel_barrel'           = @{ Material = 'steel';           Colour = 0xA7A7A7 }
    'aluminum_barrel'        = @{ Material = 'aluminium';       Colour = 0x7DB9D8 }
    'stainless_steel_barrel' = @{ Material = 'stainless_steel'; Colour = 0xEDEDFD }
    'titanium_barrel'        = @{ Material = 'titanium';        Colour = 0xED8EEA }
    'quantum_barrel'         = @{ Material = 'quantum_hull';    Palette = 'hull' }
    'creative_barrel'        = @{ Material = 'creative';        Colour = '' }
}

function Assert-Source {
    param([string]$Key)
    $spec = $Sources[$Key]
    if (-not (Test-Path $spec.Path)) { throw "missing GregTech source: $($spec.Path)" }
    $md5 = (Get-FileHash $spec.Path -Algorithm MD5).Hash
    if ($md5 -ne $spec.Md5) { throw "GregTech source changed: $Key  expected $($spec.Md5)  found $md5" }
    if ($spec.Width -gt 0) {
        $bmp = [System.Drawing.Bitmap]::FromFile($spec.Path)
        try {
            if ($bmp.Width -ne $spec.Width -or $bmp.Height -ne $spec.Height) {
                throw "GregTech source $Key is $($bmp.Width)x$($bmp.Height), expected $($spec.Width)x$($spec.Height)"
            }
        } finally { $bmp.Dispose() }
    }
    return $spec.Path
}

function Backup-File {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return }
    $rel  = $Path.Substring((Join-Path $PackRoot 'assets').Length).TrimStart('\', '/')
    $dest = Join-Path $BackupRoot $rel
    if (Test-Path $dest) { return }   # never overwrite an existing rollback copy
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -Path $Path -Destination $dest -Force
}

function Get-Lum {
    param([System.Drawing.Color]$C)
    return (0.299 * $C.R + 0.587 * $C.G + 0.114 * $C.B)
}

function Get-LumRange {
    param([System.Drawing.Bitmap]$Bmp, [int]$Top)
    $lo = 999.0; $hi = -1.0
    for ($y = 0; $y -lt $Bmp.Height; $y++) {
        for ($x = 0; $x -lt $Bmp.Width; $x++) {
            $c = $Bmp.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $l = Get-Lum $c
            if ($l -lt $lo) { $lo = $l }
            if ($l -gt $hi) { $hi = $l }
        }
    }
    if ($hi -le $lo) { $hi = $lo + 1.0 }
    return @($lo, $hi)
}

# Map a grey template pixel onto a single material colour: keep the template's
# shading as a 40%..100% brightness ramp over the material's own hue.
function Tint-ByColour {
    param([System.Drawing.Bitmap]$Src, [int]$Colour)
    $cr = ($Colour -shr 16) -band 0xFF
    $cg = ($Colour -shr 8) -band 0xFF
    $cb = $Colour -band 0xFF
    $range = Get-LumRange $Src 0
    $lo = $range[0]; $hi = $range[1]
    $bmp = New-Object System.Drawing.Bitmap($Src.Width, $Src.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $Src.Height; $y++) {
        for ($x = 0; $x -lt $Src.Width; $x++) {
            $c = $Src.GetPixel($x, $y)
            if ($c.A -eq 0) { $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
            $t = ((Get-Lum $c) - $lo) / ($hi - $lo)
            $s = 0.40 + 0.60 * $t
            $r = [int][math]::Round($cr * $s); if ($r -gt 255) { $r = 255 }
            $g = [int][math]::Round($cg * $s); if ($g -gt 255) { $g = 255 }
            $b = [int][math]::Round($cb * $s); if ($b -gt 255) { $b = 255 }
            $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
        }
    }
    return $bmp
}

# Map a grey template pixel onto an existing palette (the creative tank's own
# tones) so a barrel of that material reads as the same family as its tank.
function Tint-ByRamp {
    param([System.Drawing.Bitmap]$Src, [System.Drawing.Color]$Pal0, [System.Drawing.Color]$Pal1)
    $range = Get-LumRange $Src 0
    $lo = $range[0]; $hi = $range[1]
    $bmp = New-Object System.Drawing.Bitmap($Src.Width, $Src.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $Src.Height; $y++) {
        for ($x = 0; $x -lt $Src.Width; $x++) {
            $c = $Src.GetPixel($x, $y)
            if ($c.A -eq 0) { $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
            $t = ((Get-Lum $c) - $lo) / ($hi - $lo)
            $r = [int][math]::Round($Pal0.R + ($Pal1.R - $Pal0.R) * $t)
            $g = [int][math]::Round($Pal0.G + ($Pal1.G - $Pal0.G) * $t)
            $b = [int][math]::Round($Pal0.B + ($Pal1.B - $Pal0.B) * $t)
            $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
        }
    }
    return $bmp
}

# Read one tint per animation frame from an existing MI texture: take the frame's
# most common colour and scale it so its brightest channel reaches 255. Without
# that normalisation the hull's own frames (luminance 95..130) would tint the
# barrel far darker than the six solid metal barrels next to it.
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

# Same 40%..100% luminance stretch as Tint-ByColour, but every frame gets its own
# tint and the frames are stacked into one 16x(16*N) strip.
function New-ColourisedFrames {
    param([System.Drawing.Bitmap]$Source, [int[]]$SourceFrames, $Tints, [double]$Lo, [double]$Hi)
    $span = $Hi - $Lo
    if ($span -le 0) { $span = 1 }
    $n = $Tints.Count
    # 16 * $n has to be computed first: inside a New-Object argument list the comma
    # binds tighter than the multiply, so it would be read as an array, not a number.
    $stripHeight = 16 * $n
    $out = New-Object System.Drawing.Bitmap(16, $stripHeight, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($f = 0; $f -lt $n; $f++) {
        $tint = $Tints[$f]
        $srcY = $SourceFrames[$f] * 16
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $c = $Source.GetPixel($x, $srcY + $y)
                if ($c.A -eq 0) { $out.SetPixel($x, ($f * 16) + $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
                $t = ((Get-Lum $c) - $Lo) / $span
                $s = 0.40 + 0.60 * $t
                $r = [int][math]::Min(255, [math]::Round($tint.R * $s))
                $g = [int][math]::Min(255, [math]::Round($tint.G * $s))
                $b = [int][math]::Min(255, [math]::Round($tint.B * $s))
                $out.SetPixel($x, ($f * 16) + $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
            }
        }
    }
    return $out
}

function Save-Png {
    param([System.Drawing.Bitmap]$Bmp, [string]$Path)    $dir = Split-Path -Parent $Path
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $tmp = Join-Path $env:TEMP ("smfcore-" + [guid]::NewGuid().ToString('N') + ".png")
    $Bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    if (Test-Path $Path) { Remove-Item $Path -Force }
    Move-Item -Path $tmp -Destination $Path
}

function New-BarrelModel {
    param([string]$Id)
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('{')
    [void]$sb.AppendLine('  "parent": "minecraft:block/cube_bottom_top",')
    [void]$sb.AppendLine('  "textures": {')
    [void]$sb.AppendLine("    `"top`": `"modern_industrialization:block/barrel/${Id}_top`",")
    [void]$sb.AppendLine("    `"bottom`": `"modern_industrialization:block/barrel/${Id}_bottom`",")
    [void]$sb.AppendLine("    `"side`": `"modern_industrialization:block/barrel/${Id}_side`"")
    [void]$sb.AppendLine('  }')
    [void]$sb.AppendLine('}')
    return $sb.ToString()
}

# ---------------------------------------------------------------------------
# Sources
# ---------------------------------------------------------------------------
$drumSidePath   = Assert-Source 'drum/side'
$drumTopPath    = Assert-Source 'drum/top'
$drumBottomPath = Assert-Source 'drum/bottom'
$tankSidePath   = Assert-Source 'tank/side'
$tankSideMcPath = Assert-Source 'tank/side.mcmeta'
$tankTopPath    = Assert-Source 'tank/top'

$drumSideBmp   = [System.Drawing.Bitmap]::FromFile($drumSidePath)
$drumTopBmp    = [System.Drawing.Bitmap]::FromFile($drumTopPath)
$drumBottomBmp = [System.Drawing.Bitmap]::FromFile($drumBottomPath)
$tankSideBmp   = [System.Drawing.Bitmap]::FromFile($tankSidePath)
$tankTopBmp    = [System.Drawing.Bitmap]::FromFile($tankTopPath)

$FrameH = $drumSideBmp.Height
$Frames = [int]($tankSideBmp.Height / $FrameH)

# Creative tank palette endpoints, taken from the tank's own top texture.
$rampLo = $null; $rampHi = $null; $loL = 999.0; $hiL = -1.0
for ($y = 0; $y -lt $tankTopBmp.Height; $y++) {
    for ($x = 0; $x -lt $tankTopBmp.Width; $x++) {
        $c = $tankTopBmp.GetPixel($x, $y)
        if ($c.A -eq 0) { continue }
        $l = Get-Lum $c
        if ($l -lt $loL) { $loL = $l; $rampLo = $c }
        if ($l -gt $hiL) { $hiL = $l; $rampHi = $c }
    }
}

# Cells of the creative tank side that actually animate. Everything outside this
# octagonal window is the tank's own shell shading and must not reach the barrel.
$changes = @{}
for ($y = 0; $y -lt $FrameH; $y++) {
    for ($x = 0; $x -lt $drumSideBmp.Width; $x++) {
        $c0 = $tankSideBmp.GetPixel($x, $y)
        for ($f = 1; $f -lt $Frames; $f++) {
            $cf = $tankSideBmp.GetPixel($x, $f * $FrameH + $y)
            if ($cf.ToArgb() -ne $c0.ToArgb()) { $changes["$x,$y"] = $true; break }
        }
    }
}

Write-Host "GregTech sources verified (drum 16x16 template, tank side $Frames frame(s))"
Write-Host ("creative tank palette: {0},{1},{2} .. {3},{4},{5}   animated window: {6} cell(s)" -f `
    $rampLo.R, $rampLo.G, $rampLo.B, $rampHi.R, $rampHi.G, $rampHi.B, $changes.Count)

# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------
$names = if ($Name) { @($Name) } else { @($Table.Keys) }
$built = 0
$errors = New-Object System.Collections.Generic.List[string]

foreach ($id in $names) {
    if (-not $Table.Contains($id)) { $errors.Add("unknown barrel '$id'"); continue }
    $spec = $Table[$id]
    $isCreative = ($spec.ContainsKey('Colour') -and $spec.Colour -eq '')
    $isPalette  = $spec.ContainsKey('Palette')

    $modelPath = Join-Path $ModelDir "$id.json"
    $topPath    = Join-Path $TexDir ("{0}_top.png" -f $id.Replace('_barrel',''))
    $sidePath   = Join-Path $TexDir ("{0}_side.png" -f $id.Replace('_barrel',''))
    $botPath    = Join-Path $TexDir ("{0}_bottom.png" -f $id.Replace('_barrel',''))
    $mcPath     = "$sidePath.mcmeta"

    if ($WhatIf) {
        $kind = if ($isCreative) { 'creative palette + animated sides' } elseif ($isPalette) { 'MI hull palette, five tinted frames' } else { 'material colour' }
        Write-Host "   would build $id  ($kind)"
        Write-Host "      model   $modelPath"
        Write-Host "      textures $topPath / $botPath / $sidePath"
        if ($isCreative) { Write-Host "      animation $mcPath ($Frames frames)" }
        if ($isPalette) { Write-Host "      animation 16x80 per face, MI hull metadata" }
        continue
    }

    Backup-File $modelPath
    Backup-File $topPath
    Backup-File $sidePath
    Backup-File $botPath
    Backup-File $mcPath

    if ($isPalette) {
        # Animated palette (quantum_barrel): every face cycles through the hues of
        # MI's own quantum machine hull, so the barrel matches its tank. The hull's
        # .mcmeta is copied byte for byte, which keeps interpolate/frametime in sync.
        $tints = Get-PaletteTints $HullTex
        $hullMc = "$HullTex.mcmeta"
        $srcFrames = New-Object 'int[]' $tints.Count
        $rTop = Get-LumRange $drumTopBmp 0
        $rBot = Get-LumRange $drumBottomBmp 0
        $rSide = Get-LumRange $drumSideBmp 0
        $bmpTop = New-ColourisedFrames $drumTopBmp    $srcFrames $tints $rTop[0]  $rTop[1]
        $bmpBot = New-ColourisedFrames $drumBottomBmp $srcFrames $tints $rBot[0]  $rBot[1]
        $bmpSide = New-ColourisedFrames $drumSideBmp  $srcFrames $tints $rSide[0] $rSide[1]
        Save-Png $bmpTop $topPath
        Save-Png $bmpBot $botPath
        Save-Png $bmpSide $sidePath
        foreach ($mp in @("$topPath.mcmeta", "$botPath.mcmeta", "$sidePath.mcmeta")) {
            Copy-Item -Path $hullMc -Destination $mp -Force }
        $bmpTop.Dispose(); $bmpBot.Dispose(); $bmpSide.Dispose()
        [System.IO.File]::WriteAllText($modelPath, (New-BarrelModel $id.Replace('_barrel','')), $Utf8)
        $built++
        Write-Host ("   {0,-24} {1}" -f $id, ("hull palette, {0} tinted frame(s)" -f $tints.Count))
        continue
    }

    # top / bottom are static in every barrel
    if ($isCreative) {
        $bmpTop = Tint-ByRamp $drumTopBmp $rampLo $rampHi
        $bmpBot = Tint-ByRamp $drumBottomBmp $rampLo $rampHi
        $bmpSideBase = Tint-ByRamp $drumSideBmp $rampLo $rampHi
    } else {
        $bmpTop = Tint-ByColour $drumTopBmp ([int]$spec.Colour)
        $bmpBot = Tint-ByColour $drumBottomBmp ([int]$spec.Colour)
        $bmpSideBase = Tint-ByColour $drumSideBmp ([int]$spec.Colour)
    }

    Save-Png $bmpTop $topPath
    Save-Png $bmpBot $botPath

    if ($isCreative) {
        $bmpSide = New-Object System.Drawing.Bitmap($drumSideBmp.Width, ($FrameH * $Frames), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        for ($f = 0; $f -lt $Frames; $f++) {
            for ($y = 0; $y -lt $FrameH; $y++) {
                for ($x = 0; $x -lt $drumSideBmp.Width; $x++) {
                    $base = $bmpSideBase.GetPixel($x, $y)
                    if ($changes.ContainsKey("$x,$y")) {
                        # Inside the window: take the creative tank pixel verbatim,
                        # so the void / blink / infinity cycle survives intact.
                        $px = $tankSideBmp.GetPixel($x, ($f * $FrameH) + $y)
                    } else {
                        $px = $base
                    }
                    $bmpSide.SetPixel($x, (($f * $FrameH) + $y), $px)
                }
            }
        }
        Save-Png $bmpSide $sidePath
        Copy-Item -Path $tankSideMcPath -Destination $mcPath -Force
        $bmpSide.Dispose()
    } else {
        Save-Png $bmpSideBase $sidePath
        if (Test-Path $mcPath) { Remove-Item $mcPath -Force }
    }

    [System.IO.File]::WriteAllText($modelPath, (New-BarrelModel $id.Replace('_barrel','')), $Utf8)

    $bmpTop.Dispose(); $bmpBot.Dispose(); $bmpSideBase.Dispose()
    $built++
    Write-Host ("   {0,-24} {1}" -f $id, $(if ($isCreative) { "creative palette, $Frames animated side frame(s)" } else { "material colour 0x{0:X6}" -f $spec.Colour }))
}

$drumSideBmp.Dispose(); $drumTopBmp.Dispose(); $drumBottomBmp.Dispose()
$tankSideBmp.Dispose(); $tankTopBmp.Dispose()

if ($WhatIf) { Write-Host "BARREL BUILD (dry run)"; exit 0 }

# ---------------------------------------------------------------------------
# Verify
# ---------------------------------------------------------------------------
foreach ($id in $names) {
    if (-not $Table.Contains($id)) { continue }
    $isCreative = ($Table[$id].ContainsKey('Colour') -and $Table[$id].Colour -eq '')
    $short     = $id.Replace('_barrel','')
    $modelPath = Join-Path $ModelDir "$id.json"
    $topPath   = Join-Path $TexDir ("{0}_top.png" -f $short)
    $sidePath  = Join-Path $TexDir ("{0}_side.png" -f $short)
    $botPath   = Join-Path $TexDir ("{0}_bottom.png" -f $short)
    $mcPath    = "$sidePath.mcmeta"

    if (-not (Test-Path $modelPath)) { $errors.Add("$id : model not written"); continue }
    $model = Get-Content $modelPath -Raw
    if ($model -notmatch '"parent"\s*:\s*"minecraft:block/cube_bottom_top"') { $errors.Add("$id : model is not cube_bottom_top") }
    if ($model -match 'athena|loader|gtceu:') { $errors.Add("$id : model carries a loader or a gtceu texture reference") }
    foreach ($key in @('top', 'bottom', 'side')) {
        if ($model -notmatch ('"' + $key + '"\s*:\s*"modern_industrialization:block/barrel/' + [regex]::Escape($short) + '_' + $key + '"')) {
            $errors.Add("$id : model does not sample modern_industrialization:block/barrel/${short}_$key") } }

    if (-not (Test-Path $topPath)) { $errors.Add("$id : missing $(Split-Path -Leaf $topPath)") }
    if (-not (Test-Path $botPath)) { $errors.Add("$id : missing $(Split-Path -Leaf $botPath)") }

    if (-not (Test-Path $sidePath)) { $errors.Add("$id : missing side texture"); continue }
    $bmp = [System.Drawing.Bitmap]::FromFile($sidePath)
    try {
        if ($bmp.Width -ne 16) { $errors.Add("$id : side width $($bmp.Width), expected 16") }
        if ($isCreative) {
            if ($bmp.Height -ne (16 * $Frames)) { $errors.Add("$id : side height $($bmp.Height), expected $(16 * $Frames)") }
            if (-not (Test-Path $mcPath)) { $errors.Add("$id : missing animation metadata") }
            else {
                $a = (Get-FileHash $mcPath -Algorithm MD5).Hash
                $b = (Get-FileHash $tankSideMcPath -Algorithm MD5).Hash
                if ($a -ne $b) { $errors.Add("$id : animation metadata is not GregTech's original") } }
            # borders (rows 0..3 and 12..15) must be identical in every frame
            $borderDiff = 0
            for ($f = 1; $f -lt $Frames; $f++) {
                for ($y = 0; $y -lt 16; $y++) {
                    if ($y -ge 4 -and $y -le 11) { continue }
                    for ($x = 0; $x -lt 16; $x++) {
                        if ($bmp.GetPixel($x, ($f * 16) + $y).ToArgb() -ne $bmp.GetPixel($x, $y).ToArgb()) { $borderDiff++ } } } }
            if ($borderDiff -ne 0) { $errors.Add("$id : border rows change across frames (${borderDiff} pixel(s))") }
            # the window must actually animate
            $winDiff = 0
            for ($y = 4; $y -le 11; $y++) { for ($x = 0; $x -lt 16; $x++) {
                if (-not $changes.ContainsKey("$x,$y")) { continue }
                for ($f = 1; $f -lt $Frames; $f++) {
                    if ($bmp.GetPixel($x, ($f * 16) + $y).ToArgb() -ne $bmp.GetPixel($x, $y).ToArgb()) { $winDiff++; break } } } }
            if ($winDiff -lt 10) { $errors.Add("$id : animated window is missing (${winDiff} cell(s) change)") }
        } elseif ($Table[$id].ContainsKey('Palette')) {
            # hull palette: every face carries the same number of frames as the hull
            $hullFrames = 5
            $hullPb = [System.Drawing.Bitmap]::FromFile((Resolve-Path $HullTex).Path)
            try { $hullFrames = [int]($hullPb.Height / 16) } finally { $hullPb.Dispose() }
            $want = 16 * $hullFrames
            foreach ($pair in @(@('side', $sidePath), @('top', $topPath), @('bottom', $botPath))) {
                $p = $pair[1]
                $b2 = [System.Drawing.Bitmap]::FromFile((Resolve-Path $p).Path)
                try {
                    if ($b2.Height -ne $want) { $errors.Add("$id : $($pair[0]) height $($b2.Height), expected $want") }
                } finally { $b2.Dispose() }
                $mp = "$p.mcmeta"
                if (-not (Test-Path $mp)) { $errors.Add("$id : missing $(Split-Path -Leaf $mp)") }
                else {
                    $a = (Get-FileHash $mp -Algorithm MD5).Hash
                    $b = (Get-FileHash "$HullTex.mcmeta" -Algorithm MD5).Hash
                    if ($a -ne $b) { $errors.Add("$id : $(Split-Path -Leaf $mp) is not MI's hull metadata") } } }
            # the five frame means must actually differ, otherwise it is not cycling
            $means = @{}
            for ($f = 0; $f -lt $hullFrames; $f++) {
                $sum = 0; $n = 0
                for ($y = 0; $y -lt 16; $y++) { for ($x = 0; $x -lt 16; $x++) {
                    $c = $bmp.GetPixel($x, ($f * 16) + $y); if ($c.A -eq 0) { continue }
                    $sum += ($c.R + $c.G + $c.B); $n++ } }
                if ($n -gt 0) { $means[[int]($sum / $n)] = $true } }
            if ($means.Count -lt $hullFrames) { $errors.Add("$id : only $($means.Count) of $hullFrames frame(s) differ in brightness") }
        } else {
            if ($bmp.Height -ne 16) { $errors.Add("$id : side height $($bmp.Height), expected 16") }
            if (Test-Path $mcPath) { $errors.Add("$id : static barrel still ships animation metadata") } }
    } finally { $bmp.Dispose() }
}

if ($errors.Count -gt 0) {
    Write-Host ''
    Write-Host "BARREL BUILD FAILED"
    foreach ($e in $errors) { Write-Host "   ! $e" }
    exit 1
}

Write-Host ''
Write-Host "BARREL BUILD DONE: $built barrel(s) rebuilt on GregTech's metal drum template"
