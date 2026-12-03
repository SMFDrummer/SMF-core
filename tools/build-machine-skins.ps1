# Machine skins: give a Modern Industrialization machine GregTech's face set.
#
# Modern Industrialization draws a machine as a casing cube plus a few whole-face overlay
# sprites (idle and active, picked per facing by its machine loader). So the artwork can be
# swapped without touching any model JSON: we write GregTech's textures into the exact slots
# MI's own model already points at.
#
# Two details matter:
#   1. GregTech splits a face into a base layer and an `overlay_*_emissive` layer drawn with a
#      full-bright override. MI has no emissive layer, so the emissive pixels are
#      alpha-composited onto the base texture here.
#   2. A machine body is a casing, resolved through models/machine_casing/<key>.json. When
#      GregTech uses a different casing than MI (bricked bronze for the boiler, for instance)
#      the casing textures are copied as well, so only the machines using that casing change.
#
# Anything not listed keeps its MI artwork.

param(
    [string]$Name = '',
    [switch]$WhatIf
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$RepoRoot = Split-Path $PSScriptRoot -Parent
$GtTextures = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block'
$MiGenerated = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/generated/resources/assets/modern_industrialization'
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$BackupRoot = Join-Path $env:TEMP 'machine-skins-before/pack'
$Utf8 = New-Object System.Text.UTF8Encoding($false)

# MI's cutting machines declare a front panel only, while GregTech's cutter also draws a side
# panel, so those two keys have to be inserted into the copied model. Built here because the
# replacement spans lines.
$cutFrontActive = '"front_active": "modern_industrialization:block/machines/cutting_machine/overlay_front_active",'
$cutFrontActiveWithSides = $cutFrontActive + "`n" +
    '    "side": "modern_industrialization:block/machines/cutting_machine/overlay_side",' + "`n" +
    '    "side_active": "modern_industrialization:block/machines/cutting_machine/overlay_side_active",'

# Same trick for the still: MI declares front/front_active only, while GregTech's distillery paints
# the two side faces and the lid as well.
$distFrontActive = '"front_active": "modern_industrialization:block/machines/distillery/overlay_front_active",'
$distFrontActiveFull = $distFrontActive + "`n" +
    '    "side": "modern_industrialization:block/machines/distillery/overlay_side",' + "`n" +
    '    "side_active": "modern_industrialization:block/machines/distillery/overlay_side_active",' + "`n" +
    '    "top": "modern_industrialization:block/machines/distillery/overlay_top",' + "`n" +
    '    "top_active": "modern_industrialization:block/machines/distillery/overlay_top_active",'

# The wiremill is the mirror case: MI already declares front/front_active and top/top_active, while
# GregTech also paints the two side faces, so only the two side keys get inserted.
$wmFrontActive = '"front_active": "modern_industrialization:block/machines/wiremill/overlay_front_active",'
$wmFrontActiveFull = $wmFrontActive + "`n" +
    '    "side": "modern_industrialization:block/machines/wiremill/overlay_side",' + "`n" +
    '    "side_active": "modern_industrialization:block/machines/wiremill/overlay_side_active",'

# Water pumps need a different slot set: MI's generated models declare front/front_active and a
# top_active as well, but GregTech draws the very same panel on all four sides and a pipe mouth on
# the lid, so those three keys are simply dropped by writing the model out by hand.
$pumpModel = @'
{
  "casing": "CASING",
  "default_overlays": {
    "fluid_auto": "modern_industrialization:block/overlays/fluid_auto",
    "item_auto": "modern_industrialization:block/overlays/item_auto",
    "output": "modern_industrialization:block/overlays/output",
    "side": "modern_industrialization:block/machines/water_pump/overlay_side",
    "side_active": "modern_industrialization:block/machines/water_pump/overlay_side_active",
    "top": "modern_industrialization:block/machines/water_pump/overlay_top"
  },
  "loader": "modern_industrialization:machine"
}
'@
$pumpModelBronze = $pumpModel.Replace('CASING', 'bronze')
$pumpModelSteel = $pumpModel.Replace('CASING', 'steel')

# lv_pump is static: a pump relief on the sides and a screen on the lid. Its own folder keeps the
# electric pump from inheriting the steam panels above.
$pumpModelElectric = @'
{
  "casing": "lv",
  "default_overlays": {
    "fluid_auto": "modern_industrialization:block/overlays/fluid_auto",
    "item_auto": "modern_industrialization:block/overlays/item_auto",
    "output": "modern_industrialization:block/overlays/output",
    "side": "modern_industrialization:block/machines/electric_water_pump/overlay_side",
    "top": "modern_industrialization:block/machines/electric_water_pump/overlay_top",
    "top_active": "modern_industrialization:block/machines/electric_water_pump/overlay_top_active"
  },
  "loader": "modern_industrialization:machine"
}
'@

# smfcore:large_electrolyzer keeps GregTech's slot set: the casing is smfcore:nonconducting_casing
# (already GregTech's connected texture) and the only overlay is the shared front screen. MI's own
# model also painted the four sides, which would cover the casing, so those keys are dropped here.
$largeElectrolyzerModel = @'
{
  "casing": "smfcore:nonconducting_casing",
  "default_overlays": {
    "fluid_auto": "modern_industrialization:block/overlays/fluid_auto",
    "front": "smfcore:block/machines/large_electrolyzer/overlay_front",
    "front_active": "smfcore:block/machines/large_electrolyzer/overlay_front_active",
    "item_auto": "modern_industrialization:block/overlays/item_auto",
    "output": "modern_industrialization:block/overlays/output"
  },
  "loader": "modern_industrialization:machine"
}
'@

# MI's three diesel generators are built with hasFacing = false
# (GeneratorMachineBlockEntity(..., "lv_diesel_generator", false, ...) -> OrientationComponent.Params
# .noFacing(false, false)), so frontDirection is null and MI's front panel is painted on the north
# face wherever the machine is placed. GregTech's combustion engine has no such panel at all - its
# body is a bare voltage casing with a single animated lid - so the two keys are dropped rather than
# repainted. What is left is the casing, the top pair (ported from GregTech) and the output face,
# which keeps the pipe-and-red-ring plate every other small MI machine already uses.
$dieselGeneratorModel = @'
{
  "casing": "CASING",
  "default_overlays": {
    "output": "modern_industrialization:block/overlays/output",
    "top": "modern_industrialization:block/machines/diesel_generator/overlay_top",
    "top_active": "modern_industrialization:block/machines/diesel_generator/overlay_top_active"
  },
  "loader": "modern_industrialization:machine"
}
'@
$dieselGeneratorModelLv = $dieselGeneratorModel.Replace('CASING', 'lv')
$dieselGeneratorModelMv = $dieselGeneratorModel.Replace('CASING', 'mv')
$dieselGeneratorModelHv = $dieselGeneratorModel.Replace('CASING', 'hv')

# MI's large diesel generator is a titanium-cased multiblock, and the controller is repainted with the
# titanium pipe casing to match the walls around it. Its front panel lived in the shared
# small-generator folder, so it moves into a folder of its own to stop the three single-block
# generators from inheriting the big screen.
$largeDieselGeneratorModel = @'
{
  "casing": "titanium_machine_casing_pipe",
  "default_overlays": {
    "fluid_auto": "modern_industrialization:block/overlays/fluid_auto",
    "front": "modern_industrialization:block/machines/large_diesel_generator/overlay_front",
    "front_active": "modern_industrialization:block/machines/large_diesel_generator/overlay_front_active",
    "item_auto": "modern_industrialization:block/overlays/item_auto",
    "output": "modern_industrialization:block/overlays/output"
  },
  "loader": "modern_industrialization:machine"
}
'@

# smfcore's large gas generator is the same story: stainless steel pipe shell, GregTech's extreme
# combustion engine face. Its overlays already live under one GregTech folder, so only the casing
# key and the art change - the slot set stays exactly as it was.
$largeGasGeneratorModel = @'
{
  "casing": "stainless_steel_machine_casing_pipe",
  "default_overlays": {
    "fluid_auto": "modern_industrialization:block/overlays/fluid_auto",
    "front": "smfcore:block/machines/large_gas_generator/overlay_front",
    "front_active": "smfcore:block/machines/large_gas_generator/overlay_front_active",
    "item_auto": "modern_industrialization:block/overlays/item_auto",
    "output": "modern_industrialization:block/overlays/output"
  },
  "loader": "modern_industrialization:machine"
}
'@

# The three single-block steam turbines share one overlay folder, so one pair of textures serves all of
# them; only the casing key differs. GregTech's rotor sits on the side faces, but MI only ever draws a
# front overlay on these machines, so the rotor becomes the front. The output slot is repointed from
# MI's little arrow to the shared small-machine pipe plate, since the wrench-selected face needs to look
# like the other single blocks.
$steamTurbineModel = @'
{
  "casing": "CASING",
  "default_overlays": {
    "front": "modern_industrialization:block/machines/steam_turbine/overlay_front",
    "front_active": "modern_industrialization:block/machines/steam_turbine/overlay_front_active",
    "output": "modern_industrialization:block/overlays/output"
  },
  "loader": "modern_industrialization:machine"
}
'@
$steamTurbineModelLv = $steamTurbineModel.Replace('CASING', 'lv')
$steamTurbineModelMv = $steamTurbineModel.Replace('CASING', 'mv')
$steamTurbineModelHv = $steamTurbineModel.Replace('CASING', 'hv')

# The replicator keeps MI's overlay slots but swaps two things:
#   casing          superconductor -> plasma_handling_iridium_machine_casing, whose machine-casing
#                   model in this pack is smfcore:gt_ctm with both an idle and an active sheet, so the
#                   shell picks up the same RGB cycle the plain casing block has while the machine runs
#   side overlays   dropped entirely, so the face that GregTech's network switch shows is the only
#                   overlay left and it turns with the machine instead of being repeated on four sides
$replicatorModel = @'
{
  "casing": "plasma_handling_iridium_machine_casing",
  "default_overlays": {
    "fluid_auto": "modern_industrialization:block/overlays/fluid_auto",
    "front": "modern_industrialization:block/machines/replicator/overlay_front",
    "front_active": "modern_industrialization:block/machines/replicator/overlay_front_active",
    "item_auto": "modern_industrialization:block/overlays/item_auto",
    "output": "modern_industrialization:block/overlays/output"
  },
  "loader": "modern_industrialization:machine"
}
'@

$Table = [ordered]@{

    # gtceu:lv_assembler -> MI assembler. Body is the LV voltage casing; one front panel and
    # one top vent, and the running front is a 19-frame animation.
    'assembler' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'machines/assembler'
        OutDir = 'textures/block/machines/assembler'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = 'DC1B540F1C2549E29D60A919FBE9E922'
               Emissive = 'overlay_front_emissive.png' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = '8908BD046F94C59821910CEAEA4817B9'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta   = 'overlay_front_active.png.mcmeta' }
            @{ Out = 'overlay_top.png'
               Src = 'overlay_top.png'
               Md5 = '3ECA153C2E1058B13EFB0F2F77920F51'
               Emissive = 'overlay_top_emissive.png' }
            @{ Out = 'overlay_top_active.png'
               Src = 'overlay_top_active.png'
               Md5 = '991DACA5CE060F32083DD6A1F0C58C43'
               Emissive = 'overlay_top_active_emissive.png' }
        )
        # MI resolves the `lv` casing through models/machine_casing/lv.json -> the
        # basic_machine_hull block model, whose north face now carries the animated energy
        # ring. Flatten it so the ring stays on the hull block and not on every LV machine.
        CasingModel = @{ Key = 'lv'; Hull = 'basic_machine_hull' }
    }

    # gtceu:lp_steam_solid_boiler (bronze) and gtceu:hp_steam_solid_boiler (steel) share one
    # front overlay: the coal hatch, dark while idle and full of fire while running. Both MI
    # boilers point at the single textures/block/machines/boiler slot, so one entry covers
    # both; only the body casing differs (bricked bronze vs bricked steel).
    'boiler' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'generators/boiler/coal'
        OutDir = 'textures/block/machines/boiler'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = 'F79BD802F1B423189132C04F93B6FA54'
               Emissive = 'overlay_front_emissive.png' }
            # GregTech ships the burning grate as a single still frame (its frametime:3
            # metadata sits on a 16px-tall image, so nothing actually animates). MI's own
            # boiler used to flicker, so the fire pixels are given a seamless loop here.
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = 'D047830CC13A74C782483BD8AFB2CAE3'
               Emissive = 'overlay_front_active_emissive.png'
               Flicker  = @{ Frames = 8; FrameTime = 2; Amount = 0.35 } }
        )
        Copies = @(
            @{ Out = 'textures/block/casings/bricked_bronze.png'
               Src = 'casings/steam/bricked_bronze/side.png'
               Md5 = 'B4CC0A0EA8F6D7658F59674D8D650178' }
            @{ Out = 'textures/block/casings/bricked_bronze_top.png'
               Src = 'casings/steam/bricked_bronze/top.png'
               Md5 = 'C684D95FA03F8A90E7B43F133CCCCF02' }
            @{ Out = 'textures/block/casings/bricked_bronze_bottom.png'
               Src = 'casings/steam/bricked_bronze/bottom.png'
               Md5 = '596AC6B2CEA99B220DB6D9B54C786571' }
            @{ Out = 'textures/block/casings/bricked_steel.png'
               Src = 'casings/steam/bricked_steel/side.png'
               Md5 = 'DCEAE6901BDD1FA05405C0682D8F53E4' }
            @{ Out = 'textures/block/casings/bricked_steel_top.png'
               Src = 'casings/steam/bricked_steel/top.png'
               Md5 = 'E949854319876E7C730A9CC10952E116' }
            @{ Out = 'textures/block/casings/bricked_steel_bottom.png'
               Src = 'casings/steam/bricked_steel/bottom.png'
               Md5 = 'EFE2F63CFCC031E54E557829151479F0' }
        )
    }

    # gtceu:bronze_large_boiler -> MI large_steam_boiler and advanced_large_steam_boiler.
    # Both MI multiblocks share the one textures/block/machines/large_boiler slot (their
    # block models are byte identical), so a single entry repaints both. GregTech's running
    # front is a 3 frame strip (frametime 16) with its own emissive strip, so the metadata
    # is copied verbatim from the source instead of being written by hand.
    'large_boiler' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/generator/large_bronze_boiler'
        OutDir = 'textures/block/machines/large_boiler'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = '75AE1194C9A78108C3DADA95E689C5AC'
               Emissive = 'overlay_front_emissive.png' }
            # GregTech ships three identical frames here - its flame is drawn on the firebox
            # blocks of the multiblock, not on the controller face - so the cold window
            # (x 4..11, y 4..7, the 25,25,25 panel) is filled with an animated fire bed.
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = 'A2627D3605A54EEC624C67F16EB45274'
               Emissive = 'overlay_front_active_emissive.png'
               Fire     = @{ Frames = 12; FrameTime = 2; X0 = 4; X1 = 11; Y0 = 4; Y1 = 7 } }
            # The advanced boiler burns blue. The two MI blocks share one texture slot, so the
            # blue strip lives next to the orange one and only the advanced model points at it.
            @{ Out = 'overlay_front_active_blue.png'
               Src = 'overlay_front_active.png'
               Md5 = 'A2627D3605A54EEC624C67F16EB45274'
               Emissive = 'overlay_front_active_emissive.png'
               Fire     = @{ Frames = 12; FrameTime = 2; X0 = 4; X1 = 11; Y0 = 4; Y1 = 7; Palette = 'blue' } }
            # The two high pressure boilers are built out of clean stainless, so GregTech's bronze
            # face would put a tan panel on a grey body. They take GregTech's *steel* boiler face
            # instead (its window sits at the very same x4..11 / y4..7), and only the flame tells
            # the tiers apart: a red one and a violet one.
            @{ Out = 'overlay_front_stainless.png'
               GtDir = 'multiblock/generator/large_steel_boiler'
               Src = 'overlay_front.png'
               Md5 = '76C9C7B51412ACA35F6222E79B982134'
               Emissive = 'overlay_front_emissive.png' }
            @{ Out = 'overlay_front_active_red.png'
               GtDir = 'multiblock/generator/large_steel_boiler'
               Src = 'overlay_front_active.png'
               Md5 = '88572B1446257EA8B7EC2C9A6643CD7C'
               Emissive = 'overlay_front_active_emissive.png'
               Fire     = @{ Frames = 12; FrameTime = 2; X0 = 4; X1 = 11; Y0 = 4; Y1 = 7; Palette = 'red' } }
            @{ Out = 'overlay_front_active_purple.png'
               GtDir = 'multiblock/generator/large_steel_boiler'
               Src = 'overlay_front_active.png'
               Md5 = '88572B1446257EA8B7EC2C9A6643CD7C'
               Emissive = 'overlay_front_active_emissive.png'
               Fire     = @{ Frames = 12; FrameTime = 2; X0 = 4; X1 = 11; Y0 = 4; Y1 = 7; Palette = 'purple' } }
        )
        # All four MI boilers point at one of two shared slots upstream, so each one that has to
        # differ needs its own model: the advanced burns blue, and the high pressure pair keeps
        # the stainless casing but takes the red and violet flame respectively.
        ModelFile = @(
            @{ Out = 'models/block/advanced_large_steam_boiler.json'
               Casing = 'bronze_plated_bricks'
               Front = 'modern_industrialization:block/machines/large_boiler/overlay_front'
               FrontActive = 'modern_industrialization:block/machines/large_boiler/overlay_front_active_blue' }
            @{ Out = 'models/block/high_pressure_large_steam_boiler.json'
               Casing = 'clean_stainless_steel_machine_casing'
               Front = 'modern_industrialization:block/machines/large_boiler/overlay_front_stainless'
               FrontActive = 'modern_industrialization:block/machines/large_boiler/overlay_front_active_red' }
            @{ Out = 'models/block/high_pressure_advanced_large_steam_boiler.json'
               Casing = 'clean_stainless_steel_machine_casing'
               Front = 'modern_industrialization:block/machines/large_boiler/overlay_front_stainless'
               FrontActive = 'modern_industrialization:block/machines/large_boiler/overlay_front_active_purple' }
        )
        # MI's own "_advanced" pair was only ever used by the two high pressure boilers. They now
        # draw the ported face like the other two, so those two leftovers would just sit in the
        # pack unreferenced (and build-gt-pack -Clean would copy them back from CTMI).
        Dead = @(
            'textures/block/machines/large_boiler/overlay_front_advanced.png'
            'textures/block/machines/large_boiler/overlay_front_active_advanced.png'
        )
    }

    # gtceu:lp_steam_compressor / hp_steam_compressor / <tier>_compressor -> the MI compressors
    # bronze, steel and electric. GregTech draws all sixteen of its compressors from the single
    # gtceu:block/machines/compressor folder, so one repainted copy serves the three MI machines
    # too. They also all share MI's original folder, so the retouched panels go into a folder of
    # their own and the three models are repointed at it.
    'compressor' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'machines/compressor'
        OutDir = 'textures/block/machines/compressor_gt'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = '545B04B4131D882DC7665BACF98FDD38'
               Emissive = 'overlay_front_emissive.png' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = '9D7C748D460711BBC5B47A62FD3E79AA'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta   = 'overlay_front_active.png.mcmeta' }
            @{ Out = 'overlay_side.png'
               Src = 'overlay_side.png'
               Md5 = '0D316647790A41C211D42B31ED9A6C46'
               Emissive = 'overlay_side_emissive.png' }
            @{ Out = 'overlay_side_active.png'
               Src = 'overlay_side_active.png'
               Md5 = '54FB563BA7411B8A80168B6F235B568F'
               Emissive = 'overlay_side_active_emissive.png'
               Mcmeta   = 'overlay_side_active.png.mcmeta' }
            # GregTech's idle and running top panels are the same 126 byte sprite, and both are
            # completely transparent - its compressor has no top panel at all.
            @{ Out = 'overlay_top.png'
               Src = 'overlay_top.png'
               Md5 = '7C0BA03E961C7A7481E8F330971BEEFD'
               Emissive = 'overlay_top_emissive.png' }
            @{ Out = 'overlay_top_active.png'
               Src = 'overlay_top_active.png'
               Md5 = '7C0BA03E961C7A7481E8F330971BEEFD'
               Emissive = 'overlay_top_active_emissive.png' }
        )
        # The MI models carry nine overlays; rather than regenerate them, copy each and swap the
        # folder, so side/top/auto/output keep pointing where MI expects them.
        ModelFile = @(
            @{ Out     = 'models/block/bronze_compressor.json'
               From    = 'models/block/bronze_compressor.json'
               Replace = @{ From = 'block/machines/compressor/'
                            To   = 'block/machines/compressor_gt/' } }
            @{ Out     = 'models/block/steel_compressor.json'
               From    = 'models/block/steel_compressor.json'
               Replace = @{ From = 'block/machines/compressor/'
                            To   = 'block/machines/compressor_gt/' } }
            @{ Out     = 'models/block/electric_compressor.json'
               From    = 'models/block/electric_compressor.json'
               Replace = @{ From = 'block/machines/compressor/'
                            To   = 'block/machines/compressor_gt/' } }
        )
    }

    # gtceu:lv_cutter ... uxv_cutter (and the large cutter's controller) -> the MI cutting
    # machines bronze / steel / electric. GregTech's fourteen cutters all draw from the single
    # gtceu:block/machines/cutter folder, and MI's three cutting machines already share one
    # folder that nothing else uses, so the panels are simply written over MI's own.
    'cutting_machine' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'machines/cutter'
        OutDir = 'textures/block/machines/cutting_machine'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = '6E605012DDF769B4F078A1258CF66BCE' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = '9333CC2FF2B6217E3C58A00D3AD52817'
               Mcmeta = 'overlay_front_active.png.mcmeta' }
            @{ Out = 'overlay_side.png'
               Src = 'overlay_side.png'
               Md5 = 'CBBB3AB3A792E44008F6051F3F27C20D' }
            @{ Out = 'overlay_side_active.png'
               Src = 'overlay_side_active.png'
               Md5 = '76109519B5DE7CCABDD5787A360EDFD6'
               Mcmeta = 'overlay_side_active.png.mcmeta' }
        )
        # The MI models only declare front and front_active; GregTech's cutter also has side
        # panels, so those two keys are inserted into the copies.
        ModelFile = @(
            @{ Out     = 'models/block/bronze_cutting_machine.json'
               From    = 'models/block/bronze_cutting_machine.json'
               Replace = @{ From = $cutFrontActive; To = $cutFrontActiveWithSides } }
            @{ Out     = 'models/block/steel_cutting_machine.json'
               From    = 'models/block/steel_cutting_machine.json'
               Replace = @{ From = $cutFrontActive; To = $cutFrontActiveWithSides } }
            @{ Out     = 'models/block/electric_cutting_machine.json'
               From    = 'models/block/electric_cutting_machine.json'
               Replace = @{ From = $cutFrontActive; To = $cutFrontActiveWithSides } }
        )
    }

    # gtceu:lp_steam_furnace / hp_steam_furnace -> MI bronze_furnace / steel_furnace. GregTech
    # draws both steam furnaces from one panel folder and only changes the body: bricked bronze
    # for the low pressure one, bricked steel for the high pressure one. MI's own two machines
    # likewise share this folder, so the panels go straight over MI's copy and only the casing
    # key changes - MI already has matching bricked_bronze / bricked_steel casings (the large
    # boiler entry above wrote GregTech's brick art into them).
    'furnace' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'machines/furnace'
        OutDir = 'textures/block/machines/furnace'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = 'A5DF2D55180B42B5B6016CD0D19AF2CF'
               Emissive = 'overlay_front_emissive.png' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = '2C7FF0AD0FF6EDFD46361332A1340E6B'
               Emissive = 'overlay_front_active_emissive.png' }
        )
        ModelFile = @(
            @{ Out     = 'models/block/bronze_furnace.json'
               From    = 'models/block/bronze_furnace.json'
               Replace = @{ From = '"casing": "bronze",'; To = '"casing": "bricked_bronze",' } }
            @{ Out     = 'models/block/steel_furnace.json'
               From    = 'models/block/steel_furnace.json'
               Replace = @{ From = '"casing": "steel",'; To = '"casing": "bricked_steel",' } }
        )
    }

    # gtceu:lv_electric_furnace ... -> MI electric_furnace. Same base panel as the steam
    # furnaces, but a different emissive pass over it, so it needs a folder of its own; the body
    # stays on the LV casing, exactly like GregTech's.
    'electric_furnace' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'machines/electric_furnace'
        OutDir = 'textures/block/machines/electric_furnace'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = 'A5DF2D55180B42B5B6016CD0D19AF2CF'
               Emissive = 'overlay_front_emissive.png' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = '2C7FF0AD0FF6EDFD46361332A1340E6B'
               Emissive = 'overlay_front_active_emissive.png' }
        )
        ModelFile = @(
            @{ Out     = 'models/block/electric_furnace.json'
               From    = 'models/block/electric_furnace.json'
               Replace = @{ From = 'block/machines/furnace/'
                            To   = 'block/machines/electric_furnace/' } }
        )
    }

    # All fifteen GregTech macerators (lp_steam .. opv) share machines/macerator, so one repaint
    # serves all three MI macerators at once.  The casings stay exactly as MI has them: none of the
    # three recipes asks for bricks, so 'bronze' / 'steel' / 'lv' are all left alone and no model is
    # rewritten (unlike the furnaces, whose GregTech bodies really are bricked steam casings).
    # GregTech's four _emissive sheets here are fully transparent (0 opaque pixel), so they are
    # deliberately not merged - the base images already carry every lit pixel.
    'macerator' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'machines/macerator'
        OutDir = 'textures/block/machines/macerator'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = 'FA003A7A89EC3AA45C2CB0A664E9CAD3' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = '4B0AD68C11E0FD9521B80690B418D38E'
               Mcmeta = 'overlay_front_active.png.mcmeta' }
            @{ Out = 'overlay_top.png'
               Src = 'overlay_top.png'
               Md5 = '0DA0B92A7DC78DC5745BFAA5F9C3A363' }
            @{ Out = 'overlay_top_active.png'
               Src = 'overlay_top_active.png'
               Md5 = '3B64DE1772EC21252677B8D56750A3D6'
               Mcmeta = 'overlay_top_active.png.mcmeta' }
        )
    }

    # Thirteen GregTech mixers (lv .. opv) share machines/mixer.  GregTech has no steam mixer at
    # all, but all three MI mixers take the same electric panels - only their casings differ, and
    # those stay exactly as MI has them ('bronze' / 'steel' / 'lv'), so no model is rewritten.
    # machines/mixer has no _emissive sheet, and its overlay_back pair is fully transparent
    # (75 B, 0 opaque pixel), so MI not declaring a 'back' slot makes no visual difference.
    'mixer' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'machines/mixer'
        OutDir = 'textures/block/machines/mixer'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = '4351B9AD927F9D3C8CABE9B488694D22' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = 'B796E4DCB18C8DB7F926D3BE609560C0'
               Mcmeta = 'overlay_front_active.png.mcmeta' }
            @{ Out = 'overlay_side.png'
               Src = 'overlay_side.png'
               Md5 = 'E0C29CE5D438DC868520DDC6F054ACBC' }
            @{ Out = 'overlay_side_active.png'
               Src = 'overlay_side_active.png'
               Md5 = '79F875525B1BC31DBAD8756289ABA8A0'
               Mcmeta = 'overlay_side_active.png.mcmeta' }
            @{ Out = 'overlay_top.png'
               Src = 'overlay_top.png'
               Md5 = 'B5A1DB133F78C85EA72EEDA1263EF577' }
            @{ Out = 'overlay_top_active.png'
               Src = 'overlay_top_active.png'
               Md5 = '6204E6265AFE88781B481DC217475537'
               Mcmeta = 'overlay_top_active.png.mcmeta' }
        )
    }

    # GregTech's centrifuge front and side use the very same two images (identical MD5) and its
    # back overlay is a fully transparent 75 B placeholder, so MI's six slots map straight across
    # and 'back' is simply left unset. All three active sheets are four frames at frametime 1.
    'centrifuge' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'machines/centrifuge'
        OutDir = 'textures/block/machines/centrifuge'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = '1E79EE0966980A32FE2383F758C314BE' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = '6AA40810BB1C6D19321B8487C02AA34E'
               Mcmeta = 'overlay_front_active.png.mcmeta' }
            @{ Out = 'overlay_side.png'
               Src = 'overlay_side.png'
               Md5 = '1E79EE0966980A32FE2383F758C314BE' }
            @{ Out = 'overlay_side_active.png'
               Src = 'overlay_side_active.png'
               Md5 = '6AA40810BB1C6D19321B8487C02AA34E'
               Mcmeta = 'overlay_side_active.png.mcmeta' }
            @{ Out = 'overlay_top.png'
               Src = 'overlay_top.png'
               Md5 = '370010E8B6120DBBAEF91C8166518F21' }
            @{ Out = 'overlay_top_active.png'
               Src = 'overlay_top_active.png'
               Md5 = '02A0B2A095E7BA33DA37BC9B8BA15AF0'
               Mcmeta = 'overlay_top_active.png.mcmeta' }
        )
    }

    # The coke oven is a multiblock on both sides, and MI builds its own out of vanilla bricks while
    # GregTech uses machine_coke_bricks, so only the controller's machine face is ported here and the
    # casing stays untouched. GregTech's idle face is a full 16x16 opaque brick panel, so painting it
    # on would hide the mod's own bricks: the brick pixels are dropped and the neutral ones survive as
    # a translucent grey mask instead, letting the casing read through the recess. The fire is written
    # opaque afterwards because it is the light source, not another grey.
    'coke_oven' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/coke_oven'
        OutDir = 'textures/block/machines/coke_oven'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = 'D6C36487D766654D2B1D5B085C817EB7'
               GreyMask = @{ ChromaMax = 25; LumCavity = 45; AlphaCavity = 190; AlphaFrame = 140 } }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = 'AE5DCA18013FAB131AF068B7F1C76E54'
               Emissive = 'overlay_front_active_emissive.png'
               GreyMask = @{ ChromaMax = 25; LumCavity = 45; AlphaCavity = 190; AlphaFrame = 140; KeepColoured = $true } }
        )
    }

    # The chemical reactor only ever shows a front face in GregTech as well, so MI's two slots map
    # straight across. Its idle emissive layer is empty, but the six running frames carry 39 glow
    # pixels each, which have to be baked into the sheet or the reaction bubble loses its light.
    'chemical_reactor' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'machines/chemical_reactor'
        OutDir = 'textures/block/machines/chemical_reactor'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = 'CCB16A63249B32FB50E64346BDC92822' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = '778AF5AF1E80C33591C5B8D2C6214FAD'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta = 'overlay_front_active.png.mcmeta' }
        )
    }

    # gtceu:large_brewer is one of the Gregicality multiblocks, so its face lives under
    # multiblock/gcym/ rather than multiblock/ - and all twenty-four of them share the very same
    # screen (one distinct overlay_front.png across the whole folder), which is why the machine
    # reads as a generic large-machine terminal. MI's heat exchanger declares front/front_active
    # only, so just the two overlays are ported and the casing stays as it is. GregTech also ships
    # a paused pair, but MI has no paused state to put it in, so those two files are left alone.
    'heat_exchanger' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/gcym/large_brewer'
        OutDir = 'textures/block/machines/heat_exchanger'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = '5BA676BE123E0013C65C10C01B160879'
               Emissive = 'overlay_front_emissive.png' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = '457B96DB54982121C51F2B8456E297D6'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta = 'overlay_front_active.png.mcmeta' }
        )
    }

    # gtceu:lv_distillery -> MI distillery. GregTech's still paints three panels (front, the two side
    # faces, the lid) plus emissive layers; MI's model declares front/front_active only, so the side
    # and top keys are inserted. The casing itself is left alone: MI's inherited LV body stays.
    'distillery' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'machines/distillery'
        OutDir = 'textures/block/machines/distillery'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Emissive = 'overlay_front_emissive.png'
               Md5 = '63111D81520C5D6846BE149E5FBC7810' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta = 'overlay_front_active.png.mcmeta'
               Md5 = 'A257F39A99E52A5046A34621CA8C005F' }
            @{ Out = 'overlay_side.png'
               Src = 'overlay_side.png'
               Md5 = '8609AAEDAD35AA03DA2AED605206C96E' }
            @{ Out = 'overlay_side_active.png'
               Src = 'overlay_side_active.png'
               Emissive = 'overlay_side_active_emissive.png'
               Md5 = '71E36C0295168E5EB43DB2B7BB9D34D4' }
            @{ Out = 'overlay_top.png'
               Src = 'overlay_top.png'
               Md5 = '4DC64EE21B9A9AA0BCE5B48109455DBF' }
            @{ Out = 'overlay_top_active.png'
               Src = 'overlay_top_active.png'
               Emissive = 'overlay_top_active_emissive.png'
               Md5 = '44DA170B74386A47579DC6AC67D3196D' }
        )
        ModelFile = @(
            @{ Out     = 'models/block/distillery.json'
               From    = 'models/block/distillery.json'
               Replace = @{ From = $distFrontActive; To = $distFrontActiveFull } }
        )
    }

    # gtceu:distillation_tower -> MI distillation_tower. Both are multiblocks with one front panel
    # (GregTech reuses its shared 16x16 screen sheet here), so this is a straight two file swap and
    # MI's own clean stainless body stays untouched.
    'distillation_tower' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/distillation_tower'
        OutDir = 'textures/block/machines/distillation_tower'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Emissive = 'overlay_front_emissive.png'
               Md5 = '5BA676BE123E0013C65C10C01B160879' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta = 'overlay_front_active.png.mcmeta'
               Md5 = '457B96DB54982121C51F2B8456E297D6' }
        )
    }

    # GregTech has exactly one steam pump. Its whole face set is a single four-frame sheet
    # (16x64, frametime 1) drawn on the front only, so MI gets it on all four sides: the first
    # frame fills 'side' and the whole strip fills 'side_active', which makes the animation run
    # only while the machine actually works. The lid takes the 6x6 pipe mouth that every hatch
    # shows before an IO face is chosen.
    'water_pump' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/primitive_pump'
        OutDir = 'textures/block/machines/water_pump'
        Files  = @(
            @{ Out = 'overlay_side.png'
               Src = 'overlay_front.png'
               Md5 = 'ED3A8BBE78B6C9A352BE0E6B4CF721F7'
               Frame0 = $true }
            @{ Out = 'overlay_side_active.png'
               Src = 'overlay_front.png'
               Md5 = 'ED3A8BBE78B6C9A352BE0E6B4CF721F7'
               Mcmeta = 'overlay_front.png.mcmeta' }
            @{ Out = 'overlay_top.png'
               GtSrc = 'overlay/machine/overlay_pipe.png'
               Md5 = 'DA106BA66AAB8FCEDCC43A1AF4AD27A9'
               Crop = @{ X = 5; Y = 5; W = 6; H = 6 } }
        )
        ModelFile = @(
            @{ Out = 'models/block/bronze_water_pump.json'; Literal = $pumpModelBronze }
            @{ Out = 'models/block/steel_water_pump.json'; Literal = $pumpModelSteel }
        )
    }

    # lv_pump has no active artwork: the sides are a static pump relief and the lid is a screen.
    # GregTech animates only the glow on that lid (a static plate under a four-frame screen_emissive
    # sheet), so the still plate becomes 'top' and the same plate merged with each glow frame
    # becomes 'top_active', which is what makes the lid come alive only while the pump runs.
    'electric_water_pump' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'overlay/machine'
        OutDir = 'textures/block/machines/electric_water_pump'
        Files  = @(
            @{ Out = 'overlay_side.png'
               Src = 'overlay_adv_pump.png'
               Md5 = '51946EDAA399026783720DEB0BFC3B00' }
            @{ Out = 'overlay_top.png'
               Src = 'overlay_screen.png'
               Md5 = 'C98C092F4ED08B1129F2456BFCE4A2A2'
               Emissive = 'overlay_screen_emissive.png'
               Frame0 = $true }
            # GregTech animates only the glow on this lid, under a static plate. MI's top slot is
            # static, so the idle face keeps frame 0 and this four frame strip is only shown while
            # the pump runs (top_active).
            @{ Out = 'overlay_top_active.png'
               Src = 'overlay_screen.png'
               Md5 = 'C98C092F4ED08B1129F2456BFCE4A2A2'
               Emissive = 'overlay_screen_emissive.png'
               Mcmeta = 'overlay_screen_emissive.png.mcmeta' }
        )
        ModelFile = @(
            @{ Out = 'models/block/electric_water_pump.json'; Literal = $pumpModelElectric }
        )
    }

    # GregTech's blast furnace is a heatproof body with a single front plate, and that body is the
    # very casing this pack already ported, so only the two front plates change. GregTech draws
    # both of them as one still frame while MI animated the running one, so that animation goes
    # away rather than freezing; the 14 / 38 glow pixels are baked into the base sheets and MI's
    # leftover .mcmeta is dropped with it.
    'electric_blast_furnace' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/electric_blast_furnace'
        OutDir = 'textures/block/machines/electric_blast_furnace'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Emissive = 'overlay_front_emissive.png'
               Md5 = 'DC859DE68552435841C21D12095D6CD5' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Emissive = 'overlay_front_active_emissive.png'
               Md5 = '8C72937D7DF07390168ADED43620BA76' }
        )
    }

    # GregTech has fourteen packers and every one of them shares this single front plate pair;
    # neither plate is animated or emissive, so both are a straight copy. MI's steel and electric
    # packers are the only models pointing at this folder, and their bodies stay untouched.
    'packer' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'machines/packer'
        OutDir = 'textures/block/machines/packer'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = 'C6D86B0581016B4F9EEB681DDA46A72A' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = '928484FD200BB9B23287BB20CE90297C' }
        )
    }

    # GregTech's bedrock ore miner and large miner are the same machine face: every one of the eight
    # files in their two folders is byte identical (and six other multiblocks share that same big
    # screen plate), so the two quarries end up looking alike exactly as they do in GregTech. Their
    # bodies are the solid steel casing this pack already ported, so nothing else has to change.
    'steam_quarry' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/bedrock_ore_miner'
        OutDir = 'textures/block/machines/steam_quarry'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Emissive = 'overlay_front_emissive.png'
               Md5 = '5BA676BE123E0013C65C10C01B160879' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta = 'overlay_front_active.png.mcmeta'
               Md5 = '457B96DB54982121C51F2B8456E297D6' }
        )
    }

    'electric_quarry' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/large_miner'
        OutDir = 'textures/block/machines/electric_quarry'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Emissive = 'overlay_front_emissive.png'
               Md5 = '5BA676BE123E0013C65C10C01B160879' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta = 'overlay_front_active.png.mcmeta'
               Md5 = '457B96DB54982121C51F2B8456E297D6' }
        )
    }

    # GregTech has no unpacker, so the forming press stands in for it. Only the front plate is
    # ported, as asked: the press also draws side and top plates, and those slots are left alone.
    # Both plates are single still frames (the press does not animate its front), so MI's unpackers
    # keep a straight idle -> working swap; the idle glow layer is empty and the working one adds
    # 64 pixels, which get baked in.
    'unpacker' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'machines/forming_press'
        OutDir = 'textures/block/machines/unpacker'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Emissive = 'overlay_front_emissive.png'
               Md5 = '092AF715818072889220E4B1FCC67B9C' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Emissive = 'overlay_front_active_emissive.png'
               Md5 = '7EBE03E84B60241249D632BC7440461A' }
        )
    }

    # GregTech's wiremill paints front, side and top. MI's model already carries front and top, so
    # only the two side keys are inserted. The working front plate animates (three frames at
    # frametime 2) and every emissive layer is baked in; the idle front glow is empty while the side
    # and lid glows are a handful of pixels.
    'wiremill' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'machines/wiremill'
        OutDir = 'textures/block/machines/wiremill'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Emissive = 'overlay_front_emissive.png'
               Md5 = 'B50503F4D52F29863329F4BD552E80EA' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta = 'overlay_front_active.png.mcmeta'
               Md5 = 'FE01AE71436091F5D11B056C72DFA038' }
            @{ Out = 'overlay_side.png'
               Src = 'overlay_side.png'
               Md5 = '34F494FB5676AF630E2C3F3184D89F22' }
            @{ Out = 'overlay_side_active.png'
               Src = 'overlay_side_active.png'
               Emissive = 'overlay_side_active_emissive.png'
               Md5 = '85A097835EF44B342BF411D95B40754E' }
            @{ Out = 'overlay_top.png'
               Src = 'overlay_top.png'
               Emissive = 'overlay_top_emissive.png'
               Md5 = '5353F0CDE2FCB2D8B1950A6567FD253B' }
            @{ Out = 'overlay_top_active.png'
               Src = 'overlay_top_active.png'
               Emissive = 'overlay_top_active_emissive.png'
               Md5 = 'A199D3ADA58888C4A82EC563605C53A1' }
        )
        ModelFile = @(
            @{ Out     = 'models/block/steel_wiremill.json'
               From    = 'models/block/steel_wiremill.json'
               Replace = @{ From = $wmFrontActive; To = $wmFrontActiveFull } }
            @{ Out     = 'models/block/electric_wiremill.json'
               From    = 'models/block/electric_wiremill.json'
               Replace = @{ From = $wmFrontActive; To = $wmFrontActiveFull } }
        )
    }

    # gtceu:lv_electrolyzer -> MI electrolyzer. GregTech paints a front plate and a side plate; both
    # idle emissive layers are empty and the two working plates are two-frame animations. GregTech
    # also ships a back overlay, but MI's model has no back slot and that overlay is empty anyway.
    'electrolyzer' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'machines/electrolyzer'
        OutDir = 'textures/block/machines/electrolyzer'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Emissive = 'overlay_front_emissive.png'
               Md5 = 'F05618D67EF5F6DEA65F061B96D2968F' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta = 'overlay_front_active.png.mcmeta'
               Md5 = '39A91DD1C9C3EF42C66CBBF982533239' }
            @{ Out = 'overlay_side.png'
               Src = 'overlay_side.png'
               Emissive = 'overlay_side_emissive.png'
               Md5 = 'EFEE1F304D9360A37A4B150805370911' }
            @{ Out = 'overlay_side_active.png'
               Src = 'overlay_side_active.png'
               Emissive = 'overlay_side_active_emissive.png'
               Mcmeta = 'overlay_side_active.png.mcmeta'
               Md5 = 'D54906B4B696E9A1B389AC8E0AE13CBE' }
        )
    }

    # gtceu:large_electrolyzer -> smfcore large electrolyzer. This front plate is the same 5718 B big
    # screen shared by seven GregTech multiblocks, and the casing key already points at the
    # nonconducting casing we ported, so only the front pair changes and the side keys are dropped to
    # let the casing show through the way GregTech does.
    'large_electrolyzer' = @{
        Ns     = 'smfcore'
        GtRoot = 'multiblock/gcym/large_electrolyzer'
        OutDir = 'textures/block/machines/large_electrolyzer'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Emissive = 'overlay_front_emissive.png'
               Md5 = '5BA676BE123E0013C65C10C01B160879' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta = 'overlay_front_active.png.mcmeta'
               Md5 = '457B96DB54982121C51F2B8456E297D6' }
        )
        ModelFile = @(
            @{ Out     = 'models/block/large_electrolyzer.json'
               Literal = $largeElectrolyzerModel }
        )
    }

    # gtceu:lv_combustion -> the three MI diesel generators. Only the lid is ported: GregTech's
    # combustion engine is a voltage casing with one animated top (frametime 4 + interpolate), no
    # side or front panel whatsoever. MI paints a front panel on these machines even though they
    # have no facing, so that panel is dropped outright instead of being repainted, and the front
    # pair of textures is deleted for the same reason. The wrench-selected face is energy output on
    # this machine (GeneratorMachineBlockEntity always writes an outputDirection), and it is left on
    # the shared overlays/output plate so it looks like every other small MI machine.
    'diesel_generator' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'generators/combustion'
        OutDir = 'textures/block/machines/diesel_generator'
        Files  = @(
            @{ Out = 'overlay_top.png'
               Src = 'overlay_top.png'
               Md5 = '1F7A6D92EE2A1CDEDEDF4D7AADF8B2CA' }
            @{ Out = 'overlay_top_active.png'
               Src = 'overlay_top_active.png'
               Md5 = 'D7485893578F68AD3AC1B65BEE7B98D1'
               Mcmeta = 'overlay_top_active.png.mcmeta' }
        )
        Dead   = @(
            'textures/block/machines/diesel_generator/overlay_front.png'
            'textures/block/machines/diesel_generator/overlay_front_active.png'
            'textures/block/machines/diesel_generator/overlay_front_active.png.mcmeta'
        )
        ModelFile = @(
            @{ Out = 'models/block/lv_diesel_generator.json'
               Literal = $dieselGeneratorModelLv }
            @{ Out = 'models/block/mv_diesel_generator.json'
               Literal = $dieselGeneratorModelMv }
            @{ Out = 'models/block/hv_diesel_generator.json'
               Literal = $dieselGeneratorModelHv }
        )
    }

    # gtceu:large_combustion_engine -> MI large diesel generator. The shell is repainted to the
    # stainless steel pipe casing; only the specialised face is ported (front + its emissive under a
    # 16x16 idle plate, front_active + its emissive as a three-frame 16x48 strip on GregTech's own
    # frametime 16 metadata). GregTech's paused pair is skipped - MI has no paused state.
    'large_diesel_generator' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/generator/large_combustion_engine'
        OutDir = 'textures/block/machines/large_diesel_generator'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Emissive = 'overlay_front_emissive.png'
               Md5 = '5BA676BE123E0013C65C10C01B160879' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta = 'overlay_front_active.png.mcmeta'
               Md5 = '457B96DB54982121C51F2B8456E297D6' }
        )
        ModelFile = @(
            @{ Out     = 'models/block/large_diesel_generator.json'
               Literal = $largeDieselGeneratorModel }
        )
    }

    # gtceu:extreme_combustion_engine -> smfcore large gas generator. GregTech ships byte-identical
    # faces for both combustion engines (same MD5s), so the art is the same; what differs is the
    # namespace of the machine and of its texture folder.
    'large_gas_generator' = @{
        Ns     = 'smfcore'
        GtRoot = 'multiblock/generator/extreme_combustion_engine'
        OutDir = 'textures/block/machines/large_gas_generator'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Emissive = 'overlay_front_emissive.png'
               Md5 = '5BA676BE123E0013C65C10C01B160879' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta = 'overlay_front_active.png.mcmeta'
               Md5 = '457B96DB54982121C51F2B8456E297D6' }
        )
        ModelFile = @(
            @{ Out     = 'models/block/large_gas_generator.json'
               Literal = $largeGasGeneratorModel }
        )
    }

    # gtceu:lv/mv/hv_steam_turbine -> MI steam turbines. GregTech has exactly one animated face on these:
    # the rotor cut into the side (a 16x16 plate plus a four-frame 16x64 strip on frametime 1). MI draws
    # its overlay on the front of a facingly-placed machine and layers front_active from the block entity
    # renderer while it runs, so the rotor pair drops straight into front/front_active and spins only
    # while the turbine is generating.
    'steam_turbine' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'generators/steam_turbine'
        OutDir = 'textures/block/machines/steam_turbine'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_side.png'
               Md5 = 'A676D51808EDDF80ADC1BC3080242D1C' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_side_active.png'
               Md5 = 'EA9DA2366336C2B9E4F9406596665BDD'
               Mcmeta = 'overlay_side_active.png.mcmeta' }
        )
        ModelFile = @(
            @{ Out     = 'models/block/lv_steam_turbine.json'
               Literal = $steamTurbineModelLv }
            @{ Out     = 'models/block/mv_steam_turbine.json'
               Literal = $steamTurbineModelMv }
            @{ Out     = 'models/block/hv_steam_turbine.json'
               Literal = $steamTurbineModelHv }
        )
    }

    # gtceu:steam_large_turbine -> MI large steam turbine, specialised face only. MI has no separate
    # emissive layer, so GregTech's four-frame active emissive is composited into each frame of the
    # active strip. The idle emissive is empty, so the idle plate is GregTech's plain front. The paused
    # pair is skipped: MI has no paused state.
    'large_steam_turbine' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/generator/large_steam_turbine'
        OutDir = 'textures/block/machines/steam_turbine'
        Files  = @(
            @{ Out = 'overlay_front_large.png'
               Src = 'overlay_front.png'
               Emissive = 'overlay_front_emissive.png'
               Md5 = 'E00284424687C72CC798F8AD7D851E8B' }
            @{ Out = 'overlay_front_active_large.png'
               Src = 'overlay_front_active.png'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta = 'overlay_front_active.png.mcmeta'
               Md5 = 'EBDDFA0DA0DCDC6E2B98DB90172DE5D6' }
        )
    }

    # GregTech's steel multiblock tank wears a single small porthole lens on the solid steel casing.
    # Its `active` face is a byte-identical copy of the idle one (same MD5), so MI's front-only slot
    # loses nothing by taking the idle art verbatim.
    'large_tank' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/multiblock_tank'
        OutDir = 'textures/block/machines/large_tank'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = '67444A2581C698E0B4B6A32B2CCCA7B6' }
        )
    }

    # MI's implosion compressor is the single-block titanium compressor wearing a titanium face; GregTech
    # builds it as a multiblock on a solid steel casing. The steel frame is exactly what the port wants, and
    # the two titanium faces are referenced by nothing but this machine, so they are replaced in place.
    # GregTech's idle emissive sheet is the empty one, so the idle face is a verbatim copy; the active face
    # has its 26 fullbright ember pixels merged in, as MI has no separate emissive layer.
    'implosion_compressor' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/implosion_compressor'
        OutDir = 'textures/block/machines/compressor'
        Files  = @(
            @{ Out = 'overlay_front_titanium.png'
               Src = 'overlay_front.png'
               Md5 = 'FD5D00554C36E34CFF32A80D2D030318' }
            @{ Out = 'overlay_front_active_titanium.png'
               Src = 'overlay_front_active.png'
               Md5 = 'A9914E4A3423A64C12CCA6EF88B8929C'
               Emissive = 'overlay_front_active_emissive.png' }
        )
    }

    # MI's oil drilling rig is a single-block machine on the solid steel casing, and every GregTech
    # fluid drilling rig (mv/hv/ev) is a multiblock on that same solid steel casing, so only the front
    # face travels: the frame around it is the casing itself.
    # GregTech keeps its glow on a separate emissive sheet and MI has no such layer, so the 18
    # fullbright pixels of the active sheet are merged into the face; the idle sheet is the empty one.
    # GregTech's active face is a single 16x16 frame while MI shipped a 16x64 four-frame strip, so the
    # old .mcmeta is dropped - leaving it in place would animate a still image.
    'oil_drilling_rig' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/fluid_drilling_rig'
        OutDir = 'textures/block/machines/oil_drilling_rig'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = '4FE52D974AF7AF4BB81238D2C25F6252' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = '939BB25630CB657CE36C04AA7447DDA6'
               Emissive = 'overlay_front_active_emissive.png' }
        )
        Dead   = @(
            'textures/block/machines/oil_drilling_rig/overlay_front_active.png.mcmeta'
        )
    }

    # gtceu:lv_polarizer -> MI's polarizer. Both sit on the LV voltage casing (MI asks for casing
    # "lv", GregTech's model parents gtceu:block/casings/voltage/lv), so the shell already matches and
    # only the four overlay faces travel. MI declares front/front_active plus top/top_active, exactly
    # the four slots GregTech fills, so no model edit is needed either.
    # GregTech keeps the glow on separate emissive sheets while MI has no such layer, so the 38 px of
    # the active front and the 64 px of the active lid are merged into their faces. The two idle
    # emissive sheets are empty, and GregTech's paused pair is dropped - MI has no paused state.
    'polarizer' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'machines/polarizer'
        OutDir = 'textures/block/machines/polarizer'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = '337E2E28B0051DAFA762EA60D440AB9D' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = '99FED0490D0D396E0D2AAA196BA0425E'
               Emissive = 'overlay_front_active_emissive.png' }
            @{ Out = 'overlay_top.png'
               Src = 'overlay_top.png'
               Md5 = '3598FE6C4024774BDB9647B4258C3F20' }
            @{ Out = 'overlay_top_active.png'
               Src = 'overlay_top_active.png'
               Md5 = '612A5372D2F538F882EF2BF4230F36FB'
               Emissive = 'overlay_top_active_emissive.png' }
        )
    }

    # gtceu:primitive_blast_furnace -> MI's steam blast furnace (m13961). The shell already matches:
    # MI builds this machine on the "firebricks" casing, which is a block imitation of fire_clay_bricks,
    # and that block already carries GregTech's machine_primitive_bricks art. Only the two faces move.
    # GregTech's own overlay_front_active.png.mcmeta says frametime 1, but the image is a single 16x16
    # frame, so the animation is dead data -- it is not copied, and MI's side has no mcmeta either.
    'steam_blast_furnace' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/primitive_blast_furnace'
        OutDir = 'textures/block/machines/steam_blast_furnace'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = '6B19DB0B7DE846F67C38C2C7D5FB0DB0' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = 'C3B92BA69095C722D46B68C973ECC02D'
               Emissive = 'overlay_front_active_emissive.png' }
        )
    }

    # gtceu:large_extractor -> MI's pressurizer. Only faces travel here: GregTech builds it on the gcym
    # watertight casing while MI puts the pressurizer on the titanium pipe casing, and the pipe casing
    # is what this pack already ships for it.
    # large_extractor is one of the twenty-four gcym multiblocks that share a single terminal screen,
    # so its overlay set is byte-identical to large_brewer's (the same 5718 B front and the same
    # 16x48 three-frame active strip) - the resulting files match the heat exchanger's, which is
    # exactly what GregTech does too. The frame is animated, so GregTech's 87 B mcmeta comes along.
    'pressurizer' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/gcym/large_extractor'
        OutDir = 'textures/block/machines/pressurizer'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = '5BA676BE123E0013C65C10C01B160879'
               Emissive = 'overlay_front_emissive.png' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = '457B96DB54982121C51F2B8456E297D6'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta = 'overlay_front_active.png.mcmeta' }
        )
    }

    # gtceu:network_switch -> MI's replicator. Two changes, both in the model this time:
    # the casing becomes the plasma handling iridium casing (its machine-casing model in this pack is
    # smfcore:gt_ctm with an idle and an active sheet, so the shell runs the same RGB cycle the plain
    # casing block does), and the side overlays are gone so only the player-facing panel remains.
    # GregTech's panel is animated on both states - 16x64 four frames idle, 16x80 five frames active,
    # frametime 8 - while MI's idle face was a still image, so its .mcmeta is new as well.
    'replicator' = @{
        Ns     = 'modern_industrialization'
        GtRoot = 'multiblock/network_switch'
        OutDir = 'textures/block/machines/replicator'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'overlay_front.png'
               Md5 = 'F714358667F666A15D97712DC1AA9619'
               Emissive = 'overlay_front_emissive.png'
               Mcmeta = 'overlay_front.png.mcmeta' }
            @{ Out = 'overlay_front_active.png'
               Src = 'overlay_front_active.png'
               Md5 = 'B533334DEA8DF5E55C131B470E9516AB'
               Emissive = 'overlay_front_active_emissive.png'
               Mcmeta = 'overlay_front_active.png.mcmeta' }
        )
        Dead   = @(
            'textures/block/machines/replicator/overlay_side.png'
            'textures/block/machines/replicator/overlay_side_active.png'
            'textures/block/machines/replicator/overlay_side_active.png.mcmeta'
        )
        ModelFile = @(
            @{ Out = 'models/block/replicator.json'
               Literal = $replicatorModel }
        )
    }
}

$script:errors = New-Object System.Collections.Generic.List[string]
$script:written = 0

function Add-Error {
    param([string]$Message)
    $script:errors.Add($Message) | Out-Null
}

function Get-Md5 {
    param([string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm MD5).Hash
}

function Backup-File {
    param([string]$Path, [string]$Rel)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $dest = Join-Path $BackupRoot $Rel
    if (Test-Path -LiteralPath $dest) { return }
    $dir = Split-Path $dest -Parent
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    Copy-Item -LiteralPath $Path -Destination $dest -Force
}

function Mix-Pixel {
    param([System.Drawing.Color]$Under, [System.Drawing.Color]$Over)
    if ($Over.A -eq 255) { return $Over }
    $a = $Over.A / 255.0
    return [System.Drawing.Color]::FromArgb(
        [int][Math]::Round($Under.A + ($Over.A - $Under.A) * $a),
        [int][Math]::Round($Under.R * (1 - $a) + $Over.R * $a),
        [int][Math]::Round($Under.G * (1 - $a) + $Over.G * $a),
        [int][Math]::Round($Under.B * (1 - $a) + $Over.B * $a))
}

# Alpha-composite an emissive layer onto the base art, returning how many pixels it touched.
# A single 16x16 emissive map repeats over every frame of an animated (16xN) base.
function Merge-Emissive {
    param([System.Drawing.Bitmap]$Base, [System.Drawing.Bitmap]$Top, [switch]$Opaque)
    if ($Top.Width -ne $Base.Width) {
        Add-Error ("emissive layer {0}x{1} does not match base width {2}" -f $Top.Width, $Top.Height, $Base.Width)
        return 0
    }
    $merged = 0
    if ($Top.Height -eq $Base.Height) {
        for ($y = 0; $y -lt $Base.Height; $y++) {
            for ($x = 0; $x -lt $Base.Width; $x++) {
                $t = $Top.GetPixel($x, $y)
                if ($t.A -eq 0) { continue }
                if ($Opaque) { $Base.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $t.R, $t.G, $t.B)) } else { $Base.SetPixel($x, $y, (Mix-Pixel $Base.GetPixel($x, $y) $t)) }
                $merged++
            }
        }
        return $merged
    }
    if ($Top.Height -ne 16) {
        Add-Error ("emissive layer {0}x{1} fits neither base height {2} nor a single 16px frame" -f $Top.Width, $Top.Height, $Base.Height)
        return 0
    }
    $frames = [int]($Base.Height / 16)
    for ($f = 0; $f -lt $frames; $f++) {
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $t = $Top.GetPixel($x, $y)
                if ($t.A -eq 0) { continue }
                $row = $f * 16 + $y
                if ($Opaque) { $Base.SetPixel($x, $row, [System.Drawing.Color]::FromArgb(255, $t.R, $t.G, $t.B)) } else { $Base.SetPixel($x, $row, (Mix-Pixel $Base.GetPixel($x, $row) $t)) }
                $merged++
            }
        }
    }
    return $merged
}

# Brighten toward white-hot rather than scaling into the 255 ceiling: a straight multiply
# clips the already-bright flame cores and the flicker goes flat there.
function Get-Flare {
    param([int]$Channel, [double]$Factor)
    $delta = $Factor - 1.0
    if ($delta -ge 0) {
        $v = $Channel + (255 - $Channel) * $delta * 1.6
    } else {
        $v = $Channel * (1.0 + $delta)
    }
    return [int][Math]::Max(0, [Math]::Min(255, [Math]::Round($v)))
}

# Give the lit pixels of a merged face a seamless flicker loop and return the 16x(16*N)
# strip. Every pixel gets its own phase offset plus a shared slow swell, and both run a
# whole number of cycles over the frame count, so frame N is frame 0 again.
function New-FlickerStrip {
    param([System.Drawing.Bitmap]$Face, [System.Drawing.Bitmap]$Emissive, [hashtable]$Spec)

    $frames = [int]$Spec.Frames
    $amount = [double]$Spec.Amount
    if ($frames -lt 2) { throw "a flicker needs at least 2 frames, got $frames" }

    $mask = New-Object System.Collections.Generic.List[object]
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            if ($Emissive.GetPixel($x, $y).A -gt 0) { $mask.Add(@($x, $y)) }
        }
    }
    if ($mask.Count -eq 0) { throw 'a flicker was requested but the emissive layer has no lit pixel' }

    # New-Object reads its argument list with commas binding tighter than the multiply, so the
    # strip height has to be folded into a variable first.
    $stripWidth = $Face.Width
    $stripHeight = $Face.Height * $frames
    $strip = New-Object System.Drawing.Bitmap($stripWidth, $stripHeight, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($f = 0; $f -lt $frames; $f++) {
        $row = $f * 16
        $t = $f / [double]$frames
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $strip.SetPixel($x, $row + $y, $Face.GetPixel($x, $y))
            }
        }
        for ($i = 0; $i -lt $mask.Count; $i++) {
            $mx = $mask[$i][0]
            $my = $mask[$i][1]
            # Three terms: per-pixel shimmer on two harmonics for the ember texture, plus one
            # shared swell so the whole fire visibly breathes instead of averaging flat. All
            # three run a whole number of cycles across the strip, so the loop closes exactly.
            # The swell is a cosine and the shimmer's second harmonic is half a cycle out of
            # phase, otherwise every pixel would land back on its frame 0 value at the halfway
            # point and the animation would stutter there.
            $phaseA = ($i * 0.37) % 1.0
            $phaseB = ($i * 0.61 + 0.5) % 1.0
            $factor = 1.0 + $amount * (0.38 * [Math]::Sin(2 * [Math]::PI * (2 * $t + $phaseA)) + 0.24 * [Math]::Sin(2 * [Math]::PI * (3 * $t + $phaseB)) + 0.38 * [Math]::Cos(2 * [Math]::PI * $t))
            $src = $Face.GetPixel($mx, $my)
            $strip.SetPixel($mx, $row + $my, [System.Drawing.Color]::FromArgb(
                $src.A,
                (Get-Flare $src.R $factor),
                (Get-Flare $src.G $factor),
                (Get-Flare $src.B $factor)))
        }
    }
    return $strip
}

# Paint a bed of fire inside one rectangular window of the face and animate it. GregTech's
# large boiler front has no flame of its own (the fire lives on the firebox blocks of the
# structure), so the cold window is filled with a flame whose height per column rises and
# falls; every column runs a whole number of cycles across the strip so the loop closes.
function New-FireStrip {
    param([System.Drawing.Bitmap]$Face, [hashtable]$Spec)

    $frames = [int]$Spec.Frames
    if ($frames -lt 2) { throw "a fire needs at least 2 frames, got $frames" }
    $x0 = [int]$Spec.X0
    $x1 = [int]$Spec.X1
    $y0 = [int]$Spec.Y0
    $y1 = [int]$Spec.Y1
    if ($x1 -lt $x0 -or $y1 -lt $y0) { throw "empty fire window $x0..$x1 / $y0..$y1" }

    $stripWidth = $Face.Width
    # GregTech's source strip is three identical frames, so the fire is built on the first
    # 16px frame and the output is exactly 16 x (16 * frames).
    $stripHeight = 16 * $frames
    $strip = New-Object System.Drawing.Bitmap($stripWidth, $stripHeight, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

    # index 0 is the bottom row: white hot core, then orange, then ember red at the tip
    $palettes = @{
        'orange' = @(
            [System.Drawing.Color]::FromArgb(255, 255, 232, 138),
            [System.Drawing.Color]::FromArgb(255, 255, 168, 52),
            [System.Drawing.Color]::FromArgb(255, 232, 108, 30),
            [System.Drawing.Color]::FromArgb(255, 168, 62, 20)
        )
        # a hotter, cleaner burn for the advanced boiler
        'blue'   = @(
            [System.Drawing.Color]::FromArgb(255, 214, 246, 255),
            [System.Drawing.Color]::FromArgb(255, 130, 198, 255),
            [System.Drawing.Color]::FromArgb(255, 74, 132, 255),
            [System.Drawing.Color]::FromArgb(255, 38, 64, 198)
        )
        # the high pressure pair burns hotter still: one towards red, one towards violet
        'red'    = @(
            [System.Drawing.Color]::FromArgb(255, 255, 226, 190),
            [System.Drawing.Color]::FromArgb(255, 255, 132, 72),
            [System.Drawing.Color]::FromArgb(255, 214, 48, 32),
            [System.Drawing.Color]::FromArgb(255, 124, 20, 16)
        )
        'purple' = @(
            [System.Drawing.Color]::FromArgb(255, 246, 226, 255),
            [System.Drawing.Color]::FromArgb(255, 200, 140, 255),
            [System.Drawing.Color]::FromArgb(255, 146, 76, 226),
            [System.Drawing.Color]::FromArgb(255, 74, 28, 148)
        )
    }
    $paletteName = if ($Spec.ContainsKey('Palette')) { [string]$Spec.Palette } else { 'orange' }
    if (-not $palettes.ContainsKey($paletteName)) { throw "unknown fire palette '$paletteName'" }
    $palette = $palettes[$paletteName]
    $rows = $y1 - $y0 + 1
    $cols = $x1 - $x0 + 1

    for ($f = 0; $f -lt $frames; $f++) {
        $row = $f * 16
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $strip.SetPixel($x, $row + $y, $Face.GetPixel($x, $y))
            }
        }
        $t = $f / [double]$frames
        for ($cx = 0; $cx -lt $cols; $cx++) {
            $x = $x0 + $cx
            $h = 2.1 + 1.0 * [Math]::Sin(2 * [Math]::PI * (1 * $t + $cx * 0.19)) + 0.5 * [Math]::Sin(2 * [Math]::PI * (2 * $t + $cx * 0.47))
            $lit = [int][Math]::Round($h)
            if ($lit -lt 1) { $lit = 1 }
            if ($lit -gt $rows) { $lit = $rows }
            for ($d = 0; $d -lt $lit; $d++) {
                $y = $y1 - $d
                $c = $palette[[Math]::Min($d, $palette.Count - 1)]
                $shimmer = 0.86 + 0.14 * [Math]::Sin(2 * [Math]::PI * (2 * $t + $cx * 0.31 + $d * 0.11))
                $strip.SetPixel($x, $row + $y, [System.Drawing.Color]::FromArgb(255,
                    (Get-Flare $c.R $shimmer),
                    (Get-Flare $c.G $shimmer),
                    (Get-Flare $c.B $shimmer)))
            }
        }
    }
    return $strip
}

# A copy of the MI machine model with the running front repointed, so one of two blocks that
# share a texture slot upstream can carry its own face.
function New-MachineOverlayModel {
    param([string]$Ns, [string]$Casing, [string]$Front, [string]$FrontActive)
    $overlays = "modern_industrialization:block/overlays"
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('{')
    [void]$sb.AppendLine(("  `"casing`": `"{0}`"," -f $Casing))
    [void]$sb.AppendLine('  "default_overlays": {')
    [void]$sb.AppendLine(("    `"fluid_auto`": `"{0}/fluid_auto`"," -f $overlays))
    [void]$sb.AppendLine(("    `"front`": `"{0}`"," -f $Front))
    [void]$sb.AppendLine(("    `"front_active`": `"{0}`"," -f $FrontActive))
    [void]$sb.AppendLine(("    `"item_auto`": `"{0}/item_auto`"," -f $overlays))
    [void]$sb.AppendLine(("    `"output`": `"{0}/output`"" -f $overlays))
    [void]$sb.AppendLine('  },')
    [void]$sb.AppendLine('  "loader": "modern_industrialization:machine"')
    [void]$sb.AppendLine('}')
    return $sb.ToString()
}

function New-CasingModel {    param([string]$Ns, [string]$Hull)
    $tex = "${Ns}:block/$Hull"
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('{')
    [void]$sb.AppendLine('  "parent": "minecraft:block/cube",')
    [void]$sb.AppendLine('  "textures": {')
    [void]$sb.AppendLine(("    `"particle`": `"{0}`"," -f $tex))
    [void]$sb.AppendLine(("    `"down`": `"{0}_bottom`"," -f $tex))
    [void]$sb.AppendLine(("    `"up`": `"{0}_top`"," -f $tex))
    $faces = @('north', 'south', 'west', 'east')
    for ($i = 0; $i -lt $faces.Count; $i++) {
        $tail = if ($i -eq $faces.Count - 1) { '' } else { ',' }
        [void]$sb.AppendLine(("    `"{0}`": `"{1}`"{2}" -f $faces[$i], $tex, $tail))
    }
    [void]$sb.AppendLine('  }')
    [void]$sb.AppendLine('}')
    return $sb.ToString()
}

foreach ($id in $Table.Keys) {
    if ($Name -ne '' -and $id -ne $Name) { continue }

    $spec = $Table[$id]
    $ns = $spec.Ns
    $gtDir = Join-Path $GtTextures $spec.GtRoot
    $outDir = Join-Path $PackRoot ("assets/$ns/" + $spec.OutDir)
    $outRel = "assets/$ns/" + $spec.OutDir

    Write-Host ("== {0}  <-  gtceu:{1}" -f $id, $spec.GtRoot)

    foreach ($f in $spec.Files) {
        # GtDir lets a single entry pull one face out of a neighbouring GregTech folder (the two
        # high pressure MI boilers wear a stainless body, so they take GregTech's steel boiler
        # face while the rest of the entry stays on the bronze one). Its base, emissive and
        # animation metadata all resolve against that folder.
        $fileDir = if ($f.ContainsKey('GtDir')) { Join-Path $GtTextures $f.GtDir } else { $gtDir }
        # GtSrc points anywhere under textures/block (used when a face comes from another
        # GregTech folder, e.g. the pipe mouth shared by every hatch).
        $srcPath = if ($f.ContainsKey('GtSrc')) { Join-Path $GtTextures $f.GtSrc } else { Join-Path $fileDir $f.Src }
        $srcLabel = if ($f.ContainsKey('GtSrc')) { $f.GtSrc } elseif ($f.ContainsKey('GtDir')) { "$($f.GtDir)/$($f.Src)" } else { "$($spec.GtRoot)/$($f.Src)" }
        if (-not (Test-Path -LiteralPath $srcPath)) {
            Add-Error "missing GregTech texture: $srcLabel"
            continue
        }
        $md5 = Get-Md5 $srcPath
        if ($md5 -ne $f.Md5) {
            Add-Error ("{0}: MD5 {1} does not match the pinned {2}" -f $f.Src, $md5, $f.Md5)
            continue
        }

        $base = [System.Drawing.Bitmap]::FromFile($srcPath)
        $merged = 0
        $emi = $null
        if ($f.ContainsKey('GreyMask')) {
            # GregTech paints its own casing colour into the machine face. When the pack keeps the
            # mod's casing instead (the coke oven is built out of bricks that differ between both
            # mods), those casing pixels have to go and the neutral ones become a translucent grey
            # mask, so the underlying casing still shows through the recess.
            # KeepColoured decides what a coloured pixel means on this face: on the idle sheet it is
            # brickwork and gets dropped, on the running sheet it is fire and stays fully opaque.
            $gm = $f.GreyMask
            $keepColoured = ($gm.ContainsKey('KeepColoured') -and [bool]$gm.KeepColoured)
            $kept = 0
            $dropped = 0
            $lit = 0
            for ($gy = 0; $gy -lt $base.Height; $gy++) {
                for ($gx = 0; $gx -lt $base.Width; $gx++) {
                    $px = $base.GetPixel($gx, $gy)
                    if ($px.A -eq 0) { continue }
                    $chroma = [Math]::Max($px.R, [Math]::Max($px.G, $px.B)) - [Math]::Min($px.R, [Math]::Min($px.G, $px.B))
                    if ($chroma -gt $gm.ChromaMax) {
                        if ($keepColoured) { $lit++; continue }
                        $base.SetPixel($gx, $gy, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                        $dropped++
                        continue
                    }
                    $lum = 0.299 * $px.R + 0.587 * $px.G + 0.114 * $px.B
                    $alpha = if ($lum -lt $gm.LumCavity) { $gm.AlphaCavity } else { $gm.AlphaFrame }
                    $base.SetPixel($gx, $gy, [System.Drawing.Color]::FromArgb($alpha, $px.R, $px.G, $px.B))
                    $kept++
                }
            }
            Write-Host ("   {0,-26} grey mask {1} px kept, {2} casing px dropped, {3} lit px kept" -f $f.Out, $kept, $dropped, $lit)
        }
        if ($f.ContainsKey('Emissive')) {
            $emiPath = Join-Path $fileDir $f.Emissive
            if (Test-Path -LiteralPath $emiPath) {
                $emi = [System.Drawing.Bitmap]::FromFile($emiPath)
                if ($base.Height -eq 16 -and $emi.Height -gt 16) {
                    # GregTech sometimes animates only the emissive layer (lv_pump's lid screen is
                    # a static plate under a four-frame glow). Repeat the base frame first so the
                    # merged sheet ends up with as many frames as the glow has.
                    $stripFramesTmp = [int]($emi.Height / 16)
                    $stripH = 16 * $stripFramesTmp
                    $expanded = New-Object System.Drawing.Bitmap(16, $stripH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
                    for ($fr = 0; $fr -lt $stripFramesTmp; $fr++) {
                        for ($y = 0; $y -lt 16; $y++) {
                            for ($x = 0; $x -lt 16; $x++) {
                                $expanded.SetPixel($x, $fr * 16 + $y, $base.GetPixel($x, $y))
                            }
                        }
                    }
                    $base.Dispose()
                    $base = $expanded
                }
                $merged = Merge-Emissive -Base $base -Top $emi -Opaque:($f.ContainsKey('GreyMask'))
            } else {
                Add-Error "missing emissive layer: $($spec.GtRoot)/$($f.Emissive)"
            }
        }

        if ($f.ContainsKey('Frame0') -and $base.Height -gt $base.Width) {
            # Keep only the first frame of an animated GregTech sheet. MI shows this very slot
            # while the machine is idle, so the animation has to stand still there; the animated
            # variant of the same sheet goes into the matching *_active slot.
            $first = New-Object System.Drawing.Bitmap(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            for ($y = 0; $y -lt 16; $y++) {
                for ($x = 0; $x -lt 16; $x++) { $first.SetPixel($x, $y, $base.GetPixel($x, $y)) }
            }
            $base.Dispose()
            $base = $first
        }

        if ($f.ContainsKey('Crop')) {
            # Pull one small motif out of a GregTech sheet (the 6x6 pipe mouth, for instance) and
            # keep it at its original position inside a 16x16 face.
            $c = $f.Crop
            $cropped = New-Object System.Drawing.Bitmap(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            for ($y = 0; $y -lt $c.H; $y++) {
                for ($x = 0; $x -lt $c.W; $x++) {
                    $cropped.SetPixel($c.X + $x, $c.Y + $y, $base.GetPixel($c.X + $x, $c.Y + $y))
                }
            }
            $base.Dispose()
            $base = $cropped
        }

        $stripFrames = 1
        if ($f.ContainsKey('Fire')) {
            $strip = New-FireStrip -Face $base -Spec $f.Fire
            $base.Dispose()
            $base = $strip
            $stripFrames = [int]$f.Fire.Frames
        } elseif ($f.ContainsKey('Flicker')) {
            $strip = New-FlickerStrip -Face $base -Emissive $emi -Spec $f.Flicker
            $base.Dispose()
            $base = $strip
            $stripFrames = [int]$f.Flicker.Frames
        }
        if ($emi) { $emi.Dispose() }

        $outPath = Join-Path $outDir $f.Out
        $relOut = "$outRel/$($f.Out)"
        $note = if ($f.ContainsKey('Fire')) { " fire $stripFrames frame(s)" } elseif ($stripFrames -gt 1) { " flicker $stripFrames frame(s)" } else { '' }
        Write-Host ("   {0,-26} {1,3}x{2,-4} frame(s) {3,-3} emissive px {4,4}{5}" -f $f.Out, $base.Width, $base.Height, [int]($base.Height / 16), $merged, $note)

        if ($WhatIf) {
            Write-Host ("   would write {0}" -f $relOut)
            $base.Dispose()
        } else {
            if (-not (Test-Path -LiteralPath $outDir)) {
                New-Item -ItemType Directory -Path $outDir -Force | Out-Null
            }
            Backup-File -Path $outPath -Rel $relOut
            # GDI+ keeps a handle on the source file, so save next to it and move into place.
            $tmp = Join-Path $env:TEMP ("smfcore-skin-" + [guid]::NewGuid().ToString('N') + '.png')
            $base.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
            $base.Dispose()
            Move-Item -LiteralPath $tmp -Destination $outPath -Force
            $script:written++
        }

        if ($f.ContainsKey('Flicker') -or $f.ContainsKey('Fire')) {
            # We generated the frames, so the metadata has to describe our own timing.
            $timing = if ($f.ContainsKey('Fire')) { [int]$f.Fire.FrameTime } else { [int]$f.Flicker.FrameTime }
            $metaOut = "$outPath.mcmeta"
            $relMeta = "$relOut.mcmeta"
            $meta = "{`n  `"animation`": {`n    `"frametime`": $timing`n  }`n}`n"
            if ($WhatIf) {
                Write-Host ("   would write {0} (frametime {1})" -f $relMeta, $timing)
            } else {
                Backup-File -Path $metaOut -Rel $relMeta
                [System.IO.File]::WriteAllText($metaOut, $meta, $Utf8)
                $script:written++
            }
        } elseif ($f.ContainsKey('Mcmeta')) {
            $metaSrc = Join-Path $fileDir $f.Mcmeta
            $metaOut = "$outPath.mcmeta"
            $relMeta = "$relOut.mcmeta"
            if (-not (Test-Path -LiteralPath $metaSrc)) {
                Add-Error "missing animation metadata: $($spec.GtRoot)/$($f.Mcmeta)"
                continue
            }
            if ($WhatIf) {
                Write-Host ("   would copy {0}" -f $relMeta)
            } else {
                Backup-File -Path $metaOut -Rel $relMeta
                Copy-Item -LiteralPath $metaSrc -Destination $metaOut -Force
                $script:written++
            }
        } elseif (Test-Path -LiteralPath "$outPath.mcmeta") {
            # A static replacement must not inherit an animation definition from MI.
            if ($WhatIf) {
                Write-Host ("   would delete stale {0}.mcmeta" -f $relOut)
            } else {
                Backup-File -Path "$outPath.mcmeta" -Rel "$relOut.mcmeta"
                Remove-Item -LiteralPath "$outPath.mcmeta" -Force
            }
        }
    }

    if ($spec.ContainsKey('Copies')) {
        foreach ($c in $spec.Copies) {
            $srcPath = Join-Path $GtTextures $c.Src
            if (-not (Test-Path -LiteralPath $srcPath)) {
                Add-Error "missing GregTech texture: $($c.Src)"
                continue
            }
            $md5 = Get-Md5 $srcPath
            if ($md5 -ne $c.Md5) {
                Add-Error ("{0}: MD5 {1} does not match the pinned {2}" -f $c.Src, $md5, $c.Md5)
                continue
            }
            $outPath = Join-Path $PackRoot ("assets/$ns/" + $c.Out)
            $relOut = "assets/$ns/" + $c.Out
            Write-Host ("   copy {0,-44} -> {1}" -f $c.Src, $c.Out)
            if ($WhatIf) {
                Write-Host ("   would copy {0}" -f $relOut)
            } else {
                $dir = Split-Path $outPath -Parent
                if (-not (Test-Path -LiteralPath $dir)) {
                    New-Item -ItemType Directory -Path $dir -Force | Out-Null
                }
                Backup-File -Path $outPath -Rel $relOut
                Copy-Item -LiteralPath $srcPath -Destination $outPath -Force
                $script:written++
            }
        }
    }

    if ($spec.ContainsKey('ModelFile')) {
        $modelDir = Join-Path $PackRoot ("assets/$ns/models/block")
        # One entry may carry a single model or a list of them (several machines can share one
        # repainted folder).
        foreach ($mf in @($spec.ModelFile)) {
            $modelPath = Join-Path $modelDir $mf.Out.Split('/')[-1]
            $modelRel = "assets/$ns/" + $mf.Out
            if ($mf.ContainsKey('Literal')) {
                # A hand-authored model, used when the slot set itself differs from MI's (the water
                # pumps drop MI's front/front_active and keep side + top only).
                $json = $mf.Literal
                Write-Host ("   model {0} -> literal overlay set" -f $mf.Out.Split('/')[-1])
            } elseif ($mf.ContainsKey('From')) {
                # Copy MI's own model and apply one or more literal rewrites to it.
                $miModel = Join-Path $MiGenerated $mf.From
                $json = ''
                if (-not (Test-Path -LiteralPath $miModel)) {
                    Add-Error "missing MI model to copy: $($mf.From)"
                } else {
                    $json = [System.IO.File]::ReadAllText($miModel)
                    $notes = New-Object System.Collections.Generic.List[string]
                    foreach ($rule in @($mf.Replace)) {
                        $before = $json
                        $json = $json.Replace($rule.From, $rule.To)
                        if ($json -eq $before) {
                            Add-Error ("{0}: nothing replaced, MI model no longer mentions {1}" -f $mf.Out, $rule.From)
                        } elseif ($rule.To.Contains("`n")) {
                            $notes.Add('extra keys inserted') | Out-Null
                        } else {
                            $notes.Add($rule.To.Trim()) | Out-Null
                        }
                    }
                    Write-Host ("   model {0} -> {1}" -f $mf.Out.Split('/')[-1], ($notes -join ' + '))
                }
            } else {
                $json = New-MachineOverlayModel -Ns $ns -Casing $mf.Casing -Front $mf.Front -FrontActive $mf.FrontActive
                Write-Host ("   model {0} -> front_active {1}" -f $mf.Out.Split('/')[-1], $mf.FrontActive.Split('/')[-1])
            }
            if ($json -eq '') {
                # an error was recorded above
            } elseif ($WhatIf) {
                Write-Host ("   would write {0}" -f $modelRel)
            } else {
                if (-not (Test-Path -LiteralPath $modelDir)) {
                    New-Item -ItemType Directory -Path $modelDir -Force | Out-Null
                }
                Backup-File -Path $modelPath -Rel $modelRel
                [System.IO.File]::WriteAllText($modelPath, $json, $Utf8)
                $script:written++
            }
        }
    }

    if ($spec.ContainsKey('Dead')) {
        # Files MI still ships but nothing points at any more. build-gt-pack -Clean recopies the
        # whole CTMI tree, so they have to be dropped again on every run.
        foreach ($dead in $spec.Dead) {
            $deadPath = Join-Path $PackRoot "assets/$ns/$dead"
            if (-not (Test-Path -LiteralPath $deadPath)) { continue }
            if ($WhatIf) { Write-Host ("   would remove {0}" -f $dead); continue }
            Backup-File -Path $deadPath -Rel "assets/$ns/$dead"
            Remove-Item -LiteralPath $deadPath -Force
            Write-Host ("   removed {0}" -f $dead)
        }
    }

    if ($spec.ContainsKey('CasingModel')) {
        $casing = $spec.CasingModel
        $casingDir = Join-Path $PackRoot ("assets/$ns/models/machine_casing")
        $casingPath = Join-Path $casingDir ($casing.Key + '.json')
        $casingRel = "assets/$ns/models/machine_casing/$($casing.Key).json"
        Write-Host ("   casing {0} -> flat cube of {1}" -f $casing.Key, $casing.Hull)
        if ($WhatIf) {
            Write-Host ("   would write {0}" -f $casingRel)
        } else {
            if (-not (Test-Path -LiteralPath $casingDir)) {
                New-Item -ItemType Directory -Path $casingDir -Force | Out-Null
            }
            Backup-File -Path $casingPath -Rel $casingRel
            [System.IO.File]::WriteAllText($casingPath, (New-CasingModel -Ns $ns -Hull $casing.Hull), $Utf8)
            $script:written++
        }
    }
}

if ($WhatIf) {
    Write-Host 'MACHINE SKINS: dry run, nothing written'
} elseif ($script:errors.Count -gt 0) {
    Write-Host 'MACHINE SKINS FAILED'
    foreach ($e in $script:errors) { Write-Host ("   ! " + $e) }
} else {
    Write-Host ("MACHINE SKINS DONE: {0} file(s) written" -f $script:written)
}
