# port-smfcore-cobalt.ps1 -- GregTech's cobalt art onto smfcore's own cobalt items and blocks.
#
# Scope: this script owns exactly twelve files under
#   src/main/resources/assets/smfcore/textures/{item,block}
# and nothing else. It never touches the resource pack (run/resourcepacks/...): smfcore's item and
# block art lives in the mod, and the pack only mirrors a handful of block textures, none of them
# cobalt. It also never touches any other smfcore texture -- the twelve names below are an explicit
# list, there is no wildcard anywhere in this file.
#
# Where the source art comes from
# -------------------------------
# .refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu is a flat dump of 9210 PNGs, every one of them
# 128x128 with the *same* circular alpha mask -- they are GregTech's block/item preview renderings
# (an isometric marble), not sprites. Three different things hide in that dump and they need
# different treatment:
#
#   * item art (ingot / dust / nugget / plate / raw ore) is a clean 8x nearest-neighbour upscale of
#     the real 16x16 sprite. Test-Clean8x proves it per pixel, and sampling at (x*8, y*8) recovers
#     the original exactly. Six of the twelve use this path.
#
#   * block art (ore / storage block / raw ore block) is NOT usable from the dump at all: the preview
#     has GregTech's own stone baked in and the block drawn as a sphere. GregTech ships *no* per
#     material block PNG -- those blocks are tint masks composited at runtime. So the four blocks are
#     rebuilt exactly the way GregTech builds them:
#         ore           = vanilla stone  + tint(dull/ore, P) over tint(dull/ore_layer2, S)
#         storage block = tint(dull/block, P) over tint(dull/block_secondary, S)
#         raw ore block = tint(metallic/raw_ore_block, P) over tint(..._secondary, S)
#     This is also what tools/port-ores.ps1, port-storage-blocks.ps1 and port-raw-blocks.ps1 have
#     already baked into the pack for every other MI material, and the recipe is verified: replaying
#     it reproduces tin_ore / nickel_ore / lead_ore / tin_block / nickel_block / lead_block /
#     cupronickel_block / chromium_block / electrum_block / raw_tin_block / raw_nickel_block /
#     raw_lead_block at differing=0/256, maxDelta=0 against the shipped pack art. Using the preview
#     dump instead would make smfcore's cobalt the only ore in the project on GregTech's own dark
#     stone base. Four of the twelve use this path.
#
#   * double ingot and large plate do not exist in GregTech as 16x16 art at all. GregTech has no
#     double ingot, and its large plate is the "dense plate" mask. Both of them are therefore a white
#     model times a cobalt palette, the same recipe the pack already ran for every other MI material
#     (tools/port-double-ingots.ps1 and tools/port-large-plates.ps1), just with cobalt's colours:
#
#         white model  = the pack's own modern_industrialization:<aluminum>_<kind>.png, i.e. the
#                        sprite the player actually sees, because the pack overrides MI's art. It
#                        supplies the alpha mask (the shape) and the luminance field (the shading).
#         palette      = the shades of gtceu:cobalt_ingot / gtceu:cobalt_plate, read off the 128x128
#                        preview by sampling every 8th pixel (they are clean 8x upscales).
#         result       = every opaque pixel is normalised across the white model and linearly
#                        interpolated into the ramp, so smfcore's cobalt inherits the aluminum
#                        sprite's exact lighting and only its hue changes.
#
#     Why the large plate's white model is not rebuilt from the masks directly: it would be the same
#     picture. Replaying GregTech's dull plate_dense{, _secondary, _overlay} stack with aluminium's
#     two colours (0x7db9d8 / 0x56ac9c) reproduces the shipped 260 B aluminum_large_plate.png
#     byte for byte (MD5 0A33C66FED0C1BCF89D3DB07C79685A9), so reading the pack sprite is equivalent
#     and keeps one source of truth.
#
#     Earlier versions reused smfcore's own original silhouettes for those two (199 / 142 opaque) and
#     remapped them by luminance rank. That is not a white model: it kept smfcore's hand-drawn
#     shading and only pushed it through GregTech's ramp, which read as a flat tint. Both are now
#     built from the aluminum white models. Two of the twelve use this path.
#
# The palette
# -----------
# GregTech's cobalt material is defined in ElementMaterials.java:186-190 as
#   .color(0x5050FA).secondaryColor(0x2d2d7a).iconSet(METALLIC)
# The six item sprites carry that ramp already baked in, so they are copied verbatim. The four
# blocks are tinted with the two material colours -- primary for layer 0, secondary for layer 1 --
# which is exactly what MaterialBlock.tintedColor() hands to the renderer
# (block.material.getLayerARGB(tintIndex), and getLayerARGB walks materialInfo.colors in order).
# Both numbers are re-read from the GregTech sources on every run and a drift aborts the run, the
# same guard tools/build-scaffoldings.ps1 uses.
#
# The ramp handed to the two white-model items is not the two material colours: it is the eight
# distinct shades of the gtceu:cobalt_ingot sprite, dark to light:
#   0B0B1E 15153C 19194A 232368 2E2E8C 3A3AB4 4747DF 8F8FF9
# GregTech ships each material's sprite already shaded, so its palette *is* what the player sees;
# the material colours only matter where a tint mask has to be multiplied (the blocks). Using them
# for the items too would throw the mid-tones away and produce a three-shade sprite.
#
# Why METALLIC still means the dull masks
# ---------------------------------------
# MaterialIconSet.java:16 is `METALLIC = new MaterialIconSet(GTCEu.id("metallic"))`, and that
# single-argument constructor is `this(id, MaterialIconSet.DULL)` -- so metallic's parent is dull,
# not null. metallic ships only raw_ore_block{,_secondary}.png, so its ore and storage-block art
# resolve through the parent chain to dull. $IconSetParents below records metallic as a dead end and
# the resolver falls through to dull explicitly, which lands on the same set the game does.
#
# Usage
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/port-smfcore-cobalt.ps1 -List
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/port-smfcore-cobalt.ps1 -WhatIf
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/port-smfcore-cobalt.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/port-smfcore-cobalt.ps1 -Name cobalt_ingot
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/port-smfcore-cobalt.ps1 -Restore
#
# -List and -WhatIf are pure reports: they never write, never create the backup directory.
# -Restore puts the twelve originals back from %TEMP%\port-smfcore-cobalt-before and removes nothing.

param(
    [string[]]$Name = @(),
    [switch]$Restore,
    [switch]$WhatIf,
    [switch]$List
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$RepoRoot   = Split-Path -Parent $PSScriptRoot
$ModAssets  = Join-Path $RepoRoot 'src/main/resources/assets/smfcore'
$ItemDir    = Join-Path $ModAssets 'textures/item'
$BlockDir   = Join-Path $ModAssets 'textures/block'
$GtRoot     = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$GtMaskRoot = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/material_sets'
$GtModelRoot = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/models/block/material_sets'
$GtMatRoot  = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials'
$VanillaDir = Join-Path $PSScriptRoot '_vanilla'
# The two white models are read out of the pack, never written: this script owns only the twelve
# files under src/main/resources. Reading the pack sprite is deliberate -- it is the art the player
# actually sees for modern_industrialization:aluminum_double_ingot / _large_plate in game.
$MiItemDir  = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$BackupRoot = Join-Path $env:TEMP 'port-smfcore-cobalt-before'

$Size      = 16
$Scale     = 8

# ---------------------------------------------------------------------------------------------------
# The twelve. Mode decides how the target is built:
#   Down  - clean 8x nearest-neighbour downsample of a GregTech item sprite
#   Ore   - vanilla stone + tint(ore mask, primary) + tint(ore_layer2, secondary)
#   Block - tint(block mask, primary) + tint(block_secondary, secondary)
#   Raw   - tint(raw_ore_block mask, primary) + tint(raw_ore_block_secondary, secondary)
#   White - white model (pack's aluminum sprite) x GregTech's cobalt ramp, by normalised luminance
# Src is either a file name inside $GtRoot (Down, White) or the icon set whose masks are used
# (Ore, Block, Raw). Stone names the vanilla base for the two ores; White names the pack sprite
# whose alpha mask and shading are borrowed.
# ---------------------------------------------------------------------------------------------------
$Table = [ordered]@{
    'raw_cobalt'           = @{ Mode = 'Down';  Gt = 'raw_cobalt.png';       Dir = 'item';  Ramp = $null }
    'cobalt_dust'          = @{ Mode = 'Down';  Gt = 'cobalt_dust.png';      Dir = 'item';  Ramp = $null }
    'cobalt_tiny_dust'     = @{ Mode = 'Down';  Gt = 'tiny_cobalt_dust.png'; Dir = 'item';  Ramp = $null }
    'cobalt_ingot'         = @{ Mode = 'Down';  Gt = 'cobalt_ingot.png';     Dir = 'item';  Ramp = $null }
    'cobalt_nugget'        = @{ Mode = 'Down';  Gt = 'cobalt_nugget.png';    Dir = 'item';  Ramp = $null }
    'cobalt_plate'         = @{ Mode = 'Down';  Gt = 'cobalt_plate.png';     Dir = 'item';  Ramp = $null }

    'cobalt_ore'           = @{ Mode = 'Ore';   Gt = $null; Dir = 'block'; Ramp = $null; Set = 'dull';     Stone = 'stone.png' }
    'deepslate_cobalt_ore' = @{ Mode = 'Ore';   Gt = $null; Dir = 'block'; Ramp = $null; Set = 'dull';     Stone = 'deepslate.png' }
    'cobalt_block'         = @{ Mode = 'Block'; Gt = $null; Dir = 'block'; Ramp = $null; Set = 'dull' }
    'raw_cobalt_block'     = @{ Mode = 'Raw';   Gt = $null; Dir = 'block'; Ramp = $null; Set = 'metallic' }

    'cobalt_double_ingot'  = @{ Mode = 'White'; Gt = $null; Dir = 'item'; Ramp = 'cobalt_ingot.png'; White = 'aluminum_double_ingot.png' }
    'cobalt_large_plate'   = @{ Mode = 'White'; Gt = $null; Dir = 'item'; Ramp = 'cobalt_plate.png';  White = 'aluminum_large_plate.png' }
}

# ---------------------------------------------------------------------------------------------------
# Cobalt's two material colours, straight out of ElementMaterials.java:
#   new Material.Builder(GTCEu.id("cobalt")).ingot()...color(0x5050FA).secondaryColor(0x2d2d7a)
# Re-read from the sources on every run; a drift aborts rather than silently repainting the mod.
# ---------------------------------------------------------------------------------------------------
$ExpectPrimary   = 0x5050FA
$ExpectSecondary = 0x2D2D7A

# ---------------------------------------------------------------------------------------------------
# helpers
#
# Every pixel access goes through Bitmap::GetPixel / SetPixel on purpose. Indexing a Color[,] and then
# feeding the element straight into [Color]::FromArgb(...) is a PowerShell 5.1 parse error
# ("missing ] after array index expression"), and a helper that takes the array still blows up when
# the argument happens to be a Bitmap. 16x16 is 256 pixels; there is nothing to optimise here.
# ---------------------------------------------------------------------------------------------------

function Get-Lum {
    param([System.Drawing.Color]$C)
    return (0.2126 * $C.R + 0.7152 * $C.G + 0.0722 * $C.B)
}

function Get-Colour {
    param([int]$A, [int]$R, [int]$G, [int]$B)
    return [System.Drawing.Color]::FromArgb($A, $R, $G, $B)
}

function Count-Opaque {
    param([System.Drawing.Bitmap]$Bmp)
    $n = 0
    for ($y = 0; $y -lt $Bmp.Height; $y++) {
        for ($x = 0; $x -lt $Bmp.Width; $x++) {
            if ($Bmp.GetPixel($x, $y).A -gt 0) { $n++ }
        }
    }
    return $n
}

function Get-ColourCount {
    param([System.Drawing.Bitmap]$Bmp)
    $seen = @{}
    for ($y = 0; $y -lt $Bmp.Height; $y++) {
        for ($x = 0; $x -lt $Bmp.Width; $x++) {
            $c = $Bmp.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $k = "$($c.R),$($c.G),$($c.B)"
            if (-not $seen.ContainsKey($k)) { $seen[$k] = $true }
        }
    }
    return $seen.Count
}

function Test-Clean8x {
    # True only when every 8x8 block of the 128x128 sheet is one flat colour, i.e. the sheet is a
    # nearest-neighbour upscale of a real 16x16 sprite and sampling recovers it losslessly.
    param([System.Drawing.Bitmap]$Bmp)
    if ($Bmp.Width -ne ($Size * $Scale) -or $Bmp.Height -ne ($Size * $Scale)) { return $false }
    $bad = 0
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $ref = $Bmp.GetPixel($x * $Scale, $y * $Scale)
            for ($dy = 0; $dy -lt $Scale; $dy++) {
                for ($dx = 0; $dx -lt $Scale; $dx++) {
                    $c = $Bmp.GetPixel($x * $Scale + $dx, $y * $Scale + $dy)
                    if ($c.ToArgb() -ne $ref.ToArgb()) { $bad++ }
                }
            }
        }
    }
    return ($bad -eq 0)
}

function Get-Downsampled {
    param([System.Drawing.Bitmap]$Bmp)
    $out = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $out.SetPixel($x, $y, $Bmp.GetPixel($x * $Scale, $y * $Scale))
        }
    }
    return $out
}

# ---------------------------------------------------------------------------------------------------
# Compositing, mirroring GregTech's own renderer.
#
# Convert-Tint  == vanilla tintindex: colour = texel * tint / 255, alpha untouched.
# Blend-Over    == out = under * (1 - a) + over * a.
#
# The two are applied in exactly the order the model declares its layers, because GregTech's masks are
# greyscale with alpha and the material colour is a plain multiply. tools/port-ores.ps1,
# port-storage-blocks.ps1 and port-raw-blocks.ps1 use these same two helpers; keeping the maths
# identical is what makes the cobalt blocks sit next to the ported MI blocks without a seam.
# ---------------------------------------------------------------------------------------------------

function Convert-Tint {
    param([System.Drawing.Color]$Pixel, [int]$Tint)
    $tr = ($Tint -shr 16) -band 0xFF
    $tg = ($Tint -shr 8) -band 0xFF
    $tb = $Tint -band 0xFF
    return @(
        [int][math]::Round($Pixel.R * $tr / 255.0),
        [int][math]::Round($Pixel.G * $tg / 255.0),
        [int][math]::Round($Pixel.B * $tb / 255.0)
    )
}

function Blend-Over {
    param([int[]]$Under, [int[]]$Over, [double]$Alpha)
    return @(
        [int][math]::Round($Under[0] * (1.0 - $Alpha) + $Over[0] * $Alpha),
        [int][math]::Round($Under[1] * (1.0 - $Alpha) + $Over[1] * $Alpha),
        [int][math]::Round($Under[2] * (1.0 - $Alpha) + $Over[2] * $Alpha)
    )
}

function Get-MaterialColours {
    # Reads cobalt's `.color(...)` and `.secondaryColor(...)` out of the GregTech material sources.
    # Both are 0xRRGGBB; the secondary one is what layer 1 (ore_layer2 / block_secondary /
    # raw_ore_block_secondary) gets tinted with. getLayerARGB(tintIndex) returns colors[0] for index 0
    # and colors[1] for index 1, falling back to colors[0] when a material declares no secondary.
    param([string]$Material)

    $pattern = '(?s)new Material\.Builder\(GTCEu\.id\("' + [regex]::Escape($Material) + '"\)\)(.*?)\.buildAndRegister\(\)'
    foreach ($file in (Get-ChildItem -LiteralPath $GtMatRoot -File -Filter '*.java')) {
        $raw = [System.IO.File]::ReadAllText($file.FullName)
        $hit = [regex]::Match($raw, $pattern)
        if (-not $hit.Success) { continue }
        $body = $hit.Groups[1].Value
        $c = [regex]::Match($body, '\.color\(0x([0-9A-Fa-f]{6,8})\)')
        $s = [regex]::Match($body, '\.secondaryColor\(0x([0-9A-Fa-f]{6,8})\)')
        if (-not $c.Success) { continue }
        $primary = [Convert]::ToInt32($c.Groups[1].Value, 16) -band 0xFFFFFF
        # A seven-digit literal (aluminium carries 0x756ac9c) is truncated by the & 0xFFFFFF mask above,
        # matching `Material.Builder` packing the value with | 0xFF000000 and the renderer reading the
        # low 24 bits -- see tools/material-alias.ps1 for the same note.
        $secondary = if ($s.Success) { [Convert]::ToInt32($s.Groups[1].Value, 16) -band 0xFFFFFF } else { $primary }
        return @{ Primary = $primary; Secondary = $secondary; File = $file.Name }
    }
    throw "material '$Material' not found under $GtMatRoot"
}

function Get-MaskPair {
    # Returns the two 16x16 greyscale masks a material_set contributes for one render type. $BaseMask is
    # the layer that carries the shape (tinted with the primary colour), $TopMask the optional overlay
    # (tinted with the secondary). A set without the base mask is a miss, not an error: the caller walks
    # the icon-set parent chain.
    param([string]$IconSet, [string]$BaseMask, [string]$TopMask)

    $basePath = Join-Path (Join-Path $GtMaskRoot $IconSet) $BaseMask
    if (-not (Test-Path -LiteralPath $basePath)) { return $null }
    $topPath = $null
    if ($TopMask) {
        $candidate = Join-Path (Join-Path $GtMaskRoot $IconSet) $TopMask
        if (Test-Path -LiteralPath $candidate) { $topPath = $candidate }
    }
    return @{ Base = $basePath; Top = $topPath; Set = $IconSet }
}

function Resolve-MaskPair {
    # MaterialIconSet's parent chain (MaterialIconSet.java:16-36). METALLIC is
    # `new MaterialIconSet(GTCEu.id("metallic"))`, and that one-argument constructor is
    # `this(id, MaterialIconSet.DULL)` -- so metallic's parent is dull, not nothing. DULL, FINE and
    # FLUID are the three roots (`isRootIconset = true`).
    param([string]$IconSet, [string]$BaseMask, [string]$TopMask)

    $parents = @{
        'metallic' = 'dull'; 'magnetic' = 'metallic'; 'shiny' = 'metallic'; 'bright' = 'shiny'
        'diamond' = 'shiny'; 'emerald' = 'diamond'; 'gem_horizontal' = 'emerald'
        'gem_vertical' = 'emerald'; 'ruby' = 'emerald'; 'opal' = 'ruby'; 'glass' = 'ruby'
        'netherstar' = 'glass'; 'fine' = $null; 'sand' = 'fine'; 'wood' = 'fine'; 'rough' = 'fine'
        'flint' = 'rough'; 'lignite' = 'rough'; 'quartz' = 'rough'; 'certus' = 'quartz'
        'lapis' = 'quartz'; 'fluid' = $null; 'radioactive' = 'metallic'; 'dull' = $null
        'paper' = 'dull'; 'powder' = 'fine'
    }

    $set = $IconSet
    for ($i = 0; $i -lt 12 -and $set; $i++) {
        $pair = Get-MaskPair $set $BaseMask $TopMask
        if ($pair) { return $pair }
        $set = $parents[$set]
    }
    return $null
}

function New-CompositeTexture {
    # stone -> tint(base, P) -> tint(top, S) over it. $StonePath is $null for the two block kinds that
    # have no stone underneath (storage block, raw ore block); their base mask is already fully opaque.
    param([string]$StonePath, [string]$BasePath, [string]$TopPath, [int]$Primary, [int]$Secondary)

    $bmpStone = $null
    $bmpBase  = $null
    $bmpTop   = $null
    try {
        if ($StonePath) {
            $bmpStone = New-Object System.Drawing.Bitmap($StonePath)
            if ($bmpStone.Width -ne $Size -or $bmpStone.Height -ne $Size) {
                throw "$([System.IO.Path]::GetFileName($StonePath)) is $($bmpStone.Width)x$($bmpStone.Height), expected ${Size}x${Size}"
            }
        }
        $bmpBase = New-Object System.Drawing.Bitmap($BasePath)
        if ($bmpBase.Width -ne $Size -or $bmpBase.Height -ne $Size) {
            throw "$([System.IO.Path]::GetFileName($BasePath)) is $($bmpBase.Width)x$($bmpBase.Height), expected ${Size}x${Size}"
        }
        if ($TopPath) {
            $bmpTop = New-Object System.Drawing.Bitmap($TopPath)
            if ($bmpTop.Width -ne $Size -or $bmpTop.Height -ne $Size) {
                throw "$([System.IO.Path]::GetFileName($TopPath)) is $($bmpTop.Width)x$($bmpTop.Height), expected ${Size}x${Size}"
            }
        }

        $out = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $spotPixels = 0
        $sparkPixels = 0
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                if ($bmpStone) {
                    $s = $bmpStone.GetPixel($x, $y)
                    $rgb = @($s.R, $s.G, $s.B)
                } else {
                    $rgb = @(0, 0, 0)
                }

                $b = $bmpBase.GetPixel($x, $y)
                if ($b.A -gt 0) {
                    $spotPixels++
                    $rgb = Blend-Over $rgb (Convert-Tint $b $Primary) ($b.A / 255.0)
                }

                if ($bmpTop) {
                    $t = $bmpTop.GetPixel($x, $y)
                    if ($t.A -gt 0) {
                        $sparkPixels++
                        $rgb = Blend-Over $rgb (Convert-Tint $t $Secondary) ($t.A / 255.0)
                    }
                }

                $out.SetPixel($x, $y, (Get-Colour 255 $rgb[0] $rgb[1] $rgb[2]))
            }
        }
        return @{ Bitmap = $out; Spot = $spotPixels; Sparkle = $sparkPixels }
    }
    finally {
        if ($bmpStone) { $bmpStone.Dispose() }
        if ($bmpBase)  { $bmpBase.Dispose() }
        if ($bmpTop)   { $bmpTop.Dispose() }
    }
}

function Get-Ramp {
    # Every distinct opaque colour of the reference sprite, ordered dark to light. GregTech's own
    # sprites carry a handful of flat shades per material, so this *is* the palette: no interpolation,
    # nothing invented. The caller hands in an already-downsampled 16x16 sheet, so step defaults to 1;
    # the 128x128 previews are clean 8x upscales, so a stride other than 1 is only for the full sheet.
    param([System.Drawing.Bitmap]$Ref, [int]$Step = 1)
    $acc = @{}
    for ($y = 0; $y -lt $Ref.Height; $y += $Step) {
        for ($x = 0; $x -lt $Ref.Width; $x += $Step) {
            $c = $Ref.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $k = "$($c.R),$($c.G),$($c.B)"
            if (-not $acc.ContainsKey($k)) { $acc[$k] = @($c.R, $c.G, $c.B) }
        }
    }
    $list = @($acc.Values)
    $ordered = @($list | Sort-Object { Get-Lum (Get-Colour 255 $_[0] $_[1] $_[2]) })
    return $ordered
}

function Get-WhiteModelled {
    # The white model supplies BOTH the alpha mask and the luminance field; only the hue is replaced.
    # Every opaque pixel's luminance is normalised across the whole sprite and then linearly
    # interpolated into the reference ramp. Interpolation (not a nearest-rank lookup) matters: the
    # white models carry 8-22 distinct shades while GregTech's cobalt ramp has 7-8, so a rank lookup
    # would quantise the light back into a handful of flat steps and undo the model's shading.
    param([System.Drawing.Bitmap]$White, $Ramp)

    $min = [double]::MaxValue
    $max = [double]::MinValue
    $field = New-Object 'double[]' ($White.Width * $White.Height)
    for ($y = 0; $y -lt $White.Height; $y++) {
        for ($x = 0; $x -lt $White.Width; $x++) {
            $c = $White.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $l = Get-Lum $c
            $field[$y * $White.Width + $x] = $l
            if ($l -lt $min) { $min = $l }
            if ($l -gt $max) { $max = $l }
        }
    }
    $span = $max - $min
    if ($span -le 0) { $span = 1.0 }
    $n = @($Ramp).Count
    $last = $n - 1
    if ($last -lt 1) { $last = 1 }

    $out = New-Object System.Drawing.Bitmap($White.Width, $White.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $White.Height; $y++) {
        for ($x = 0; $x -lt $White.Width; $x++) {
            $c = $White.GetPixel($x, $y)
            if ($c.A -eq 0) {
                $out.SetPixel($x, $y, (Get-Colour 0 0 0 0))
                continue
            }
            $t = ($field[$y * $White.Width + $x] - $min) / $span
            $pos = $t * $last
            $lo = [int][math]::Floor($pos)
            if ($lo -lt 0) { $lo = 0 }
            if ($lo -gt $last) { $lo = $last }
            $hi = [int][math]::Min($lo + 1, $last)
            $f = $pos - $lo
            $a = $Ramp[$lo]
            $b = $Ramp[$hi]
            $out.SetPixel($x, $y, (Get-Colour 255 (
                [int][math]::Round($a[0] + ($b[0] - $a[0]) * $f)) (
                [int][math]::Round($a[1] + ($b[1] - $a[1]) * $f)) (
                [int][math]::Round($a[2] + ($b[2] - $a[2]) * $f))))
        }
    }
    return $out
}

function Backup-File {
    param([string]$Path, [string]$Dir)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $rel = $Path.Substring($RepoRoot.Length).TrimStart('\', '/')
    $dest = Join-Path $BackupRoot $rel
    $parent = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    if (Test-Path -LiteralPath $dest) { return }   # keep the first copy, never overwrite the baseline
    Copy-Item -LiteralPath $Path -Destination $dest
}

function Save-Png {
    # Write-then-replace. Move-Item -Force onto an existing file in the same directory throws
    # "Cannot create a file when that file already exists" on Windows often enough to matter on
    # reruns, so the replacement goes through File.Copy(..., $true) and the temp is cleaned up.
    param([System.Drawing.Bitmap]$Bmp, [string]$Path)
    $parent = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    $tmp = "$Path.new"
    $Bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    [System.IO.File]::Copy($tmp, $Path, $true)
    Remove-Item -LiteralPath $tmp -Force
}

# ---------------------------------------------------------------------------------------------------
# target selection
# ---------------------------------------------------------------------------------------------------
$wanted = @($Table.Keys)
if (@($Name).Count -gt 0) {
    $picked = @()
    foreach ($n in @($Name)) {
        if (-not $Table.Contains($n)) {
            throw "unknown name '$n'; expected one of: $($wanted -join ', ')"
        }
        $picked += $n
    }
    $wanted = $picked
}

if (-not (Test-Path -LiteralPath $GtRoot)) { throw "GregTech source root not found: $GtRoot" }
if (-not (Test-Path -LiteralPath $GtMaskRoot)) { throw "GregTech mask root not found: $GtMaskRoot" }

# Cobalt's two material colours are read once, before anything is built, and the hard-coded numbers
# above are only there to catch a silent upstream change.
$Material = Get-MaterialColours 'cobalt'
if ($Material.Primary -ne $ExpectPrimary -or $Material.Secondary -ne $ExpectSecondary) {
    throw ("cobalt material colour drifted: expected 0x{0:X6}/0x{1:X6}, found 0x{2:X6}/0x{3:X6} in {4}" -f `
        $ExpectPrimary, $ExpectSecondary, $Material.Primary, $Material.Secondary, $Material.File)
}
$Primary   = $Material.Primary
$Secondary = $Material.Secondary

# ---------------------------------------------------------------------------------------------------
# -List / -Restore
# ---------------------------------------------------------------------------------------------------
if ($List) {
    Write-Host "PORT-SMF CORE COBALT -- plan ($($wanted.Count) file(s))"
    Write-Host "  mod assets : $ModAssets"
    Write-Host "  gt sprite  : $GtRoot"
    Write-Host "  gt mask    : $GtMaskRoot"
    Write-Host ('  palette    : 0x{0:X6} / 0x{1:X6}  (from {2})' -f $Primary, $Secondary, $Material.File)
    Write-Host "  backup     : $BackupRoot"
    Write-Host ""
    foreach ($id in $wanted) {
        $spec = $Table[$id]
        $dir  = if ($spec.Dir -eq 'item') { $ItemDir } else { $BlockDir }
        $dest = Join-Path $dir "$id.png"
        $mode = $spec.Mode
        if ($mode -eq 'Down') {
            $src = Join-Path $GtRoot $spec.Gt
            $size = 'missing'
            if (Test-Path -LiteralPath $src) {
                $b = New-Object System.Drawing.Bitmap($src)
                $size = "$($b.Width)x$($b.Height)"
                $b.Dispose()
            }
            Write-Host ("  {0,-22} {1,-4} sprite={2} ({3}) -> {4}" -f $id, $mode, $spec.Gt, $size, $dest.Substring($ModAssets.Length + 1))
        } elseif ($mode -eq 'White') {
            Write-Host ("  {0,-22} {1,-5} white<-{2} ramp<-{3} -> {4}" -f $id, $mode, $spec.White, $spec.Ramp, $dest.Substring($ModAssets.Length + 1))
        } else {
            $baseName = switch ($mode) { 'Ore' { 'ore.png' } 'Block' { 'block.png' } 'Raw' { 'raw_ore_block.png' } }
            $topName  = switch ($mode) { 'Ore' { 'ore_layer2.png' } 'Block' { 'block_secondary.png' } 'Raw' { 'raw_ore_block_secondary.png' } }
            $pair = Resolve-MaskPair $spec.Set $baseName $topName
            $setLabel = if ($pair) { $pair.Set } else { 'MISSING' }
            $stoneLabel = if ($spec.Stone) { $spec.Stone } else { '-' }
            Write-Host ("  {0,-22} {1,-5} set={2} ({3}+{4}) stone={5} -> {6}" -f $id, $mode, $setLabel, $baseName, $topName, $stoneLabel, $dest.Substring($ModAssets.Length + 1))
        }
        if (Test-Path -LiteralPath $dest) {
            $b = New-Object System.Drawing.Bitmap($dest)
            Write-Host ("  {0,-22}       now {1}x{2} opaque={3} colours={4} {5} B" -f '', $b.Width, $b.Height, (Count-Opaque $b), (Get-ColourCount $b), (Get-Item -LiteralPath $dest).Length)
            $b.Dispose()
        } else {
            Write-Host ("  {0,-22}       now <absent>" -f '')
        }
    }
    return
}

if ($Restore) {
    if (-not (Test-Path -LiteralPath $BackupRoot)) { throw "nothing to restore from: $BackupRoot does not exist" }
    $restored = 0
    foreach ($id in $wanted) {
        $spec = $Table[$id]
        $dir  = if ($spec.Dir -eq 'item') { $ItemDir } else { $BlockDir }
        $dest = Join-Path $dir "$id.png"
        $rel  = $dest.Substring($RepoRoot.Length).TrimStart('\', '/')
        $save = Join-Path $BackupRoot $rel
        if (-not (Test-Path -LiteralPath $save)) { Write-Host ("  skip {0}: no copy in the backup" -f $id); continue }
        Copy-Item -LiteralPath $save -Destination $dest -Force
        Write-Host ("  restore {0}" -f $id)
        $restored++
    }
    Write-Host ""
    Write-Host ("PORT-SMF CORE COBALT RESTORE DONE: {0} file(s)" -f $restored)
    return
}

# ---------------------------------------------------------------------------------------------------
# build the twelve
# ---------------------------------------------------------------------------------------------------
$errors = New-Object System.Collections.Generic.List[string]
$done   = 0

foreach ($id in $wanted) {
    $spec = $Table[$id]
    $dir  = if ($spec.Dir -eq 'item') { $ItemDir } else { $BlockDir }
    $dest = Join-Path $dir "$id.png"
    $mode = $spec.Mode

    Write-Host ""
    Write-Host "[$id]  mode=$mode"

    $result = $null
    $note   = ''

    if ($mode -eq 'Down') {
        $src = Join-Path $GtRoot $spec.Gt
        if (-not (Test-Path -LiteralPath $src)) { $errors.Add("${id}: GregTech sprite missing: $($spec.Gt)"); continue }
        $sheet = New-Object System.Drawing.Bitmap($src)
        try {
            $srcSize = (Get-Item -LiteralPath $src).Length
            if (-not (Test-Clean8x $sheet)) {
                $errors.Add("${id}: $($spec.Gt) is not a clean ${Scale}x upscale of ${Size}x${Size}; sampling would blur it")
                continue
            }
            $result = Get-Downsampled $sheet
            $note = "clean ${Scale}x downsample"
            Write-Host ("   GT sprite : {0}  {1} B  {2}x{3}" -f $spec.Gt, $srcSize, $sheet.Width, $sheet.Height)
        } finally {
            $sheet.Dispose()
        }
    } elseif ($mode -eq 'Ore' -or $mode -eq 'Block' -or $mode -eq 'Raw') {
        # GregTech ships no per-material block PNG: these three are tint masks composited at runtime,
        # and that composite is what every other ported material in this project already uses.
        $baseName = switch ($mode) { 'Ore' { 'ore.png' } 'Block' { 'block.png' } 'Raw' { 'raw_ore_block.png' } }
        $topName = switch ($mode) { 'Ore' { 'ore_layer2.png' } 'Block' { 'block_secondary.png' } 'Raw' { 'raw_ore_block_secondary.png' } }

        $pair = Resolve-MaskPair $spec.Set $baseName $topName
        if (-not $pair) {
            $errors.Add("${id}: no $baseName anywhere on the icon-set chain starting at '$($spec.Set)'")
            continue
        }

        $stonePath = $null
        if ($spec.Stone) {
            $stonePath = Join-Path $VanillaDir $spec.Stone
            if (-not (Test-Path -LiteralPath $stonePath)) { $errors.Add("${id}: vanilla base missing: $($spec.Stone)"); continue }
        }

        $composite = New-CompositeTexture $stonePath $pair.Base $pair.Top $Primary $Secondary
        $result = $composite.Bitmap
        $note = ('{0}+{1} tinted 0x{2:X6}/0x{3:X6}  spot={4} sparkle={5}' -f `
            $pair.Set, $baseName, $Primary, $Secondary, $composite.Spot, $composite.Sparkle)
        $stoneLabel = if ($spec.Stone) { $spec.Stone } else { '<none>' }
        Write-Host ("   GT mask   : {0}/{1} + {2}{3}" -f $pair.Set, $baseName, $topName, $(if ($pair.Top) { '' } else { ' (absent, base only)' }))
        Write-Host ("   stone     : {0}" -f $stoneLabel)
        Write-Host ("   tint      : 0x{0:X6} / 0x{1:X6}   spot={2} sparkle={3}" -f $Primary, $Secondary, $composite.Spot, $composite.Sparkle)
    } else {
        # Mode='White': the pack's aluminum sprite is the white model, GregTech's cobalt sprite is the
        # palette. The white model is read, never written -- it belongs to the resource pack and to
        # tools/port-double-ingots.ps1 / port-large-plates.ps1, not to this script.
        $rampSrc = Join-Path $GtRoot $spec.Ramp
        if (-not (Test-Path -LiteralPath $rampSrc)) { $errors.Add("${id}: ramp source missing: $($spec.Ramp)"); continue }
        $whiteSrc = Join-Path $MiItemDir $spec.White
        if (-not (Test-Path -LiteralPath $whiteSrc)) { $errors.Add("${id}: white model missing: $($spec.White)"); continue }
        $refSheet = New-Object System.Drawing.Bitmap($rampSrc)
        $refSmall = $null
        $white    = $null
        try {
            if (-not (Test-Clean8x $refSheet)) {
                $errors.Add("${id}: ramp source $($spec.Ramp) is not a clean ${Scale}x upscale")
                continue
            }
            $refSmall = Get-Downsampled $refSheet
            $ramp = Get-Ramp $refSmall
            if (@($ramp).Count -lt 2) { $errors.Add("${id}: ramp source $($spec.Ramp) has fewer than two shades"); continue }
            $white = New-Object System.Drawing.Bitmap($whiteSrc)
            if ($white.Width -ne $Size -or $white.Height -ne $Size) {
                $errors.Add("${id}: white model $($spec.White) is $($white.Width)x$($white.Height), expected ${Size}x${Size}")
                continue
            }
            $result = Get-WhiteModelled $white $ramp
            $hexes = @($ramp | ForEach-Object { '{0:X2}{1:X2}{2:X2}' -f $_[0], $_[1], $_[2] })
            $note = "white model $($spec.White), ramp from $($spec.Ramp) ($(@($ramp).Count) shades: $($hexes -join ' '))"
            Write-Host ("   ramp      : {0}  {1} shades  {2}" -f $spec.Ramp, @($ramp).Count, ($hexes -join ' '))
            Write-Host ("   white     : {0} opaque={1} colours={2}" -f $spec.White, (Count-Opaque $white), (Get-ColourCount $white))
        } finally {
            if ($white)    { $white.Dispose() }
            if ($refSmall) { $refSmall.Dispose() }
            $refSheet.Dispose()
        }
    }

    if ($result -eq $null) { $errors.Add("${id}: nothing produced"); continue }

    try {
        $op = Count-Opaque $result
        $co = Get-ColourCount $result
        if ($op -le 0) { $errors.Add("${id}: produced a fully transparent sprite"); continue }
        if ($result.Width -ne $Size -or $result.Height -ne $Size) { $errors.Add("${id}: produced $($result.Width)x$($result.Height)"); continue }

        if ($WhatIf) {
            Write-Host ("   would write {0}  opaque={1} colours={2}  ({3})" -f $dest.Substring($ModAssets.Length + 1), $op, $co, $note)
        } else {
            Backup-File -Path $dest -Dir $dir
            Save-Png -Bmp $result -Path $dest
            Write-Host ("   wrote     : {0}  {1} B  opaque={2} colours={3}  ({4})" -f $dest.Substring($ModAssets.Length + 1), (Get-Item -LiteralPath $dest).Length, $op, $co, $note)
        }
        $done++
    } finally {
        $result.Dispose()
    }
}

Write-Host ""
if ($errors.Count -gt 0) {
    foreach ($e in $errors) { Write-Host ("  x " + $e) }
    Write-Host ""
    Write-Host ("PORT-SMF CORE COBALT FAILED: {0} problem(s), {1} file(s) written" -f $errors.Count, $done)
    exit 1
}

$verb = if ($WhatIf) { 'would write' } else { 'written' }
Write-Host ("PORT-SMF CORE COBALT DONE: {0} file(s) {1}, 0 problems" -f $done, $verb)
Write-Host ("  into : {0}" -f $ModAssets.Substring($RepoRoot.Length + 1))
if (-not $WhatIf) { Write-Host ("  backup: {0}" -f $BackupRoot) }
