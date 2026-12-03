# GregTech Refreshed -> MI family mapping table.
#
# Dot-sourced by build-gt-pack.ps1.
#
# Since the pack now generates its own five-tile CTM sets, this table is simply:
# casing id -> the GregTech texture that supplies its pixels.
#
# Rule agreed with the user: machine casings and pipes take GregTech's voltage-tiered
# casing set, with a dedicated GregTech casing winning where one is a closer match.

$GtVoltage = @{
    ulv = 'block/casings/voltage/ulv/side'
    lv  = 'block/casings/voltage/lv/side'
    mv  = 'block/casings/voltage/mv/side'
    hv  = 'block/casings/voltage/hv/side'
    ev  = 'block/casings/voltage/ev/side'
    iv  = 'block/casings/voltage/iv/side'
    luv = 'block/casings/voltage/luv/side'
    zpm = 'block/casings/voltage/zpm/side'
    uv  = 'block/casings/voltage/uv/side'
}

$GtSolid = @{
    steel            = 'block/casings/solid/machine_casing_solid_steel'
    clean_stainless  = 'block/casings/solid/machine_casing_clean_stainless_steel'
    stable_titanium  = 'block/casings/solid/machine_casing_stable_titanium'
    robust_tungsten  = 'block/casings/solid/machine_casing_robust_tungstensteel'
    heatproof        = 'block/casings/solid/machine_casing_heatproof'
    frostproof       = 'block/casings/solid/machine_casing_frost_proof'
    inert_ptfe       = 'block/casings/solid/machine_casing_inert_ptfe'
    bronze_plated    = 'block/casings/solid/machine_casing_bronze_plated_bricks'
    sturdy_hsse      = 'block/casings/solid/machine_casing_sturdy_hsse'
    coke_bricks      = 'block/casings/solid/machine_coke_bricks'
    primitive_bricks = 'block/casings/solid/machine_primitive_bricks'
}

$GtCoils = @{
    cupronickel    = 'block/casings/coils/machine_coil_cupronickel'
    kanthal        = 'block/casings/coils/machine_coil_kanthal'
    nichrome       = 'block/casings/coils/machine_coil_nichrome'
    hssg           = 'block/casings/coils/machine_coil_hssg'
    naquadah       = 'block/casings/coils/machine_coil_naquadah'
    superconductor = 'block/casings/coils/machine_coil_superconductor'
}

$GtPipe = @{
    bronze        = 'block/casings/pipe/machine_casing_pipe_bronze'
    steel         = 'block/casings/pipe/machine_casing_pipe_steel'
    titanium      = 'block/casings/pipe/machine_casing_pipe_titanium'
    tungstensteel = 'block/casings/pipe/machine_casing_pipe_tungstensteel'
    ptfe          = 'block/casings/pipe/machine_casing_pipe_polytetrafluoroethylene'
}

# Transparent GregTech casings. Any translucent block must use one of these, or the reskin
# turns it into a solid cube.
# 'frame' used to live here for the three scaffoldings. They no longer go through
# Write-GtCasing at all -- see tools/build-scaffoldings.ps1 -- because a frame is not a
# casing: it is two tinted layers, and the CTM set this path produced drew a border in the
# middle of a wall.
$GtTransparent = @{
    tempered_glass = 'block/casings/transparent/tempered_glass'
}

# ---------------------------------------------------------------- MI casings

$script:MiCasings = [ordered]@{
    'bronze_machine_casing'                  = $GtVoltage.ulv
    # 'steel_machine_casing' is NOT generated here any more. It now points at GregTech's
    # solid_machine_casing 32x32 sheet through smfcore:gt_ctm
    # (tools/build-gt-ctm-casing.ps1). Re-adding it would rebuild the fifteen-slice
    # athena set under casings/steel plus the single-variant blockstate that overrode it.
    # 'solid_titanium_machine_casing' is NOT generated here any more. It now points at GregTech's
    # stable_machine_casing 32x32 sheet through smfcore:gt_ctm
    # (tools/build-gt-ctm-casing.ps1). Re-adding it would rebuild the ten-slice athena set
    # under casings/solid_titanium_machine_casing plus the single-variant blockstate.
    'stainless_steel_machine_casing_pipe'    = $GtVoltage.hv
    'clean_stainless_steel_machine_casing'   = $GtSolid.clean_stainless
    # 'heatproof_machine_casing' is NOT generated here any more. It now points at
    # GregTech's own 32x32 sheet through the smfcore:gt_ctm model loader
    # (tools/build-gt-ctm-casing.ps1). Re-adding it would rebuild the five-slice
    # athena set plus the single-variant blockstate that overrode everything.
    'frostproof_machine_casing'              = $GtSolid.frostproof
    'plasma_handling_iridium_machine_casing' = $GtSolid.inert_ptfe
    'blastproof_casing'                      = $GtSolid.bronze_plated
    'bronze_plated_bricks'                   = $GtSolid.bronze_plated
    'nuclear_casing'                         = $GtSolid.robust_tungsten
    'configurable_tank'                      = $GtPipe.steel
    # No coil is generated here any more. All three (cupronickel, kanthal, superconductor)
    # read GregTech's own 32x32 sheet through tools/build-gt-ctm-coil.ps1, which also bakes
    # the bloom into an "active=true" model. Re-adding one would rebuild the athena
    # five-slice set and a single-variant blockstate over the two-state coil.
    'bronze_machine_casing_pipe'             = $GtPipe.bronze
    'steel_machine_casing_pipe'              = $GtPipe.steel
    'titanium_machine_casing_pipe'           = $GtPipe.titanium
    'iridium_machine_casing_pipe'            = $GtPipe.tungstensteel
    'nuclear_alloy_machine_casing_pipe'      = $GtPipe.tungstensteel
}

# MI's machine hulls do not have their own tile folder: their blockstates point at CTMI's
# per-voltage tile sets (lv/mv/hv/ev/superconductor). Missing these leaves the hull
# blockstates referencing textures the pack never writes, so the hulls lose their reskin.
$script:MiVoltageTilesets = [ordered]@{
    'lv'            = $GtVoltage.lv
    'mv'            = $GtVoltage.mv
    'hv'            = $GtVoltage.hv
    'ev'            = $GtVoltage.ev
    'superconductor' = $GtSolid.sturdy_hsse
}

# ---------------------------------------------------------------- EI casings

$script:EiCasings = [ordered]@{
    'polished_silver_machine_casing' = $GtVoltage.luv
    'steel_plated_bricks'            = $GtSolid.bronze_plated
    'aluminum_tesla_winding'         = $GtCoils.kanthal
    'annealed_copper_tesla_winding'  = $GtCoils.cupronickel
    'copper_tesla_winding'           = $GtCoils.cupronickel
    'electrum_tesla_winding'         = $GtCoils.nichrome
    'superconductor_tesla_winding'   = $GtCoils.naquadah
    # Model-only casing: EI's large_steel_crate model samples tiles 0/1/2 from this folder.
    'large_configurable_chest'       = 'block/storage/crates/metal_crate'
}

# ---------------------------------------------------------------- SMF Core
#
# smfcore already uses the identical five-slot convention, so only the pixels change.
# Translucent blocks (glass) take a translucent GT casing.

$script:SmfCasings = [ordered]@{
    'high_temperature_smelting_machine_casing' = $GtSolid.heatproof
    'nonconducting_casing'                     = $GtSolid.inert_ptfe
    'tempered_glass'                           = $GtTransparent.tempered_glass
    # heat_vent is not here either. It is gtceu's own block/casings/unique/heat_vent plus
    # heat_vent_bloom, living in the mod's own assets -- see tools/build-heat-vent.ps1.
    # It has no connected texture set at all: inactive is a plain cube_all and active is a
    # two-layer model whose upper layer is the 32-frame bloom animation. Routing it through
    # Write-GtCasing produced an athena five-tile set from the hv casing *and* a blockstate
    # with a single "" variant, which shadowed the mod's active=false/active=true table.
    # None of the three scaffoldings are here. Each is gtceu's
    # block/material_sets/dull/frame_gt.png plus frame_gt_secondary.png flattened and
    # tinted with that material's two colours, built by tools/build-scaffoldings.ps1.
    # Routing them through Write-GtCasing generated an athena:ctm override whose five
    # tiles repainted the outer ring with 116,116,116 -- not one of GregTech's tones --
    # and whose empty/center slots were swapped, so fully surrounded blocks drew the
    # border in the middle of a wall.
}

# Flat (non-CTM) smfcore block textures.
# There are none left. All three machine pipe casings -- steel, stainless_steel and titanium --
# now carry GregTech's pipe casing texture verbatim (machine_casing_pipe_steel, _tungstensteel
# and _titanium respectively), written by tools/build-pipe-casing.ps1 to both the mod and the
# pack. Routing any of them back through this table would overwrite the port with other art.
$script:SmfFlat = [ordered]@{ }

# Kept as an alias so older callers keep working.
$script:GtCasingSource = $script:MiCasings
