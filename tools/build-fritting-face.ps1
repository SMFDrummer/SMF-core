<#
.SYNOPSIS
    Gives `smfcore:electric_fritting_furnace` GregTech's alloy blast smelter face, and moves the
    machine onto `smfcore:high_temperature_smelting_machine_casing`.

.DESCRIPTION
    Only the specialty face is ported. GregTech's controller model for `gtceu:alloy_blast_smelter`
    is a `cube_all/sided` template whose body is the high temperature smelting casing and whose
    front is one overlay; every other face is bare casing. The casing body is not copied, because
    the machine is now built out of our own casing block (see the model rewrite below).

    GregTech draws that front in two layers:

        overlay_front.png                 16x16  the screen plate, 134 opaque pixels, 52 colours
        overlay_front_emissive.png        16x16  the 18 lit pixels on top of it (red status lamps,
                                                 two amber segments, three grey marks)
        overlay_front_active.png          16x48  the same panel in three "working" frames
        overlay_front_active_emissive.png 16x48  three frames of 23 lit pixels (the green charge
                                                 bar plus the moving dot on the bottom edge)

    **Both layers animate, and each frame has to pair with its own.** `overlay_front_active.png`
    is a 16x48 strip, not a single plate: frame 1 and frame 2 of the panel differ from frame 0 in
    27 and 31 pixels (the bottom status bar and one window cell). Compositing every frame's glow
    onto frame 0 would leave five pixels moving and still look like an animation in a screenshot,
    which is exactly the bug the pairwise motion floor below exists to catch.

    Modern Industrialization has exactly one sprite per overlay slot and no emissive pass
    (`ModelHelper.bakeSprite` writes plain white vertices with `setLight(0)`), so the emissive
    layer is alpha-composited onto the plate here and the finished sheet is what MI renders. This
    is the same treatment `build-fusion-reactor.ps1` gives the fusion reactor face.

    GregTech's own mcmeta runs the strip at frametime 16 over frames [0,1,2]; 2 is the identity
    order, so the emitted mcmeta only carries the frametime. `overlay_front_paused` is not ported:
    MI's machine loader has no paused slot (`MachineUnbakedModel.OverlaysJson` has no such field),
    so the file would never be sampled.

    Outputs (resource pack, `smfcore` namespace - the mod ships an older hand-drawn face, the pack
    overrides it):
        assets/smfcore/textures/block/machines/electric_fritting_furnace/overlay_front.png
        assets/smfcore/textures/block/machines/electric_fritting_furnace/overlay_front_active.png
        assets/smfcore/textures/block/machines/electric_fritting_furnace/overlay_front_active.png.mcmeta

    Outputs (mod, `smfcore` namespace):
        assets/smfcore/models/block/electric_fritting_furnace.json
            `"casing": "heatproof_machine_casing"` ->
            `"casing": "smfcore:high_temperature_smelting_machine_casing"`
            Everything else in the file stays byte-identical; only that one line is replaced.
        assets/smfcore/models/machine_casing/high_temperature_smelting_machine_casing.json
            MI resolves a machine body through `models/machine_casing/<casing path>.json`
            (`MachineBakedModel.getCasingModelId`), and no such file exists for our casing. It is
            written as `modern_industrialization:use_block_model`, exactly like
            `models/machine_casing/nonconducting_casing.json`: the loader delegates to the block's
            own blockstate model, which is already the `smfcore:gt_ctm` sheet. Delegating instead
            of duplicating that JSON means the machine shell follows the block model if the casing
            artwork is ever rebuilt.

    The shape's member and hatch casing are switched over in Kotlin
    (ElectricFrittingFurnaceBlockEntity), not here. `MachineCasings.createBlockImitation` for the
    casing is registered in SMFMachines.init() before the shape templates are built, because
    `MachineCasings.get` throws for an unregistered key.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-fritting-face.ps1

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-fritting-face.ps1 -WhatIf

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-fritting-face.ps1 -Restore
#>
[CmdletBinding()]
param(
    [string] $Name,
    [switch] $WhatIf,
    [switch] $Restore
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Drawing

$RepoRoot = Split-Path -Parent $PSScriptRoot
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$ModRoot = Join-Path $RepoRoot 'src/main/resources'

# GregTech-Modern's source tree, not the Refreshed export: the export has no
# `block/multiblock/gcym/blast_alloy_smelter/` directory at all.
$GtDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/multiblock/gcym/blast_alloy_smelter'

$BackupRoot = Join-Path $env:TEMP 'fritting-face-before'
$Utf8 = New-Object System.Text.UTF8Encoding($false)

$Id = 'electric_fritting_furnace'
$CasingPath = 'high_temperature_smelting_machine_casing'
$CasingKey = 'smfcore:high_temperature_smelting_machine_casing'

$CasingModelRel = "assets/smfcore/models/machine_casing/$CasingPath.json"
$BlockModelRel = "assets/smfcore/models/block/$Id.json"
$TexDirRel = "assets/smfcore/textures/block/machines/$Id"

$CasingFrom = '"casing": "heatproof_machine_casing"'
$CasingTo = '"casing": "smfcore:high_temperature_smelting_machine_casing"'

# ---------------------------------------------------------------------------------------------
# Sources (pinned: a GregTech update that redraws this face must fail loudly, not silently
# produce a different machine)
# ---------------------------------------------------------------------------------------------
$Frames = 3
$FrameTime = 16

# How much of the face has to change between frame 0 and the other frames. GregTech's own plate
# differs from frame 0 in 27 (frame 1) and 31 (frame 2) pixels; anything near zero means the frames
# are being painted onto frame 0 instead of onto their own.
$MinFrameDelta = 20

$SrcIdle = @{ File = 'overlay_front.png'; Md5 = '5BA676BE123E0013C65C10C01B160879'; Size = 5718; Opaque = 134; Colours = 52 }
$SrcIdleGlow = @{ File = 'overlay_front_emissive.png'; Md5 = '74613D1AA8751C3DDF393EC619DB53F8'; Size = 219; Opaque = 18 }
$SrcActive = @{ File = 'overlay_front_active.png'; Md5 = '457B96DB54982121C51F2B8456E297D6'; Size = 10058; Opaque = 402 }
$SrcActiveGlow = @{ File = 'overlay_front_active_emissive.png'; Md5 = 'B4F324B094FACF56C2BA6829ADD2D6D9'; Size = 312; Opaque = 69 }

# ---------------------------------------------------------------------------------------------
# The files this script owns, and nothing else. Root is the tree the path is relative to, and it
# is kept in the backup path so a restored file cannot land in the wrong tree.
# ---------------------------------------------------------------------------------------------
$Outputs = @(
    @{ Root = 'pack'; Rel = "$TexDirRel/overlay_front.png" }
    @{ Root = 'pack'; Rel = "$TexDirRel/overlay_front_active.png" }
    @{ Root = 'pack'; Rel = "$TexDirRel/overlay_front_active.png.mcmeta" }
    @{ Root = 'mod'; Rel = $BlockModelRel }
    @{ Root = 'mod'; Rel = $CasingModelRel }
)

function Get-RootOf {
    param([string] $Root)
    if ($Root -eq 'pack') { return $PackRoot }
    return $ModRoot
}

function Get-PathOf {
    param($Entry)
    return (Join-Path (Get-RootOf $Entry.Root) $Entry.Rel)
}

function Assert-File {
    param([string] $Path, [string] $Md5, [long] $Size, [string] $What)
    if (-not (Test-Path -LiteralPath $Path)) { throw "$What not found: $Path" }
    $item = Get-Item -LiteralPath $Path
    if ($item.Length -ne $Size) { throw "$What is $($item.Length) B, expected $Size B ($Path)" }
    $hash = (Get-FileHash -LiteralPath $Path -Algorithm MD5).Hash
    if ($hash -ne $Md5) { throw "$What MD5 is $hash, expected $Md5 ($Path)" }
}

$ManifestPath = Join-Path $BackupRoot 'manifest.tsv'

function Initialize-Backup {
    # Snapshot what each owned file looked like BEFORE this script ever touched it, exactly once.
    #
    # Copying on demand is not enough: the pack's three files do not exist on a fresh tree, so a
    # write leaves nothing behind to copy, and the *next* run would then "back up" the version this
    # script had just produced -- turning -Restore into a no-op that silently keeps the new art.
    # The manifest records absence as a fact of its own, and it is written before the first write.
    if ($WhatIf) { return }
    if (Test-Path -LiteralPath $ManifestPath) { return }
    $lines = New-Object System.Collections.ArrayList
    foreach ($entry in $Outputs) {
        $path = Get-PathOf $entry
        $dest = Join-Path (Join-Path $BackupRoot $entry.Root) $entry.Rel
        if (Test-Path -LiteralPath $path) {
            $parent = Split-Path -Parent $dest
            if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
            Copy-Item -LiteralPath $path -Destination $dest -Force
            [void]$lines.Add("$($entry.Root)`t$($entry.Rel)`tpresent`t$((Get-FileHash -LiteralPath $path -Algorithm MD5).Hash)")
        } else {
            [void]$lines.Add("$($entry.Root)`t$($entry.Rel)`tabsent`t-")
        }
    }
    if (-not (Test-Path -LiteralPath $BackupRoot)) { New-Item -ItemType Directory -Force -Path $BackupRoot | Out-Null }
    [System.IO.File]::WriteAllText($ManifestPath, (($lines -join "`n") + "`n"), $Utf8)
}

function Read-Manifest {
    # root <TAB> rel <TAB> present|absent <TAB> md5  ->  keyed by "root/rel"
    $map = @{}
    if (-not (Test-Path -LiteralPath $ManifestPath)) { return $map }
    foreach ($line in [System.IO.File]::ReadAllLines($ManifestPath)) {
        if ($line -eq '') { continue }
        $f = $line -split "`t"
        if ($f.Count -lt 3) { continue }
        $map["$($f[0])/$($f[1])"] = @{ Existed = ($f[2] -eq 'present'); Md5 = $f[3] }
    }
    return $map
}

function Save-Png {
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path, [string] $Relative, [string] $Root)
    $temp = Join-Path $env:TEMP ('smf-fritting-' + [System.IO.Path]::GetFileName($Path))
    $Bitmap.Save($temp, [System.Drawing.Imaging.ImageFormat]::Png)
    if ($WhatIf) {
        $size = (Get-Item -LiteralPath $temp).Length
        Remove-Item -LiteralPath $temp -Force
        Write-Host "   [whatif] would write $Relative ($size B)"
        return
    }
    $parent = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
    # Not Move-Item: overwriting a file in its own directory throws there.
    [System.IO.File]::Copy($temp, $Path, $true)
    Remove-Item -LiteralPath $temp -Force
}

function Get-OpaqueCount {
    param([System.Drawing.Bitmap] $Bitmap, [int] $Y0, [int] $Y1)
    $count = 0
    for ($y = $Y0; $y -lt $Y1; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            if ($Bitmap.GetPixel($x, $y).A -gt 0) { $count++ }
        }
    }
    return $count
}

function Get-ColourCount {
    param([System.Drawing.Bitmap] $Bitmap, [int] $Y0, [int] $Y1)
    $set = New-Object 'System.Collections.Generic.HashSet[int]'
    for ($y = $Y0; $y -lt $Y1; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -gt 0) { [void]$set.Add($c.ToArgb()) }
        }
    }
    return $set.Count
}

function Get-MaskKeys {
    param([System.Drawing.Bitmap] $Bitmap, [int] $Y0, [int] $Y1)
    $keys = New-Object 'System.Collections.Generic.HashSet[string]'
    for ($y = $Y0; $y -lt $Y1; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            if ($Bitmap.GetPixel($x, $y).A -gt 0) { [void]$keys.Add("$x,$($y - $Y0)") }
        }
    }
    return $keys
}

function Test-BinaryAlpha {
    # MI renders overlays in cutoutMipped, and the compositor below assumes 0 or 255; a soft edge in
    # GregTech's sheet would turn into a hard-edged halo, so refuse it instead of guessing.
    param([System.Drawing.Bitmap] $Bitmap, [int] $Y0, [int] $Y1, [string] $What)
    for ($y = $Y0; $y -lt $Y1; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $a = $Bitmap.GetPixel($x, $y).A
            if ($a -ne 0 -and $a -ne 255) { throw "$What has a soft alpha edge at $x,$($y - $Y0) (alpha $a)" }
        }
    }
}

function New-Composite {
    # Source-over, but both layers are fully opaque where they exist, so the result is simply
    # "the glow's own colour where the glow is, the plate's colour elsewhere" - which is exactly
    # what GregTech's second layer puts on screen.
    param([System.Drawing.Bitmap] $Plate, [System.Drawing.Bitmap] $Emissive, [int] $FrameIndex)
    # The plate can be a strip of its own: this GregTech sheet ships the active plate as 16x48, so
    # its frame has to advance together with the emissive's. Reading row $y for every frame paints
    # all three frames on top of frame 0 and leaves almost nothing moving -- the pairwise motion
    # floor below is what catches that, and it did.
    if ($Plate.Height -ne 16 -and $Plate.Height -ne (16 * $Frames)) {
        throw "composite plate is 16x$($Plate.Height); expected 16x16 or 16x$((16 * $Frames))"
    }
    $out = New-Object System.Drawing.Bitmap(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $changed = 0
    for ($y = 0; $y -lt 16; $y++) {
        $plateRow = if ($Plate.Height -eq 16) { $y } else { ($FrameIndex * 16) + $y }
        for ($x = 0; $x -lt 16; $x++) {
            $under = $Plate.GetPixel($x, $plateRow)
            $over = $Emissive.GetPixel($x, ($FrameIndex * 16) + $y)
            if ($over.A -eq 0) {
                $out.SetPixel($x, $y, $under)
                continue
            }
            $sa = $over.A / 255.0
            $ba = $under.A / 255.0
            $r = [int][math]::Round(($over.R * $sa) + ($under.R * $ba * (1.0 - $sa)))
            $g = [int][math]::Round(($over.G * $sa) + ($under.G * $ba * (1.0 - $sa)))
            $b = [int][math]::Round(($over.B * $sa) + ($under.B * $ba * (1.0 - $sa)))
            $a = [int][math]::Round(255.0 * ($sa + ($ba * (1.0 - $sa))))
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($a, $r, $g, $b))
            $changed++
        }
    }
    return @{ Bitmap = $out; Changed = $changed }
}

$whatIfText = if ($WhatIf) { ' (dry run)' } else { '' }

# ---------------------------------------------------------------------------------------------
# Restore
# ---------------------------------------------------------------------------------------------
if ($Restore) {
    Write-Host 'Restoring the pre-build copies'
    $manifest = Read-Manifest
    if ($manifest.Count -eq 0) { throw "no backup manifest at $ManifestPath -- nothing to restore from" }
    $restored = 0
    foreach ($entry in $Outputs) {
        $path = Get-PathOf $entry
        $backup = Join-Path (Join-Path $BackupRoot $entry.Root) $entry.Rel
        $key = "$($entry.Root)/$($entry.Rel)"
        if (-not $manifest.ContainsKey($key)) {
            throw "$key is not in the backup manifest -- this script never wrote it"
        }
        if ($manifest[$key].Existed) {
            if (-not (Test-Path -LiteralPath $backup)) { throw "manifest says $key existed before, but its copy is gone: $backup" }
            $parent = Split-Path -Parent $path
            if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
            Copy-Item -LiteralPath $backup -Destination $path -Force
            Write-Host "   restored $key  $((Get-Item -LiteralPath $path).Length) B  md5 $((Get-FileHash -LiteralPath $path -Algorithm MD5).Hash.Substring(0, 12))"
            $restored++
        } elseif (Test-Path -LiteralPath $path) {
            # The manifest remembers that this file did not exist before the first run, so putting
            # the tree back means removing it again -- not keeping whatever the last run produced.
            Remove-Item -LiteralPath $path -Force
            Write-Host "   removed  $key  (did not exist before this script)"
            $restored++
        }
    }
    Write-Host "RESTORE DONE: $restored file(s)"
    exit 0
}

Write-Host "Porting the GregTech alloy blast smelter face onto $Id$whatIfText"
if ($Name -ne '' -and $Name -ne $Id) { throw "unknown id '$Name'; this script only manages '$Id'" }

if (-not (Test-Path -LiteralPath $GtDir)) { throw "GregTech source directory not found: $GtDir" }
foreach ($src in @($SrcIdle, $SrcIdleGlow, $SrcActive, $SrcActiveGlow)) {
    Assert-File (Join-Path $GtDir $src.File) $src.Md5 $src.Size "GregTech $($src.File)"
}

$platePath = Join-Path $GtDir $SrcIdle.File
$idleGlowPath = Join-Path $GtDir $SrcIdleGlow.File
$activePath = Join-Path $GtDir $SrcActive.File
$activeGlowPath = Join-Path $GtDir $SrcActiveGlow.File

$bmpPlate = [System.Drawing.Bitmap]::FromFile($platePath)
$bmpIdleGlow = [System.Drawing.Bitmap]::FromFile($idleGlowPath)
$bmpActive = [System.Drawing.Bitmap]::FromFile($activePath)
$bmpActiveGlow = [System.Drawing.Bitmap]::FromFile($activeGlowPath)

$errors = New-Object System.Collections.Generic.List[string]

try {
    if ($bmpPlate.Width -ne 16 -or $bmpPlate.Height -ne 16) {
        throw "GT idle plate is $($bmpPlate.Width)x$($bmpPlate.Height), expected 16x16"
    }
    if ($bmpIdleGlow.Width -ne 16 -or $bmpIdleGlow.Height -ne 16) {
        throw "GT idle glow is $($bmpIdleGlow.Width)x$($bmpIdleGlow.Height), expected 16x16"
    }
    if ($bmpActive.Width -ne 16 -or $bmpActive.Height -ne (16 * $Frames)) {
        throw "GT active strip is $($bmpActive.Width)x$($bmpActive.Height), expected 16x$((16 * $Frames))"
    }
    if ($bmpActiveGlow.Width -ne 16 -or $bmpActiveGlow.Height -ne (16 * $Frames)) {
        throw "GT active glow strip is $($bmpActiveGlow.Width)x$($bmpActiveGlow.Height), expected 16x$((16 * $Frames))"
    }

    Test-BinaryAlpha $bmpPlate 0 16 'GT idle plate'
    Test-BinaryAlpha $bmpIdleGlow 0 16 'GT idle glow'
    Test-BinaryAlpha $bmpActive 0 (16 * $Frames) 'GT active strip'
    Test-BinaryAlpha $bmpActiveGlow 0 (16 * $Frames) 'GT active glow strip'

    $plateOpaque = Get-OpaqueCount $bmpPlate 0 16
    if ($plateOpaque -ne $SrcIdle.Opaque) { throw "GT idle plate has $plateOpaque opaque pixels, expected $($SrcIdle.Opaque)" }
    $idleGlowOpaque = Get-OpaqueCount $bmpIdleGlow 0 16
    if ($idleGlowOpaque -ne $SrcIdleGlow.Opaque) { throw "GT idle glow has $idleGlowOpaque pixels, expected $($SrcIdleGlow.Opaque)" }

    # The glow has to live inside the plate: a lit pixel on bare casing would leave a floating dot
    # once the two layers are flattened.
    $plateMask = Get-MaskKeys $bmpPlate 0 16
    $idleGlowMask = Get-MaskKeys $bmpIdleGlow 0 16
    foreach ($key in $idleGlowMask) {
        if (-not $plateMask.Contains($key)) { throw "GT idle glow has a pixel outside the plate at $key" }
    }

    $frameOpaque = New-Object 'int[]' $Frames
    $frameGlowOpaque = New-Object 'int[]' $Frames
    for ($frame = 0; $frame -lt $Frames; $frame++) {
        $y0 = $frame * 16
        $framePlate = Get-OpaqueCount $bmpActive  $y0 ($y0 + 16)
        $frameOpaque[$frame] = $framePlate
        if ($framePlate -ne $SrcIdle.Opaque) {
            throw "GT active frame $frame has $framePlate opaque pixels, expected $($SrcIdle.Opaque) (same silhouette as the idle plate)"
        }
        $frameGlowOpaque[$frame] = Get-OpaqueCount $bmpActiveGlow $y0 ($y0 + 16)
        $frameMask = Get-MaskKeys $bmpActive $y0 ($y0 + 16)
        foreach ($key in (Get-MaskKeys $bmpActiveGlow $y0 ($y0 + 16))) {
            if (-not $frameMask.Contains($key)) { throw "GT active glow frame $frame has a pixel outside its plate at $key" }
        }
    }

    $idle = New-Composite -Plate $bmpPlate -Emissive $bmpIdleGlow -FrameIndex 0
    if ($idle.Changed -ne $idleGlowOpaque) {
        $errors.Add("idle: $($idle.Changed) pixel(s) composited, but the glow has $idleGlowOpaque -- a lit pixel was lost")
    }

    $strip = New-Object System.Drawing.Bitmap(16, (16 * $Frames), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $stripChanged = New-Object 'int[]' $Frames
    for ($frame = 0; $frame -lt $Frames; $frame++) {
        $composed = New-Composite -Plate $bmpActive -Emissive $bmpActiveGlow -FrameIndex $frame
        $stripChanged[$frame] = $composed.Changed
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $strip.SetPixel($x, (($frame * 16) + $y), $composed.Bitmap.GetPixel($x, $y))
            }
        }
        $composed.Bitmap.Dispose()
    }

    for ($frame = 0; $frame -lt $Frames; $frame++) {
        if ($stripChanged[$frame] -ne $frameGlowOpaque[$frame]) {
            $errors.Add("active frame ${frame}: $($stripChanged[$frame]) pixel(s) composited, but the glow has $($frameGlowOpaque[$frame])")
        }
    }

    # A strip whose frames are all equal would be a still image pretending to animate -- but "not
    # equal" is too weak a test: painting every frame's glow onto frame 0 leaves five pixels moving
    # and still passes. Require a real share of the face to change, which is what a lit control panel
    # does (GregTech's own plate differs from frame 0 in 27 and 31 pixels).
    $frameDelta = New-Object 'int[]' $Frames
    for ($frame = 1; $frame -lt $Frames; $frame++) {
        $moved = 0
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                if ($strip.GetPixel($x, $y).ToArgb() -ne $strip.GetPixel($x, (($frame * 16) + $y)).ToArgb()) { $moved++ }
            }
        }
        $frameDelta[$frame] = $moved
        if ($moved -lt $MinFrameDelta) {
            throw "active frame $frame differs from frame 0 in only $moved pixel(s), expected at least $MinFrameDelta -- the animation would barely move"
        }
    }

    # The composite must not change the silhouette: the plate's alpha is the machine's outline.
    $idleAlphaKeys = Get-MaskKeys $idle.Bitmap 0 16
    $idleMismatch = 0
    foreach ($key in $plateMask) { if (-not $idleAlphaKeys.Contains($key)) { $idleMismatch++ } }
    foreach ($key in $idleAlphaKeys) { if (-not $plateMask.Contains($key)) { $idleMismatch++ } }
    if ($idleMismatch -ne 0) { $errors.Add("idle: $idleMismatch alpha cell(s) differ from the plate -- the composite changed the silhouette") }

    $idleOpaque = Get-OpaqueCount $idle.Bitmap 0 16
    if ($idleOpaque -ne $SrcIdle.Opaque) { $errors.Add("idle: $idleOpaque opaque pixels, expected $($SrcIdle.Opaque)") }

    $idleColours = Get-ColourCount $idle.Bitmap 0 16
    $stripColours = New-Object 'int[]' $Frames
    for ($frame = 0; $frame -lt $Frames; $frame++) {
        $stripColours[$frame] = Get-ColourCount $strip ($frame * 16) (($frame * 16) + 16)
    }

    # -----------------------------------------------------------------------------------------
    # Write
    # -----------------------------------------------------------------------------------------
    Write-Host ''
    # Once, before the first byte goes out: record which of the owned files already existed, so
    # -Restore can delete the ones this script created instead of keeping them forever.
    Initialize-Backup
    Save-Png -Bitmap $idle.Bitmap -Path (Get-PathOf $Outputs[0]) -Relative $Outputs[0].Rel -Root $Outputs[0].Root
    Save-Png -Bitmap $strip      -Path (Get-PathOf $Outputs[1]) -Relative $Outputs[1].Rel -Root $Outputs[1].Root

    # GregTech ships {"animation": {"frametime": 16, "frames": [0,1,2]}}; the frame list is the
    # identity order, so only the frametime is emitted.
    $mcmeta = "{`n  `"animation`": {`n    `"frametime`": $FrameTime`n  }`n}`n"
    $mcmetaPath = Get-PathOf $Outputs[2]
    if ($WhatIf) {
        Write-Host "   [whatif] would write $($Outputs[2].Rel) ($($mcmeta.Length) chars)"
    } else {
        $parent = Split-Path -Parent $mcmetaPath
        if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
        [System.IO.File]::WriteAllText($mcmetaPath, $mcmeta, $Utf8)
    }

    # Controller model: MI's own file, one line swapped. Everything else stays byte-identical.
    $blockModelPath = Get-PathOf $Outputs[3]
    if (-not (Test-Path -LiteralPath $blockModelPath)) { throw "controller model not found: $blockModelPath" }
    $modelText = [System.IO.File]::ReadAllText($blockModelPath)
    $hitsFrom = ([regex]::Matches($modelText, [regex]::Escape($CasingFrom))).Count
    $hitsTo = ([regex]::Matches($modelText, [regex]::Escape($CasingTo))).Count
    if ($hitsFrom -eq 1 -and $hitsTo -eq 0) {
        $modelOut = $modelText.Replace($CasingFrom, $CasingTo)
    } elseif ($hitsFrom -eq 0 -and $hitsTo -eq 1) {
        # Already swapped by an earlier run: re-running must not fail, and must not rewrite the
        # file either (a rerun that changes nothing is how the caller checks idempotency).
        $modelOut = $modelText
    } else {
        throw "controller model declares '$CasingFrom' $hitsFrom time(s) and '$CasingTo' $hitsTo time(s); expected exactly one of them -- it was edited upstream"
    }
    if ($modelOut -ne $modelText) {
        if ($WhatIf) {
            Write-Host "   [whatif] would write $($Outputs[3].Rel) with casing $CasingKey"
        } else {
            [System.IO.File]::WriteAllText($blockModelPath, $modelOut, $Utf8)
        }
    } else {
        Write-Host "   model  : already declares casing $CasingKey, left untouched"
    }

    # Machine casing model: MI looks up models/machine_casing/<casing path>.json to draw the body.
    $casingModelPath = Get-PathOf $Outputs[4]
    $casingModel = @"
{
  "block": "$CasingKey",
  "loader": "modern_industrialization:use_block_model"
}
"@
    if ($WhatIf) {
        Write-Host "   [whatif] would write $($Outputs[4].Rel)"
    } else {
        $parent = Split-Path -Parent $casingModelPath
        if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
        [System.IO.File]::WriteAllText($casingModelPath, $casingModel, $Utf8)
    }

    Write-Host ''
    Write-Host ("   idle   : plate {0} px, glow {1} px -> {2} px, {3} colours" -f $plateOpaque, $idleGlowOpaque, $idleOpaque, $idleColours)
    Write-Host ("   active : {0} frames, glow {1} px per frame, {2} colours" -f $Frames, ($frameGlowOpaque -join '/'), ($stripColours -join '/'))
    Write-Host ("   motion : frames vs frame 0 -> {0} px changed (floor {1})" -f (($frameDelta[1..($Frames - 1)]) -join '/'), $MinFrameDelta)
    Write-Host ("   mcmeta : frametime {0} (GregTech's own)" -f $FrameTime)
    Write-Host ("   model  : casing {0}" -f $CasingKey)

    # -----------------------------------------------------------------------------------------
    # Verify what actually landed on disk
    # -----------------------------------------------------------------------------------------
    if (-not $WhatIf) {
        Write-Host ''
        Write-Host 'Verifying'

        $idleOut = Get-PathOf $Outputs[0]
        $activeOut = Get-PathOf $Outputs[1]
        $mcmetaOut = Get-PathOf $Outputs[2]

        foreach ($entry in $Outputs) {
            $p = Get-PathOf $entry
            if (-not (Test-Path -LiteralPath $p)) { $errors.Add("$($entry.Rel) was not written") }
        }

        if (Test-Path -LiteralPath $idleOut) {
            $readIdle = [System.Drawing.Bitmap]::FromFile($idleOut)
            try {
                if ($readIdle.Width -ne 16 -or $readIdle.Height -ne 16) {
                    $errors.Add("written idle face is $($readIdle.Width)x$($readIdle.Height), expected 16x16")
                } else {
                    $diff = 0
                    for ($y = 0; $y -lt 16; $y++) {
                        for ($x = 0; $x -lt 16; $x++) {
                            if ($readIdle.GetPixel($x, $y).ToArgb() -ne $idle.Bitmap.GetPixel($x, $y).ToArgb()) { $diff++ }
                        }
                    }
                    if ($diff -ne 0) { $errors.Add("written idle face differs from the composed bitmap in $diff pixel(s)") }
                }
            } finally { $readIdle.Dispose() }
            Write-Host ("   idle   : {0} B  md5 {1}" -f (Get-Item -LiteralPath $idleOut).Length, (Get-FileHash -LiteralPath $idleOut -Algorithm MD5).Hash)
        }

        if (Test-Path -LiteralPath $activeOut) {
            $readActive = [System.Drawing.Bitmap]::FromFile($activeOut)
            try {
                if ($readActive.Width -ne 16 -or $readActive.Height -ne (16 * $Frames)) {
                    $errors.Add("written active strip is $($readActive.Width)x$($readActive.Height), expected 16x$((16 * $Frames))")
                } else {
                    $diff = 0
                    for ($y = 0; $y -lt (16 * $Frames); $y++) {
                        for ($x = 0; $x -lt 16; $x++) {
                            if ($readActive.GetPixel($x, $y).ToArgb() -ne $strip.GetPixel($x, $y).ToArgb()) { $diff++ }
                        }
                    }
                    if ($diff -ne 0) { $errors.Add("written active strip differs from the composed bitmap in $diff pixel(s)") }
                }
            } finally { $readActive.Dispose() }
            Write-Host ("   active : {0} B  md5 {1}" -f (Get-Item -LiteralPath $activeOut).Length, (Get-FileHash -LiteralPath $activeOut -Algorithm MD5).Hash)
        }

        if (Test-Path -LiteralPath $mcmetaOut) {
            $mcText = [System.IO.File]::ReadAllText($mcmetaOut)
            if ($mcText -notmatch ('"frametime"\s*:\s*' + $FrameTime)) {
                $errors.Add("mcmeta does not declare frametime $FrameTime")
            }
            if ($mcText -match '"frames"') {
                $errors.Add("mcmeta declares a frame order; GregTech's is the identity order and was meant to be dropped")
            }
            Write-Host ("   mcmeta : {0} B" -f (Get-Item -LiteralPath $mcmetaOut).Length)
        }

        $modelRead = [System.IO.File]::ReadAllText($blockModelPath)
        if (-not $modelRead.Contains($CasingTo)) { $errors.Add("controller model does not declare casing $CasingKey") }
        if ($modelRead.Contains($CasingFrom)) { $errors.Add('controller model still declares the heatproof casing') }
        foreach ($key in @('"front"', '"front_active"', '"output"', '"item_auto"', '"fluid_auto"', '"loader": "modern_industrialization:machine"')) {
            if (-not $modelRead.Contains($key)) { $errors.Add("controller model lost $key") }
        }
        if (-not $modelRead.Contains("smfcore:block/machines/$Id/overlay_front")) {
            $errors.Add('controller model no longer points at the ported front face')
        }
        Write-Host ("   model  : {0} B  casing {1}" -f (Get-Item -LiteralPath $blockModelPath).Length, $CasingKey)

        if (Test-Path -LiteralPath $casingModelPath) {
            $casingRead = [System.IO.File]::ReadAllText($casingModelPath)
            if (-not $casingRead.Contains('"modern_industrialization:use_block_model"')) {
                $errors.Add('casing model does not use the use_block_model loader')
            }
            if (-not $casingRead.Contains('"block": "' + $CasingKey + '"')) {
                $errors.Add("casing model does not declare block $CasingKey")
            }
            if ($casingRead -match 'gtceu:') {
                $errors.Add('casing model samples a gtceu: texture -- GregTech would replace the model with its own CTM and MI would lose the front direction')
            }
            Write-Host ("   casing : {0} B  use_block_model -> {1}" -f (Get-Item -LiteralPath $casingModelPath).Length, $CasingKey)
        }

        # Read-only guard on the block whose model the casing defers to: if that ever stops being
        # the connected sheet, the machine body silently loses its CTM.
        $blockModelJson = Join-Path $ModRoot "assets/smfcore/models/block/$CasingPath.json"
        $blockStateJson = Join-Path $ModRoot "assets/smfcore/blockstates/$CasingPath.json"
        foreach ($needed in @($blockModelJson, $blockStateJson, (Join-Path $ModRoot "assets/smfcore/textures/block/$CasingPath.png"), (Join-Path $ModRoot "assets/smfcore/textures/block/${CasingPath}_ctm.png"))) {
            if (-not (Test-Path -LiteralPath $needed)) { $errors.Add("casing dependency missing: $needed") }
        }
        if (Test-Path -LiteralPath $blockModelJson) {
            $bmRead = [System.IO.File]::ReadAllText($blockModelJson)
            if (-not $bmRead.Contains('"smfcore:gt_ctm"')) {
                $errors.Add("$CasingPath block model is not a smfcore:gt_ctm sheet, so use_block_model would give the machine a flat body")
            }
            if (-not $bmRead.Contains("smfcore:block/${CasingPath}_ctm")) {
                $errors.Add("$CasingPath block model does not reference its CTM sheet")
            }
        }
    }
} finally {
    $bmpPlate.Dispose()
    $bmpIdleGlow.Dispose()
    $bmpActive.Dispose()
    $bmpActiveGlow.Dispose()
}

Write-Host ''
if ($WhatIf) { Write-Host 'WHATIF DONE (nothing written)'; exit 0 }

if ($errors.Count -gt 0) {
    foreach ($e in $errors) { Write-Host "x $e" }
    Write-Host 'FRITTING FACE FAILED'
    exit 1
}
Write-Host "FRITTING FACE DONE: $Id now wears GregTech's alloy blast smelter face on $CasingKey"
exit 0
