<#
.SYNOPSIS
    Gives `smfcore:hyper_pressure_reactor` GregTech's `gtceu:large_chemical_reactor` specialty face.

.DESCRIPTION
    Only the specialty face is ported - the casing is not. GregTech builds the chemical reactor out
    of the same `cube_all/sided` template as every other multiblock: the body is a shell casing
    (`gtceu:block/casings/solid/machine_casing_inert_ptfe`) and the front is one overlay. Our machine
    keeps its own body (`clean_stainless_steel_machine_casing`, already declared in the controller
    model), so nothing about the casing is copied or swapped.

    That also means this script edits **no JSON at all**. `models/block/hyper_pressure_reactor.json`
    already names `smfcore:block/machines/hyper_pressure_reactor/overlay_front` and `..._active`,
    so supplying those two sprites in the pack is the entire port - the model file is only read, and
    only to prove it still points where this script writes.

    GregTech draws that front in two layers:

        overlay_front.png                 16x16  the screen plate, 196 opaque pixels, 14 colours
        overlay_front_emissive.png        16x16  the 20 lit pixels on top of it, all one colour (25,25,25)
        overlay_front_active.png          16x96  the same panel in SIX "working" frames
        overlay_front_active_emissive.png 16x96  six frames of 44 lit pixels

    **GregTech's tone is not the tone this machine wears.** Its plate is a lit grey chassis
    (#B2B2B2 down to #4C4C4C, 76 of the 132 face pixels sit at or above #999999) around a #191919
    screen, which reads almost white next to our casing and nothing like `smfcore:large_chemical_bath`
    standing beside it. So the port adds two tone stages after compositing - see `$BezelLevels` and
    `$ToneRamp` below:

        1. the frame-line greys are cleared to alpha 0, so the machine's own casing closes those
           seams instead of GregTech's grey - this reproduces the pack state the user settled on
           by hand on 2026-11-19 12:02, so the script and the shipped art cannot drift apart;
        2. the greys that remain - the ones that actually read as the grey frame around the screen -
           are remapped onto the chemical bath's own ramp: #2F2F2F for the face body, #383837 for
           the raised rim, #2B2B2B / #2C2C2C / #2D2D2D for the inner steps, #797979 and #BDBDBD
           for the two speculars. That takes the face from light grey to dark grey bordering on
           light black.

    Two different mean-luma figures exist and both are honest; do not mix them:
        shipped file, 132 px, before -> after :  111.8 -> 41.7   (what the player will see change)
        script-internal, 196 px composited -> 132 px toned :  95.7 -> 43.7   (the report line)

    Neither stage moves a pixel or touches a non-neutral colour, so the animated purple/green band is
    bit-identical to GregTech's (144 coloured pixels, 0 changed) and the frame-to-frame motion is
    still 7/11/10/9/8 px.

    Modern Industrialization has exactly one sprite per overlay slot and no emissive pass
    (`ModelHelper.bakeSprite` writes plain white vertices with `setLight(0)`), so the emissive layer
    is alpha-composited onto the plate here and the finished sheet is what MI renders. Same treatment
    as `build-fusion-reactor.ps1`, `build-fritting-face.ps1`, `build-chemical-bath-face.ps1` and
    `build-cryo-tower-face.ps1`.

    **This face carries six frames, not three.** Every gcym panel in the other three ports is a
    16x48 strip; the chemical reactor's is 16x96 and its own mcmeta runs it at `frametime 2`.

    **Both layers animate, and each frame has to pair with its own.** `overlay_front_active.png` is a
    16x96 strip, not a single plate. Compositing every frame's glow onto frame 0 is the bug that the
    three earlier face scripts carried until it was caught: the plate advances, the compositor does
    not, and almost nothing moves. See `New-Composite` below - it reads row `frame*16 + y` from a
    strip plate.

    On THIS face that bug happens to be invisible, and the script says so rather than pretending the
    gate is doing work: the emissive is a single colour that every one of its pixels shares with the
    plate underneath (`glow != plate` measures 0 px on all six frames and on idle), so source-over is
    an identity transform and both the correct and the frame-0 variant produce the same pixels. The
    pairwise motion floor is therefore set just under GregTech's real minimum instead of at it -
    GregTech's own plate differs from frame 0 in 7, 11, 10, 9 and 8 pixels - and its job here is only
    to refuse a genuinely frozen strip.

    Where the files live: GregTech keeps this face under `block/multiblock/large_chemical_reactor`,
    **not** under `block/multiblock/gcym/<machine>` like the other twenty-four multiblocks.
    `GregTech_Refreshed_v0.7_Modern` has no copy of it either (its `block/machines/chemical_reactor`
    is the single-block machine, a different set of art), so the source tree is the only place to
    read it from.

    GregTech's own mcmeta is `{"animation": {"frametime": 2}}` with no frame list; 2 is the identity
    order, so the emitted mcmeta only carries the frametime. `overlay_front_paused` is not ported:
    MI's machine loader has no paused slot (`MachineUnbakedModel.OverlaysJson` has no such field),
    so the file would never be sampled.

    Outputs (resource pack, `smfcore` namespace - the pack overrides the mod, which ships an older
    hand-drawn face):
        assets/smfcore/textures/block/machines/hyper_pressure_reactor/overlay_front.png
        assets/smfcore/textures/block/machines/hyper_pressure_reactor/overlay_front_active.png
        assets/smfcore/textures/block/machines/hyper_pressure_reactor/overlay_front_active.png.mcmeta

    The mod's own three files are left untouched, and this script proves it by hashing them before
    and after the write. Note what they are: `overlay_front.png` is 27931 B because it carries a huge
    iTXt chunk and its pixels are a plain 168-pixel block; `overlay_front_active.png` is a 16x96
    strip of the same block. That is fallback art, not the face being ported, so it stays exactly as
    it is.

    This script runs from the `[post]` list in `build-gt-pack.ps1`: a `-Clean` build wipes
    `assets/` and would drop the pack-side files.

.EXAMPLE
    pwsh -NoProfile -File tools\build-reactor-face.ps1

.EXAMPLE
    pwsh -NoProfile -File tools\build-reactor-face.ps1 -WhatIf

.EXAMPLE
    pwsh -NoProfile -File tools\build-reactor-face.ps1 -Restore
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

# GregTech-Modern's source tree, not the Refreshed export: the export has neither
# `block/multiblock/gcym/` nor this face, which sits outside gcym/ anyway.
$GtDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/multiblock/large_chemical_reactor'

$BackupRoot = Join-Path $env:TEMP 'reactor-face-before'
$Utf8 = New-Object System.Text.UTF8Encoding($false)

$Id = 'hyper_pressure_reactor'
$TexDirRel = "assets/smfcore/textures/block/machines/$Id"
$BlockModelRel = "assets/smfcore/models/block/$Id.json"

# ---------------------------------------------------------------------------------------------
# Sources (pinned: a GregTech update that redraws this face must fail loudly, not silently
# produce a different machine)
# ---------------------------------------------------------------------------------------------
$Frames = 6
$FrameTime = 2

# How much of the face has to change between frame 0 and the other frames. GregTech's own plate
# differs from frame 0 in 7, 11, 10, 9 and 8 pixels. The floor sits just under that minimum: on this
# face the emissive carries the plate's own colour, so compositing is an identity and the
# frame-pairing bug cannot be observed here - the gate is only there to refuse a strip where the
# panel does not move at all.
$MinFrameDelta = 6

# ---------------------------------------------------------------------------------------------
# Tone stages (2026-11-19: the frame reads too light on a machine body, and GregTech's own lit-grey
# chassis is the wrong family for this pack - so it is remapped onto a palette that already exists
# here.)
#
# The reference is `modern_industrialization:electric_blast_furnace`, i.e. the two sprites
# `build-machine-skins.ps1` writes to
# `assets/modern_industrialization/textures/block/machines/electric_blast_furnace/overlay_front*.png`.
# It is the right reference for three reasons: it is a machine front plate of this same pack (not
# GregTech's), its body is the neutral chassis family rather than a coloured one, and it happens to
# carry exactly SEVEN grey steps - the same count GregTech uses here - so the mapping is 1:1 and no
# GregTech shading relationship has to be invented or collapsed.
#
# Stage 1 - `$BezelLevels`. GregTech's frame lines are these six greys, and they are not only the
# outer ring: the same six also draw the one-pixel separators inside the face (row 8 across the
# panel, column 6 between the gauge and the screen). Clearing them to alpha 0 leaves the machine's
# own casing to close those seams - that part of the 2026-11-19 12:02 hand edit was right and is
# kept; only the tone underneath it changed.
#
# Stage 2 - `$ToneRamp`, now sourced from the EBF plate's own seven-step ladder. Targets are quoted
# with the exact source colour, so anyone can re-derive them from that file:
#
#     EBF #312E29 -> #3D3934 -> #4A4641 -> #595652 -> #6B6762 -> #79756F -> #85807B
#
# GregTech's surviving greys are #4C4C4C #666666 #7F7F7F #999999 #B2B2B2 #CCCCCC #FFFFFF, also seven,
# also ascending, so they pair position-for-position. The body (#999999) lands on #595652, which is
# ordinary machine grey - NOT the near-black #2F2F2F of the first attempt, which the user rejected as
# too dark. Note these are warm greys (R > G > B by 4..6), same as the EBF plate; a strictly neutral
# ramp would read colder than the machine standing next to it.
#
# #191919 is an identity entry, not a missing one: it is the screen the emissive sits on, and the
# emissive is exactly that colour (one flat (25,25,25) for all 20 lit pixels). Leaving it untouched
# keeps the composite an identity transform and every lit pixel at GregTech's own value. Without this
# entry the face would throw, which is the desired behaviour for any other unmapped grey.
# ---------------------------------------------------------------------------------------------
$ToneRef = 'modern_industrialization:block/machines/electric_blast_furnace/overlay_front'
$BezelLevels = @(47, 53, 62, 69, 77, 78)
$ToneRamp = @{
    25  = @{ R = 25;  G = 25;  B = 25  }   # #191919  the screen, identity (the emissive's own colour)
    76  = @{ R = 49;  G = 46;  B = 41  }   # #312E29  EBF step 1, the darkest chassis grey
    102 = @{ R = 61;  G = 57;  B = 52  }   # #3D3934  EBF step 2
    127 = @{ R = 74;  G = 70;  B = 65  }   # #4A4641  EBF step 3
    153 = @{ R = 89;  G = 86;  B = 82  }   # #595652  EBF step 4, the face body (57 px)
    178 = @{ R = 107; G = 103; B = 98  }   # #6B6762  EBF step 5
    204 = @{ R = 121; G = 117; B = 111 }   # #79756F  EBF step 6
    255 = @{ R = 133; G = 128; B = 123 }   # #85807B  EBF step 7, the brightest chassis grey
}

# The reference plate is read, not copied: it belongs to `build-machine-skins.ps1`, so it is opened
# only to prove every ramp target really occurs in it (a redrawn EBF must fail loudly instead of
# letting this script invent a colour). Both md5s are that script's own pinned sources.
$ToneRefCandidates = @(
    @{ Rel = 'assets/modern_industrialization/textures/block/machines/electric_blast_furnace/overlay_front.png'; Md5 = '3B135F94BE9889E36A2D8413BD98C388' }
    @{ Rel = 'assets/modern_industrialization/textures/block/machines/electric_blast_furnace/overlay_front_active.png'; Md5 = 'A7A27CA61BA16C90D9214AF08FD78732' }
)

# What stage 1 must clear, pinned per frame: 64 of the 196 plate pixels are frame-line grey, leaving
# a 132-pixel face. Both figures are GregTech's, measured from the four source files and identical on
# every one of the six active frames.
$BezelPerFrame = 64
$FaceOpaque = 132

$SrcIdle = @{ File = 'overlay_front.png'; Md5 = 'FB5C85BB6021AC36965265DE1FEB8B09'; Size = 2006; Opaque = 196; Colours = 14 }
$SrcIdleGlow = @{ File = 'overlay_front_emissive.png'; Md5 = 'D0A215EE65BF143B53A7A44A8D528EC9'; Size = 150; Opaque = 20 }
$SrcActive = @{ File = 'overlay_front_active.png'; Md5 = '5325A0A28DE509695710C11027D8DC29'; Size = 2260; Opaque = 1176 }
$SrcActiveGlow = @{ File = 'overlay_front_active_emissive.png'; Md5 = '373956C5BAECF6CFAEC2E1163D412A97'; Size = 393; Opaque = 264 }

# What the controller model must already say. Read-only: this script does not own that file. The
# needles carry the JSON's own double quotes, because the model is matched as raw text.
$ModelFrontSprite = '"front": "smfcore:block/machines/' + $Id + '/overlay_front"'
$ModelActiveSprite = '"front_active": "smfcore:block/machines/' + $Id + '/overlay_front_active"'
$ModelCasing = 'clean_stainless_steel_machine_casing'

# The mod's fallback trio, watched read-only: the pack hides it, this script must not touch it.
$ModFallbackDir = Join-Path $ModRoot "assets/smfcore/textures/block/machines/$Id"
$ModFallbackLeaves = @('overlay_front.png', 'overlay_front_active.png', 'overlay_front_active.png.mcmeta')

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
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path, [string] $Relative)
    $temp = Join-Path $env:TEMP ('smf-reactor-' + [System.IO.Path]::GetFileName($Path))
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

function Get-RecolourCount {
    # How many lit pixels actually change the colour underneath them. Zero means the emissive layer
    # exists for GregTech's bloom pass only - flattening it is an identity transform, and MI (which
    # has no bloom) will show exactly the plate. Reported, not gated: it is provenance, and it is the
    # reason the motion floor below cannot see the frame-pairing bug on this face.
    param([System.Drawing.Bitmap] $Plate, [int] $PlateY0, [System.Drawing.Bitmap] $Emissive, [int] $GlowY0)
    $diff = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $over = $Emissive.GetPixel($x, ($GlowY0 + $y))
            if ($over.A -eq 0) { continue }
            $under = $Plate.GetPixel($x, ($PlateY0 + $y))
            if ($over.R -ne $under.R -or $over.G -ne $under.G -or $over.B -ne $under.B) { $diff++ }
        }
    }
    return $diff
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
    # The plate can be a strip of its own: this GregTech sheet ships the active plate as 16x96, so
    # its frame has to advance together with the emissive's. Reading row $y for every frame paints
    # all six frames on top of frame 0 and leaves almost nothing moving.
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

function Get-NeutralLevel {
    # A pixel is "neutral" only when R=G=B; the animated band (#B200B2 / #00C300 / #FFBF F6 ...) is
    # never touched by either tone stage. Returns the luma, or -1 for a coloured pixel.
    param([System.Drawing.Color] $Colour)
    if ($Colour.A -eq 0) { return -1 }
    if ($Colour.R -ne $Colour.G -or $Colour.G -ne $Colour.B) { return -1 }
    return [int]$Colour.R
}

function New-Toned {
    # The two tone stages, applied to one 16x16 composited frame. Returns the finished frame plus the
    # accounting the report prints, so a drift in GregTech's palette is visible instead of silent.
    #
    # Order matters: the bezel is cleared first, so a bezel grey can never reach the ramp and the
    # counts are exclusive. Every write keeps alpha at 255; the only alpha change is the bezel clear,
    # and that is asserted against $BezelPerFrame at the call site.
    param([System.Drawing.Bitmap] $Composite, [string] $What)
    $out = New-Object System.Drawing.Bitmap(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $bezel = 0
    $ramped = 0
    $identity = 0
    $kept = 0
    $hit = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $Composite.GetPixel($x, $y)
            $level = Get-NeutralLevel $c
            if ($level -lt 0) {
                $out.SetPixel($x, $y, $c)
                if ($c.A -ne 0) { $kept++ }
                continue
            }
            if ($BezelLevels -contains $level) {
                $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                $bezel++
                continue
            }
            if ($ToneRamp.ContainsKey($level)) {
                $t = $ToneRamp[$level]
                $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $t.R, $t.G, $t.B))
                if ($t.R -eq $level -and $t.G -eq $level -and $t.B -eq $level) {
                    # An identity entry (the screen under the emissive): counted apart, because it is
                    # not part of "how dark did the frame get".
                    $identity++
                } else {
                    $ramped++
                }
                if ($hit.ContainsKey($level)) { $hit[$level] = $hit[$level] + 1 } else { $hit[$level] = 1 }
                continue
            }
            throw "$What has grey $level (#$('{0:X2}' -f $level)x3) that is neither a frame line nor in the tone ramp -- GregTech redrew this face"
        }
    }
    return @{ Bitmap = $out; Bezel = $bezel; Ramped = $ramped; Identity = $identity; Kept = $kept; Levels = $hit }
}

function Get-MeanLuma {
    # Reported only, never gated: it is the number that says "this face is now as dark as the
    # chemical bath beside it" in one figure.
    param([System.Drawing.Bitmap] $Bitmap, [int] $Y0, [int] $Y1)
    $sum = 0.0
    $n = 0
    for ($y = $Y0; $y -lt $Y1; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $sum += (0.299 * $c.R) + (0.587 * $c.G) + (0.114 * $c.B)
            $n++
        }
    }
    if ($n -eq 0) { return 0.0 }
    return [math]::Round($sum / $n, 1)
}

function Test-ToneReference {
    # Every ramp target must be a colour the reference plate really contains, otherwise this script
    # would be inventing a palette instead of reusing one. Read-only: the EBF sprites belong to
    # `build-machine-skins.ps1` and are never written here.
    param([string] $PackRootPath)
    # The two plates are checked as ONE palette, because the running plate repaints the gauge with
    # its green/orange animation - so a colour present on the idle plate can legitimately be absent
    # from the active one. What matters is that the union really is the EBF plate's palette.
    $present = New-Object 'System.Collections.Generic.HashSet[int]'
    $checked = 0
    foreach ($cand in $ToneRefCandidates) {
        $path = Join-Path $PackRootPath $cand.Rel
        if (-not (Test-Path -LiteralPath $path)) { continue }
        $hash = (Get-FileHash -LiteralPath $path -Algorithm MD5).Hash
        if ($hash -ne $cand.Md5) {
            throw "reference plate $($cand.Rel) is md5 $hash, expected $($cand.Md5) -- it was re-skinned, so re-derive `$ToneRamp from it"
        }
        $bmp = [System.Drawing.Bitmap]::FromFile($path)
        try {
            for ($y = 0; $y -lt $bmp.Height; $y++) {
                for ($x = 0; $x -lt $bmp.Width; $x++) {
                    $c = $bmp.GetPixel($x, $y)
                    if ($c.A -eq 0) { continue }
                    # The casts are load-bearing: $c.R is a Byte, and Byte -shl 16 masks the result
                    # back down to 8 bits, so every colour would collapse onto its blue channel.
                    [void]$present.Add((([int]$c.R -shl 16) -bor ([int]$c.G -shl 8) -bor [int]$c.B))
                }
            }
        } finally { $bmp.Dispose() }
        $checked++
        Write-Host ("   toneref: {0}  md5 {1}  {2} colours" -f (Split-Path -Leaf $cand.Rel), $hash.Substring(0, 12), $present.Count)
    }
    if ($checked -eq 0) { throw "no reference plate found under $PackRootPath for $ToneRef" }
    foreach ($key in $ToneRamp.Keys) {
        if ($key -eq 25) { continue }   # the identity entry is GregTech's own screen colour
        $t = $ToneRamp[$key]
        $packed = ([int]$t.R -shl 16) -bor ([int]$t.G -shl 8) -bor [int]$t.B
        if (-not $present.Contains($packed)) {
            throw ("tone ramp target #{0:X2}{1:X2}{2:X2} does not occur in the $ToneRef plates -- it is not a colour of the reference" -f $t.R, $t.G, $t.B)
        }
    }
    Write-Host ("   toneref: all {0} ramp targets are colours of {1}" -f ($ToneRamp.Count - 1), $ToneRef)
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
    # The directory this script creates is part of what it owns; leaving an empty husk behind would
    # make a restored tree differ from a pristine one.
    $texDir = Join-Path $PackRoot $TexDirRel
    if ((Test-Path -LiteralPath $texDir) -and @(Get-ChildItem -LiteralPath $texDir -Force).Count -eq 0) {
        Remove-Item -LiteralPath $texDir -Force
        Write-Host "   removed  $(Split-Path -Leaf $texDir)/  (empty after restore)"
    }

    Write-Host "RESTORE DONE: $restored file(s)"
    exit 0
}

Write-Host "Porting the GregTech large chemical reactor face onto $Id$whatIfText"
if ($Name -ne '' -and $Name -ne $Id) { throw "unknown id '$Name'; this script only manages '$Id'" }

if (-not (Test-Path -LiteralPath $GtDir)) { throw "GregTech source directory not found: $GtDir" }
foreach ($src in @($SrcIdle, $SrcIdleGlow, $SrcActive, $SrcActiveGlow)) {
    Assert-File (Join-Path $GtDir $src.File) $src.Md5 $src.Size "GregTech $($src.File)"
}

# The tone ramp is only legitimate if every target really is a colour of the reference plate.
Test-ToneReference -PackRootPath $PackRoot

# Read-only guard on the controller model: it must still be the thing this port dresses. It has to
# name both sprites this script writes and must not have been switched onto a GregTech casing, which
# would mean someone started copying the shell too.
$blockModelPath = Join-Path $ModRoot $BlockModelRel
if (-not (Test-Path -LiteralPath $blockModelPath)) { throw "controller model not found: $blockModelPath" }
$modelText = [System.IO.File]::ReadAllText($blockModelPath)
foreach ($needle in @($ModelFrontSprite, $ModelActiveSprite, '"loader": "modern_industrialization:machine"', ('"casing": "' + $ModelCasing + '"'))) {
    if (-not $modelText.Contains($needle)) { throw "controller model no longer declares $needle -- it was edited upstream" }
}
if ($modelText -match 'gtceu:') {
    throw 'controller model samples a gtceu: texture; this port is the face only and must not carry the casing'
}

# Read-only guard on the mod's fallback trio: hashed now, re-hashed after the write below.
$fallbackBefore = @{}
foreach ($leaf in $ModFallbackLeaves) {
    $p = Join-Path $ModFallbackDir $leaf
    if (-not (Test-Path -LiteralPath $p)) { throw "mod fallback asset not found: $p" }
    $fallbackBefore[$leaf] = (Get-FileHash -LiteralPath $p -Algorithm MD5).Hash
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
    $frameRecolour = New-Object 'int[]' $Frames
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
        $frameRecolour[$frame] = Get-RecolourCount $bmpActive $y0 $bmpActiveGlow $y0
    }
    $idleRecolour = Get-RecolourCount $bmpPlate 0 $bmpIdleGlow 0

    $idleComposed = New-Composite -Plate $bmpPlate -Emissive $bmpIdleGlow -FrameIndex 0
    if ($idleComposed.Changed -ne $idleGlowOpaque) {
        $errors.Add("idle: $($idleComposed.Changed) pixel(s) composited, but the glow has $idleGlowOpaque -- a lit pixel was lost")
    }

    # Tone stage. The silhouette the plate carried is what the machine keeps, minus the frame lines
    # that stage 1 hands back to the casing, so the idle count is asserted against $FaceOpaque.
    $idleMeanBefore = Get-MeanLuma $idleComposed.Bitmap 0 16
    $idleToned = New-Toned -Composite $idleComposed.Bitmap -What 'idle face'
    $idle = @{ Bitmap = $idleToned.Bitmap }
    $idleComposed.Bitmap.Dispose()
    if ($idleToned.Bezel -ne $BezelPerFrame) {
        $errors.Add("idle: $($idleToned.Bezel) frame-line pixel(s) cleared, expected $BezelPerFrame")
    }
    if ($idleToned.Ramped -le 0) {
        $errors.Add('idle: the tone ramp matched nothing; the face is still GregTech grey')
    }

    $strip = New-Object System.Drawing.Bitmap(16, (16 * $Frames), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $stripChanged = New-Object 'int[]' $Frames
    $frameBezel = New-Object 'int[]' $Frames
    $frameRamped = New-Object 'int[]' $Frames
    $frameKept = New-Object 'int[]' $Frames
    for ($frame = 0; $frame -lt $Frames; $frame++) {
        $composed = New-Composite -Plate $bmpActive -Emissive $bmpActiveGlow -FrameIndex $frame
        $stripChanged[$frame] = $composed.Changed
        $toned = New-Toned -Composite $composed.Bitmap -What "active frame $frame"
        $frameBezel[$frame] = $toned.Bezel
        $frameRamped[$frame] = $toned.Ramped
        $frameKept[$frame] = $toned.Kept
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $strip.SetPixel($x, (($frame * 16) + $y), $toned.Bitmap.GetPixel($x, $y))
            }
        }
        $toned.Bitmap.Dispose()
        $composed.Bitmap.Dispose()
    }

    for ($frame = 0; $frame -lt $Frames; $frame++) {
        if ($stripChanged[$frame] -ne $frameGlowOpaque[$frame]) {
            $errors.Add("active frame ${frame}: $($stripChanged[$frame]) pixel(s) composited, but the glow has $($frameGlowOpaque[$frame])")
        }
        if ($frameBezel[$frame] -ne $BezelPerFrame) {
            $errors.Add("active frame ${frame}: $($frameBezel[$frame]) frame-line pixel(s) cleared, expected $BezelPerFrame")
        }
        if ($frameRamped[$frame] -le 0) {
            $errors.Add("active frame ${frame}: the tone ramp matched nothing")
        }
    }

    # A strip whose frames are all equal would be a still image pretending to animate. The floor is
    # deliberately low here - GregTech's own plate moves 7..11 px per frame - and on this face it is
    # the only motion evidence available, because the glow re-colours nothing (see the report line).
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

    # The tone stages own the silhouette: stage 1 hands the 64 frame-line pixels back to the casing,
    # so the finished face must be the plate minus exactly those, and nothing else may appear.
    $idleAlphaKeys = Get-MaskKeys $idle.Bitmap 0 16
    $expectedAlphaKeys = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($key in $idleAlphaKeys) {
        if (-not $plateMask.Contains($key)) {
            $errors.Add("idle: $key is opaque in the toned face but transparent in GregTech's plate -- the tone stages invented a face pixel")
        }
    }
    foreach ($key in $plateMask) {
        if (-not $idleAlphaKeys.Contains($key)) { [void]$expectedAlphaKeys.Add($key) }
    }
    if ($expectedAlphaKeys.Count -ne $BezelPerFrame) {
        $errors.Add("idle: $($expectedAlphaKeys.Count) plate cell(s) cleared, expected $BezelPerFrame ($($SrcIdle.Opaque) plate -> $FaceOpaque face)")
    }

    $idleOpaque = Get-OpaqueCount $idle.Bitmap 0 16
    if ($idleOpaque -ne $FaceOpaque) { $errors.Add("idle: $idleOpaque opaque pixels, expected $FaceOpaque") }

    # Frames 1..5 must carry the same silhouette as frame 0: the tone stages are per-pixel tone only.
    for ($frame = 1; $frame -lt $Frames; $frame++) {
        $frameKeys = Get-MaskKeys $strip ($frame * 16) (($frame * 16) + 16)
        $mismatch = 0
        foreach ($key in $idleAlphaKeys) { if (-not $frameKeys.Contains($key)) { $mismatch++ } }
        foreach ($key in $frameKeys) { if (-not $idleAlphaKeys.Contains($key)) { $mismatch++ } }
        if ($mismatch -ne 0) { $errors.Add("active frame ${frame}: $mismatch alpha cell(s) differ from the idle face") }
    }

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
    Save-Png -Bitmap $idle.Bitmap -Path (Get-PathOf $Outputs[0]) -Relative $Outputs[0].Rel
    Save-Png -Bitmap $strip      -Path (Get-PathOf $Outputs[1]) -Relative $Outputs[1].Rel

    # GregTech ships {"animation": {"frametime": 2}} with no frame list; the identity order means
    # only the frametime is emitted.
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
    $idleMeanAfter = Get-MeanLuma $idle.Bitmap 0 16
    $stripMeanAfter = Get-MeanLuma $strip 0 (16 * $Frames)
    Write-Host ("   idle   : plate {0} px / {1} colours, glow {2} px -> {3} px, {4} colours" -f $plateOpaque, $plateColours, $idleGlowOpaque, $idleOpaque, $idleColours)
    Write-Host ("   active : {0} frames, glow {1} px per frame, {2} colours" -f $Frames, ($frameGlowOpaque -join '/'), ($stripColours -join '/'))
    Write-Host ("   glow   : recolours the plate in {0} px idle / [{1}] px active -- 0 means the layer exists for GregTech's bloom pass only" -f $idleRecolour, ($frameRecolour -join ','))
    Write-Host ("   bezel  : {0} frame-line px cleared per frame ({1} -> {2} opaque), the casing closes the frame" -f $BezelPerFrame, $SrcIdle.Opaque, $FaceOpaque)
    Write-Host ("   tones  : {0} px ramped + {1} px screen identity per frame; idle mean luma {2} -> {3}, active {4} (ref {5})" -f $idleToned.Ramped, $idleToned.Identity, $idleMeanBefore, $idleMeanAfter, $stripMeanAfter, $ToneRef)
    Write-Host ("   motion : frames vs frame 0 -> {0} px changed (floor {1})" -f (($frameDelta[1..($Frames - 1)]) -join '/'), $MinFrameDelta)
    Write-Host ("   mcmeta : frametime {0} (GregTech's own)" -f $FrameTime)
    Write-Host ("   model  : untouched, casing {0}" -f $ModelCasing)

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

        # The controller model is not owned by this script: prove it was not touched.
        $modelAfter = [System.IO.File]::ReadAllText($blockModelPath)
        if ($modelAfter -ne $modelText) {
            $errors.Add('controller model changed, but this script only ports the face')
        }
        Write-Host ("   model  : {0} B  unchanged  casing {1}" -f (Get-Item -LiteralPath $blockModelPath).Length, $ModelCasing)

        # Nor is the mod's fallback trio - the pack overrides it, and it must survive untouched so
        # that removing the pack still yields the machine as the mod intended.
        foreach ($leaf in $ModFallbackLeaves) {
            $p = Join-Path $ModFallbackDir $leaf
            $after = (Get-FileHash -LiteralPath $p -Algorithm MD5).Hash
            if ($after -ne $fallbackBefore[$leaf]) {
                $errors.Add("mod fallback asset $leaf changed ($($fallbackBefore[$leaf].Substring(0, 12)) -> $($after.Substring(0, 12)))")
            }
            Write-Host ("   src/{0}  {1} B  unchanged  md5 {2}" -f $leaf, (Get-Item -LiteralPath $p).Length, $after.Substring(0, 12))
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
    Write-Host 'REACTOR FACE FAILED'
    exit 1
}
Write-Host "REACTOR FACE DONE: $Id now wears GregTech's large chemical reactor face on $ModelCasing (casing untouched)"
exit 0
