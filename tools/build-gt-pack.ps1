# Build the GregTech Refreshed resource pack for the MI family + SMF Core.
#
# Approach (matching how CTMI itself does it):
#
#   athena's simplified CTM needs exactly FIVE tiles per casing. The index assignment is
#   fixed by athena's own bytecode (CtmUtils.parseCtmMaterials, athena 4.0.6) and matches
#   CTMI, the pack this one sits on top of:
#       ctm/0.png  particle     nothing connects        <- full border
#       ctm/1.png  empty        all eight connect       <- NO border (interior block)
#       ctm/2.png  center       both sides, no diagonal <- no border + corner nubs
#       ctm/3.png  vertical     up/down connect         <- border left/right only
#       ctm/4.png  horizontal   left/right connect      <- border top/bottom only
#   athena picks "empty" via a single-quad fast path for every fully surrounded block, so
#   tile 1 must be the borderless one; get that backwards and walls draw their border in
#   the middle instead of around the outside.
#   and a blockstate with those five keys. CTMI uses this exact ordering everywhere.
#
#   So for each casing: take one GregTech texture, derive those five tiles from it, and
#   write a five-key blockstate. CTMI's optional up/down groups (tiles 5..14) are a
#   refinement and are not needed.
#
# Everything else (machine overlays, items, flat faces) is copied from CTMI, so the pack is
# a reskin rather than a re-implementation.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-gt-pack.ps1 -Clean

[CmdletBinding()]
param(
    [string]$RepoRoot = '',
    [switch]$Clean
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($RepoRoot)) {
    $here = $PSScriptRoot
    if ([string]::IsNullOrWhiteSpace($here)) { $here = Split-Path -Parent $MyInvocation.MyCommand.Definition }
    $RepoRoot = Split-Path -Parent $here
}
$RepoRoot = (Resolve-Path $RepoRoot).Path

. (Join-Path $PSScriptRoot 'gt-pack-port.ps1') -RepoRoot $RepoRoot -Clean:$Clean
. (Join-Path $PSScriptRoot 'gt-mapping.ps1')

Write-Host "GregTech source : $GtRoot"
Write-Host "Pack target     : $PackRoot"
Write-Host ''

$tilesWritten = 0
$blockstates  = 0

# ================================================================ 1. MI casings

Write-Host '[1/4] Modern Industrialization casings (5-tile athena CTM from GregTech)'

foreach ($id in $script:MiCasings.Keys) {
    $gtRel = $script:MiCasings[$id]
    $gtPath = Get-GtTexture "$gtRel.png"
    if (-not $gtPath) { Write-Host "   ! no GT source for $id ($gtRel)"; continue }

    Write-GtCasing -Namespace 'modern_industrialization' -CasingId $id `
        -GtRel $gtRel -TileRoot 'block/casings'
    $tilesWritten += 5
    $blockstates++
    Write-Host "   + $id  <-  $gtRel"
}

# ================================================================ 2. EI + IO casings

Write-Host ''
Write-Host '[2/4] Extended Industrialization casings'

foreach ($id in $script:EiCasings.Keys) {
    $gtRel = $script:EiCasings[$id]
    $gtPath = Get-GtTexture "$gtRel.png"
    if (-not $gtPath) { Write-Host "   ! no GT source for $id ($gtRel)"; continue }

    Write-GtCasing -Namespace 'extended_industrialization' -CasingId $id `
        -GtRel $gtRel -TileRoot 'block/casings'
    $tilesWritten += 5
    $blockstates++
    Write-Host "   + $id  <-  $gtRel"
}

# MI's machine hulls have no tile folder of their own; their blockstates (copied from CTMI
# further below) reference CTMI's per-voltage tile sets. Generate those, or the hulls end
# up pointing at textures the pack never writes.
foreach ($v in $script:MiVoltageTilesets.Keys) {
    $gtRel = $script:MiVoltageTilesets[$v]
    $gtPath = Get-GtTexture "$gtRel.png"
    if (-not $gtPath) { Write-Host "   ! no GT source for tileset $v ($gtRel)"; continue }
    $outDir = Join-Path $PackRoot "assets/modern_industrialization/textures/block/casings/$v/ctm"
    # The CTMI source set for this tier. It supplies the frame count and the .mcmeta for
    # animated tiers -- the superconductor tileset is an animated strip in CTMI, so without it
    # the animation would be silently flattened to a single frame.
    $ctmiDir = Join-Path $RefRoot "modern_industrialization/textures/block/casings/$v/ctm"
    # The hull blockstates are CTMI's nested three-group form, so they address tiles 5..14.
    [void](New-GtCtmSet -GtBase $gtPath -OutDir $outDir -IncludeUpDown -CtmiTileDir $ctmiDir)
    $tilesWritten += 15
    Write-Host "   + tileset $v  <-  $gtRel  (15 tiles: hull blockstates use the nested form)"
}

# Blocks the pack deliberately leaves on the mod's own artwork. Empty right now: the nuke used to be
# listed here, but the 2.5.6 jar points its lids at vanilla minecraft:block/tnt_top / tnt_bottom, so
# the pack has to ship models/block/nuke.json (written by tools/build-nuke.ps1) for any of the nuke
# textures to be sampled at all. Keep the list for the next block that needs it.
$script:DroppedFromCtmi = @(
    # The drill is being redesigned from Modern Industrialization's own art first: keeping CTMI's
    # repaint here would hide the jar texture the redesign is supposed to start from. Drop it from
    # the CTMI mirror so the pack falls back to the mod's own 553 B sprite.
    'modern_industrialization/textures/item/aluminum_drill.png'
)

# Textures the pack supplies itself and CTMI must never touch. Unlike DroppedFromCtmi these are not
# deleted from the pack either -- the file already sitting there is the deliverable. The nuclear mixed
# plate is hand painted, so copying CTMI's 26821 B repaint over it (or removing it) would throw the
# work away.
$script:KeptFromCtmi = @(
    'modern_industrialization/textures/item/mixed_plate_nuclear.png'
    # The processing array's face comes from GregTech's assembly line via
    # tools/build-processing-array-face.ps1, which runs from [post]. CTMI's repaints of EI's own flat
    # face (two 26 KB PNGs that are almost entirely iTXt) would be copied back over the port on every
    # incremental build without this, because the CTMI copy below happens long before [post].
    'extended_industrialization/textures/block/machines/processing_array/overlay_front.png'
    'extended_industrialization/textures/block/machines/processing_array/overlay_front_active.png'
)

# ================================================================ 3. other textures

Write-Host ''
Write-Host '[3/4] Machine overlays, items, flat faces (from CTMI)'

$texCount = 0
foreach ($t in @('modern_industrialization/textures',
                 'extended_industrialization/textures',
                 'industrialization_overdrive/textures')) {
    $srcDir = Join-Path $RefRoot $t
    if (-not (Test-Path $srcDir)) { continue }
    foreach ($f in (Get-ChildItem $srcDir -Recurse -File)) {
        $rel = $f.FullName.Substring($srcDir.Length).TrimStart('\','/')
        # CTM tiles are generated in steps 1, 2 and 4. Skipping CTMI's originals here is not
        # enough on its own: a casing whose generated set is smaller than CTMI's would keep
        # the leftover high-index tiles, so drop any tile file in a ctm/ directory that this
        # build did not just write.
        if ($rel -match '[\\/]ctm[\\/]') { continue }
        if ($script:DroppedFromCtmi -contains ($t + '/' + ($rel -replace '\\', '/'))) { continue }
        if ($script:KeptFromCtmi -contains ($t + '/' + ($rel -replace '\\', '/'))) { continue }

        # MI item textures are produced by tools/convert-item-textures.ps1, which reskins them
        # onto GregTech shapes. Copying CTMI's originals over them here would silently undo
        # that, so only that one directory is left to its own step. Other namespaces' item
        # textures are not converted (this round only covers modern_industrialization) and
        # must still be copied, or they vanish from the pack entirely.
        if ($t -eq 'modern_industrialization/textures' -and $rel -match '^item[\\/]') { continue }
        $dest = Join-Path $PackRoot "assets/$t/$rel"
        $dd = Split-Path -Parent $dest
        if (-not (Test-Path $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
        Copy-Item -LiteralPath $f.FullName -Destination $dest -Force
        $texCount++
    }
}
Write-Host "   copied $texCount texture file(s)"

# Models and non-casing blockstates come straight from CTMI (they need no change).
$cfgCount = 0
foreach ($kind in @('models','blockstates')) {
    foreach ($nsDir in (Get-ChildItem $RefRoot -Directory)) {
        $srcDir = Join-Path $nsDir.FullName $kind
        if (-not (Test-Path $srcDir)) { continue }
        foreach ($f in (Get-ChildItem $srcDir -Recurse -File -Filter '*.json')) {
            # Casing blockstates are generated in steps 1 / 4.
            if ($kind -eq 'blockstates' -and $script:GtCasingSource.Keys -contains $f.BaseName) { continue }
            $rel = $f.FullName.Substring($srcDir.Length).TrimStart('\','/')
            if ($script:DroppedFromCtmi -contains ($nsDir.Name + '/' + $kind + '/' + ($rel -replace '\\', '/'))) { continue }
            $dest = Join-Path $PackRoot "assets/$($nsDir.Name)/$kind/$rel"
            $dd = Split-Path -Parent $dest
            if (-not (Test-Path $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
            Copy-Item -LiteralPath $f.FullName -Destination $dest -Force
            $cfgCount++
        }
    }
}
Write-Host "   copied $cfgCount model/blockstate file(s)"

# An incremental build on an existing pack would still carry the dropped files from last time.
$droppedNow = 0
foreach ($entry in $script:DroppedFromCtmi) {
    $stale = Join-Path $PackRoot ('assets/' + $entry)
    if (Test-Path -LiteralPath $stale) {
        Remove-Item -LiteralPath $stale -Force
        $droppedNow++
    }
}
if ($droppedNow -gt 0) { Write-Host "   dropped $droppedNow file(s) the mod already supplies" }

$filled = Fill-MissingModelTextures
Write-Host "   filled $filled model texture reference(s)"

# Some casings are addressed two ways at once: a generated athena blockstate reads their
# tiles from <folder>/ctm/, while a model reads the same tiles flat from <folder>/. Mirror
# the nested set flat wherever a model asks for it. This runs after models are copied, since
# the model that needs the flat copies is what gets inspected.
$mirrored = Copy-TilesForFlatModels
Write-Host "   mirrored $mirrored tile(s) into flat layout for models"

# Item textures: rebuilt from GregTech shapes and tinted with the CTMI/MI material colour.
# This runs after the CTMI copy so the converter always sees a full set of source textures,
# and it is the only step that writes into textures/item.
Write-Host ''
Write-Host '   converting item textures to GregTech shapes...'
& (Join-Path $PSScriptRoot 'convert-item-textures.ps1') -RepoRoot $RepoRoot | Select-Object -Last 4 | ForEach-Object { Write-Host "   $_" }

# ================================================================ 4. SMF Core

Write-Host ''
Write-Host '[4/4] SMF Core casings'

foreach ($id in $script:SmfCasings.Keys) {
    $gtRel = $script:SmfCasings[$id]
    if (-not (Get-GtTexture "$gtRel.png")) {
        Write-Host "   ! no GT source for smfcore/$id ($gtRel)"
        continue
    }
    Write-GtCasing -Namespace 'smfcore' -CasingId $id -GtRel $gtRel -TileRoot 'block/casings'
    $tilesWritten += 5
    $blockstates++
    Write-Host "   + smfcore/$id  <-  $gtRel"
}

foreach ($id in $script:SmfFlat.Keys) {
    $gtPath = Get-GtTexture "$($script:SmfFlat[$id]).png"
    if (-not $gtPath) { continue }
    Copy-Texture -Source $gtPath -Namespace 'smfcore' -RelDest "textures/block/$id.png" | Out-Null
    Write-Host "   + smfcore/$id  <-  $($script:SmfFlat[$id])"
}

# ================================================================ integrity

Write-Host ''

# Drop any CTM tile no blockstate references. CTMI sometimes ships a larger set than this
# pack generates (a 10- or 15-tile set versus our 5), so a stray high-index tile can survive
# the copy steps as dead weight.
$pruned = Remove-UnreferencedTiles
Write-Host "pruned $pruned unreferenced tile(s)"

# Verify the prune did not remove anything live. A bug here silently strips every casing of
# its textures, so check the references again immediately afterwards.
$missingNow = @(Test-CtmTilesResolve)
if ($missingNow.Count -gt 0) {
    Write-Host "! $($missingNow.Count) CTM tile reference(s) no longer resolve after pruning:"
    $missingNow | Select-Object -First 5 | ForEach-Object { Write-Host "   - $_" }
    throw 'Tile pruning removed tiles that blockstates still reference.'
}
Write-Host 'CTM tile references: all resolve'

$broken = @(Test-AllBlockstateModels)
if ($broken.Count -gt 0) {
    Write-Host "! $($broken.Count) blockstate(s) reference a model that resolves nowhere:"
    $broken | Select-Object -First 10 | ForEach-Object { Write-Host "   - $_" }
} else {
    Write-Host 'blockstate model references: all resolve'
}

Write-Host ''
Write-Host '============================================================'

# smfcore:steel_scaffolding and smfcore:stainless_steel_scaffolding are NOT produced by
# the tables above. Each is GregTech's block/material_sets/dull/frame_gt.png plus
# frame_gt_secondary.png flattened and tinted with that material's two colours, written by
# tools/build-scaffoldings.ps1. Nothing here overwrites them, but a -Clean build wipes
# assets/ and would leave those blocks with no texture of their own, so re-run their
# builder whenever it exists.
$scaffoldBuilder = Join-Path $PSScriptRoot 'build-scaffoldings.ps1'
if (Test-Path $scaffoldBuilder) {
    Write-Host ''
    Write-Host '[post] scaffoldings (gtceu frame_gt + frame_gt_secondary, tinted per material, no CTM)'
    try {
        & $scaffoldBuilder | Out-Host
    } catch {
        Write-Host "   ! scaffolding builder failed: $($_.Exception.Message)"
    }
}

# Same reasoning as the scaffoldings above: the GT-sheet casings and coils are written by their
# own builders (a 32x32 sheet plus mcmeta-free MI-namespace textures, and for coils the pair of
# "active" models). A -Clean build wipes assets/ and would leave those blocks pointing at models
# that no longer exist, so re-run each builder whenever it exists.
foreach ($gtSheetBuilder in @('build-gt-ctm-casing.ps1', 'build-gt-ctm-coil.ps1', 'build-plain-casing.ps1',
        'build-vent-pipe-casing.ps1', 'build-tanks.ps1', 'build-barrels.ps1', 'build-machine-hulls.ps1',
        'build-machine-skins.ps1',
    'build-io-hatches.ps1', 'build-freezer-overlays.ps1',
        # trim-machine-face.ps1 is intentionally absent: every machine it used to crop now carries a
        # GregTech face verbatim, so its table is empty (see the comment in that script).
        'build-plasma-casing.ps1', 'tint-casings.ps1', 'build-configurable-casings.ps1',
        'build-creative-storage-unit.ps1', 'build-transformers.ps1', 'build-storage-units.ps1',
        'build-fusion-reactor.ps1', 'build-plasma-turbine-face.ps1', 'build-plain-faces.ps1',
        # GregTech's alloy blast smelter face on the fritting furnace. Writes three files into the
        # pack (idle face, 3-frame active strip, mcmeta); its two model edits live under src/, so
        # -Clean does not touch them, but the pack side has to be rebuilt.
        'build-fritting-face.ps1',
        # The same face on the large chemical bath, pack side only - that machine's model already
        # names these two sprites, so the script edits no JSON at all.
        'build-chemical-bath-face.ps1',
        # The same face on the cryogenic fractionation tower (taken from GT's large distillery).
        # Pack side only, again: the controller model already names both sprites.
        'build-cryo-tower-face.ps1',
        # GregTech's large chemical reactor face on the hyper pressure reactor. Pack side only as
        # well, and note the frame count differs: that panel is a 16x96 six frame strip run at
        # frametime 2, not the 16x48 three frame strip the three ports above share.
        'build-reactor-face.ps1',
        # GregTech's assembly line face on Extended Industrialization's processing array. Pack side
        # only - EI's controller model lives in its jar and already names both sprites - and its two
        # sprites are in $script:KeptFromCtmi above, or the CTMI copy would restore EI's flat face.
        # The panel is the same 16x48 / frametime 16 one the three ports above use.
        'build-processing-array-face.ps1',
        # Needs build-vent-pipe-casing.ps1 to have written the nuclear alloy casing first.
        'build-nuke.ps1',
        # Reads the steel pipe casing written by build-vent-pipe-casing.ps1 and the vanilla lava tile
        # in tools/_vanilla, so it has to come after that builder as well.
        'build-trash-can.ps1',
        # Needs build-machine-skins.ps1 to have written the replicator's network switch sheets first.
        'recolor-replicator.ps1',
        # Ore blocks are baked from GregTech's stone + ore/layer2 masks; -Clean restores MI's own art
        # from CTMI.zip, so this has to run again afterwards. The material porters below need -All:
        # without it they only print their discovery and write nothing.
        'port-ores.ps1 -All',
        # Same story for the blocks of raw ore: two tinted GregTech masks baked into one cube_all face.
        'port-raw-blocks.ps1 -All',
        # And the metal/gem blocks: GregTech's block + block_secondary masks, tinted with the material's
        # two colours. Same -Clean caveat.
        'port-storage-blocks.ps1 -All',
        # Turbine blades: four sampled from GregTech's own renders, two built from the white model plus
        # an ingot palette. -Clean restores MI's blade art from CTMI, so this has to run again.
        'port-blades.ps1',
        # Bolts: every one sampled from GregTech's bolt render; the ingot/dust palette fallback only
        # kicks in for materials GregTech never made a bolt for.
        'port-bolts.ps1',
        # Curved plates: GregTech has no curved plate, so the foil stands in - eight sampled from its
        # foil render, two tinted from the ingot palette, blastproof alloy kept on MI art (GregTech
        # has no such material).
        'port-curved-plates.ps1',
        # Double ingots: GregTech has none, so the white model is averaged from MI's own 25 double
        # ingots (per-pixel mean of normalised luminance) and tinted with GregTech's ingot palette.
        'port-double-ingots.ps1',
        # Drill heads: five sampled from GregTech's own renders, copper and gold tinted from the white
        # model because GregTech draws their ingots from the metallic icon set.
        'port-drill-heads.ps1',
        # Drills: MI's own sprite mirrored left/right, with the bit region rebuilt from the matching
        # drill head's palette; the shank keeps MI's grey.
        'port-drills.ps1',
        # Dusts: GregTech's dust + dust_secondary masks tinted with each material's two colours.
        # The small dusts use a separate pair of masks (dust_tiny / dust_tiny_secondary), and the
        # crushed ones borrow the purified ore item's pair (crushed / crushed_secondary).
        'port-dusts.ps1 -All',
        'port-dusts.ps1 -Kind tiny -All',
        'port-dusts.ps1 -Kind crushed -All',
        # Gears: seven straight from GregTech's 128x128 gear renders, three (copper/gold/tin) from
        # the gear masks of their own icon set, tinted with the material's two colours.
        'port-gears.ps1',
        # Ingots: GregTech's ingot + ingot_secondary + untinted ingot_overlay, and for the hot ones
        # the same three plus the pre-coloured ingot_hot_overlay glow.
        'port-ingots.ps1 -All',
        'port-ingots.ps1 -Kind hot -All',
        # Mixed ingots: three slabs stacked, painted band by band from a white model taken from MI's
        # own art (tungsten/titanium/stainless steel, and blastproof/iridium/blastproof).
        'port-mixed-ingots.ps1',
        # Plates: <material>_plate.png straight from the dump where a render exists, otherwise the
        # icon-set plate masks tinted with the material colours (or a ramp from a ported casing).
        'port-plates.ps1',
        # Doped silicon: GregTech's plate body plus Modern Industrialization's N / P badge. Needs
        # port-plates.ps1 to have written silicon_plate.png first, that file is the badge's canvas.
        'port-doped-silicon.ps1',
        # Large plates: GregTech's dense plate masks, tinted per icon set (steel uses the one dense
        # render in the dump, the MI-only alloys borrow a ported casing ramp).
        'port-large-plates.ps1',
        # Nuggets: GregTech's nugget shape per icon set (dull 46 px, metallic 41 px, shiny/bright 37 px).
        # The five uranium-family blends read the freshly ported nuggets, so they run after the rest.
        'port-nuggets.ps1',
        # Rings: GregTech's three ring layers stitched per icon set (metallic borrows shiny's overlay,
        # shiny borrows dull's). Only invar needs the tinted path, the other nine come from the dump.
        'port-rings.ps1',
        # Rods: GregTech's rod, plus the magnetic overlay stamp for the two magnetised variants. The
        # magnetic twins are built from the already ported plain rod so only the mark differs.
        'port-rods.ps1',
        # Rotors: the small `rotor` item (not turbine_rotor). Five come straight from the dump, the
        # one dull material without a render is tinted through the dull masks.
        'port-rotors.ps1',
        # Wires: GregTech has no wire item, so the ten MI wires borrow the voltage coil of their
        # tier. The coil is built from two colour families (winding and magnetic rod), and both are
        # re-hued here -- the winding with the MI material, the rod with the tier's magnetic metal.
        'port-wires.ps1',
        # Fine wire is a normal three-layer tinted item, sampled from GregTech's own render.
        'port-wires.ps1 -Kind fine',
        # Batteries: GregTech draws them as an eight frame charge animation; frame 8 (the lit one) is
        # the base and only the 13 px charge notch in its middle is repainted with the dust palette of
        # the material MI assembles that battery from. No animation ships -- MI's item model is a plain
        # item/generated with a single layer0.
        'port-batteries.ps1',
        # Buckets: MI ships 72 fluid buckets and the pack had none of them. GregTech draws 434, all
        # a clean 8x upscale, and its two alpha masks are cell-for-cell the same as MI's two groups --
        # so the liquid shape (28 cells, including the 4 MI never paints) is transplanted while MI's
        # own 118-cell body is kept byte for byte. -Clean restores MI's bucket art, so this has to
        # run again afterwards.
        'port-buckets.ps1',
        # Fluids: MI bakes shape and colour into textures/fluid/<id>_still.png at datagen time and never
        # overrides getTintColor, so the pack has to carry the finished pixels. 44 of MI's 72 fluids have
        # a GregTech counterpart -- 23 with a hand-drawn customStill (copied verbatim, since textures(true)
        # turns tint off) and 21 built from a white model times the material colour. Frame count stays
        # MI's own so the existing mcmeta keeps matching; the other 28 keep MI's texture untouched.
        'port-fluids.ps1')) {
    $parts = $gtSheetBuilder -split '\s+'
    $builderName = $parts[0]
    # Named arguments have to go in as a hashtable: splatting a plain array passes its elements
    # positionally, so "-All" would land in the first string parameter instead of binding a switch.
    $builderArgs = @{}
    for ($i = 1; $i -lt $parts.Count; $i++) {
        $token = $parts[$i]
        if (-not $token.StartsWith('-')) { continue }
        $paramName = $token.Substring(1)
        $next = if ($i + 1 -lt $parts.Count) { $parts[$i + 1] } else { $null }
        if ($null -ne $next -and -not $next.StartsWith('-')) {
            $builderArgs[$paramName] = $next
            $i++
        } else {
            $builderArgs[$paramName] = [switch]$true
        }
    }
    $builderPath = Join-Path $PSScriptRoot $builderName
    if (-not (Test-Path $builderPath)) { continue }
    Write-Host ''
    Write-Host "[post] $gtSheetBuilder (GregTech textures rebuilt from GregTech sources)"
    try {
        & $builderPath @builderArgs | Out-Host
    } catch {
        Write-Host "   ! $gtSheetBuilder failed: $($_.Exception.Message)"
    }
}

Write-Host ''
Write-Host '============================================================'
$total = (Get-ChildItem $PackRoot -Recurse -File).Count
Write-Host "files=$total  ctm_tiles=$tilesWritten  blockstates=$blockstates  textures=$texCount  configs=$cfgCount"
Write-Host 'Done.'
