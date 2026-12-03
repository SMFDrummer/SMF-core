# Rebuilds the Modern Industrialization IO hatch / bus machine faces on GregTech's
# overlay art, and rewrites the hatch block models so they point at the new art.
#
# GregTech's hatch face is a stack of four north-facing planes (see
# assets/gtceu/models/block/machine/template/part/hatch_machine.json and
# part/energy_input_hatch.json), so the whole stack is flattened here into one
# 16x16 (or 16x96 animated) texture per face:
#
#   item / fluid IO face : overlay_pipe (10x10 port, x3..12)      <- GregTech's own
#                        + overlay_pipe_in/out_emissive (frame)   <- animated, green in / red out
#                          (the both-ways hatches fuse the two into yellow, see New-DualRingFace)
#   item / fluid sides   : the port's inner 6x6 (x5..10, y5..10) only
#   the four chevrons    : go into the item_auto / fluid_auto slot, so they only
#                          appear while the GUI has auto insert/extract enabled
#   energy input sides   : overlay_energy_1a_in (8x8 ring) + _tinted core + _in_emissive
#   energy output face   : same stack, output variant
#   energy output sides  : the tinted 4x4 core only (x6..9, y6..9)
#
# The energy core is drawn with tintindex 2 in GregTech, which resolves to
# GTValues.VC[tier] (api/GTValues.java), so it is multiplied by the tier colour
# below before it is baked into the texture.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-io-hatches.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-io-hatches.ps1 -Name item
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-io-hatches.ps1 -WhatIf

param(
    [string]$Name = '',
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path $PSScriptRoot -Parent
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$MiAssets = Join-Path $PackRoot 'assets/modern_industrialization'
$OutTex = Join-Path $MiAssets 'textures/block/hatch_io'
$OutModel = Join-Path $MiAssets 'models/block'
$BackupRoot = Join-Path $env:TEMP 'io-hatch-before/pack'
$GtOverlay = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/overlay/machine'

$Utf8 = New-Object System.Text.UTF8Encoding($false)
$MiBlock = 'modern_industrialization:block'
$Hatchery = "$MiBlock/hatch_io"

# ---------------------------------------------------------------------------
# sources (MD5 pinned so a GregTech update cannot silently change the result)
# ---------------------------------------------------------------------------
$SrcFiles = [ordered]@{
    'pipe'            = @{ File = 'overlay_pipe.png';                   Md5 = 'DA106BA66AAB8FCEDCC43A1AF4AD27A9'; Size = 1770 }
    'frame_in'        = @{ File = 'overlay_pipe_in_emissive.png';       Md5 = '29BEBE916FD571ED68B3FA5B985D1F44'; Size = 996 }
    'frame_out'       = @{ File = 'overlay_pipe_out_emissive.png';      Md5 = 'A1496D721857E539034832217AD2060E'; Size = 953 }
    'item_in'         = @{ File = 'overlay_item_hatch_input.png';       Md5 = '3F2EA01C24B24682FA4C828AC43B5CBF'; Size = 675 }
    'item_out'        = @{ File = 'overlay_item_hatch_output.png';      Md5 = '54966C1F81F2415588843E24E749FE16'; Size = 668 }
    'fluid_in'        = @{ File = 'overlay_fluid_hatch_input.png';      Md5 = '46DEF024691DBF758615A4FE3EA22033'; Size = 679 }
    'fluid_out'       = @{ File = 'overlay_fluid_hatch_output.png';     Md5 = 'F5BCA67CA7AAB87DD0C8D6ACF5F7468B'; Size = 680 }
    # GregTech already ships the combined four chevrons (orange left/right for items,
    # blue up/down for fluids) as the dual hatch overlay, so the machine slots are cut
    # straight out of it instead of being assembled from the item and fluid halves.
    'dual_out'        = @{ File = 'overlay_dual_hatch_output.png';      Md5 = '3535C34D1B3A92B93D87BF099CD87F13'; Size = 195 }
    'energy_in'       = @{ File = 'overlay_energy_1a_in.png';           Md5 = '47238D8B774FFAA9A4343EC2A51344A5'; Size = 214 }
    'energy_out'      = @{ File = 'overlay_energy_1a_out.png';          Md5 = '19CFB059432391175FCC243A62FC207A'; Size = 212 }
    'energy_in_em'    = @{ File = 'overlay_energy_1a_in_emissive.png';  Md5 = 'E03870B3A6FA19F8B68D2E79420C55D6'; Size = 182 }
    'energy_out_em'   = @{ File = 'overlay_energy_1a_out_emissive.png'; Md5 = 'FFAD34FD7923672EB031CEED1D018EFD'; Size = 186 }
    'energy_tint'     = @{ File = 'overlay_energy_1a_tinted.png';       Md5 = '3407D4E3F6C5F85D4B172596741514C3'; Size = 126 }
}

# MI tier id -> the GT voltage colour that tintindex 2 resolves to, per
# api/GTValues.java VC[] (0 ULV, 1 LV, 2 MV, 3 HV, 4 EV, 5 IV, 10 UEV).
$EnergyTiers = [ordered]@{
    'lv'             = @{ Casing = 'lv';             Vc = 0xDCDCDC }
    'mv'             = @{ Casing = 'mv';             Vc = 0xFF6400 }
    'hv'             = @{ Casing = 'hv';             Vc = 0xFFFF1E }
    'ev'             = @{ Casing = 'ev';             Vc = 0x808080 }
    'superconductor' = @{ Casing = 'superconductor'; Vc = 0x0B5CFE }
}

# MI item / fluid tiers: model file prefix -> casing key in the model JSON.
$SolidTiers = [ordered]@{
    'bronze'          = 'bronze'
    'steel'           = 'steel'
    'advanced'        = 'mv'
    'turbo'           = 'hv'
    'highly_advanced' = 'ev'
}

$FrameCount = 6
$FrameTime = 2

# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
function Assert-Source {
    param([string]$Key)
    $spec = $SrcFiles[$Key]
    $path = Join-Path $GtOverlay $spec.File
    if (-not (Test-Path $path)) { throw "missing GregTech source $($spec.File)" }
    $size = (Get-Item $path).Length
    if ($size -ne $spec.Size) { throw "$($spec.File) is $size B, expected $($spec.Size) B" }
    $md5 = (Get-FileHash $path -Algorithm MD5).Hash
    if ($md5 -ne $spec.Md5) { throw "$($spec.File) md5 $md5, expected $($spec.Md5)" }
    return $path
}

function New-Canvas {
    param([int]$Width = 16, [int]$Height = 16)
    $bmp = New-Object System.Drawing.Bitmap($Width, $Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.Clear([System.Drawing.Color]::FromArgb(0, 0, 0, 0))
    $g.Dispose()
    return $bmp
}

# Source-over compositing is done per pixel on purpose: Graphics.DrawImage
# rescales whenever the source PNG carries a non-96 DPI chunk, which silently
# offset GregTech's 16x16 overlays by a pixel and a half.
function Copy-PixelOver {
    param($Destination, [int]$X, [int]$Y, $Src)
    if ($Src.A -eq 0) { return }
    if ($X -lt 0 -or $Y -lt 0 -or $X -ge $Destination.Width -or $Y -ge $Destination.Height) { return }
    if ($Src.A -eq 255) { $Destination.SetPixel($X, $Y, $Src); return }
    $dst = $Destination.GetPixel($X, $Y)
    $sa = $Src.A / 255.0
    $da = $dst.A / 255.0
    $oa = $sa + $da * (1.0 - $sa)
    if ($oa -le 0.0) { $Destination.SetPixel($X, $Y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); return }
    $r = [int][Math]::Round(($Src.R * $sa + $dst.R * $da * (1.0 - $sa)) / $oa)
    $g = [int][Math]::Round(($Src.G * $sa + $dst.G * $da * (1.0 - $sa)) / $oa)
    $b = [int][Math]::Round(($Src.B * $sa + $dst.B * $da * (1.0 - $sa)) / $oa)
    $Destination.SetPixel($X, $Y, [System.Drawing.Color]::FromArgb([int][Math]::Round($oa * 255.0), $r, $g, $b))
}

function Copy-Over {
    param($Destination, $Source)
    for ($y = 0; $y -lt $Source.Height; $y++) {
        for ($x = 0; $x -lt $Source.Width; $x++) {
            Copy-PixelOver $Destination $x $y $Source.GetPixel($x, $y)
        }
    }
}

function Copy-Region {
    param($Destination, $Source, [int]$X, [int]$Y, [int]$Width, [int]$Height)
    for ($dy = 0; $dy -lt $Height; $dy++) {
        for ($dx = 0; $dx -lt $Width; $dx++) {
            $Destination.SetPixel($X + $dx, $Y + $dy, $Source.GetPixel($X + $dx, $Y + $dy))
        }
    }
}

function Set-Tint {
    param($Bitmap, [int]$Colour)
    $tr = ($Colour -shr 16) -band 0xFF
    $tg = ($Colour -shr 8) -band 0xFF
    $tb = $Colour -band 0xFF
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $px = $Bitmap.GetPixel($x, $y)
            if ($px.A -eq 0) { continue }
            $r = [int][Math]::Round($px.R * $tr / 255.0)
            $g = [int][Math]::Round($px.G * $tg / 255.0)
            $b = [int][Math]::Round($px.B * $tb / 255.0)
            $Bitmap.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($px.A, $r, $g, $b))
        }
    }
}

function Save-Png {
    param($Bitmap, [string]$Path)
    if ($WhatIf) {
        Write-Host ("   would write {0}  {1}x{2}" -f (Split-Path $Path -Leaf), $Bitmap.Width, $Bitmap.Height)
        return
    }
    $dir = Split-Path $Path -Parent
    if (-not (Test-Path $dir)) { [void](New-Item -ItemType Directory -Path $dir -Force) }
    $temp = Join-Path $env:TEMP ('io-' + (Split-Path $Path -Leaf))
    if (Test-Path $temp) { Remove-Item $temp -Force }
    $Bitmap.Save($temp, [System.Drawing.Imaging.ImageFormat]::Png)
    if (Test-Path $Path) { Remove-Item $Path -Force }
    Move-Item $temp $Path
}

function Backup-File {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return }
    if ($WhatIf) { return }
    $rel = $Path.Substring($MiAssets.Length).TrimStart('\', '/')
    $dest = Join-Path $BackupRoot $rel
    if (Test-Path $dest) { return }
    $dir = Split-Path $dest -Parent
    if (-not (Test-Path $dir)) { [void](New-Item -ItemType Directory -Path $dir -Force) }
    Copy-Item $Path $dest
}

function Write-Text {
    param([string]$Path, [string]$Text)
    Backup-File $Path
    if ($WhatIf) {
        Write-Host ("   would write {0}" -f (Split-Path $Path -Leaf))
        return
    }
    $dir = Split-Path $Path -Parent
    if (-not (Test-Path $dir)) { [void](New-Item -ItemType Directory -Path $dir -Force) }
    [System.IO.File]::WriteAllText($Path, $Text, $Utf8)
}

# ---------------------------------------------------------------------------
# face building
# ---------------------------------------------------------------------------
function New-AnimatedFace {
    param($Port, $Frame, [int]$Frames)
    $strip = New-Object System.Drawing.Bitmap(16, (16 * $Frames), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($strip)
    $g.Clear([System.Drawing.Color]::FromArgb(0, 0, 0, 0))
    $g.Dispose()
    for ($f = 0; $f -lt $Frames; $f++) {
        $cell = New-Canvas
        Copy-Over $cell $Port
        # the emissive frame is a vertical strip; lift frame f into a 16x16 canvas first
        $lifted = New-Canvas
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $lifted.SetPixel($x, $y, $Frame.GetPixel($x, $f * 16 + $y))
            }
        }
        Copy-Over $cell $lifted
        $lifted.Dispose()
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $strip.SetPixel($x, $f * 16 + $y, $cell.GetPixel($x, $y))
            }
        }
        $cell.Dispose()
    }
    return $strip
}

function New-EnergyFace {
    param($Ring, $Core, $Emissive, [int]$Vc)
    $tinted = New-Canvas
    Copy-Region $tinted $Core 6 6 4 4
    Set-Tint $tinted $Vc
    $face = New-Canvas
    Copy-Over $face $tinted
    Copy-Over $face $Ring
    Copy-Over $face $Emissive
    $tinted.Dispose()
    return $face
}

function New-CorePanel {
    param($Core, [int]$Vc)
    $panel = New-Canvas
    Copy-Region $panel $Core 6 6 4 4
    Set-Tint $panel $Vc
    return $panel
}

# ---------------------------------------------------------------------------
# the simultaneous in/out ring, fused into the colour the two add up to
#
# A normal hatch is either an input (green frame) or an output (red frame), never
# both. The nuclear hatches of MI are both at once: they auto-insert and auto-extract
# on the same face. Blending the two colours would give one muddy amber and lose the
# information, so the red ring stays the base and the green highlight of the input
# sheet runs along it: the frame reads "this port moves fluid both ways", and the
# green dot still tells you the inlet side is live.
# ---------------------------------------------------------------------------
function New-DualRingFace {
    param($Port, $InFrames, $OutFrames, [int]$Frames)
    $strip = New-Object System.Drawing.Bitmap(16, (16 * $Frames), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($strip)
    $g.Clear([System.Drawing.Color]::FromArgb(0, 0, 0, 0))
    $g.Dispose()
    for ($f = 0; $f -lt $Frames; $f++) {
        # Green in and red out, fused into the one colour they add up to: yellow.
        # Blending the two sheets naively (average, multiply, screen) gives brown mud,
        # because the red sheet's green channel is only ~70 while the green sheet's red
        # channel is only ~130. Adding them channel by channel the way two lights add
        # does work: take the brighter of the two per channel, and keep the blue down so
        # the result stays saturated yellow instead of drifting to cream.
        # The travelling highlight of the input sheet survives in the green channel,
        # so the fused ring still animates exactly like GregTech's input ring.
        $cell = New-Canvas
        Copy-Over $cell $Port
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $pin = $InFrames.GetPixel($x, $f * 16 + $y)
                $pout = $OutFrames.GetPixel($x, $f * 16 + $y)
                if ($pin.A -eq 0 -and $pout.A -eq 0) { continue }
                $r = [math]::Max($pin.R, $pout.R)
                $g = [math]::Max($pin.G, $pout.G)
                $b = [math]::Min($pin.B, $pout.B)
                $cell.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $r, $g, $b))
            }
        }
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) { $strip.SetPixel($x, $f * 16 + $y, $cell.GetPixel($x, $y)) }
        }
        $cell.Dispose()
    }
    return $strip
}

# The four chevrons. GregTech ships an input sheet (every arrow pointing inwards) and
# an output sheet (every arrow pointing outwards); each axis is taken from whichever
# of the two carries the meaning that face needs, so nothing is redrawn here:
#   fluid hatch, as seen on the top face : left/right outwards + up/down inwards
#   item hatch,  as seen on the top face : up/down outwards  + left/right inwards
# The MI machine model rotates the up face by a quarter turn, so "left/right" in the
# texture is what the player sees on the vertical edges and vice versa.
function New-ChevronPair {
    param($Horizontal, $Vertical)
    $canvas = New-Canvas
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $onRow = ($y -le 2) -or ($y -ge 13)
            $onCol = ($x -le 2) -or ($x -ge 13)
            $p = if ($onRow) { $Vertical.GetPixel($x, $y) } elseif ($onCol) { $Horizontal.GetPixel($x, $y) } else { $null }
            if ($null -ne $p -and $p.A -gt 0) {
                $canvas.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $p.R, $p.G, $p.B))
            }
        }
    }
    return $canvas
}

# ---------------------------------------------------------------------------
# model JSON
# ---------------------------------------------------------------------------
function New-HatchModel {
    param([string]$Casing, [string]$Front, [string]$Side, [string]$AutoKey, [string]$Auto, [string]$Output, [string]$Top)
    $lines = @()
    if ($Front) { $lines += ('    "front": "' + $Front + '"') }
    if ($Side) { $lines += ('    "side": "' + $Side + '"') }
    if ($Top) { $lines += ('    "top": "' + $Top + '"') }
    if ($AutoKey) { $lines += ('    "' + $AutoKey + '": "' + $Auto + '"') }
    if ($Output) { $lines += ('    "output": "' + $Output + '"') }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append("{`n")
    [void]$sb.Append('  "casing": "' + $Casing + '",' + "`n")
    [void]$sb.Append('  "default_overlays": {' + "`n")
    [void]$sb.Append(($lines -join ("," + "`n")) + "`n")
    [void]$sb.Append('  },' + "`n")
    [void]$sb.Append('  "loader": "modern_industrialization:machine"' + "`n")
    [void]$sb.Append('}' + "`n")
    return $sb.ToString()
}

# ---------------------------------------------------------------------------
# build
# ---------------------------------------------------------------------------
$wanted = @('item', 'fluid', 'energy', 'machine', 'nuclear')
if ($Name -ne '') {
    if ($wanted -notcontains $Name) { throw "-Name must be one of: $($wanted -join ', ')" }
    $wanted = @($Name)
}

Write-Host 'GregTech IO hatch faces'
Write-Host ("   sources : {0}" -f $GtOverlay)
Write-Host ("   output  : {0}" -f $OutTex)
Write-Host ''

$mcmeta = '{' + "`n" + '  "animation": {' + "`n" + '    "frametime": ' + $FrameTime + "`n" + '  }' + "`n" + '}' + "`n"
$port = [System.Drawing.Bitmap]::FromFile((Assert-Source 'pipe'))

# ---------------------------------------------------------------------------
# machines: the three shared overlay slots every processing machine points at
#   overlays/output.png      -> port + red frame, animated (the IO face)
#   overlays/item_auto.png   -> orange left/right chevrons (item auto on)
#   overlays/fluid_auto.png  -> blue up/down chevrons (fluid auto on)
# GregTech's four chevrons are split by side so a machine that auto-ejects both
# items and fluids shows all four at once, without a per-machine model edit.
# ---------------------------------------------------------------------------
if ($wanted -contains 'machine') {
    $machineOverlays = Join-Path $MiAssets 'textures/block/overlays'
    $frameOutM = [System.Drawing.Bitmap]::FromFile((Assert-Source 'frame_out'))
    if ($frameOutM.Height -ne 16 * $FrameCount) { throw "frame_out is $($frameOutM.Height) px tall, expected $(16 * $FrameCount)" }

    $machineFace = New-AnimatedFace $port $frameOutM $FrameCount
    Save-Png $machineFace (Join-Path $machineOverlays 'output.png')
    Write-Text (Join-Path $machineOverlays 'output.png.mcmeta') $mcmeta
    $machineFace.Dispose()
    $frameOutM.Dispose()

    # GregTech already ships the finished four-chevron overlay for the dual hatch:
    # overlay_dual_hatch_output.png is 24 px, orange (254,106,0 -> 168,69,0) on the
    # left/right edges and blue (0,135,255 -> 0,89,168) on the top/bottom edges.
    # Its left/right half is pixel identical to overlay_item_hatch_output, its
    # top/bottom half identical to overlay_fluid_hatch_output, so both machine slots
    # are cut straight out of this one file with no redrawing and no recolouring.
    $chevrons = [System.Drawing.Bitmap]::FromFile((Assert-Source 'dual_out'))
    $itemChevrons = New-Canvas
    $fluidChevrons = New-Canvas
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            # left/right belong to the item side, top/bottom to the fluid side
            if ($x -le 2 -or $x -ge 13) {
                $px = $chevrons.GetPixel($x, $y)
                if ($px.A -gt 0) { $itemChevrons.SetPixel($x, $y, $px) }
            }
            if ($y -le 3 -or $y -ge 12) {
                $px = $chevrons.GetPixel($x, $y)
                if ($px.A -gt 0) { $fluidChevrons.SetPixel($x, $y, $px) }
            }
        }
    }
    $chevrons.Dispose()
    Save-Png $itemChevrons (Join-Path $machineOverlays 'item_auto.png')
    Save-Png $fluidChevrons (Join-Path $machineOverlays 'fluid_auto.png')
    $itemChevrons.Dispose()
    $fluidChevrons.Dispose()
    Write-Host '   machine : overlays/output.png (animated) + item_auto / fluid_auto chevrons'
}


if ($wanted -contains 'item' -or $wanted -contains 'fluid') {
    $frameIn = [System.Drawing.Bitmap]::FromFile((Assert-Source 'frame_in'))
    $frameOut = [System.Drawing.Bitmap]::FromFile((Assert-Source 'frame_out'))
    if ($frameIn.Height -ne 16 * $FrameCount) { throw "frame_in is $($frameIn.Height) px tall, expected $(16 * $FrameCount)" }

    # the port's inner 6x6 is exactly the area the red/green frame encloses
    $sidePanel = New-Canvas
    Copy-Region $sidePanel $port 5 5 6 6

    $faceIn = New-AnimatedFace $port $frameIn $FrameCount
    $faceOut = New-AnimatedFace $port $frameOut $FrameCount

    foreach ($kind in @('item', 'fluid')) {
        if ($wanted -notcontains $kind) { continue }
        $chevIn = [System.Drawing.Bitmap]::FromFile((Assert-Source "${kind}_in"))
        $chevOut = [System.Drawing.Bitmap]::FromFile((Assert-Source "${kind}_out"))

        Save-Png $faceIn (Join-Path $OutTex "${kind}_face_input.png")
        Save-Png $faceOut (Join-Path $OutTex "${kind}_face_output.png")
        Save-Png $sidePanel (Join-Path $OutTex "${kind}_side.png")
        Save-Png $chevIn (Join-Path $OutTex "${kind}_auto_input.png")
        Save-Png $chevOut (Join-Path $OutTex "${kind}_auto_output.png")

        $mcmeta = '{' + "`n" + '  "animation": {' + "`n" + '    "frametime": ' + $FrameTime + "`n" + '  }' + "`n" + '}' + "`n"
        Write-Text (Join-Path $OutTex "${kind}_face_input.png.mcmeta") $mcmeta
        Write-Text (Join-Path $OutTex "${kind}_face_output.png.mcmeta") $mcmeta

        $autoKey = if ($kind -eq 'item') { 'item_auto' } else { 'fluid_auto' }
        $output = "$MiBlock/overlays/output_$kind"
        foreach ($tier in $SolidTiers.Keys) {
            $casing = $SolidTiers[$tier]
            # Hatches are built with OrientationComponent.Params.noFacing(...), so they never
            # report a frontDirection: the wrench-selected face only ever reaches the model as
            # outputDirection. The IO face therefore has to ride in the "output" slot, which
            # MachineBakedModel bakes onto that exact face; a "front" key would only ever show
            # up on the north face.
            $json = New-HatchModel $casing '' "$Hatchery/${kind}_side" $autoKey "$Hatchery/${kind}_auto_input" "$Hatchery/${kind}_face_input"
            Write-Text (Join-Path $OutModel "${tier}_${kind}_input_hatch.json") $json
            $json = New-HatchModel $casing '' "$Hatchery/${kind}_side" $autoKey "$Hatchery/${kind}_auto_output" "$Hatchery/${kind}_face_output"
            Write-Text (Join-Path $OutModel "${tier}_${kind}_output_hatch.json") $json
        }
        $chevIn.Dispose()
        $chevOut.Dispose()
        Write-Host ("   {0} : faces + side + 2 chevrons, 10 model(s)" -f $kind)
    }
    $sidePanel.Dispose()
    $faceIn.Dispose()
    $faceOut.Dispose()
    $frameIn.Dispose()
    $frameOut.Dispose()
}

if ($wanted -contains 'energy') {
    $ringIn = [System.Drawing.Bitmap]::FromFile((Assert-Source 'energy_in'))
    $ringOut = [System.Drawing.Bitmap]::FromFile((Assert-Source 'energy_out'))
    $emIn = [System.Drawing.Bitmap]::FromFile((Assert-Source 'energy_in_em'))
    $emOut = [System.Drawing.Bitmap]::FromFile((Assert-Source 'energy_out_em'))
    $core = [System.Drawing.Bitmap]::FromFile((Assert-Source 'energy_tint'))

    foreach ($tier in $EnergyTiers.Keys) {
        $spec = $EnergyTiers[$tier]
        $vc = [int]$spec.Vc
        $inFace = New-EnergyFace $ringIn $core $emIn $vc
        $outFace = New-EnergyFace $ringOut $core $emOut $vc
        $outCore = New-CorePanel $core $vc

        Save-Png $inFace (Join-Path $OutTex "energy_in_face_$tier.png")
        Save-Png $outFace (Join-Path $OutTex "energy_out_face_$tier.png")
        Save-Png $outCore (Join-Path $OutTex "energy_out_core_$tier.png")

        $casing = $spec.Casing
        # the input hatch cannot be re-oriented, so every horizontal face shows the ring
        $model = New-HatchModel $casing '' "$Hatchery/energy_in_face_$tier" '' '' ''
        Write-Text (Join-Path $OutModel "${tier}_energy_input_hatch.json") $model
        # The output hatch is re-orientable but still has no facing: the ring has to ride in
        # the "output" slot so it lands on the wrench-selected face, and the bare core fills
        # the other four sides.
        $model = New-HatchModel $casing '' "$Hatchery/energy_out_core_$tier" '' '' "$Hatchery/energy_out_face_$tier"
        Write-Text (Join-Path $OutModel "${tier}_energy_output_hatch.json") $model

        $inFace.Dispose()
        $outFace.Dispose()
        $outCore.Dispose()
    }
    $ringIn.Dispose()
    $ringOut.Dispose()
    $emIn.Dispose()
    $emOut.Dispose()
    $core.Dispose()
    Write-Host ("   energy : 5 tier(s) x 3 texture(s), 10 model(s)")
}

# ---------------------------------------------------------------------------
# the hatches that move material both ways
#   nuclear_fluid_hatch / nuclear_item_hatch put the only IO face on the top of
#   the block (data.outputDirection = Direction.UP in NuclearHatch), and they are
#   the one place where MI inserts and extracts through the same port, so they
#   get the red+green ring and a four-chevron sheet that says so.
#   large_tank_hatch is fluid in and out as well, so it follows the same ring.
# ---------------------------------------------------------------------------
if ($wanted -contains 'nuclear') {
    $ringIn = [System.Drawing.Bitmap]::FromFile((Assert-Source 'frame_in'))
    $ringOut = [System.Drawing.Bitmap]::FromFile((Assert-Source 'frame_out'))
    $itemIn = [System.Drawing.Bitmap]::FromFile((Assert-Source 'item_in'))
    $itemOut = [System.Drawing.Bitmap]::FromFile((Assert-Source 'item_out'))
    $fluidIn = [System.Drawing.Bitmap]::FromFile((Assert-Source 'fluid_in'))
    $fluidOut = [System.Drawing.Bitmap]::FromFile((Assert-Source 'fluid_out'))

    $bothFace = New-DualRingFace $port $ringIn $ringOut $FrameCount
    Save-Png $bothFace (Join-Path $OutTex 'io_face_both.png')
    Write-Text (Join-Path $OutTex 'io_face_both.png.mcmeta') $mcmeta
    $bothFace.Dispose()

    # the up face is rotated a quarter turn, so the axis a player reads as
    # left/right is the texture's up/down axis. Fluid: outwards left/right seen,
    # inwards up/down seen -> vertical arrows from the output sheet, horizontal
    # from the input sheet.
    $fluidAuto = New-ChevronPair $fluidIn $fluidOut
    Save-Png $fluidAuto (Join-Path $OutTex 'nuclear_fluid_auto.png')
    $fluidAuto.Dispose()

    # Item: outwards up/down seen, inwards left/right seen -> horizontal arrows
    # from the output sheet, vertical from the input sheet.
    $itemAuto = New-ChevronPair $itemOut $itemIn
    Save-Png $itemAuto (Join-Path $OutTex 'nuclear_item_auto.png')
    $itemAuto.Dispose()

    $ringIn.Dispose()
    $ringOut.Dispose()
    $itemIn.Dispose()
    $itemOut.Dispose()
    $fluidIn.Dispose()
    $fluidOut.Dispose()

    $model = New-HatchModel 'nuclear_casing' '' '' 'fluid_auto' "$Hatchery/nuclear_fluid_auto" '' `
        "$Hatchery/io_face_both"
    Write-Text (Join-Path $OutModel 'nuclear_fluid_hatch.json') $model
    $model = New-HatchModel 'nuclear_casing' '' '' 'item_auto' "$Hatchery/nuclear_item_auto" '' `
        "$Hatchery/io_face_both"
    Write-Text (Join-Path $OutModel 'nuclear_item_hatch.json') $model

    $model = New-HatchModel 'steel' '' "$Hatchery/io_face_both" '' '' "$Hatchery/io_face_both"
    Write-Text (Join-Path $OutModel 'large_tank_hatch.json') $model

    Write-Host '   nuclear: fused yellow ring, 2 chevron sheets, 3 model(s)'
}

$port.Dispose()

# ---------------------------------------------------------------------------
# verify
# ---------------------------------------------------------------------------
$errors = New-Object System.Collections.Generic.List[string]

function Count-Opaque {
    param([string]$Path)
    $bmp = [System.Drawing.Bitmap]::FromFile($Path)
    $n = 0
    for ($y = 0; $y -lt $bmp.Height; $y++) {
        for ($x = 0; $x -lt $bmp.Width; $x++) { if ($bmp.GetPixel($x, $y).A -gt 0) { $n++ } }
    }
    $bmp.Dispose()
    return $n
}

if (-not $WhatIf) {
    foreach ($kind in @('item', 'fluid')) {
        if ($wanted -notcontains $kind) { continue }
        foreach ($dir in @('input', 'output')) {
            $p = Join-Path $OutTex "${kind}_face_$dir.png"
            if (-not (Test-Path $p)) { $errors.Add("missing ${kind}_face_$dir.png"); continue }
            $bmp = [System.Drawing.Bitmap]::FromFile($p)
            if ($bmp.Width -ne 16 -or $bmp.Height -ne 16 * $FrameCount) { $errors.Add("${kind}_face_$dir.png is $($bmp.Width)x$($bmp.Height), expected 16x$(16 * $FrameCount)") }
            $bmp.Dispose()
            $mc = "$p.mcmeta"
            if (-not (Test-Path $mc)) { $errors.Add("missing ${kind}_face_$dir.png.mcmeta") }
            elseif (-not ((Get-Content $mc -Raw) -match '"frametime"\s*:\s*2')) { $errors.Add("${kind}_face_$dir.png.mcmeta has no frametime 2") }
        }
        $side = Join-Path $OutTex "${kind}_side.png"
        if (-not (Test-Path $side)) { $errors.Add("missing ${kind}_side.png") }
        else {
            $opaque = Count-Opaque $side
            if ($opaque -ne 36) { $errors.Add("${kind}_side.png has $opaque opaque pixel(s), expected 36 (6x6)") }
        }
    }

    foreach ($tier in $EnergyTiers.Keys) {
        foreach ($role in @('in_face', 'out_face', 'out_core')) {
            $p = Join-Path $OutTex "energy_${role}_$tier.png"
            if (-not (Test-Path $p)) { $errors.Add("missing energy_${role}_$tier.png") }
        }
        $corePath = Join-Path $OutTex "energy_out_core_$tier.png"
        if (Test-Path $corePath) {
            $opaque = Count-Opaque $corePath
            if ($opaque -ne 16) { $errors.Add("energy_out_core_$tier.png has $opaque opaque pixel(s), expected 16 (4x4)") }
        }
    }

    $modelCount = 0
    foreach ($file in (Get-ChildItem $OutModel -Filter '*_hatch.json')) {
        $text = [System.IO.File]::ReadAllText($file.FullName)
        if ($text -notmatch 'modern_industrialization:machine') { continue }
        $modelCount++
        if ($text -match 'gtceu:') { $errors.Add("$($file.Name) still references a gtceu texture") }
    }
    if ($modelCount -lt 30) { $errors.Add("only $modelCount hatch model(s) rewritten, expected 30") }

    if ($wanted -contains 'nuclear') {
        $nuclearModels = @(
            @{ File = 'nuclear_fluid_hatch.json'
               Need = @('"casing": "nuclear_casing"', '"top": "modern_industrialization:block/hatch_io/io_face_both"',
                        '"fluid_auto": "modern_industrialization:block/hatch_io/nuclear_fluid_auto"') }
            @{ File = 'nuclear_item_hatch.json'
               Need = @('"casing": "nuclear_casing"', '"top": "modern_industrialization:block/hatch_io/io_face_both"',
                        '"item_auto": "modern_industrialization:block/hatch_io/nuclear_item_auto"') }
            @{ File = 'large_tank_hatch.json'
               Need = @('"casing": "steel"', '"side": "modern_industrialization:block/hatch_io/io_face_both"',
                        '"output": "modern_industrialization:block/hatch_io/io_face_both"') }
        )
        foreach ($spec in $nuclearModels) {
            $path = Join-Path $OutModel $spec.File
            if (-not (Test-Path $path)) { $errors.Add("missing models/block/$($spec.File)"); continue }
            $text = [System.IO.File]::ReadAllText($path)
            foreach ($needle in $spec.Need) {
                if (-not $text.Contains($needle)) { $errors.Add("$($spec.File) is missing $needle") }
            }
            if ($text -match '"front"') { $errors.Add("$($spec.File) must not declare a front face") }
            if ($text -match 'gtceu:') { $errors.Add("$($spec.File) still references a gtceu texture") }
        }

        $bothPath = Join-Path $OutTex 'io_face_both.png'
        if (-not (Test-Path $bothPath)) { $errors.Add('missing io_face_both.png') }
        else {
            $bmp = [System.Drawing.Bitmap]::FromFile($bothPath)
            if ($bmp.Width -ne 16 -or $bmp.Height -ne 16 * $FrameCount) {
                $errors.Add("io_face_both.png is $($bmp.Width)x$($bmp.Height), expected 16x$(16 * $FrameCount)")
            }
            # every frame must be yellow: red-dominant, green present, blue suppressed.
            # Only the 28 px frame of the 10x10 port is checked; the port art under it
            # is GregTech's grey and is not part of the ring.
            $prevFrame = $null
            for ($f = 0; $f -lt $FrameCount; $f++) {
                $yellow = 0; $other = 0
                for ($y = 4; $y -le 11; $y++) {
                    for ($x = 4; $x -le 11; $x++) {
                        if ($x -ne 4 -and $x -ne 11 -and $y -ne 4 -and $y -ne 11) { continue }
                        $c = $bmp.GetPixel($x, $f * 16 + $y)
                        if ($c.R -gt 120 -and $c.G -gt 90 -and $c.R -gt ($c.B + 60) -and $c.G -gt ($c.B + 40)) { $yellow++ }
                        else { $other++ }
                    }
                }
                if ($yellow -ne 28) { $errors.Add("io_face_both.png frame $f has only $yellow of 28 ring pixel(s) yellow") }
                if ($other -gt 0) { $errors.Add("io_face_both.png frame $f has $other ring pixel(s) that are not yellow") }
                $cur = @()
                for ($y = 4; $y -le 11; $y++) {
                    for ($x = 4; $x -le 11; $x++) {
                        if ($x -ne 4 -and $x -ne 11 -and $y -ne 4 -and $y -ne 11) { continue }
                        $cur += $bmp.GetPixel($x, $f * 16 + $y).ToArgb()
                    }
                }
                if ($null -ne $prevFrame -and (Compare-Object $prevFrame $cur -SyncWindow 0).Count -eq 0) {
                    $errors.Add("io_face_both.png frame $f is identical to frame $($f - 1): the highlight is not moving")
                }
                $prevFrame = $cur
            }
            $bmp.Dispose()
            if (-not (Test-Path "$bothPath.mcmeta")) { $errors.Add('missing io_face_both.png.mcmeta') }
        }

        foreach ($kind in @('nuclear_fluid_auto', 'nuclear_item_auto')) {
            $p = Join-Path $OutTex "$kind.png"
            if (-not (Test-Path $p)) { $errors.Add("missing $kind.png"); continue }
            $bmp = [System.Drawing.Bitmap]::FromFile($p)
            if ($bmp.Width -ne 16 -or $bmp.Height -ne 16) { $errors.Add("$kind.png is not 16x16") }
            $rows = 0; $cols = 0
            for ($y = 0; $y -lt 16; $y++) {
                for ($x = 0; $x -lt 16; $x++) {
                    if ($bmp.GetPixel($x, $y).A -eq 0) { continue }
                    if ($y -le 2 -or $y -ge 13) { $rows++ }
                    if ($x -le 2 -or $x -ge 13) { $cols++ }
                }
            }
            $bmp.Dispose()
            # both axes must be populated: one pair points out, the other pair points in
            if ($rows -lt 8) { $errors.Add("$kind.png has only $rows vertical arrow pixel(s), expected a full pair") }
            if ($cols -lt 8) { $errors.Add("$kind.png has only $cols horizontal arrow pixel(s), expected a full pair") }
        }
    }
}

if ($errors.Count -gt 0) {
    Write-Host ''
    Write-Host 'IO HATCH FAILED'
    foreach ($e in $errors) { Write-Host ("   - {0}" -f $e) }
    exit 1
}

if ($WhatIf) {
    Write-Host ''
    Write-Host 'IO HATCH DRY RUN: nothing written'
} else {
    Write-Host ''
    Write-Host ("IO HATCH DONE: {0} family/families rebuilt on GregTech's hatch overlays" -f $wanted.Count)
}
