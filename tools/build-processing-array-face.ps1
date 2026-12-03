<#
.SYNOPSIS
    Gives `extended_industrialization:processing_array` GregTech's `gtceu:assembly_line` specialty face.

.DESCRIPTION
    Only the specialty face is ported - the casing is not. GregTech builds the assembly line out of
    `cube_all/sided` with `machine_casing_solid_steel` as the body; our machine keeps the casing EI
    already declares (`clean_stainless_steel_machine_casing`), so nothing about the shell is copied
    or swapped.

    This script writes **no JSON at all**, not even a pack-side model override. EI ships its own
    controller model inside its jar (`assets/extended_industrialization/models/block/processing_array.json`,
    528 B):

        "casing": "clean_stainless_steel_machine_casing",
        "default_overlays": {
          "front":        "extended_industrialization:block/machines/processing_array/overlay_front",
          "front_active": "extended_industrialization:block/machines/processing_array/overlay_front_active",
          ... fluid_auto / item_auto / output from modern_industrialization
        },
        "loader": "modern_industrialization:machine"

    so the two sprite paths this script writes are already the ones that model samples - supplying
    the pixels in the pack is the entire port. Unlike the smfcore face ports, the model lives in a
    jar rather than on disk, so the read-only guard below opens that jar and checks the two sprite
    ids are still declared there.

    GregTech draws that front in two layers:

        overlay_front.png                 16x16  the screen plate, 134 opaque pixels, 52 colours
        overlay_front_emissive.png        16x16  the 18 lit pixels on top of it (red status lamps,
                                                  two amber segments, three grey marks)
        overlay_front_active.png          16x48  the same panel in three "working" frames
        overlay_front_active_emissive.png 16x48  three frames of 23 lit pixels (the green charge
                                                  bar plus the moving dot on the bottom edge)

    Modern Industrialization has exactly one sprite per overlay slot and no emissive pass
    (`ModelHelper.bakeSprite` writes plain white vertices with `setLight(0)`), so the emissive layer
    is alpha-composited onto the plate here and the finished sheet is what MI renders. Same treatment
    as `build-fusion-reactor.ps1`, `build-fritting-face.ps1`, `build-chemical-bath-face.ps1` and
    `build-cryo-tower-face.ps1`.

    **Both layers animate, and each frame has to pair with its own.** `overlay_front_active.png` is a
    16x48 strip, not a single plate: frame 1 and frame 2 of the panel differ from frame 0 in 27 and
    31 pixels (the bottom status bar and one window cell). Compositing every frame's glow onto frame
    0 would leave five pixels moving and still look like an animation in a screenshot, which is
    exactly the bug the pairwise motion floor below exists to catch.

    GregTech's `assembly_line` directory is not under `block/multiblock/gcym/` - it is a direct child
    of `block/multiblock/` - but its six source files are byte-identical to the panel all 24 gcym
    multiblocks share (`5BA676BE...`, `74613D1A...`, `457B96DB...`, `B4F324B0...`). The output of
    this script is therefore byte-identical to the three ports already shipped (fritting furnace,
    large chemical bath, cryogenic fractionation tower): 448 B idle, 666 B active strip, 45 B mcmeta.
    It is still a separate script because it owns different files.

    Note what this one port is **not**: the hyper pressure reactor wears GregTech's large chemical
    reactor face, which is a 16x96 six frame strip at frametime 2. Do not copy that frame count or
    frametime here.

    GregTech's own mcmeta runs this strip at frametime 16 over frames [0,1,2]; 2 is the identity
    order, so the emitted mcmeta only carries the frametime. `overlay_front_paused` is not ported:
    MI's machine loader has no paused slot (`MachineUnbakedModel.OverlaysJson` has no such field),
    so the file would never be sampled.

    Outputs (resource pack, `extended_industrialization` namespace):
        assets/extended_industrialization/textures/block/machines/processing_array/overlay_front.png
        assets/extended_industrialization/textures/block/machines/processing_array/overlay_front_active.png
        assets/extended_industrialization/textures/block/machines/processing_array/overlay_front_active.png.mcmeta

    What is being replaced there is CTMI's repaint of EI's own flat face: two 26 KB PNGs whose pixels
    are a plain 144-cell block and whose size is almost entirely a 26262-byte iTXt chunk. Those files
    arrive with `build-gt-pack.ps1`'s CTMI copy, which is why both sprite paths are listed in that
    script's `$script:KeptFromCtmi` - otherwise every build would copy CTMI's version back over the
    port before this script runs. This script still runs from `[post]`, because a `-Clean` build wipes
    `assets/` and the pack side has to be rebuilt.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-processing-array-face.ps1

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-processing-array-face.ps1 -WhatIf

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-processing-array-face.ps1 -Restore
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
$ModsDir = Join-Path $RepoRoot 'run/mods'

# GregTech-Modern's source tree, not the Refreshed export: the export has no
# `block/multiblock/assembly_line/` directory at all.
$GtDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/multiblock/assembly_line'

$BackupRoot = Join-Path $env:TEMP 'processing-array-face-before'
$Utf8 = New-Object System.Text.UTF8Encoding($false)

$Id = 'processing_array'
$TexDirRel = "assets/extended_industrialization/textures/block/machines/$Id"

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

# What the controller model inside EI's jar must already say. Read-only: this script does not own
# that file and cannot even edit it. The needles carry the JSON's own double quotes, because the
# model is matched as raw text.
$JarModelEntry = "assets/extended_industrialization/models/block/$Id.json"
$ModelFrontSprite = '"front": "extended_industrialization:block/machines/' + $Id + '/overlay_front"'
$ModelActiveSprite = '"front_active": "extended_industrialization:block/machines/' + $Id + '/overlay_front_active"'
$ModelCasing = 'clean_stainless_steel_machine_casing'

# The pack pair this script overwrites, as CTMI ships it (two 26 KB repaints of EI's flat face).
# Guarded so a hand repaint of those files is not clobbered silently; a run of this script itself
# leaves the ported bytes there instead, which the check below accepts.
$PriorSprite = @{
    'overlay_front.png' = @{ Md5 = '6EDA2F8C2621EF74B7E96FAA316C5A1D'; Size = 26658 }
    'overlay_front_active.png' = @{ Md5 = 'E3C55269354202C381D69C67A2673219'; Size = 26674 }
}

# ---------------------------------------------------------------------------------------------
# The files this script owns, and nothing else. The root is kept in the backup path so a restored
# file cannot land in the wrong tree.
# ---------------------------------------------------------------------------------------------
$Outputs = @(
    @{ Root = 'pack'; Rel = "$TexDirRel/overlay_front.png" }
    @{ Root = 'pack'; Rel = "$TexDirRel/overlay_front_active.png" }
    @{ Root = 'pack'; Rel = "$TexDirRel/overlay_front_active.png.mcmeta" }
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

function Get-EiJarPath {
    # EI is a runtime mod here, not a project dependency, so the only authority on how the machine is
    # modelled is the jar the game will actually load.
    $jar = Get-ChildItem -LiteralPath $ModsDir -File -ErrorAction SilentlyContinue |
           Where-Object { $_.Name -match 'extended-industrialization.*\.jar$' } |
           Select-Object -First 1
    if ($null -eq $jar) { throw "no Extended Industrialization jar found in $ModsDir" }
    return $jar.FullName
}

function Read-ZipEntryText {
    param([string] $JarPath, [string] $EntryName)
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [System.IO.Compression.ZipFile]::OpenRead($JarPath)
    try {
        $entry = $zip.GetEntry($EntryName)
        if ($null -eq $entry) { throw "$EntryName is not in $JarPath" }
        $reader = New-Object System.IO.StreamReader($entry.Open())
        try { return $reader.ReadToEnd() } finally { $reader.Dispose() }
    } finally { $zip.Dispose() }
}

$ManifestPath = Join-Path $BackupRoot 'manifest.tsv'

function Initialize-Backup {
    # Snapshot what each owned file looked like BEFORE this script ever touched it, exactly once.
    #
    # Copying on demand is not enough: the pack's mcmeta does not exist on a fresh tree, so a write
    # leaves nothing behind to copy, and the *next* run would then "back up" the version this script
    # had just produced -- turning -Restore into a no-op that silently keeps the new art. The
    # manifest records absence as a fact of its own, and it is written before the first write.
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
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path, [string] $Relative)
    $temp = Join-Path $env:TEMP ('smf-paface-' + [System.IO.Path]::GetFileName($Path))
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
    # all three frames on top of frame 0 and leaves almost nothing moving -- the pairwise gate below
    # is what catches that, and it did.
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
    # The directory this script fills is not created by it (the CTMI copy makes it), but an empty
    # husk would still be a tree the pristine pack does not have.
    $texDir = Join-Path $PackRoot $TexDirRel
    if ((Test-Path -LiteralPath $texDir) -and @(Get-ChildItem -LiteralPath $texDir -Force).Count -eq 0) {
        Remove-Item -LiteralPath $texDir -Force
        Write-Host "   removed  $(Split-Path -Leaf $texDir)/  (empty after restore)"
    }

    Write-Host "RESTORE DONE: $restored file(s)"
    exit 0
}

Write-Host "Porting the GregTech assembly line face onto $Id$whatIfText"
if ($Name -ne '' -and $Name -ne $Id) { throw "unknown id '$Name'; this script only manages '$Id'" }

if (-not (Test-Path -LiteralPath $GtDir)) { throw "GregTech source directory not found: $GtDir" }
foreach ($src in @($SrcIdle, $SrcIdleGlow, $SrcActive, $SrcActiveGlow)) {
    Assert-File (Join-Path $GtDir $src.File) $src.Md5 $src.Size "GregTech $($src.File)"
}

# Read-only guard on the controller model inside EI's jar: it must still be the thing this port
# dresses. It has to name both sprites this script writes and must not have been switched onto a
# GregTech casing, which would mean someone started copying the shell too.
$eiJar = Get-EiJarPath
$modelText = Read-ZipEntryText $eiJar $JarModelEntry
foreach ($needle in @($ModelFrontSprite, $ModelActiveSprite, '"loader": "modern_industrialization:machine"', ('"casing": "' + $ModelCasing + '"'))) {
    if (-not $modelText.Contains($needle)) { throw "EI's $JarModelEntry no longer declares $needle -- the machine changed upstream" }
}
if ($modelText -match 'gtceu:') {
    throw "EI's $JarModelEntry samples a gtceu: texture; this port is the face only and must not carry the casing"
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

    $plateColours = Get-ColourCount $bmpPlate 0 16
    if ($plateColours -ne $SrcIdle.Colours) { throw "GT idle plate has $plateColours colours, expected $($SrcIdle.Colours)" }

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
        $framePlate = Get-OpaqueCount $bmpActive $y0 ($y0 + 16)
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

    # Guard what is being replaced. Both sprites exist in the pack (CTMI's repaints of EI's flat
    # face); accepting either that pinned art or this script's own output keeps the run idempotent
    # while still refusing to clobber a third, unknown image.
    foreach ($leaf in @('overlay_front.png', 'overlay_front_active.png')) {
        $p = Join-Path $PackRoot "$TexDirRel/$leaf"
        if (-not (Test-Path -LiteralPath $p)) { continue }
        $have = (Get-FileHash -LiteralPath $p -Algorithm MD5).Hash
        $pin = $PriorSprite[$leaf]
        # $idle is the hashtable New-Composite returns; $strip is a plain bitmap. Take the bitmap out
        # of the hashtable here rather than reaching through it in the loop.
        $oursBmp = if ($leaf -eq 'overlay_front.png') { $idle.Bitmap } else { $strip }
        $mine = $false
        $readHave = [System.Drawing.Bitmap]::FromFile($p)
        try {
            if ($readHave.Width -eq $oursBmp.Width -and $readHave.Height -eq $oursBmp.Height) {
                $mine = $true
                for ($y = 0; $y -lt $readHave.Height -and $mine; $y++) {
                    for ($x = 0; $x -lt $readHave.Width; $x++) {
                        if ($readHave.GetPixel($x, $y).ToArgb() -ne $oursBmp.GetPixel($x, $y).ToArgb()) { $mine = $false; break }
                    }
                }
            }
        } finally { $readHave.Dispose() }
        if (-not $mine -and $have -ne $pin.Md5) {
            throw "pack $leaf is $((Get-Item -LiteralPath $p).Length) B md5 $($have.Substring(0, 12)), which is neither CTMI's pinned art ($($pin.Md5.Substring(0, 12))) nor this script's own output -- someone repainted it by hand"
        }
    }

    # -----------------------------------------------------------------------------------------
    # Write
    # -----------------------------------------------------------------------------------------
    Write-Host ''
    # Once, before the first byte goes out: record which of the owned files already existed, so
    # -Restore can delete the ones this script created instead of keeping them forever.
    Initialize-Backup
    Save-Png -Bitmap $idle.Bitmap -Path (Get-PathOf $Outputs[0]) -Relative $Outputs[0].Rel
    Save-Png -Bitmap $strip      -Path (Get-PathOf $Outputs[1]) -Relative $Outputs[1].Rel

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

    Write-Host ''
    Write-Host ("   idle   : plate {0} px / {1} colours, glow {2} px -> {3} px, {4} colours" -f $plateOpaque, $plateColours, $idleGlowOpaque, $idleOpaque, $idleColours)
    Write-Host ("   active : {0} frames, glow {1} px per frame, {2} colours" -f $Frames, ($frameGlowOpaque -join '/'), ($stripColours -join '/'))
    Write-Host ("   motion : frames vs frame 0 -> {0} px changed (floor {1})" -f (($frameDelta[1..($Frames - 1)]) -join '/'), $MinFrameDelta)
    Write-Host ("   mcmeta : frametime {0} (GregTech's own)" -f $FrameTime)
    Write-Host ("   model  : {0} in EI's jar, untouched, casing {1}" -f $JarModelEntry, $ModelCasing)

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

        # EI's model lives in a jar this script cannot write: read it again to prove that.
        $modelAfter = Read-ZipEntryText $eiJar $JarModelEntry
        if ($modelAfter -ne $modelText) {
            $errors.Add("EI's $JarModelEntry changed while this script ran")
        }
        Write-Host ("   model  : {0} B in EI's jar  unchanged  casing {1}" -f $modelText.Length, $ModelCasing)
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
    Write-Host 'PROCESSING ARRAY FACE FAILED'
    exit 1
}
Write-Host "PROCESSING ARRAY FACE DONE: $Id now wears GregTech's assembly line face on $ModelCasing (casing untouched)"
exit 0
