# port-smfcore-items.ps1 -- GregTech's art onto smfcore's own single items.
#
# Scope: this script owns exactly the files listed in $Table below, all under
#   src/main/resources/assets/smfcore/textures/<Dir>
# and nothing else. It never touches the resource pack (run/resourcepacks/...), never touches
# smfcore's block textures, and never touches an item that is not an explicit row in $Table -- there
# is no wildcard anywhere in this file.
#
# Why this script exists next to the two family scripts
# -----------------------------------------------------
# tools/port-smfcore-cobalt.ps1 owns 12 cobalt ids, tools/port-smfcore-annealed-copper.ps1 owns the
# 2 annealed copper ids. Both are validated and neither overlaps this one: every id in $Table is
# checked against a second owner before anything is written, and the run aborts if a collision shows
# up. New one-off smfcore items go here as rows instead of spawning a near-identical 500-line script
# per item.
#
# Current rows
# ------------
#   tungsten_carbide_dust
#       GregTech ships this one as a real sprite: the 128x128 file in
#       .refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu is a clean 8x nearest-neighbour upscale of
#       the 16x16 art (Test-Clean8x proves it per pixel: every 8x8 block is one flat colour), so
#       sampling at (x*8, y*8) recovers the original losslessly. Shape and shading both come from
#       GregTech; its 8 shades are
#           0E0B11 1B1621 201B28 2C2437 393049 483D5C 584B72 62537E
#       The alpha mask happens to be identical to smfcore's current art (88 opaque pixels, verified
#       per pixel), so the silhouette does not move here -- only the shading does, from smfcore's
#       hand-drawn 50 colours down to GregTech's 8 baked shades.
#
#   silicon_carbide_dust
#       Not a GregTech port: the colour is a 1:1 blend of two pack sprites, per the request
#       "silicon_carbide_dust coloured as modern_industrialization:carbon_dust + silicon_dust
#       fused at 1:1". Both sources are the pack's own 16x16 dusts, so no downsampling is involved:
#           carbon_dust  0A0808 100E0E 131010 171515 1D1B1B 232121 2A2727 2E2B2B
#           silicon_dust 040A0F 0C161D 161E24 242B33 363C44 4C5057 65656C 707078
#       Result is the per-pixel midpoint, i.e. 07090C 0E1216 14171A 1E2024 2A2C30 38383C 48464A
#       4F4E52 (8 shades), which is darker and bluer than the current hand-drawn 9-shade
#       161C19 .. A7B8A8. The silhouette does not move: all three files carry the same 88-pixel dust
#       mask (verified per pixel).
#       Both sources rank their 88 opaque pixels in exactly the same luminance order and pair their
#       shades 1:1, so "average the pixels" and "average the two ramps shade by shade" are the same
#       operation here -- the midpoints are not smearing two different shapes together.
#
#   silicon_carbide_plate
#       White-model port, per the request "silicon_carbide_plate shaped by
#       modern_industrialization:cadmium_plate, coloured by smfcore:silicon_carbide_dust".
#       Both halves already exist in this repo, so no GregTech dump is involved:
#           white model = the PACK's modern_industrialization:cadmium_plate.png, 86 opaque / 8 shades.
#                         The pack overrides MI's own art, so that file is what the player sees --
#                         not MI's jar copy (124 opaque / 66 shades) and not the .refer source
#                         (97 opaque diamond). Its silhouette is GregTech's `shiny` plate mask
#                         because tools/port-plates.ps1 already re-shaped every pack plate onto
#                         GregTech's icon-set shape.
#           palette     = smfcore:silicon_carbide_dust.png, the 8 shades the row above produces:
#                             07090C 0E1216 14171A 1E2024 2A2C30 38383C 48464A 4F4E52
#       Every opaque pixel's luminance is normalised across the white model and linearly
#       interpolated into that ramp -- same rule as the two family scripts, same reason: the model
#       carries 8 distinct shades, so a nearest-rank lookup would flatten its light onto the ramp's
#       own steps. Result is 8 shades running 07090C .. 4F4E52.
#       The silhouette DOES move here: smfcore's current art is the MI 97-pixel diamond, the white
#       model is GregTech's 86-pixel plate. 11 fewer pixels and a different rim, which is the point
#       of naming a white model.
#       The palette source is a file THIS script writes. That is why the ramp is re-read every run
#       and compared against $ExpectPalette: a restored (9-shade hand-drawn) or drifted dust would
#       otherwise silently repaint the plate with the wrong ramp, and now it aborts instead.
#
#   silicon_carbide_slab
#       White-model port, per the request "silicon_carbide_slab shaped by
#       modern_industrialization:aluminum_plate, coloured by smfcore:silicon_carbide_plate".
#           white model = the PACK's aluminum_plate.png, 86 opaque / 8 shades
#           palette     = smfcore:silicon_carbide_plate.png -- the row above's OUTPUT, 8 shades
#                             07090C 0B0E11 0F1317 14171A 1D1F23 202226 3A393D 4F4E52
#       Careful: aluminum_plate and cadmium_plate are BOTH 86 opaque / 8 shades, so a count check
#       cannot tell them apart -- but they are different silhouettes. aluminum_plate carries
#       GregTech's `dull` plate mask, cadmium_plate carries `shiny`:
#           dull/plate.png  mask md5 9C75C7368E800D5281BEA4B2198F7296  (= aluminum_plate)
#           shiny/plate.png mask md5 464F36C139582309D21CB4AC22D81440  (= cadmium_plate)
#       The two differ in 6 of 256 cells -- 3 cells only aluminum has ((8,12),(9,12),(11,11)) and 3
#       cells only cadmium has ((5,5),(6,5),(8,4)). Small, but they are the tips: the top-right point
#       and the upper-left shoulder, exactly where the eye reads the shape. So $ExpectWhite pins the
#       alpha-mask md5 per white-model file, not just the counts: naming the wrong plate aborts.
#       Consequence worth knowing: the plate row above uses the shiny silhouette, this slab row uses
#       the dull one, so the family's slab and plate do not share an outline. That is what the two
#       requests asked for -- each one named its own white model.
#       The silhouette moves again: smfcore's current art is a 124-pixel centred octagon, the white
#       model is the 86-pixel dull plate. 38 pixels disappear and the whole thing shifts up.
#
#   talonite_dust
#       N-way tint mix, per the request "talonite_dust coloured 1:1:1 from smfcore:tungsten_carbide_dust
#       + smfcore:cobalt_dust + modern_industrialization:nickel_dust".
#       The three sources live in different trees, which is why the row names a root per source:
#           mod:tungsten_carbide_dust.png  -- this script's own Down row, 8 shades
#              0E0B11 1B1621 201B28 2C2437 393049 483D5C 584B72 62537E
#           mod:cobalt_dust.png            -- port-smfcore-cobalt.ps1's output, 8 shades
#              0B0B1E 15153C 19194A 232368 2E2E8C 3A3AB4 4747DF 4F4FF7
#           mi:nickel_dust.png             -- the PACK's MI dust (port-dusts.ps1's output), 8 shades
#              16150E 2E2D25 3B3C37 535856 71797D 939FAA B8C9DD CCDFF5
#       All three carry the SAME 88-pixel dust mask (md5 0EBD2C06CB92D65AEF588ADCA581E240), and so
#       does smfcore's current hand-drawn art, so the silhouette does not move -- only the shading does,
#       from 48 hand-drawn colours down to the 8 the mix produces:
#              100E14 1F1D2B 272538 363552 484871 5C5D93 7274BA 7F80CE
#       No averaging ambiguity here either: the three sources rank their 88 pixels in exactly the same
#       luminance order and pair their shades 1:1 (8 shades each, identical per-shade pixel counts), so
#       "average per pixel" and "average the three ramps rank by rank" give the same bytes.
#       Two of the three sources are other scripts' outputs, so each is pinned in $ExpectRamps: a
#       cobalt or nickel dust repaint aborts this row instead of quietly moving talonite's colour.
#
#   talonite_drill
#       Bit-mode port, per the request "talonite_drill shaped by modern_industrialization:aluminum_drill,
#       with only the drill bit coloured from smfcore:talonite_drill_head".
#       This is deliberately NOT a White row: the request says the tip changes and nothing else does.
#       The pack's aluminum_drill is a whole sprite -- a coloured lobe at the tip plus a grey shank --
#       so the rebuild keeps the shank byte for byte (all 32 of its pixels, including the two
#       semi-transparent ones at alpha 27 and 253) and repaints only the lobe:
#           white model = the PACK's aluminum_drill.png, 101 opaque / 77 shades
#                         (tools/port-drills.ps1's output: mirrored to point up-left, carrying the
#                         same 69-pixel bit as the other six MI drills)
#           palette     = smfcore:talonite_drill_head.png, 8 shades
#                             100E14 232132 262436 33324C 46466E 5D5E95 7476BD 7F80CE
#       The lobe is located exactly the way tools/port-drills.ps1 locates it: opaque pixels whose
#       chroma (largest channel minus smallest) exceeds 25. That isolates the coloured tip because the
#       shank is grey by construction -- 69 pixels, mask md5 138411783855192AF43D0D0D27E025E9, one
#       connected region at the upper-left corner. It is recomputed here rather than hard-coded so the
#       row keeps working if the art is redrawn, and pinned in $ExpectWhite so a redraw aborts instead
#       of silently coating the shank in talonite.
#       Luminance is normalised across the LOBE ONLY (45.11 .. 154.75), not across the whole sprite:
#       the shank's greys climb to 221 and would stretch the field, washing the tip's shading out.
#       Interpolation, not nearest-rank, for the same reason as the White rows -- the lobe carries 49
#       distinct shades, so a rank lookup would collapse them onto the ramp's 8 steps.
#       The silhouette moves a lot (smfcore's current art is a plain 100-pixel vertical bar, nothing
#       like a drill), but the shading inside the shank does not move at all: it is the pack's sprite,
#       copied through untouched.
#
# Modes
# -----
#   Down  - clean 8x nearest-neighbour downsample of a GregTech item sprite.
#           Guarded by Test-Clean8x: if any 8x8 block is not one flat colour the source is not an
#           upscale (it could be a hand-drawn or differently-scaled file) and the run aborts rather
#           than smoothing art it does not understand.
#   Blend - N-way per-pixel average of pack and/or smfcore sprites (same size, identical alpha
#           required for ALL of them, not just pairwise). Each source is written "root:file", where
#           `mi` is the pack's modern_industrialization tree and `mod` is smfcore's own tree -- the
#           talonite row mixes both. Guarded by Assert-SameMask: if the sources do not cover the exact
#           same opaque pixels, averaging would drag one shape's edge into another's and the run aborts.
#           Every source is also re-read through Test-Palette, because two of talonite's three inputs
#           are other scripts' outputs (cobalt_dust belongs to port-smfcore-cobalt.ps1, nickel_dust to
#           port-dusts.ps1) and a silent repaint there would move talonite's colour.
#   White - a white model's shape and shading, painted with a palette lifted from another sprite.
#           The model supplies alpha AND the luminance field; only the hue is replaced, by
#           normalised-luminance interpolation into the ramp. Two guards, because both inputs are
#           files somebody else may rewrite: Test-Palette re-reads the ramp shade by shade, and
#           $ExpectWhite pins each model's opaque count, colour count AND alpha-mask md5 (counts alone
#           cannot tell the dull and shiny plates apart -- both are 86 opaque).
#   Bit   - a white model's shape, with ONLY its saturated lobe repainted from a ramp; every other
#           pixel is the model's own, byte for byte. Which pixels are the lobe is decided by chroma
#           (max channel minus min channel > 25), the same rule tools/port-drills.ps1 uses, so this
#           mode reproduces that script's split instead of inventing a second definition of "the tip".
#           The lobe mask is pinned in $ExpectBit (count + md5): a redrawn model would otherwise move
#           the boundary and paint talonite onto the bare shank without a word. Luminance is
#           normalised across the lobe alone; interpolation, never nearest-rank.
#
# Reporting contract
# ------------------
#   (no switch)  writes the PNGs, backing each original up first
#   -List        pure report: what each target is built from and what is on disk right now
#   -WhatIf      pure report: the same, plus the byte/opaque/colour counts that would be written
#   -Restore     puts the originals back from the backup directory and removes nothing
# None of -List / -WhatIf create the backup directory or touch a file.
#
# Backup root: %TEMP%\port-smfcore-items-before\<path relative to the repo root>, so a restore can
# never guess wrong about which src/ tree a file came from.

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
$GtRoot     = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
# The pack's own MI textures: the art the player actually sees, and the palette source for Blend rows.
$MiItemDir  = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
# smfcore's own item textures: the palette source for White rows that lift a ramp off a sibling item.
$ModItemDir = Join-Path $ModAssets 'textures/item'
$BackupRoot = Join-Path $env:TEMP 'port-smfcore-items-before'

$Size  = 16
$Scale = 8

# Blend sources are written "root:file" so a row can mix the pack's MI art with smfcore's own sprites --
# talonite needs both (tungsten_carbide_dust and cobalt_dust are smfcore's, nickel_dust is the pack's).
$SourceRoots = @{
    'mi'  = $MiItemDir
    'mod' = $ModItemDir
}

function Resolve-SourcePath {
    param([string]$Spec)
    $i = $Spec.IndexOf(':')
    if ($i -lt 0) { throw "blend source '$Spec' must be written root:file (roots: $($SourceRoots.Keys -join ', '))" }
    $root = $Spec.Substring(0, $i)
    $file = $Spec.Substring($i + 1)
    if (-not $SourceRoots.ContainsKey($root)) {
        throw "blend source '$Spec' names unknown root '$root' (roots: $($SourceRoots.Keys -join ', '))"
    }
    return (Join-Path $SourceRoots[$root] $file)
}

function ConvertTo-SourceLabel {
    param([string]$Spec)
    $i     = $Spec.IndexOf(':')
    $root  = $Spec.Substring(0, $i)
    $file  = $Spec.Substring($i + 1)
    $ns    = if ($root -eq 'mi') { 'modern_industrialization' } else { 'smfcore' }
    return "$ns/$file"
}

# ---------------------------------------------------------------------------------------------------
# The rows. Mode decides how the target is built; Gt is the source sprite inside $GtRoot, Sources is
# the list of N-way blend inputs for Blend (each written "root:file", root being mi = the pack's
# modern_industrialization tree or mod = smfcore's own tree), White is the model inside $MiItemDir and
# Palette the ramp source (a smfcore sprite, read from $ModItemDir) for White, and Dir is the textures
# subdirectory the target lives in. Explicit list, no wildcard.
# ---------------------------------------------------------------------------------------------------
$Table = [ordered]@{
    'tungsten_carbide_dust' = @{ Mode = 'Down';  Gt = 'tungsten_carbide_dust.png'; Dir = 'item' }
    'silicon_carbide_dust'  = @{ Mode = 'Blend'; Sources = @('mi:carbon_dust.png', 'mi:silicon_dust.png'); Dir = 'item' }
    'silicon_carbide_plate' = @{ Mode = 'White'; White = 'mi:cadmium_plate.png'; Palette = 'mod:silicon_carbide_dust.png'; Dir = 'item' }
    'silicon_carbide_slab'  = @{ Mode = 'White'; White = 'mi:aluminum_plate.png'; Palette = 'mod:silicon_carbide_plate.png'; Dir = 'item' }
    'talonite_dust'         = @{ Mode = 'Blend'; Sources = @('mod:tungsten_carbide_dust.png', 'mod:cobalt_dust.png', 'mi:nickel_dust.png'); Dir = 'item' }
    'talonite_plate'        = @{ Mode = 'White'; White = 'mod:cobalt_plate.png'; Palette = 'mod:talonite_dust.png'; Dir = 'item' }
    'talonite_drill_head'   = @{ Mode = 'White'; White = 'mi:aluminum_drill_head.png'; Palette = 'mod:talonite_dust.png'; Dir = 'item' }
    'talonite_drill'        = @{ Mode = 'Bit';   White = 'mi:aluminum_drill.png';      Palette = 'mod:talonite_drill_head.png'; Dir = 'item' }
}

# The ramps this script reads, dark to light, keyed by item id. Every entry is a file this script does
# NOT own -- a Blend row's inputs (cobalt_dust belongs to port-smfcore-cobalt.ps1, nickel_dust to
# port-dusts.ps1) or one of its own outputs used as the next row's palette. Pinning them all means a
# repaint anywhere in the chain aborts the run instead of silently moving somebody else's colour.
$ExpectRamps = @{
    'silicon_carbide_dust'  = @('07090C', '0E1216', '14171A', '1E2024', '2A2C30', '38383C', '48464A', '4F4E52')
    'silicon_carbide_plate' = @('07090C', '0B0E11', '0F1317', '14171A', '1D1F23', '202226', '3A393D', '4F4E52')
    'tungsten_carbide_dust' = @('0E0B11', '1B1621', '201B28', '2C2437', '393049', '483D5C', '584B72', '62537E')
    'cobalt_dust'           = @('0B0B1E', '15153C', '19194A', '232368', '2E2E8C', '3A3AB4', '4747DF', '4F4FF7')
    'nickel_dust'           = @('16150E', '2E2D25', '3B3C37', '535856', '71797D', '939FAA', 'B8C9DD', 'CCDFF5')
    # The silicon_carbide_dust Blend row's two pack inputs (port-dusts.ps1's output).
    'carbon_dust'           = @('0A0808', '100E0E', '131010', '171515', '1D1B1B', '232121', '2A2727', '2E2B2B')
    'silicon_dust'          = @('040A0F', '0C161D', '161E24', '242B33', '363C44', '4C5057', '65656C', '707078')
    # talonite_dust: a Blend row's own output, reused as talonite_plate's palette. Pinned for the same
    # reason -- the plate interpolates through these 8 shades, so a drift here re-shades the plate.
    'talonite_dust'         = @('100E14', '1F1D2B', '272538', '363552', '484871', '5C5D93', '7274BA', '7F80CE')
    # talonite_drill_head: this script's own White row, reused as talonite_drill's Bit palette. Pinned
    # for the same reason as talonite_dust -- the drill interpolates through these 8 shades.
    'talonite_drill_head'   = @('100E14', '232132', '262436', '33324C', '46466E', '5D5E95', '7476BD', '7F80CE')
}

# The white models are owned by other scripts -- port-plates.ps1 re-shapes every PACK plate onto
# GregTech's icon-set plate, port-smfcore-cobalt.ps1 owns smfcore's own cobalt_plate -- so this script
# only reads them. Pin each file's alpha mask, not just its counts: aluminum_plate (dull) and
# cadmium_plate (shiny) are BOTH 86 opaque / 8 shades yet are different silhouettes, so a count-only
# check cannot tell them apart and would let a swapped file paint onto the wrong shape without a word.
# Keys are the full "root:file" spec, so mi:cobalt_plate.png and mod:cobalt_plate.png stay distinct if
# both ever exist. Ramp pins the model's own shades: a white model contributes alpha AND luminance, so
# repainting one of these upstream would silently re-shade every item painted from it.
$ExpectWhite = @{
    'mi:aluminum_plate.png' = @{
        Opaque = 86; Colours = 8; Mask = '9C75C7368E800D5281BEA4B2198F7296'
        Ramp   = @('19332E', '294D49', '2E5151', '396165', '47737C', '568596', '6596AF', '8CB4C9')
    }
    'mi:cadmium_plate.png'  = @{
        Opaque = 86; Colours = 8; Mask = '464F36C139582309D21CB4AC22D81440'
        Ramp   = @('220D1B', '2E1B2A', '3B2D3D', '494153', '5A5A6D', '636377', '9494A2', 'C5C5CC')
    }
    'mod:cobalt_plate.png'  = @{
        Opaque = 87; Colours = 7; Mask = 'D066D5EF096C0E3A9DE23DB4EB6A8F51'
        Ramp   = @('0B0B1E', '15153C', '232368', '2E2E8C', '3A3AB4', '4747DF', '8F8FF9')
    }
    # Same material, different silhouette: the drill head is an oblique wedge (88 opaque) whose ramp
    # ends at 6FA4C0, not the plate's 8CB4C9 -- so it gets its own pin rather than borrowing the plate's.
    'mi:aluminum_drill_head.png' = @{
        Opaque = 88; Colours = 8; Mask = 'AF9EFD36421A8763F21DD4C4D981376B'
        Ramp   = @('19332E', '294D49', '2E5151', '396165', '47737C', '568596', '6596AF', '6FA4C0')
    }
    # The whole MI drill, not just the head: 101 opaque / 77 shades, because it carries the grey shank
    # as well as the coloured lobe. Pinned in full here for the Bit row, which copies the shank
    # through byte for byte -- a repaint of the pack's drill would move both the silhouette and the
    # shank's greys, and neither must happen silently.
    'mi:aluminum_drill.png'      = @{
        Opaque = 101; Colours = 77; Mask = '76404F5CE0AFEC4B23DDD9315AC9C26B'
        Ramp   = @(
            '19332E', '1D3935', '21403C', '23433F', '244541', '264843', '264844', '274945', '444342', '284C48',
            '294D49', '2A4D4A', '2A4E4B', '484644', '2B4E4B', '2B4F4C', '2B4F4D', '2C4F4D', '2C4F4E', '494847',
            '2C504F', '4A4846', '2D504F', '2D5050', '2D5150', '2E5150', '2E5151', '2E5252', '2F5353', '2F5354',
            '305354', '4E4C4A', '305455', '315557', '504F4E', '325758', '325759', '355C5E', '585755', '386064',
            '3C656A', '5F5D5B', '406A70', '626261', '426C73', '446F77', '6B6A6A', '6F6C69', '4C7984', '4C7985',
            '4E7B88', '757470', '52808F', '548292', '7C7A76', '7D7C79', '578698', '807E7A', '7F7F7E', '868480',
            '6191A8', '6292AA', '8F8D8A', '6596B0', '689BB5', '6A9DB8', '9C9A96', '6FA4C0', '9D9B98', 'A1A1A0',
            'BAB9B6', 'BEBBB5', 'C7C4C0', 'C8C6C0', 'D2D0CC', 'DAD7D3', 'DFDDD8'
        )
    }
}

# Where a Bit row's lobe is. The rule is chroma > 25 on opaque pixels -- the same rule
# tools/port-drills.ps1 applies to the seven MI drills, which is why this row's split matches the
# pack's own drills instead of inventing a second definition of "the tip". Pinning the result (count
# AND md5) is what stops a redrawn model from quietly moving the boundary and painting talonite onto
# the bare shank; the counts alone would let a same-size but differently-placed lobe through.
$ExpectBit = @{
    'mi:aluminum_drill.png' = @{
        Count = 69; Mask = '138411783855192AF43D0D0D27E025E9'; Threshold = 25
        # The lobe's own luminance span, so a repainted model cannot stretch the field the tip is
        # normalised across without the run noticing.
        LumLo = 45.1114; LumHi = 154.7538
    }
}


# Ids owned by the two family scripts. A row that collides with one of these means the ownership rule
# was broken somewhere; the run must stop before it writes a file another script also writes.
$FamilyScripts = @(
    'port-smfcore-cobalt.ps1',
    'port-smfcore-annealed-copper.ps1'
)

# ---------------------------------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------------------------------
function Get-Colour {
    param([int]$A, [int]$R, [int]$G, [int]$B)
    return [System.Drawing.Color]::FromArgb($A, $R, $G, $B)
}

function Get-Lum {
    # Rec.709 luminance, the same weighting the two family scripts use, so a White row here and a
    # White row there rank their pixels identically.
    param($c)
    return 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B
}

function Count-Opaque {
    param([System.Drawing.Bitmap]$Bmp)
    $n = 0
    for ($y = 0; $y -lt $Bmp.Height; $y++) {
        for ($x = 0; $x -lt $Bmp.Width; $x++) {
            if ($Bmp.GetPixel($x, $y).A -ne 0) { $n++ }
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

function Get-PaletteHex {
    param([System.Drawing.Bitmap]$Bmp)
    $seen = @{}
    for ($y = 0; $y -lt $Bmp.Height; $y++) {
        for ($x = 0; $x -lt $Bmp.Width; $x++) {
            $c = $Bmp.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $k = '{0:X2}{1:X2}{2:X2}' -f $c.R, $c.G, $c.B
            if (-not $seen.ContainsKey($k)) { $seen[$k] = $true }
        }
    }
    $out = @($seen.Keys)
    [array]::Sort($out, [System.StringComparer]::Ordinal)
    return $out
}

# Every 8x8 block of the source must be a single flat colour, otherwise it is not a nearest-neighbour
# upscale and must not be treated as one. Cheap insurance against a re-exported or hand-drawn file.
function Test-Clean8x {
    param([System.Drawing.Bitmap]$Bmp)
    if ($Bmp.Width -ne $Size * $Scale -or $Bmp.Height -ne $Size * $Scale) { return $false }
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $ref = $Bmp.GetPixel($x * $Scale, $y * $Scale)
            for ($dy = 0; $dy -lt $Scale; $dy++) {
                for ($dx = 0; $dx -lt $Scale; $dx++) {
                    if ($Bmp.GetPixel($x * $Scale + $dx, $y * $Scale + $dy) -ne $ref) { return $false }
                }
            }
        }
    }
    return $true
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

# Every source of a Blend row must cover exactly the same pixels -- all of them, not just the first
# pair. If they do not, averaging would bleed one sprite's edge into another's and the result would be
# a third, unintended silhouette.
# Parameter names carry a Bmp prefix on purpose: PowerShell variable names are case-insensitive, so a
# local $b (blue channel) silently overwrites a [Bitmap] $B parameter and the next GetPixel call dies
# with "cannot convert 22 to System.Drawing.Bitmap". That trap is written down in AGENT.md.
function Assert-SameMask {
    param([object[]]$Bmps, [string[]]$Labels)
    $first = $Bmps[0]
    for ($i = 1; $i -lt $Bmps.Count; $i++) {
        $bmpB = $Bmps[$i]
        if ($first.Width -ne $bmpB.Width -or $first.Height -ne $bmpB.Height) {
            throw "mask mismatch: $($Labels[0]) is $($first.Width)x$($first.Height), $($Labels[$i]) is $($bmpB.Width)x$($bmpB.Height)"
        }
        $diff = 0
        for ($y = 0; $y -lt $first.Height; $y++) {
            for ($x = 0; $x -lt $first.Width; $x++) {
                $pa = $first.GetPixel($x, $y)
                $pb = $bmpB.GetPixel($x, $y)
                if (($pa.A -ne 0) -ne ($pb.A -ne 0)) { $diff++ }
            }
        }
        if ($diff -ne 0) {
            throw "mask mismatch: $($Labels[0]) and $($Labels[$i]) disagree on $diff pixel(s); refusing to blend"
        }
    }
    return $true
}

# Per-pixel average of N same-mask sprites, weighted equally (1:1 for two sources, 1:1:1 for three).
# Every channel uses the same rounding, so a flat average of the ramps and a per-pixel average of the
# sprites agree whenever the sources rank their pixels in the same order (which the caller reports).
function Get-Blended {
    param([object[]]$Bmps)
    $n = $Bmps.Count
    $out = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            if ($Bmps[0].GetPixel($x, $y).A -eq 0) {
                $out.SetPixel($x, $y, (Get-Colour 0 0 0 0))
                continue
            }
            $rSum = 0; $gSum = 0; $bSum = 0; $aSum = 0
            foreach ($bmp in $Bmps) {
                $c = $bmp.GetPixel($x, $y)
                $rSum += $c.R; $gSum += $c.G; $bSum += $c.B; $aSum += $c.A
            }
            $rMid = [int][math]::Round($rSum / [double]$n)
            $gMid = [int][math]::Round($gSum / [double]$n)
            $bMid = [int][math]::Round($bSum / [double]$n)
            $aMid = [int][math]::Round($aSum / [double]$n)
            $out.SetPixel($x, $y, (Get-Colour $aMid $rMid $gMid $bMid))
        }
    }
    return $out
}

# Every distinct opaque colour of a sprite, ordered dark to light. The caller hands in a 16x16 sheet,
# so step defaults to 1; a stride other than 1 is only used for the 128x128 GregTech previews.
function Get-Ramp {
    param([System.Drawing.Bitmap]$Ref, [int]$Step = 1)
    $acc = [ordered]@{}
    for ($y = 0; $y -lt $Ref.Height; $y += $Step) {
        for ($x = 0; $x -lt $Ref.Width; $x += $Step) {
            $c = $Ref.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $k = "{0},{1},{2}" -f $c.R, $c.G, $c.B
            if (-not $acc.Contains($k)) { $acc[$k] = @($c.R, $c.G, $c.B) }
        }
    }
    $list = @($acc.Values)
    return @($list | Sort-Object { Get-Lum (Get-Colour 255 $_[0] $_[1] $_[2]) })
}

function Get-RampHex {
    param($Ramp)
    return @($Ramp | ForEach-Object { '{0:X2}{1:X2}{2:X2}' -f $_[0], $_[1], $_[2] })
}

# Paint a white model with a ramp. The model supplies BOTH the alpha mask and the luminance field;
# only the hue is replaced. Every opaque pixel's luminance is normalised across the whole sprite and
# then linearly interpolated into the ramp. Interpolation, not nearest-rank: the model's 8 shades do
# not line up with the ramp's 8 steps, so a rank lookup would quantise the light back onto the ramp
# and lose the model's own shading. Same rule as the cobalt / annealed-copper scripts, same reason.
function Get-WhiteModelled {
    param([System.Drawing.Bitmap]$White, $Ramp)

    $min  = [double]::MaxValue
    $max  = [double]::MinValue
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
    $last = @($Ramp).Count - 1
    if ($last -lt 1) { $last = 1 }

    $out = New-Object System.Drawing.Bitmap($White.Width, $White.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $White.Height; $y++) {
        for ($x = 0; $x -lt $White.Width; $x++) {
            $c = $White.GetPixel($x, $y)
            if ($c.A -eq 0) {
                $out.SetPixel($x, $y, (Get-Colour 0 0 0 0))
                continue
            }
            $pos = (($field[$y * $White.Width + $x] - $min) / $span) * $last
            $lo  = [int][math]::Floor($pos)
            if ($lo -lt 0) { $lo = 0 }
            if ($lo -gt $last) { $lo = $last }
            $hi  = [int][math]::Min($lo + 1, $last)
            $f   = $pos - $lo
            $ca  = $Ramp[$lo]
            $cb  = $Ramp[$hi]
            $rOut = [int][math]::Round($ca[0] + ($cb[0] - $ca[0]) * $f)
            $gOut = [int][math]::Round($ca[1] + ($cb[1] - $ca[1]) * $f)
            $bOut = [int][math]::Round($ca[2] + ($cb[2] - $ca[2]) * $f)
            $out.SetPixel($x, $y, (Get-Colour 255 $rOut $gOut $bOut))
        }
    }
    return $out
}

# The saturated lobe of a sprite: opaque pixels whose chroma (largest channel minus smallest) beats
# the threshold. Same rule tools/port-drills.ps1 uses, so the two scripts agree on where the bit ends.
# Returns a byte[] of 0/1 in row-major order, plus the count, so the caller can compare both against
# $ExpectBit. Returns a hashtable, not an array, so the count is not lost to PowerShell's unrolling.
function Get-BitMask {
    param([System.Drawing.Bitmap]$Bmp, [int]$Threshold = 25)
    $w = $Bmp.Width
    $h = $Bmp.Height
    $mask  = New-Object 'byte[]' ($w * $h)
    $count = 0
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $c = $Bmp.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $mx = [math]::Max($c.R, [math]::Max($c.G, $c.B))
            $mn = [math]::Min($c.R, [math]::Min($c.G, $c.B))
            if (($mx - $mn) -gt $Threshold) {
                $mask[$y * $w + $x] = 1
                $count++
            }
        }
    }
    return @{ Mask = $mask; Count = $count; Threshold = $Threshold }
}

function Get-BitMaskHash {
    param([byte[]]$Mask)
    $sb = New-Object System.Text.StringBuilder
    foreach ($b in $Mask) { if ($b -eq 1) { [void]$sb.Append('1') } else { [void]$sb.Append('0') } }
    $md5 = [System.Security.Cryptography.MD5]::Create()
    try {
        $hash = $md5.ComputeHash([System.Text.Encoding]::ASCII.GetBytes($sb.ToString()))
    } finally {
        $md5.Dispose()
    }
    return (-join ($hash | ForEach-Object { $_.ToString('X2') }))
}

# Repaint only the lobe. Everything outside it is the model's own pixel, alpha included -- the shank
# keeps the pack's greys, its two semi-transparent pixels (alpha 27 and 253) and its exact bytes.
# Luminance is normalised across the LOBE only: the shank's greys reach 221 and would otherwise
# stretch the field and wash the tip out. Interpolation, not nearest-rank, for the same reason as the
# White rows -- this lobe carries 49 distinct shades, so a rank lookup would flatten them to 8.
function Get-BitModelled {
    param([System.Drawing.Bitmap]$White, [byte[]]$Mask, $Ramp)

    $w = $White.Width
    $h = $White.Height
    $min = [double]::MaxValue
    $max = [double]::MinValue
    $field = New-Object 'double[]' ($w * $h)
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            if ($Mask[$y * $w + $x] -ne 1) { continue }
            $l = Get-Lum ($White.GetPixel($x, $y))
            $field[$y * $w + $x] = $l
            if ($l -lt $min) { $min = $l }
            if ($l -gt $max) { $max = $l }
        }
    }
    $span = $max - $min
    if ($span -le 0) { $span = 1.0 }
    $last = @($Ramp).Count - 1
    if ($last -lt 1) { $last = 1 }

    $out = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $c = $White.GetPixel($x, $y)
            if ($Mask[$y * $w + $x] -ne 1) {
                # Outside the lobe: the model's pixel, untouched (transparent ones carry through as-is).
                $out.SetPixel($x, $y, $c)
                continue
            }
            $pos = (($field[$y * $w + $x] - $min) / $span) * $last
            $lo  = [int][math]::Floor($pos)
            if ($lo -lt 0) { $lo = 0 }
            if ($lo -gt $last) { $lo = $last }
            $hi  = [int][math]::Min($lo + 1, $last)
            $f   = $pos - $lo
            $ca  = $Ramp[$lo]
            $cb  = $Ramp[$hi]
            $rOut = [int][math]::Round($ca[0] + ($cb[0] - $ca[0]) * $f)
            $gOut = [int][math]::Round($ca[1] + ($cb[1] - $ca[1]) * $f)
            $bOut = [int][math]::Round($ca[2] + ($cb[2] - $ca[2]) * $f)
            # Alpha is the model's own, not 255: the lobe carries a soft pixel at alpha 27.
            $out.SetPixel($x, $y, (Get-Colour $c.A $rOut $gOut $bOut))
        }
    }
    return $out
}

# The ramp is read from a file this script also writes, so it is re-checked shade by shade before any
# pixel is painted: a restored or drifted palette source must abort the run, not silently repaint.
# $PaletteFile is the row's Palette value, i.e. a FILE name, optionally root-qualified
# ("silicon_carbide_dust.png" or "mod:talonite_dust.png"); the pinned table is keyed by item id, so the
# root prefix and the extension are both stripped before the lookup. A missing key must throw --
# note that @($null).Count is 1, so an unguarded lookup silently "expects 1 shade" and the real ramp
# then fails with a nonsensical message.
function Test-Palette {
    param([System.Drawing.Bitmap]$Bmp, [string]$Label, [string]$PaletteFile)
    # Accepts either a bare file name ("silicon_carbide_dust.png") or a root-qualified spec
    # ("mod:talonite_dust.png"): the "root:" prefix is stripped before the extension, so the lookup key
    # is the item id either way. Path.GetFileNameWithoutExtension cannot be used here -- it treats the
    # colon of "mod:x.png" as a drive separator.
    $name = $PaletteFile
    $i = $name.IndexOf(':')
    if ($i -ge 0) { $name = $name.Substring($i + 1) }
    $key = [System.IO.Path]::GetFileNameWithoutExtension($name)
    if (-not $ExpectRamps.ContainsKey($key)) {
        throw "no pinned ramp for '$key' -- add it to `$ExpectRamps before using it as a palette source"
    }
    $hexes = Get-RampHex (Get-Ramp $Bmp)
    $want  = @($ExpectRamps[$key])
    if ($hexes.Count -ne $want.Count) {
        throw "$Label has $($hexes.Count) shades, expected $($want.Count) (got: $($hexes -join ' '))"
    }
    for ($i = 0; $i -lt $want.Count; $i++) {
        if ($hexes[$i] -ne $want[$i]) {
            throw "$Label shade $i is $($hexes[$i]), expected $($want[$i]) -- the '$key' ramp drifted (got: $($hexes -join ' '))"
        }
    }
}

# The white model's alpha mask, as a hex digest of the 1-bit opaque map in row-major order. The caller
# compares it against $ExpectWhite: identical counts are not enough (dull and shiny plates are both 86).
function Get-MaskHash {
    param([System.Drawing.Bitmap]$Bmp)
    $sb = New-Object System.Text.StringBuilder
    for ($y = 0; $y -lt $Bmp.Height; $y++) {
        for ($x = 0; $x -lt $Bmp.Width; $x++) {
            if ($Bmp.GetPixel($x, $y).A -ne 0) { [void]$sb.Append('1') } else { [void]$sb.Append('0') }
        }
    }
    $md5 = [System.Security.Cryptography.MD5]::Create()
    try {
        $hash = $md5.ComputeHash([System.Text.Encoding]::ASCII.GetBytes($sb.ToString()))
    } finally {
        $md5.Dispose()
    }
    return (-join ($hash | ForEach-Object { $_.ToString('X2') }))
}


function Backup-File {
    param([string]$Path, [string]$RelPath)
    $dest = Join-Path $BackupRoot $RelPath
    $dir  = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $dest)) { Copy-Item -LiteralPath $Path -Destination $dest -Force }
}

function Save-Png {
    param([System.Drawing.Bitmap]$Bmp, [string]$Path)
    $tmp = "$Path.new"
    $Bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    # Move-Item refuses to overwrite inside the same directory on some hosts; copy then drop.
    [System.IO.File]::Copy($tmp, $Path, $true)
    Remove-Item -LiteralPath $tmp -Force
}

# Refuse to run if any row is already owned by one of the family scripts.
function Assert-NoSharedOwnership {
    foreach ($script in $FamilyScripts) {
        $p = Join-Path $PSScriptRoot $script
        if (-not (Test-Path -LiteralPath $p)) { continue }
        $text = [System.IO.File]::ReadAllText($p)
        foreach ($id in $Table.Keys) {
            if ($text.Contains("'$id'")) {
                throw "ownership collision: '$id' also appears in $script -- one file, one script."
            }
        }
    }
}

# ---------------------------------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------------------------------
$targets = @()
foreach ($id in $Table.Keys) {
    if ($Name.Count -gt 0 -and $Name -notcontains $id) { continue }
    $targets += $id
}
if ($targets.Count -eq 0) {
    throw "no such target; known: $($Table.Keys -join ', ')"
}

if ($Restore) {
    $n = 0
    foreach ($id in $targets) {
        $spec = $Table[$id]
        $rel  = "src/main/resources/assets/smfcore/textures/$($spec.Dir)/$id.png"
        $src  = Join-Path $BackupRoot $rel
        $dst  = Join-Path $RepoRoot  $rel
        if (-not (Test-Path -LiteralPath $src)) { Write-Host "[$id] no backup, skipped"; continue }
        Copy-Item -LiteralPath $src -Destination $dst -Force
        Write-Host ("[{0}] restored from backup  {1} B" -f $id, (Get-Item -LiteralPath $dst).Length)
        $n++
    }
    Write-Host "`nPORT-SMF CORE ITEMS RESTORE: $n file(s) restored"
    return
}

if ($List) {
    Write-Host "PORT-SMF CORE ITEMS -- list`n"
    foreach ($id in $targets) {
        $spec = $Table[$id]
        $dst  = Join-Path $RepoRoot "src/main/resources/assets/smfcore/textures/$($spec.Dir)/$id.png"
        $dsS  = if (Test-Path -LiteralPath $dst) { "$((Get-Item -LiteralPath $dst).Length) B" } else { 'MISSING' }
        Write-Host ("  {0}" -f $id)
        Write-Host ("    mode  : {0}" -f $spec.Mode)
        if ($spec.Mode -eq 'Down') {
            $gt  = Join-Path $GtRoot $spec.Gt
            $gtS = if (Test-Path -LiteralPath $gt) { "$((Get-Item -LiteralPath $gt).Length) B" } else { 'MISSING' }
            Write-Host ("    from  : gtceu/{0}  {1}" -f $spec.Gt, $gtS)
        } elseif ($spec.Mode -eq 'White' -or $spec.Mode -eq 'Bit') {
            foreach ($slot in @('White', 'Palette')) {
                $spec0 = $spec[$slot]
                $p  = Resolve-SourcePath $spec0
                $s  = if (Test-Path -LiteralPath $p) { "$((Get-Item -LiteralPath $p).Length) B" } else { 'MISSING' }
                Write-Host ("    {0,-7}: {1}  {2}" -f $slot.ToLower(), (ConvertTo-SourceLabel $spec0), $s)
            }
            if ($spec.Mode -eq 'Bit') {
                $pin = $ExpectBit[$spec.White]
                $pinS = if ($pin) { "$($pin.Count) px, mask $($pin.Mask.Substring(0, 8)), chroma > $($pin.Threshold)" } else { 'UNPINNED' }
                Write-Host ("    lobe  : {0}" -f $pinS)
                Write-Host  "    rule  : lobe repainted (lobe luminance normalised), every other pixel copied through"
            } else {
                Write-Host  "    rule  : white supplies alpha + luminance, palette supplies hue (interpolated)"
            }
        } else {
            foreach ($src in $spec.Sources) {
                $p = Resolve-SourcePath $src
                $s = if (Test-Path -LiteralPath $p) { "$((Get-Item -LiteralPath $p).Length) B" } else { 'MISSING' }
                Write-Host ("    from  : {0}  {1}" -f $src, $s)
            }
            $parts = (1..(@($spec.Sources).Count) | ForEach-Object { '1' }) -join ':'
            Write-Host ("    mix   : {0} equal parts, same mask required" -f $parts)
        }
        Write-Host ("    ondisk: textures/{0}/{1}.png  {2}" -f $spec.Dir, $id, $dsS)
        if (Test-Path -LiteralPath $dst) {
            $b = [System.Drawing.Bitmap]::new($dst)
            Write-Host ("    now   : opaque={0} colours={1}" -f (Count-Opaque $b), (Get-ColourCount $b))
            $b.Dispose()
        }
    }
    return
}

Assert-NoSharedOwnership

$written = 0
$problems = 0
$total   = 0

foreach ($id in $targets) {
    $spec = $Table[$id]
    $result = $null
    $from   = ''      # human-readable provenance, printed in both -WhatIf and real runs
    $extra  = $null   # per-mode extra report lines
    # Error paths set this and break out of the switch: `continue` inside a switch only leaves the
    # switch, it does not skip the rest of the loop iteration, so it cannot be used for "skip".
    $failed = $false
    $why    = ''

    switch ($spec.Mode) {
        'Down' {
            $gt = Join-Path $GtRoot $spec.Gt
            if (-not (Test-Path -LiteralPath $gt)) { $failed = $true; $why = "source MISSING: $gt"; break }
            $srcBmp = [System.Drawing.Bitmap]::new($gt)
            if (-not (Test-Clean8x $srcBmp)) {
                $srcBmp.Dispose()
                $failed = $true
                $why    = 'source is not a clean 8x upscale, refusing to downsample'
                break
            }
            $result = Get-Downsampled $srcBmp
            $srcBmp.Dispose()
            $from   = "gtceu/{0}  {1} B  128x128  (clean 8x)" -f $spec.Gt, (Get-Item -LiteralPath $gt).Length
        }
        'Blend' {
            $paths  = @()
            $labels = @()
            $missing = @()
            foreach ($src in $spec.Sources) {
                $p = Resolve-SourcePath $src
                $paths  += $p
                $labels += (ConvertTo-SourceLabel $src)
                if (-not (Test-Path -LiteralPath $p)) { $missing += "$src ($p)" }
            }
            if ($missing.Count -gt 0) {
                $failed = $true
                $why    = "source MISSING: $($missing -join ', ')"
                break
            }
            $bmps = @()
            try {
                foreach ($p in $paths) {
                    $b = [System.Drawing.Bitmap]::new($p)
                    if ($b.Width -ne $Size -or $b.Height -ne $Size) {
                        $b.Dispose()
                        $failed = $true
                        $why    = "source $p is $($b.Width)x$($b.Height), expected ${Size}x${Size}"
                        break
                    }
                    $bmps += $b
                }
                if ($failed) { break }
                Assert-SameMask $bmps $labels | Out-Null
                # Each input is somebody else's output (or this script's own), so pin every ramp
                # before averaging: a repaint upstream must abort here, not silently move the mix.
                for ($i = 0; $i -lt $bmps.Count; $i++) {
                    Test-Palette $bmps[$i] ("$($labels[$i])") (Split-Path -Leaf $paths[$i])
                }
                $result = Get-Blended $bmps
                $n      = $bmps.Count
                $parts  = (1..$n | ForEach-Object { '1' }) -join ':'
                $from   = "{0}  ({1} parts, same mask)" -f ($labels -join ' + '), $parts
                $sizes  = @()
                for ($i = 0; $i -lt $paths.Count; $i++) {
                    $sizes += ("{0} {1} B" -f (Split-Path -Leaf $paths[$i]), (Get-Item -LiteralPath $paths[$i]).Length)
                }
                $extra  = "   sources   : {0}" -f ($sizes -join ', ')
            } finally {
                foreach ($b in $bmps) { if ($b) { $b.Dispose() } }
            }
        }
        'White' {
            $pw = Resolve-SourcePath $spec.White
            $pp = Resolve-SourcePath $spec.Palette
            $missing = @()
            if (-not (Test-Path -LiteralPath $pw)) { $missing += "$($spec.White) ($pw)" }
            if (-not (Test-Path -LiteralPath $pp)) { $missing += "$($spec.Palette) ($pp)" }
            if ($missing.Count -gt 0) {
                $failed = $true
                $why    = "source MISSING: $($missing -join ', ')"
                break
            }
            $white = [System.Drawing.Bitmap]::new($pw)
            $pal   = [System.Drawing.Bitmap]::new($pp)
            try {
                if ($white.Width -ne $Size -or $white.Height -ne $Size) {
                    $failed = $true
                    $why    = "white model $($spec.White) is $($white.Width)x$($white.Height), expected ${Size}x${Size}"
                    break
                }
                $wOp = Count-Opaque $white
                $wCo = Get-ColourCount $white
                $wMk = Get-MaskHash $white
                $want = $ExpectWhite[$spec.White]
                if (-not $want) {
                    $failed = $true
                    $why    = "white model $($spec.White) has no pinned shape in `$ExpectWhite"
                    break
                }
                if ($wOp -ne $want.Opaque -or $wCo -ne $want.Colours -or $wMk -ne $want.Mask) {
                    $failed = $true
                    $why    = ("white model {0} is {1} opaque / {2} colours / mask {3}, expected {4} / {5} / {6} -- the plate shape drifted" -f `
                               $spec.White, $wOp, $wCo, $wMk, $want.Opaque, $want.Colours, $want.Mask)
                    break
                }
                # The white model supplies luminance as well as alpha, so its own ramp is pinned too:
                # a repaint upstream would re-shade every item painted from it without changing a pixel
                # of its silhouette, which the mask check alone would miss.
                $wHex = Get-RampHex (Get-Ramp $white)
                $wWant = @($want.Ramp)
                if ($wHex.Count -ne $wWant.Count) {
                    $failed = $true
                    $why    = "white model $($spec.White) has $($wHex.Count) shades, expected $($wWant.Count) (got: $($wHex -join ' '))"
                    break
                }
                $drift = -1
                for ($i = 0; $i -lt $wWant.Count; $i++) { if ($wHex[$i] -ne $wWant[$i]) { $drift = $i; break } }
                if ($drift -ge 0) {
                    $failed = $true
                    $why    = ("white model {0} shade {1} is {2}, expected {3} -- the model's own shading drifted (got: {4})" -f `
                               $spec.White, $drift, $wHex[$drift], $wWant[$drift], ($wHex -join ' '))
                    break
                }
                Test-Palette $pal "smfcore/$($spec.Palette)" $spec.Palette
                $ramp   = Get-Ramp $pal
                $result = Get-WhiteModelled $white $ramp
                $from   = "white {0} ({1} opaque, mask {2}) x palette {3} ({4} shades)" -f `
                          (ConvertTo-SourceLabel $spec.White), $wOp, $wMk.Substring(0, 8),
                          (ConvertTo-SourceLabel $spec.Palette), @($ramp).Count
                $extra  = "   palette   : {0}" -f ((Get-RampHex $ramp) -join ' ')
            } finally {
                $white.Dispose()
                $pal.Dispose()
            }
        }
        'Bit' {
            $pw = Resolve-SourcePath $spec.White
            $pp = Resolve-SourcePath $spec.Palette
            $missing = @()
            if (-not (Test-Path -LiteralPath $pw)) { $missing += "$($spec.White) ($pw)" }
            if (-not (Test-Path -LiteralPath $pp)) { $missing += "$($spec.Palette) ($pp)" }
            if ($missing.Count -gt 0) {
                $failed = $true
                $why    = "source MISSING: $($missing -join ', ')"
                break
            }
            $white = [System.Drawing.Bitmap]::new($pw)
            $pal   = [System.Drawing.Bitmap]::new($pp)
            try {
                if ($white.Width -ne $Size -or $white.Height -ne $Size) {
                    $failed = $true
                    $why    = "white model $($spec.White) is $($white.Width)x$($white.Height), expected ${Size}x${Size}"
                    break
                }
                # The whole sprite is pinned, not just the lobe: a Bit row copies every non-lobe pixel
                # through byte for byte, so the shank's greys and its two soft-alpha pixels are just as
                # load-bearing as the silhouette.
                $wOp = Count-Opaque $white
                $wCo = Get-ColourCount $white
                $wMk = Get-MaskHash $white
                $want = $ExpectWhite[$spec.White]
                if (-not $want) {
                    $failed = $true
                    $why    = "white model $($spec.White) has no pinned shape in `$ExpectWhite"
                    break
                }
                if ($wOp -ne $want.Opaque -or $wCo -ne $want.Colours -or $wMk -ne $want.Mask) {
                    $failed = $true
                    $why    = ("white model {0} is {1} opaque / {2} colours / mask {3}, expected {4} / {5} / {6} -- the sprite shape drifted" -f `
                               $spec.White, $wOp, $wCo, $wMk, $want.Opaque, $want.Colours, $want.Mask)
                    break
                }
                $wHex = Get-RampHex (Get-Ramp $white)
                $wWant = @($want.Ramp)
                if ($wHex.Count -ne $wWant.Count) {
                    $failed = $true
                    $why    = "white model $($spec.White) has $($wHex.Count) shades, expected $($wWant.Count) (got: $($wHex -join ' '))"
                    break
                }
                $drift = -1
                for ($i = 0; $i -lt $wWant.Count; $i++) { if ($wHex[$i] -ne $wWant[$i]) { $drift = $i; break } }
                if ($drift -ge 0) {
                    $failed = $true
                    $why    = ("white model {0} shade {1} is {2}, expected {3} -- the model's own shading drifted (got: {4})" -f `
                               $spec.White, $drift, $wHex[$drift], $wWant[$drift], ($wHex -join ' '))
                    break
                }

                $bitWant = $ExpectBit[$spec.White]
                if (-not $bitWant) {
                    $failed = $true
                    $why    = "white model $($spec.White) has no pinned lobe in `$ExpectBit"
                    break
                }
                $bit = Get-BitMask $white $bitWant.Threshold
                $bitMk = Get-BitMaskHash $bit.Mask
                if ($bit.Count -ne $bitWant.Count -or $bitMk -ne $bitWant.Mask) {
                    $failed = $true
                    $why    = ("the saturated lobe of {0} is {1} px / mask {2}, expected {3} / {4} at chroma > {5} -- the lobe boundary moved" -f `
                               $spec.White, $bit.Count, $bitMk, $bitWant.Count, $bitWant.Mask, $bitWant.Threshold)
                    break
                }

                # The lobe's own luminance span, measured on the model before any painting: this is the
                # field Get-BitModelled normalises across, so pinning it catches a repaint that keeps the
                # outline and the shade count but redistributes the light.
                $bMin = [double]::MaxValue
                $bMax = [double]::MinValue
                for ($y = 0; $y -lt $Size; $y++) {
                    for ($x = 0; $x -lt $Size; $x++) {
                        if ($bit.Mask[$y * $Size + $x] -ne 1) { continue }
                        $l = Get-Lum ($white.GetPixel($x, $y))
                        if ($l -lt $bMin) { $bMin = $l }
                        if ($l -gt $bMax) { $bMax = $l }
                    }
                }
                if ([math]::Abs($bMin - $bitWant.LumLo) -gt 0.001 -or [math]::Abs($bMax - $bitWant.LumHi) -gt 0.001) {
                    $failed = $true
                    $why    = ("the lobe of {0} spans luminance {1:F4}..{2:F4}, expected {3:F4}..{4:F4} -- the tip's shading drifted" -f `
                               $spec.White, $bMin, $bMax, $bitWant.LumLo, $bitWant.LumHi)
                    break
                }

                Test-Palette $pal "smfcore/$($spec.Palette)" $spec.Palette
                $ramp   = Get-Ramp $pal
                $result = Get-BitModelled $white $bit.Mask $ramp
                $from   = "white {0} ({1} opaque, mask {2}; lobe {3} px chroma>{4}, mask {5}) x palette {6} ({7} shades)" -f `
                          (ConvertTo-SourceLabel $spec.White), $wOp, $wMk.Substring(0, 8),
                          $bit.Count, $bit.Threshold, $bitMk.Substring(0, 8),
                          (ConvertTo-SourceLabel $spec.Palette), @($ramp).Count
                $extra  = "   palette   : {0}`n   lobe lum  : {1:F4} .. {2:F4} (normalised across the lobe only)" -f `
                          ((Get-RampHex $ramp) -join ' '), $bMin, $bMax
            } finally {
                $white.Dispose()
                $pal.Dispose()
            }
        }
        default { throw "unknown mode '$($spec.Mode)' for $id" }
    }

    if ($failed) {
        Write-Host "[$id] $why"
        $problems++
        continue
    }

    $rel = "src/main/resources/assets/smfcore/textures/$($spec.Dir)/$id.png"
    $dst = Join-Path $RepoRoot $rel
    $dir = Split-Path -Parent $dst
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }

    if ($WhatIf) {
        $tmpPath = Join-Path $env:TEMP "port-smfcore-items-whatif-$id.png"
        Save-Png $result $tmpPath
        $bytes = (Get-Item -LiteralPath $tmpPath).Length
        Remove-Item -LiteralPath $tmpPath -Force
        Write-Host ("[{0}]  mode={1}" -f $id, $spec.Mode)
        Write-Host ("   from      : {0}" -f $from)
        if ($extra) { Write-Host $extra }
        Write-Host ("   would write: {0}  {1} B  opaque={2} colours={3}" -f $rel, $bytes, (Count-Opaque $result), (Get-ColourCount $result))
        Write-Host ("   shades    : {0}" -f ((Get-PaletteHex $result) -join ' '))
        $result.Dispose()
        continue
    }

    if (Test-Path -LiteralPath $dst) { Backup-File $dst $rel }
    Save-Png $result $dst

    $len   = (Get-Item -LiteralPath $dst).Length
    $total += $len
    $op = Count-Opaque $result
    $co = Get-ColourCount $result
    Write-Host ("[{0}]  mode={1}" -f $id, $spec.Mode)
    Write-Host ("   from      : {0}" -f $from)
    if ($extra) { Write-Host $extra }
    Write-Host ("   wrote     : {0}  {1} B  opaque={2} colours={3}" -f $rel, $len, $op, $co)
    Write-Host ("   shades    : {0}" -f ((Get-PaletteHex $result) -join ' '))
    $result.Dispose()
    $written++
}

if ($WhatIf) { Write-Host "`nPORT-SMF CORE ITEMS WHATIF: $($targets.Count) target(s), nothing written"; return }

Write-Host ""
Write-Host ("PORT-SMF CORE ITEMS DONE: {0} file(s) written, {1} problems" -f $written, $problems)
if ($written -gt 0) {
    Write-Host ("  into  : src/main/resources/assets/smfcore")
    Write-Host ("  bytes : {0} B" -f $total)
    Write-Host ("  backup: {0}" -f $BackupRoot)
}
