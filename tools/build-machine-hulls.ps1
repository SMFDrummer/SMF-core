<#
Builds MI's five machine hulls on GregTech's machine-hull geometry.

GregTech's hull is a plain cube: `casings/voltage/<tier>/{side,top,bottom}.png` carry the metal,
and the red energy ring is a separate overlay model (`gtceu:block/machine/part/hull` ->
`gtceu:block/overlay/2_layer/tinted/front`), drawn as two north-facing planes at z = -0.096
(`overlay_energy_1a_out`) and z = -0.128 (`overlay_energy_1a_tinted`, tinted with the tier colour).
There is no `_ctm` sheet anywhere under `casings/voltage/<tier>/`, so GT's hulls do not connect --
these five keep the plain cube and never touch `smfcore:gt_ctm`.

What this script therefore does, per hull:

  * copies the three tier textures verbatim (they are already coloured per tier, nine tones each,
    so no tint is applied);
  * bakes both overlay planes into a new `_front` texture, so the ring becomes part of the face
    instead of floating in front of it;
  * animates only the ring pixels: a highlight sweeps around the square, `16` frames at
    `frametime` 2, which reads like a loading indicator;
  * gives the block four `facing` variants (the block class is swapped in by
    `MIBlockCoilMixin` -> `com.smf.core.blocks.FacingCasingBlock`), so the ring faces the player
    who placed it, exactly like the tanks;
  * writes the blockstate on both sides (pack and mod): the pack still holds MI's old athena
    blockstate, which would otherwise win and put the whole CTM machinery back in charge.

Usage:
  tools/build-machine-hulls.ps1                    # all five
  tools/build-machine-hulls.ps1 -Name basic_machine_hull
  tools/build-machine-hulls.ps1 -WhatIf
#>
param(
    [string]$Name = '',
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path $PSScriptRoot -Parent
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$MiAssets = Join-Path $PackRoot 'assets/modern_industrialization'
$ModAssets = Join-Path $RepoRoot 'src/main/resources/assets/modern_industrialization'
$GtTex = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/block'
$GtModernTex = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block'
$BackupRoot = Join-Path $env:TEMP 'machine-hulls-before/pack'
$BackupModRoot = Join-Path $env:TEMP 'machine-hulls-before/mod'
$Utf8 = New-Object System.Text.UTF8Encoding($false)
# MI's own hull textures: needed to spot the ones MI ships as animated strips (quantum's three).
$MiTexRoot = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/main/resources/assets/modern_industrialization/textures/block'

# The hoop has 20 red cells, so 20 frames put the head exactly on one cell every frame and the
# sweep never stutters. 20 frames x 2 ticks = 40 ticks per lap, two seconds.
$FrameCount = 20
$FrameTime = 2
# Share of the hoop the travelling light covers; 0.18 of 20 cells leaves a short trail.
$RingWindow = 0.18

# Overlay planes, shared by every hull. Only the GregTech-Modern tree has them.
$OverlayOut = Join-Path $GtModernTex 'overlay/machine/overlay_energy_1a_out.png'
$OverlayOutMd5 = '19CFB059432391175FCC243A62FC207A'
$OverlayOutSize = 212
$OverlayTint = Join-Path $GtModernTex 'overlay/machine/overlay_energy_1a_tinted.png'
$OverlayTintMd5 = '3407D4E3F6C5F85D4B172596741514C3'
$OverlayTintSize = 126

# id -> GregTech voltage tier. Sources live in casings/voltage/<tier>/.
$Table = [ordered]@{
    'basic_machine_hull' = @{
        Tier = 'lv'
        SideMd5 = 'FEAD2E5A7580535D24075CB0907F604C'; SideSize = 371
        TopMd5 = 'FEAD2E5A7580535D24075CB0907F604C'; TopSize = 371
        BottomMd5 = 'BDC2AD597F69860C5A6A1D9724C20343'; BottomSize = 334
        CasingsDir = 'lv'
    }
    'advanced_machine_hull' = @{
        Tier = 'mv'
        SideMd5 = '95C53BB69FD438930D7365AF99927AEC'; SideSize = 439
        TopMd5 = '95C53BB69FD438930D7365AF99927AEC'; TopSize = 439
        BottomMd5 = '95C53BB69FD438930D7365AF99927AEC'; BottomSize = 439
        CasingsDir = 'mv'
    }
    'turbo_machine_hull' = @{
        Tier = 'hv'
        SideMd5 = '036454E927AC0D931447FB278607FF8E'; SideSize = 483
        TopMd5 = '036454E927AC0D931447FB278607FF8E'; TopSize = 483
        BottomMd5 = '4EA8B54FBC10C5CDB70A1D41E03FE64F'; BottomSize = 411
        CasingsDir = 'hv'
    }
    'highly_advanced_machine_hull' = @{
        Tier = 'ev'
        SideMd5 = '7509866089554466BC548BBA927F6601'; SideSize = 485
        TopMd5 = '32CDF6B7265B5E2C796F2F34F39E9978'; TopSize = 473
        BottomMd5 = '32CDF6B7265B5E2C796F2F34F39E9978'; BottomSize = 473
        CasingsDir = 'ev'
    }
    'quantum_machine_hull' = @{
        Tier = 'uev'
        SideMd5 = '57E30D41D404B1DB49C59156E825B0D1'; SideSize = 2286
        TopMd5 = '9EC01A8CBD475C05A270CB81EF9F2B30'; TopSize = 2464
        BottomMd5 = '5A61D9DF7F9E55430002AA181493DE14'; BottomSize = 2209
        CasingsDir = 'superconductor'
    }
}

function Assert-File {
    param([string]$Path, [string]$Md5, [int]$Size, [string]$Label)
    if (-not (Test-Path $Path)) { throw "$Label missing: $Path" }
    $len = (Get-Item $Path).Length
    if ($len -ne $Size) { throw "$Label is $len B, expected $Size B ($Path)" }
    $hash = (Get-FileHash $Path -Algorithm MD5).Hash
    if ($hash -ne $Md5) { throw "$Label hash $hash, expected $Md5 ($Path)" }
}

function Backup-File {
    param([string]$Path, [string]$Rel, [string]$Root = $BackupRoot)
    if (-not (Test-Path $Path)) { return }
    $dest = Join-Path $Root $Rel
    if (Test-Path $dest) { return }
    $dir = Split-Path $dest -Parent
    if (-not (Test-Path $dir)) { [void](New-Item -ItemType Directory -Path $dir -Force) }
    Copy-Item -LiteralPath $Path -Destination $dest -Force
}

function Save-Png {
    param([System.Drawing.Bitmap]$Bitmap, [string]$Path)
    $tmp = Join-Path $env:TEMP ("smfcore-" + [guid]::NewGuid().ToString('N') + ".png")
    $Bitmap.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    if (Test-Path $Path) { Remove-Item -LiteralPath $Path -Force }
    Move-Item -LiteralPath $tmp -Destination $Path -Force
}

function New-BitmapFrom {
    param([string]$Path)
    return [System.Drawing.Bitmap]::FromFile($Path)
}

# MI ships a few hull faces as animation strips. The pack overrides the PNG but not the .mcmeta, and
# Minecraft resolves those two files independently -- so the mod's 5-frame definition would be
# applied to a 16x16 texture. Repeat our frame to the same count and ship MI's .mcmeta verbatim:
# the strip is static, but the file pair stays consistent.
function Get-MiAnimation {
    param([string]$Name)
    $source = Join-Path $MiTexRoot ($Name + '.png')
    $meta = $source + '.mcmeta'
    if (-not (Test-Path $meta)) { return @{ Frames = 1; Meta = $null } }
    if (-not (Test-Path $source)) { return @{ Frames = 1; Meta = $null } }
    $bitmap = [System.Drawing.Bitmap]::FromFile($source)
    $frames = [int]($bitmap.Height / 16)
    $bitmap.Dispose()
    if ($frames -lt 1) { $frames = 1 }
    return @{ Frames = $frames; Meta = $meta }
}

function New-Repeated {
    param([System.Drawing.Bitmap]$Bitmap, [int]$Times)
    if ($Times -le 1) { return $Bitmap }
    $stripHeight = $Bitmap.Height * $Times
    $copy = New-Object System.Drawing.Bitmap($Bitmap.Width, $stripHeight, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($i = 0; $i -lt $Times; $i++) {
        for ($y = 0; $y -lt $Bitmap.Height; $y++) {
            for ($x = 0; $x -lt $Bitmap.Width; $x++) {
                $copy.SetPixel($x, $i * $Bitmap.Height + $y, $Bitmap.GetPixel($x, $y))
            }
        }
    }
    return $copy
}

function Write-Face {
    param([System.Drawing.Bitmap]$Bitmap, [string]$SourcePath, [string]$Path, $Animation)
    $frames = 1
    if ($null -ne $Animation) { $frames = $Animation.Frames }
    if ($frames -le 1) {
        # GregTech's own file, byte for byte: no re-encode, so the MD5 stays the source's.
        Copy-Item -LiteralPath $SourcePath -Destination $Path -Force
        return
    }
    $out = New-Repeated -Bitmap $Bitmap -Times $frames
    Save-Png -Bitmap $out -Path $Path
    $out.Dispose()
}

function Get-Tone {
    param([System.Drawing.Color]$Colour)
    return 0.299 * $Colour.R + 0.587 * $Colour.G + 0.114 * $Colour.B
}

function Get-Brightest {
    param([System.Drawing.Bitmap]$Bitmap)
    $best = $null
    $bestTone = -1.0
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $px = $Bitmap.GetPixel($x, $y)
            if ($px.A -eq 0) { continue }
            $tone = Get-Tone $px
            if ($tone -gt $bestTone) { $bestTone = $tone; $best = $px }
        }
    }
    return $best
}

# The front face: the tier side texture, the red ring over it, and the window in the middle of the
# ring painted in the tier's own brightest tone (GregTech tints that plane with tintindex 2).
function New-FrontFace {
    param([System.Drawing.Bitmap]$Side, [System.Drawing.Bitmap]$Out, [System.Drawing.Bitmap]$Tint, [System.Drawing.Color]$Tone)

    $width = $Side.Width
    $height = $Side.Height
    $bmp = New-Object System.Drawing.Bitmap($width, $height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $height; $y++) {
        for ($x = 0; $x -lt $width; $x++) { $bmp.SetPixel($x, $y, $Side.GetPixel($x, $y)) }
    }

    for ($y = 0; $y -lt $height; $y++) {
        for ($x = 0; $x -lt $width; $x++) {
            $o = $Out.GetPixel($x, $y)
            if ($o.A -eq 0) { continue }
            $b = $bmp.GetPixel($x, $y)
            $a = $o.A / 255.0
            $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255,
                [int][math]::Round($b.R * (1.0 - $a) + $o.R * $a),
                [int][math]::Round($b.G * (1.0 - $a) + $o.G * $a),
                [int][math]::Round($b.B * (1.0 - $a) + $o.B * $a)))
        }
    }

    $sourcePeak = 0
    for ($y = 0; $y -lt $height; $y++) {
        for ($x = 0; $x -lt $width; $x++) {
            $c = $Tint.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            foreach ($channel in @($c.R, $c.G, $c.B)) { if ($channel -gt $sourcePeak) { $sourcePeak = $channel } }
        }
    }
    $scale = 1.0
    if ($sourcePeak -gt 0) { $scale = 1.0 / $sourcePeak }

    # GregTech tints this plane with the machine colour, which is white for a plain hull, so the
    # window would come out a flat grey ramp. Lift the tier tone towards white instead: bright
    # enough to read as a lit window, still carrying the tier's hue.
    $liftR = 0.55 * $Tone.R + 0.45 * 255.0
    $liftG = 0.55 * $Tone.G + 0.45 * 255.0
    $liftB = 0.55 * $Tone.B + 0.45 * 255.0

    for ($y = 0; $y -lt $height; $y++) {
        for ($x = 0; $x -lt $width; $x++) {
            $t = $Tint.GetPixel($x, $y)
            if ($t.A -eq 0) { continue }
            $r = [math]::Min(255, [int][math]::Round($liftR * ($t.R * $scale)))
            $g = [math]::Min(255, [int][math]::Round($liftG * ($t.G * $scale)))
            $b = [math]::Min(255, [int][math]::Round($liftB * ($t.B * $scale)))
            $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $r, $g, $b))
        }
    }
    return $bmp
}

# The red part of the ring only, in the order a light would travel around it: top edge left to
# right, right edge down, bottom edge right to left, left edge back up. The two-pixel grey outline
# keeps every pixel untouched, so only the red hoop pulses.
function Get-RingPixels {
    param([System.Drawing.Bitmap]$Out)
    $minX = 999
    $maxX = -1
    $minY = 999
    $maxY = -1
    for ($y = 0; $y -lt $Out.Height; $y++) {
        for ($x = 0; $x -lt $Out.Width; $x++) {
            $px = $Out.GetPixel($x, $y)
            if ($px.A -gt 0 -and ($px.R - $px.G) -ge 40) {
                if ($x -lt $minX) { $minX = $x }
                if ($x -gt $maxX) { $maxX = $x }
                if ($y -lt $minY) { $minY = $y }
                if ($y -gt $maxY) { $maxY = $y }
            }
        }
    }
    if ($maxX -lt 0) { throw 'the red hoop is missing from overlay_energy_1a_out' }

    $ring = New-Object System.Collections.ArrayList
    for ($x = $minX; $x -le $maxX; $x++) { [void]$ring.Add(@($x, $minY)) }
    for ($y = $minY + 1; $y -le $maxY; $y++) { [void]$ring.Add(@($maxX, $y)) }
    for ($x = $maxX - 1; $x -ge $minX; $x--) { [void]$ring.Add(@($x, $maxY)) }
    for ($y = $maxY - 1; $y -gt $minY; $y--) { [void]$ring.Add(@($minX, $y)) }
    return , $ring
}

# 16 x (16 * FrameCount): every frame is the static face with a highlight sweeping around the ring.
function New-FrontStrip {
    param([System.Drawing.Bitmap]$Face, [System.Collections.ArrayList]$Ring, [int]$Frames)

    $width = $Face.Width
    $single = $Face.Height
    $stripHeight = $single * $Frames
    $bmp = New-Object System.Drawing.Bitmap($width, $stripHeight, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

    for ($frame = 0; $frame -lt $Frames; $frame++) {
        for ($y = 0; $y -lt $single; $y++) {
            for ($x = 0; $x -lt $width; $x++) { $bmp.SetPixel($x, $frame * $single + $y, $Face.GetPixel($x, $y)) }
        }
        $total = $Ring.Count
        for ($i = 0; $i -lt $total; $i++) {
            $cell = $Ring[$i]
            $x = $cell[0]
            $y = $cell[1]
            # Distance travelled behind the head, in laps: a short trail, so it reads as one light.
            $offset = $i / [double]$total - $frame / [double]$Frames
            if ($offset -lt 0.0) { $offset += 1.0 }
            if ($offset -gt 0.5) { $offset = 1.0 - $offset }
            $amount = 0.0
            if ($offset -lt $RingWindow) {
                $amount = 1.0 - $offset / $RingWindow
                $amount = $amount * $amount * 0.92
            }
            $base = $Face.GetPixel($x, $y)
            # Mixing towards a fixed hot red keeps the head equally bright on every cell: the hoop's
            # own pixels are not all the same tone, and a plain multiply made the sweep flicker.
            $bmp.SetPixel($x, $frame * $single + $y, [System.Drawing.Color]::FromArgb(255,
                [int][math]::Round($base.R * (1.0 - $amount) + 255.0 * $amount),
                [int][math]::Round($base.G * (1.0 - $amount) + 120.0 * $amount),
                [int][math]::Round($base.B * (1.0 - $amount) + 80.0 * $amount)))
        }
    }
    return $bmp
}

function New-CubeModel {
    param([string]$Id)
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('{')
    [void]$sb.AppendLine('  "parent": "minecraft:block/cube",')
    [void]$sb.AppendLine('  "textures": {')
    [void]$sb.AppendLine('    "particle": "modern_industrialization:block/' + $Id + '",')
    [void]$sb.AppendLine('    "down": "modern_industrialization:block/' + $Id + '_bottom",')
    [void]$sb.AppendLine('    "up": "modern_industrialization:block/' + $Id + '_top",')
    [void]$sb.AppendLine('    "north": "modern_industrialization:block/' + $Id + '_front",')
    [void]$sb.AppendLine('    "south": "modern_industrialization:block/' + $Id + '",')
    [void]$sb.AppendLine('    "west": "modern_industrialization:block/' + $Id + '",')
    [void]$sb.AppendLine('    "east": "modern_industrialization:block/' + $Id + '"')
    [void]$sb.AppendLine('  }')
    [void]$sb.Append('}')
    return $sb.ToString()
}

function New-Blockstate {
    param([string]$Id, [string]$Model)
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('{')
    [void]$sb.AppendLine('  "variants": {')
    [void]$sb.AppendLine('    "facing=north": { "model": "' + $Model + '" },')
    [void]$sb.AppendLine('    "facing=east": { "model": "' + $Model + '", "y": 90 },')
    [void]$sb.AppendLine('    "facing=south": { "model": "' + $Model + '", "y": 180 },')
    [void]$sb.AppendLine('    "facing=west": { "model": "' + $Model + '", "y": 270 }')
    [void]$sb.AppendLine('  }')
    [void]$sb.Append('}')
    return $sb.ToString()
}

# --- write targets ------------------------------------------------------------------------------
$modelDir = Join-Path $MiAssets 'models/block'
$itemDir = Join-Path $MiAssets 'models/item'
$texDir = Join-Path $MiAssets 'textures/block'
$bsDir = Join-Path $MiAssets 'blockstates'
$modModelDir = Join-Path $ModAssets 'models/block'
$modItemDir = Join-Path $ModAssets 'models/item'
$modBsDir = Join-Path $ModAssets 'blockstates'

foreach ($dir in @($modelDir, $itemDir, $texDir, $bsDir, $modModelDir, $modItemDir, $modBsDir)) {
    if (-not (Test-Path $dir)) { [void](New-Item -ItemType Directory -Path $dir -Force) }
}

Assert-File -Path $OverlayOut -Md5 $OverlayOutMd5 -Size $OverlayOutSize -Label 'GT overlay_energy_1a_out'
Assert-File -Path $OverlayTint -Md5 $OverlayTintMd5 -Size $OverlayTintSize -Label 'GT overlay_energy_1a_tinted'

$ids = @($Table.Keys)
if ($Name -ne '') {
    if (-not $Table.Contains($Name)) { throw "unknown hull '$Name'" }
    $ids = @($Name)
}

$errors = New-Object System.Collections.ArrayList

foreach ($id in $ids) {
    $spec = $Table[$id]
    $tier = $spec.Tier
    $sidePath = Join-Path $GtTex "casings/voltage/$tier/side.png"
    $topPath = Join-Path $GtTex "casings/voltage/$tier/top.png"
    $bottomPath = Join-Path $GtTex "casings/voltage/$tier/bottom.png"
    Assert-File -Path $sidePath -Md5 $spec.SideMd5 -Size $spec.SideSize -Label "$id side"
    Assert-File -Path $topPath -Md5 $spec.TopMd5 -Size $spec.TopSize -Label "$id top"
    Assert-File -Path $bottomPath -Md5 $spec.BottomMd5 -Size $spec.BottomSize -Label "$id bottom"

    $targets = @{
        Side = Join-Path $texDir "$id.png"
        Top = Join-Path $texDir "${id}_top.png"
        Bottom = Join-Path $texDir "${id}_bottom.png"
        Front = Join-Path $texDir "${id}_front.png"
        FrontMeta = Join-Path $texDir "${id}_front.png.mcmeta"
        Model = Join-Path $modelDir "$id.json"
        Item = Join-Path $itemDir "$id.json"
        Blockstate = Join-Path $bsDir "$id.json"
        ModModel = Join-Path $modModelDir "$id.json"
        ModItem = Join-Path $modItemDir "$id.json"
        ModBlockstate = Join-Path $modBsDir "$id.json"
    }

    if ($WhatIf) {
        Write-Host "would build $id  (GT $tier)  front $FrameCount frame(s) x $FrameTime tick(s)"
        continue
    }

    foreach ($key in @('Side', 'Top', 'Bottom', 'Front', 'FrontMeta')) {
        Backup-File -Path $targets[$key] -Rel ("textures/block/" + (Split-Path $targets[$key] -Leaf))
    }
    Backup-File -Path $targets.Model -Rel ("models/block/$id.json")
    Backup-File -Path $targets.Item -Rel ("models/item/$id.json")
    Backup-File -Path $targets.Blockstate -Rel ("blockstates/$id.json")
    Backup-File -Path $targets.ModModel -Rel ("models/block/$id.json") -Root $BackupModRoot
    Backup-File -Path $targets.ModItem -Rel ("models/item/$id.json") -Root $BackupModRoot
    Backup-File -Path $targets.ModBlockstate -Rel ("blockstates/$id.json") -Root $BackupModRoot

    $bmpSide = New-BitmapFrom -Path $sidePath
    $bmpTop = New-BitmapFrom -Path $topPath
    $bmpBottom = New-BitmapFrom -Path $bottomPath
    $bmpOut = New-BitmapFrom -Path $OverlayOut
    $bmpTint = New-BitmapFrom -Path $OverlayTint

    if ($bmpSide.Width -ne 16 -or $bmpSide.Height -ne 16) {
        throw "$id side is $($bmpSide.Width)x$($bmpSide.Height), expected 16x16"
    }

    $sideAnim = Get-MiAnimation -Name $id
    $topAnim = Get-MiAnimation -Name "${id}_top"
    $bottomAnim = Get-MiAnimation -Name "${id}_bottom"

    Write-Face -Bitmap $bmpSide -SourcePath $sidePath -Path $targets.Side -Animation $sideAnim
    Write-Face -Bitmap $bmpTop -SourcePath $topPath -Path $targets.Top -Animation $topAnim
    Write-Face -Bitmap $bmpBottom -SourcePath $bottomPath -Path $targets.Bottom -Animation $bottomAnim

    foreach ($entry in @(@($sideAnim, $targets.Side), @($topAnim, $targets.Top), @($bottomAnim, $targets.Bottom))) {
        $metaPath = $entry[1] + '.mcmeta'
        if ($entry[0].Frames -gt 1) {
            Backup-File -Path $metaPath -Rel ("textures/block/" + (Split-Path $metaPath -Leaf))
            Copy-Item -LiteralPath $entry[0].Meta -Destination $metaPath -Force
        } elseif (Test-Path $metaPath) {
            Backup-File -Path $metaPath -Rel ("textures/block/" + (Split-Path $metaPath -Leaf))
            Remove-Item -LiteralPath $metaPath -Force
        }
    }

    $tone = Get-Brightest -Bitmap $bmpSide
    $face = New-FrontFace -Side $bmpSide -Out $bmpOut -Tint $bmpTint -Tone $tone
    $ring = Get-RingPixels -Out $bmpOut
    $strip = New-FrontStrip -Face $face -Ring $ring -Frames $FrameCount
    Save-Png -Bitmap $strip -Path $targets.Front

    $stripHeight = $strip.Height
    $face.Dispose()
    $strip.Dispose()
    $bmpSide.Dispose()
    $bmpTop.Dispose()
    $bmpBottom.Dispose()
    $bmpOut.Dispose()
    $bmpTint.Dispose()

    [System.IO.File]::WriteAllText($targets.FrontMeta,
        "{`n  `"animation`": {`n    `"frametime`": $FrameTime`n  }`n}", $Utf8)

    $model = New-CubeModel -Id $id
    $itemModel = "{`n  `"parent`": `"modern_industrialization:block/$id`"`n}"
    $blockstate = New-Blockstate -Id $id -Model "modern_industrialization:block/$id"

    [System.IO.File]::WriteAllText($targets.Model, $model, $Utf8)
    [System.IO.File]::WriteAllText($targets.Item, $itemModel, $Utf8)
    [System.IO.File]::WriteAllText($targets.Blockstate, $blockstate, $Utf8)
    [System.IO.File]::WriteAllText($targets.ModModel, $model, $Utf8)
    [System.IO.File]::WriteAllText($targets.ModItem, $itemModel, $Utf8)
    [System.IO.File]::WriteAllText($targets.ModBlockstate, $blockstate, $Utf8)

    # The old athena tile sheets are dead once the blockstate no longer points at them.
    $casingsDir = Join-Path $texDir ("casings/" + $spec.CasingsDir)
    $dropped = 0
    if (Test-Path $casingsDir) {
        $prefix = $casingsDir.Length + 1
        Get-ChildItem $casingsDir -Recurse -File | ForEach-Object {
            Backup-File -Path $_.FullName -Rel ("textures/block/casings/" + $spec.CasingsDir + '/' + $_.FullName.Substring($prefix))
            $dropped++
        }
        Remove-Item -LiteralPath $casingsDir -Recurse -Force
    }

    # --- verification ---------------------------------------------------------------------------
    $expectStrip = 16 * $FrameCount
    $front = [System.Drawing.Bitmap]::FromFile($targets.Front)
    if ($front.Width -ne 16 -or $front.Height -ne $expectStrip) {
        [void]$errors.Add("${id}: front is $($front.Width)x$($front.Height), expected 16x$expectStrip")
    }
    $frame0 = 0
    $frameLast = 0
    foreach ($cell in $ring) {
        $a = $front.GetPixel($cell[0], $cell[1])
        $b = $front.GetPixel($cell[0], ($FrameCount - 1) * 16 + $cell[1])
        $frame0 += $a.R + $a.G + $a.B
        $frameLast += $b.R + $b.G + $b.B
    }
    if ($frame0 -eq $frameLast) {
        [void]$errors.Add("${id}: the ring does not change between the first and last frame")
    }
    $corner = $front.GetPixel(0, 0)
    $corner2 = $front.GetPixel(0, ($FrameCount - 1) * 16)
    if ($corner.ToArgb() -ne $corner2.ToArgb()) {
        [void]$errors.Add("${id}: pixel (0,0) is not static across frames")
    }
    $front.Dispose()

    $modelText = [System.IO.File]::ReadAllText($targets.Model)
    foreach ($needle in @('"north"', "_front", '"down"', '"up"', 'modern_industrialization:block/' + $id)) {
        if (-not $modelText.Contains($needle)) { [void]$errors.Add("${id}: model is missing $needle") }
    }
    if ($modelText.Contains('gtceu:') -or $modelText.Contains('gt_ctm')) {
        [void]$errors.Add("${id}: model must not reference GregTech textures or gt_ctm")
    }
    foreach ($path in @($targets.Blockstate, $targets.ModBlockstate)) {
        $text = [System.IO.File]::ReadAllText($path)
        foreach ($variant in @('facing=north', 'facing=east', 'facing=south', 'facing=west')) {
            if (-not $text.Contains($variant)) { [void]$errors.Add("$path is missing $variant") }
        }
        if ($text.Contains('athena')) { [void]$errors.Add("$path still mentions athena") }
    }
    if (Test-Path $casingsDir) { [void]$errors.Add("${id}: $casingsDir still exists") }

    $frontLen = (Get-Item $targets.Front).Length
    Write-Host ("  {0,-32} {1,-4} side {2,5} B   front {3,5} B x{4} frame(s)   ring {5} px   dropped {6} tile(s)" -f `
        $id, $tier, (Get-Item $targets.Side).Length, $frontLen, $FrameCount, $ring.Count, $dropped)
}

if ($WhatIf) { return }

if ($errors.Count -gt 0) {
    Write-Host ''
    foreach ($e in $errors) { Write-Host "  ! $e" -ForegroundColor Red }
    Write-Host "MACHINE HULLS FAILED: $($errors.Count) problem(s)"
    exit 1
}

Write-Host ''
Write-Host "MACHINE HULLS DONE: $($ids.Count) hull(s) on GregTech's hull geometry, front ring animated"
