package com.smf.core.blocks

import com.smf.core.machines.multiblock.ActiveBlock
import net.minecraft.world.level.block.Block
import net.minecraft.world.level.block.state.BlockBehaviour
import net.minecraft.world.level.block.state.BlockState
import net.minecraft.world.level.block.state.StateDefinition
import net.minecraft.world.level.block.state.properties.BooleanProperty

/**
 * Heat vent: a dark casing with a grille, lit by a fire animation while the machine runs.
 *
 * The artwork is GregTech's own (`block/casings/unique/heat_vent` plus `heat_vent_bloom`, copied
 * verbatim by `tools/build-heat-vent.ps1`), and so is the way the two states are built: the idle
 * model is a plain `cube_all`, the active one stacks the 32-frame bloom animation over the casing
 * as a second, fully lit layer (`neoforge_data` block_light/sky_light of 15 with shading off).
 *
 * There are no connected textures here on purpose. A vent wall is a wall of identical panels, and
 * a CTM set only ever exists to hide the seams between *different* faces; GregTech's casing has a
 * border on all four sides precisely because every block draws it.
 *
 * The `active` state is not driven by the block itself: any vent that is part of an assembled
 * multiblock machine is lit while that machine is running a recipe (see [ActiveBlock] and
 * `CraftingMultiblockActiveMembersMixin`), so a vent wall reads as the machine's own activity
 * indicator. Vents that are not part of a machine stay idle.
 */
class HeatVentBlock(properties: BlockBehaviour.Properties) : Block(properties), ActiveBlock {

    init {
        registerDefaultState(stateDefinition.any().setValue(ACTIVE, false))
    }

    override fun createBlockStateDefinition(builder: StateDefinition.Builder<Block, BlockState>) {
        builder.add(ACTIVE)
    }

    override fun getActiveProperty(): BooleanProperty = ACTIVE

    companion object {
        /** True while the vent's machine is running: the copper core glows. */
        val ACTIVE: BooleanProperty = BooleanProperty.create("active")
    }
}
