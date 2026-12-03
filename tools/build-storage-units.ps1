# Rebuilds the five MI energy storage units on GregTech's lapotronic battery.
#
# Shape comes from GregTech (uv_lapotronic_battery: bright 3x3 corners, bright outer columns on the
# sides, an eight-cell window in the middle). Colour comes from the MI casing of the same tier, taken
# as a nine-step ramp:
#
#   lv            -> basic_machine_hull
#   mv            -> advanced_machine_hull
#   hv            -> turbo_machine_hull
#   ev            -> highly_advanced_machine_hull
#   superconductor-> quantum_machine_hull (frame 0)
#
# The white model is GregTech's own uncoloured battery shell, and its frame is already brighter than its
# panel, so luminance is mapped monotonically and continuously onto the nine-colour casing ramp: the
# bright frame lands on the vivid end, the recessed panel on the deep end, and every intermediate tone of
# the template keeps its own colour instead of snapping onto one of nine entries.
#
# The window is a charge gauge, never decoration: eight cells, 12.5% each, filling from the bottom, and
# the model picks the frame from the block entity's charge (com.smf.core.client.model.gauge). The gauge
# is always red, with a vertical ramp of its own; unlit cells use the dark reds of
# uhv_ultimate_battery's first frame (410000 / 540800 / 661A0B) and lit cells walk 8C1E08 -> D54C4A,
# brightening alternate cells by a further step so the eight cells never read as one flat block.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-storage-units.ps1 [-Name lv_storage_unit] [-WhatIf]
param(
    [string]$Name,
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path $PSScriptRoot -Parent
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$MiAssets = Join-Path $PackRoot 'assets/modern_industrialization'
$GtRoot = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block'
$BackupRoot = Join-Path $env:TEMP 'storage-units-before/pack'

Add-Type -AssemblyName System.Drawing
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Errors = New-Object System.Collections.Generic.List[string]

function Add-Error { param([string]$Message) $script:Errors.Add($Message) | Out-Null }

$Table = [ordered]@{
    'lv_storage_unit'             = @{ Tier = 'lv';             Hull = 'basic_machine_hull' }
    'mv_storage_unit'             = @{ Tier = 'mv';             Hull = 'advanced_machine_hull' }
    'hv_storage_unit'             = @{ Tier = 'hv';             Hull = 'turbo_machine_hull' }
    'ev_storage_unit'             = @{ Tier = 'ev';             Hull = 'highly_advanced_machine_hull' }
    'superconductor_storage_unit' = @{ Tier = 'superconductor'; Hull = 'quantum_machine_hull' }
}

$SrcSide = Join-Path $GtRoot 'casings/battery/empty_tier_iii/side.png'
$SrcTop = Join-Path $GtRoot 'casings/battery/empty_tier_iii/top.png'
$SrcSideMd5 = '4D38EE9D99030CF62222532A6ECE284D'
$SrcTopMd5 = '459B41E3AA97C06BC0C53BCD07466224'

# The eight-cell window inside the 16x16 frame, measured from the sheet itself.
$WinX0 = 4
$WinX1 = 11
$WinY0 = 4
$WinY1 = 11
$CellCount = 8

# Gauge ramp. Dark end = uhv_ultimate_battery side, frame 0, window pixels.
$DarkLo = 0x410000
$DarkHi = 0x4E0600
# Lit end = that same sheet's own red family, from its window glow up to its brightest trim.
$LitLo = 0x7E1608
$LitHi = 0xB03B2A
# Alternate cells are pulled down by this factor so neighbouring cells never share a level.
$AlternateScale = 0.74

# Frame count plus the empty frame; the strip is stacked vertically.
$StripHeight = 16 * ($CellCount + 1)

function Lum-Of { param($Pixel) return 0.299 * $Pixel.R + 0.587 * $Pixel.G + 0.114 * $Pixel.B }

function New-Rgb { param([int]$R, [int]$G, [int]$B) return [pscustomobject]@{ R = $R; G = $G; B = $B } }

function Lerp-Rgb {
    param([int]$From, [int]$To, [double]$T)
    if ($T -lt 0.0) { $T = 0.0 }
    if ($T -gt 1.0) { $T = 1.0 }
    $fr = ($From -shr 16) -band 0xFF
    $fg = ($From -shr 8) -band 0xFF
    $fb = $From -band 0xFF
    $tr = ($To -shr 16) -band 0xFF
    $tg = ($To -shr 8) -band 0xFF
    $tb = $To -band 0xFF
    return (New-Rgb ([int][Math]::Round($fr + ($tr - $fr) * $T)) `
                    ([int][Math]::Round($fg + ($tg - $fg) * $T)) `
                    ([int][Math]::Round($fb + ($tb - $fb) * $T)))
}

function Scale-Rgb {
    param($Colour, [double]$Scale)
    $r = [int][Math]::Round($Colour.R * $Scale)
    $g = [int][Math]::Round($Colour.G * $Scale)
    $b = [int][Math]::Round($Colour.B * $Scale)
    if ($r -gt 255) { $r = 255 }; if ($r -lt 0) { $r = 0 }
    if ($g -gt 255) { $g = 255 }; if ($g -lt 0) { $g = 0 }
    if ($b -gt 255) { $b = 255 }; if ($b -lt 0) { $b = 0 }
    return (New-Rgb $r $g $b)
}

function Get-HullPalette {
    # The nine colours of the tier casing, darkest first. Only frame 0 is read, so the animated
    # quantum hull yields a single static ramp.
    param([string]$Path, [string]$Id)
    if (-not (Test-Path -LiteralPath $Path)) { Add-Error "$Id : missing tier casing $Path"; return $null }
    $img = [System.Drawing.Bitmap]::FromFile($Path)
    $counts = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $px = $img.GetPixel($x, $y)
            if ($px.A -lt 255) { continue }
            $key = '{0},{1},{2}' -f $px.R, $px.G, $px.B
            if ($counts.ContainsKey($key)) { $counts[$key] = [int]$counts[$key] + 1 } else { $counts[$key] = 1 }
        }
    }
    $img.Dispose()
    $list = @()
    foreach ($key in $counts.Keys) {
        $parts = $key.Split(',')
        $rr = [int]$parts[0]; $gg = [int]$parts[1]; $bb = [int]$parts[2]
        $list += [pscustomobject]@{ R = $rr; G = $gg; B = $bb; Lum = (0.299 * $rr + 0.587 * $gg + 0.114 * $bb) }
    }
    $ramp = @($list | Sort-Object -Property Lum)
    if ($ramp.Count -ne 9) { Add-Error "$Id : tier casing should hold nine tones, found $($ramp.Count)"; return $null }
    return $ramp
}

function Get-RampColour {
    # Walks the ramp continuously instead of snapping to its nine entries, so every tonal step of the
    # white model survives the recolour.
    param($Ramp, [double]$T)
    if ($T -lt 0.0) { $T = 0.0 }
    if ($T -gt 1.0) { $T = 1.0 }
    $pos = $T * ($Ramp.Count - 1)
    $i = [int][Math]::Floor($pos)
    if ($i -ge ($Ramp.Count - 1)) { $i = $Ramp.Count - 2 }
    $f = $pos - $i
    $lo = $Ramp[$i]
    $hi = $Ramp[$i + 1]
    return (New-Rgb ([int][Math]::Round($lo.R + ($hi.R - $lo.R) * $f)) `
                    ([int][Math]::Round($lo.G + ($hi.G - $lo.G) * $f)) `
                    ([int][Math]::Round($lo.B + ($hi.B - $lo.B) * $f)))
}

function Get-Step {
    param([double]$Lum, [double]$Lo, [double]$Hi, [int]$First, [int]$Last)
    if ($Hi -le $Lo) { return $Last }
    $t = ($Lum - $Lo) / ($Hi - $Lo)
    if ($t -lt 0.0) { $t = 0.0 }
    if ($t -gt 1.0) { $t = 1.0 }
    return $First + [int][Math]::Round($t * ($Last - $First))
}

function Test-Window { param([int]$X, [int]$Y) return ($X -ge $WinX0) -and ($X -le $WinX1) -and ($Y -ge $WinY0) -and ($Y -le $WinY1) }
function Test-SideEdge { param([int]$X) return ($X -le 2) -or ($X -ge 13) }
function Test-Corner { param([int]$X, [int]$Y) return (($X -le 2) -or ($X -ge 13)) -and (($Y -le 2) -or ($Y -ge 13)) }

function Backup-File {
    param([string]$Path, [string]$Rel)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $dest = Join-Path $BackupRoot $Rel
    if (Test-Path -LiteralPath $dest) { return }
    New-Item -ItemType Directory -Force (Split-Path $dest -Parent) | Out-Null
    Copy-Item -LiteralPath $Path -Destination $dest -Force
}

function Measure-Range {
    # Luminance range of one region of the source face, used to spread that region over its own slice
    # of the ramp.
    param($Source, [scriptblock]$InRegion)
    $lo = 255.0
    $hi = 0.0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            if (-not (& $InRegion $x $y)) { continue }
            $l = Lum-Of $Source.GetPixel($x, $y)
            if ($l -lt $lo) { $lo = $l }
            if ($l -gt $hi) { $hi = $l }
        }
    }
    return @($lo, $hi)
}

function Build-Tier {
    param([string]$Id, [hashtable]$Spec)

    $tier = $Spec.Tier
    $hullPath = Join-Path $MiAssets "textures/block/$($Spec.Hull).png"
    $ramp = Get-HullPalette -Path $hullPath -Id $Id
    if ($null -eq $ramp) { return }

    $sideSrc = [System.Drawing.Bitmap]::FromFile($SrcSide)
    $topSrc = [System.Drawing.Bitmap]::FromFile($SrcTop)
    if ($sideSrc.Width -ne 16 -or $sideSrc.Height -lt 16) {
        Add-Error "$Id : unexpected GregTech side sheet $($sideSrc.Width)x$($sideSrc.Height)"
        $sideSrc.Dispose(); $topSrc.Dispose(); return
    }

    # --- luminance ranges per region (frame 0 carries the structure) -----------------------------
    # The white model is pure greyscale and already encodes its own frame-versus-panel contrast in
    # luminance, so one monotone map from luminance onto the casing ramp rebuilds the whole thing
    # (bright frame -> vivid end, dark panel -> deep end) without flattening any tonal step.
    $sideRange = Measure-Range $sideSrc { param($x, $y) -not (Test-Window $x $y) }
    $topRange = Measure-Range $topSrc { param($x, $y) $true }

    # --- gauge ramps ------------------------------------------------------------------------------
    $darkRamp = @()
    $litRamp = @()
    for ($i = 0; $i -lt $CellCount; $i++) {
        $t = $i / [double]($CellCount - 1)
        $darkRamp += (Lerp-Rgb $DarkLo $DarkHi $t)
        $litRamp += (Lerp-Rgb $LitLo $LitHi $t)
    }

    # Horizontal shape of every window row, kept from GregTech so a lit cell still has the same inner
    # shading as the sheet it came from.
    $rowShape = @{}
    for ($y = $WinY0; $y -le $WinY1; $y++) {
        $minLum = 255.0
        $maxLum = 0.0
        for ($x = $WinX0; $x -le $WinX1; $x++) {
            $l = Lum-Of $sideSrc.GetPixel($x, $y)
            if ($l -lt $minLum) { $minLum = $l }
            if ($l -gt $maxLum) { $maxLum = $l }
        }
        $rowShape[$y] = @($minLum, $maxLum)
    }

    $strip = New-Object System.Drawing.Bitmap 16, $StripHeight, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

    for ($level = 0; $level -le $CellCount; $level++) {
        for ($y = 0; $y -lt 16; $y++) {
            # Cell 0 is the bottom row of the window and the gauge fills upwards.
            $cell = $WinY1 - $y
            for ($x = 0; $x -lt 16; $x++) {
                if (Test-Window $x $y) {
                    $lit = $cell -lt $level
                    if ($lit) {
                        $base = $litRamp[$cell]
                        if (($cell % 2) -eq 1) { $base = Scale-Rgb $base $AlternateScale }
                    } else {
                        $base = $darkRamp[$cell]
                    }
                    $band = $rowShape[$y]
                    $rel = 0.0
                    if ($band[1] -gt $band[0]) { $rel = ((Lum-Of $sideSrc.GetPixel($x, $y)) - $band[0]) / ($band[1] - $band[0]) }
                    $shape = 0.97 + 0.06 * $rel
                    $colour = Scale-Rgb $base $shape
                } else {
                    $lum = Lum-Of $sideSrc.GetPixel($x, $y)
                    $t = 0.0
                    if ($sideRange[1] -gt $sideRange[0]) { $t = ($lum - $sideRange[0]) / ($sideRange[1] - $sideRange[0]) }
                    $colour = Get-RampColour $ramp $t
                }
                $px = [System.Drawing.Color]::FromArgb(255, $colour.R, $colour.G, $colour.B)
                $strip.SetPixel($x, $level * 16 + $y, $px)
            }
        }
    }

    $topOut = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $lum = Lum-Of $topSrc.GetPixel($x, $y)
            $t = 0.0
            if ($topRange[1] -gt $topRange[0]) { $t = ($lum - $topRange[0]) / ($topRange[1] - $topRange[0]) }
            $colour = Get-RampColour $ramp $t
            $topOut.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $colour.R, $colour.G, $colour.B))
        }
    }

    # Static half-charged face for the item model: a cube cannot sample a 16x144 strip.
    $itemFace = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) { $itemFace.SetPixel($x, $y, $strip.GetPixel($x, 4 * 16 + $y)) }
    }
    $sideSrc.Dispose()
    $topSrc.Dispose()

    $texDir = Join-Path $MiAssets 'textures/block/machines/electric_storage'
    $modelDir = Join-Path $MiAssets 'models/block'
    $itemDir = Join-Path $MiAssets 'models/item'
    $sideName = "$tier`_side.png"
    $topName = "$tier`_top.png"
    $itemName = "$tier`_item.png"
    $sidePath = Join-Path $texDir $sideName
    $topPath = Join-Path $texDir $topName
    $itemPath = Join-Path $texDir $itemName
    $modelPath = Join-Path $modelDir "$Id.json"
    $itemModelPath = Join-Path $itemDir "$Id.json"

    if ($WhatIf) {
        Write-Host ("   would write {0} (16x{1}), {2}, {3} and both models for {4}" -f
            $sideName, $StripHeight, $topName, $itemName, $Id)
        $strip.Dispose(); $topOut.Dispose(); $itemFace.Dispose()
        return
    }

    $relTex = "assets/modern_industrialization/textures/block/machines/electric_storage"
    Backup-File -Path $sidePath -Rel "$relTex/$sideName"
    Backup-File -Path $topPath -Rel "$relTex/$topName"
    Backup-File -Path $itemPath -Rel "$relTex/$itemName"
    Backup-File -Path $modelPath -Rel "assets/modern_industrialization/models/block/$Id.json"
    Backup-File -Path $itemModelPath -Rel "assets/modern_industrialization/models/item/$Id.json"
    New-Item -ItemType Directory -Force $texDir | Out-Null
    New-Item -ItemType Directory -Force $itemDir | Out-Null

    $tmpSide = Join-Path $env:TEMP "smfcap-$tier-side.png"
    $tmpTop = Join-Path $env:TEMP "smfcap-$tier-top.png"
    $tmpItem = Join-Path $env:TEMP "smfcap-$tier-item.png"
    $strip.Save($tmpSide, [System.Drawing.Imaging.ImageFormat]::Png)
    $topOut.Save($tmpTop, [System.Drawing.Imaging.ImageFormat]::Png)
    $itemFace.Save($tmpItem, [System.Drawing.Imaging.ImageFormat]::Png)
    $strip.Dispose()
    $topOut.Dispose()
    $itemFace.Dispose()
    Move-Item -LiteralPath $tmpSide -Destination $sidePath -Force
    Move-Item -LiteralPath $tmpTop -Destination $topPath -Force
    Move-Item -LiteralPath $tmpItem -Destination $itemPath -Force

    $model = @"
{
  "parent": "minecraft:block/block",
  "loader": "smfcore:energy_cube",
  "render_type": "minecraft:cutout",
  "textures": {
    "side": "modern_industrialization:block/machines/electric_storage/$tier`_side",
    "top": "modern_industrialization:block/machines/electric_storage/$tier`_top",
    "bottom": "modern_industrialization:block/machines/electric_storage/$tier`_top",
    "output": "modern_industrialization:block/hatch_io/energy_out_face_$tier",
    "particle": "modern_industrialization:block/machines/electric_storage/$tier`_top"
  }
}
"@
    [System.IO.File]::WriteAllText($modelPath, $model, $Utf8)

    # A model with a custom loader reports no elements, so an item model that simply inherited it would
    # render nothing in the hand. The item gets its own plain cube on the static face.
    $itemModel = @"
{
  "parent": "minecraft:block/cube_bottom_top",
  "textures": {
    "side": "modern_industrialization:block/machines/electric_storage/$tier`_item",
    "top": "modern_industrialization:block/machines/electric_storage/$tier`_top",
    "bottom": "modern_industrialization:block/machines/electric_storage/$tier`_top"
  }
}
"@
    [System.IO.File]::WriteAllText($itemModelPath, $itemModel, $Utf8)

    Write-Host ("   {0,-30} side {1} B  top {2} B  item {3} B  model {4} B  ramp {5}" -f
        $Id, (Get-Item $sidePath).Length, (Get-Item $topPath).Length, (Get-Item $itemPath).Length,
        (Get-Item $modelPath).Length, (($ramp | ForEach-Object { '{0},{1},{2}' -f $_.R, $_.G, $_.B }) -join ' '))
}

# --------------------------------------------------------------------------------------------- main
foreach ($md5Check in @(@{ Path = $SrcSide; Md5 = $SrcSideMd5 }, @{ Path = $SrcTop; Md5 = $SrcTopMd5 })) {
    if (-not (Test-Path -LiteralPath $md5Check.Path)) { Add-Error "missing GregTech source: $($md5Check.Path)"; continue }
    $actual = (Get-FileHash -LiteralPath $md5Check.Path -Algorithm MD5).Hash
    if ($actual -ne $md5Check.Md5) { Add-Error "GregTech source changed: $(Split-Path $md5Check.Path -Leaf) is $actual, expected $($md5Check.Md5)" }
}

if ($Errors.Count -eq 0) {
    foreach ($id in $Table.Keys) {
        if ($Name -and $id -ne $Name) { continue }
        Write-Host "  $id"
        Build-Tier -Id $id -Spec $Table[$id]
    }
}

# ------------------------------------------------------------------------------------- verification
if (-not $WhatIf -and $Errors.Count -eq 0) {
    foreach ($id in $Table.Keys) {
        if ($Name -and $id -ne $Name) { continue }
        $tier = $Table[$id].Tier
        $sidePath = Join-Path $MiAssets "textures/block/machines/electric_storage/$tier`_side.png"
        $modelPath = Join-Path $MiAssets "models/block/$id.json"
        $itemModelPath = Join-Path $MiAssets "models/item/$id.json"
        if (-not (Test-Path -LiteralPath $sidePath)) { Add-Error "$id : side strip missing"; continue }
        $bmp = [System.Drawing.Bitmap]::FromFile($sidePath)
        if ($bmp.Width -ne 16 -or $bmp.Height -ne $StripHeight) {
            Add-Error "$id : strip is $($bmp.Width)x$($bmp.Height), expected 16x$StripHeight"
        }

        # 1. frame n lights exactly the n bottom cells, and they are clearly brighter than the rest.
        for ($level = 0; $level -le $CellCount; $level++) {
            $cells = @()
            for ($cell = 0; $cell -lt $CellCount; $cell++) {
                $y = $WinY1 - $cell
                $sum = 0.0
                for ($x = $WinX0; $x -le $WinX1; $x++) { $sum += (Lum-Of $bmp.GetPixel($x, $level * 16 + $y)) }
                $cells += ($sum / ($WinX1 - $WinX0 + 1))
            }
            if ($level -gt 0 -and $level -lt $CellCount) {
                $litMin = ($cells[0..($level - 1)] | Measure-Object -Minimum).Minimum
                $darkMax = ($cells[$level..($CellCount - 1)] | Measure-Object -Maximum).Maximum
                if ($litMin -lt ($darkMax + 10)) {
                    Add-Error ("{0} : frame {1} lit cells are only {2:N1} brighter than the dark ones" -f $id, $level, ($litMin - $darkMax))
                }
            }
            # 2. neighbouring lit cells alternate, so the gauge never reads as one flat block.
            if ($level -ge 2) {
                for ($cell = 0; $cell + 1 -lt $level; $cell++) {
                    $gap = [Math]::Abs($cells[$cell] - $cells[$cell + 1])
                    if ($gap -lt 8) {
                        Add-Error ("{0} : frame {1} cells {2} and {3} do not alternate (gap {4:N1})" -f $id, $level, $cell, ($cell + 1), $gap)
                    }
                }
                # 3. the gauge has a vertical ramp: same-parity cells must get brighter upwards.
                for ($cell = 0; $cell + 2 -lt $level; $cell += 2) {
                    if ($cells[$cell + 2] -le $cells[$cell]) {
                        Add-Error ("{0} : frame {1} is flat between cells {2} and {3}" -f $id, $level, $cell, ($cell + 2))
                    }
                }
            }
            # 4. the gauge is red everywhere, lit or not.
            for ($cell = 0; $cell -lt $CellCount; $cell++) {
                $y = $WinY1 - $cell
                $px = $bmp.GetPixel($WinX0, $level * 16 + $y)
                if ($px.R -lt ($px.G + 40) -or $px.R -lt ($px.B + 30)) {
                    Add-Error ("{0} : frame {1} cell {2} is not red ({3},{4},{5})" -f $id, $level, $cell, $px.R, $px.G, $px.B)
                    break
                }
            }
        }
        $bmp.Dispose()

        # 5. the white model's tonal detail has to survive: the lid must keep at least as many distinct
        #    tones as the template, and a brighter template pixel must never come out darker.
        $topPath = Join-Path $MiAssets "textures/block/machines/electric_storage/$tier`_top.png"
        $top = [System.Drawing.Bitmap]::FromFile($topPath)
        $templateTop = [System.Drawing.Bitmap]::FromFile($SrcTop)
        $srcTones = @{}
        $outTones = @{}
        $breaks = 0
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $sp = $templateTop.GetPixel($x, $y)
                $op = $top.GetPixel($x, $y)
                $srcTones[('{0:N1}' -f (Lum-Of $sp))] = $true
                $outTones[('{0},{1},{2}' -f $op.R, $op.G, $op.B)] = $true
                if ($x -gt 0) {
                    $left = $templateTop.GetPixel($x - 1, $y)
                    $leftOut = $top.GetPixel($x - 1, $y)
                    $dSrc = (Lum-Of $sp) - (Lum-Of $left)
                    $dOut = (Lum-Of $op) - (Lum-Of $leftOut)
                    if (($dSrc * $dOut) -lt 0) { $breaks++ }
                }
            }
        }
        $templateTop.Dispose()
        $top.Dispose()
        if ($outTones.Count -lt ($srcTones.Count - 1)) {
            Add-Error ("{0} : the lid kept only {1} tone(s) of the white model's {2}, detail was lost" -f $id, $outTones.Count, $srcTones.Count)
        }
        if ($breaks -gt 0) {
            Add-Error ("{0} : $breaks lid pixel(s) invert the white model's shading" -f $id)
        }

        $json = [System.IO.File]::ReadAllText($modelPath)
        if ($json -notmatch 'smfcore:energy_cube') { Add-Error "$id : model does not use smfcore:energy_cube" }
        if ($json -notmatch [regex]::Escape("electric_storage/$tier`_side")) { Add-Error "$id : model does not sample the side strip" }
        if ($json -match 'gtceu:') { Add-Error "$id : model still references gtceu textures" }
        # The wrench badge is a transparent overlay floated off the face, so the model has to be cutout
        # and the badge texture has to be declared -- otherwise the output side renders as a black square.
        if ($json -notmatch 'minecraft:cutout') { Add-Error "$id : model is not minecraft:cutout, the output badge needs alpha" }
        if ($json -notmatch [regex]::Escape("hatch_io/energy_out_face_$tier")) { Add-Error "$id : model declares no output badge texture" }
        $badgePath = Join-Path $MiAssets "textures/block/hatch_io/energy_out_face_$tier.png"
        if (-not (Test-Path -LiteralPath $badgePath)) {
            Add-Error ("{0} : the output badge texture {1} does not exist" -f $id, "block/hatch_io/energy_out_face_$tier.png")
        } else {
            $badge = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $badgePath))
            $clear = 0
            for ($by = 0; $by -lt $badge.Height; $by++) {
                for ($bx = 0; $bx -lt $badge.Width; $bx++) {
                    if ($badge.GetPixel($bx, $by).A -eq 0) { $clear++ }
                }
            }
            $badge.Dispose()
            if ($clear -eq 0) { Add-Error "$id : the output badge is fully opaque, it would hide the body" }
        }
        $itemJson = [System.IO.File]::ReadAllText($itemModelPath)
        if ($itemJson -match 'smfcore:energy_cube') { Add-Error "$id : item model must not use the custom loader" }
        if ($itemJson -notmatch 'cube_bottom_top') { Add-Error "$id : item model is not a plain cube" }
    }
}

if ($Errors.Count -gt 0) {
    Write-Host ''
    foreach ($e in $Errors) { Write-Host "FAILED: $e" }
    exit 1
}
Write-Host "STORAGE UNITS DONE: five tiers on GregTech's lapotronic battery, gauge driven by charge"
