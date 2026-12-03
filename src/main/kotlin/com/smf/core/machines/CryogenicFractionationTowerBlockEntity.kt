package com.smf.core.machines

import aztech.modern_industrialization.MIText
import aztech.modern_industrialization.api.machine.holder.EnergyListComponentHolder
import aztech.modern_industrialization.machines.BEP
import aztech.modern_industrialization.machines.blockentities.multiblocks.AbstractElectricCraftingMultiblockBlockEntity
import aztech.modern_industrialization.machines.components.OrientationComponent
import aztech.modern_industrialization.machines.components.OverdriveComponent
import aztech.modern_industrialization.machines.components.UpgradeComponent
import aztech.modern_industrialization.machines.guicomponents.ShapeSelection
import aztech.modern_industrialization.machines.guicomponents.SlotPanel
import aztech.modern_industrialization.machines.init.MachineTier
import aztech.modern_industrialization.machines.models.MachineCasings
import aztech.modern_industrialization.machines.multiblocks.HatchFlags
import aztech.modern_industrialization.machines.multiblocks.HatchTypes
import aztech.modern_industrialization.machines.multiblocks.ShapeTemplate
import aztech.modern_industrialization.machines.multiblocks.SimpleMember
import aztech.modern_industrialization.machines.recipe.MachineRecipeType
import com.smf.core.SMFCore
import com.smf.core.blocks.SMFBlocks
import net.minecraft.core.BlockPos
import net.minecraft.network.chat.Component
import net.minecraft.resources.ResourceLocation
import net.minecraft.world.level.block.entity.BlockEntityType
import net.minecraft.world.level.block.state.BlockState

/**
 * Cryogenic Fractionation Tower: separates helium-rich natural gas into methane (for the Large Gas
 * Generator / plastic chain) and helium (for the He-3 chain).
 *
 * Adjustable height (1-9 segments) like MI's distillation tower: a taller tower allows more recipe
 * fluid outputs (see [getMaxFluidOutputs]) and exposes more 'd' fluid-output hatch slots.
 *
 * LAYOUT. The shape is the five-slice reference layout written in [ShapeTemplate.LayeredBuilder]
 * syntax. The outer array index is a depth slice, the inner index is a row of that slice and the
 * characters are the width, so every slice is 5 wide and `height + 3` tall. Slices and rows are
 * anchored on the controller '#', which sits in the LAST slice (the plane facing the player) on the
 * second row from the bottom: the tower body therefore grows away from the player and upwards, and
 * `ShapeTemplate.Builder#build` drops the controller cell itself.
 *
 * - 'a' frostproof machine casing: item input/output, energy input, fluid input hatches
 * - 'b' MI titanium machine casing pipe: no hatch
 * - 'c' this mod's titanium machine pipe casing: no hatch (the central spine of the tower)
 * - 'd' frostproof machine casing: fluid output hatches
 * - '#' the controller
 *
 * HEIGHT. Height 1 and height 2 reproduce the reference character for character. Every further
 * segment adds one more repeated middle row - `  d  ` / ` bbb ` / `dbcbd` / ` bbb ` / `  d  ` on the
 * five slices - right below the capped top, which is exactly the reference band that repeats, so
 * heights 3-9 are that same band stretched. The top row stays empty on the back and controller
 * slices, so the tower is closed off by the ` bcb ` cap alone.
 */
class CryogenicFractionationTowerBlockEntity(bep: BEP) :
    AbstractElectricCraftingMultiblockBlockEntity(
        bep,
        ResourceLocation.fromNamespaceAndPath(SMFCore.ID, ID),
        OrientationComponent.Params(false, false, false),
        SHAPE_TEMPLATES
    ), EnergyListComponentHolder {

    private val upgrades = UpgradeComponent()
    private val overdrive = OverdriveComponent()

    init {
        registerComponents(upgrades, overdrive)
        registerGuiComponent(
            SlotPanel(this)
                .withRedstoneControl(redstoneControl)
                .withUpgrades(upgrades)
                .withOverdrive(overdrive)
        )
        // Height selector: index i builds the shape with i + 1 segments. The same array drives the
        // REI/JEI shape variants registered in SMFMachines and the fluid-output budget below.
        registerGuiComponent(
            ShapeSelection(
                object : ShapeSelection.Behavior {
                    override fun handleClick(clickedLine: Int, delta: Int) {
                        activeShape.incrementShape(this@CryogenicFractionationTowerBlockEntity, delta)
                    }

                    override fun getCurrentIndex(line: Int): Int = activeShape.getActiveShapeIndex()
                },
                ShapeSelection.LineInfo(heightLabels, false)
            )
        )
    }

    override fun recipeType(): MachineRecipeType = SMFMachines.CRYOGENIC_FRACTIONATION_TOWER_RECIPE_TYPE

    override fun getBaseRecipeEu(): Long = MachineTier.MULTIBLOCK.getBaseEu().toLong()

    override fun getMaxRecipeEu(): Long =
        MachineTier.MULTIBLOCK.getMaxEu() + upgrades.getAddMaxEUPerTick()

    override fun isOverdriving(): Boolean = overdrive.shouldOverdrive()

    /** MI distillation tower equivalent: a taller tower may split the recipe over more outputs. */
    override fun getMaxFluidOutputs(): Int = activeShape.getActiveShapeIndex() + 1

    companion object {
        const val ID = "cryogenic_fractionation_tower"
        const val MAX_HEIGHT = 9

        /**
         * Rows that are not part of the growable stack: the casing floor, the controller row and the
         * capped top. A tower of `height` segments therefore spans `height + 3` rows, which is what
         * the reference layout shows (4 rows at height 1, 5 rows at height 2).
         */
        private const val FIXED_ROWS = 3

        private val frostproof: SimpleMember = SimpleMember.forBlockId(
            ResourceLocation.fromNamespaceAndPath("modern_industrialization", "frostproof_machine_casing")
        )
        private val titaniumCasingPipe: SimpleMember = SimpleMember.forBlockId(
            ResourceLocation.fromNamespaceAndPath("modern_industrialization", "titanium_machine_casing_pipe")
        )

        /** This mod's own titanium pipe casing, the 'c' spine of the tower. */
        private val titaniumMachinePipeCasing: SimpleMember =
            SimpleMember.forBlock(SMFBlocks.TITANIUM_MACHINE_PIPE_CASING)

        /** 'a': item input/output, energy input and fluid input hatches. */
        private val casingFlags: HatchFlags = HatchFlags.Builder()
            .with(
                HatchTypes.ITEM_INPUT, HatchTypes.ITEM_OUTPUT,
                HatchTypes.ENERGY_INPUT, HatchTypes.FLUID_INPUT
            )
            .build()

        /** 'd': fluid output hatches only. */
        private val outputFlags: HatchFlags = HatchFlags.Builder()
            .with(HatchTypes.FLUID_OUTPUT)
            .build()

        /** GUI labels of the height selector: "Height: 1" .. "Height: 9". */
        private val heightLabels: List<Component> =
            (1..MAX_HEIGHT).map { MIText.ShapeTextHeight.text(it) }

        /** One shape per height, index == height - 1. Also registered as the REI shape variants. */
        val SHAPE_TEMPLATES: Array<ShapeTemplate> = Array(MAX_HEIGHT) { i -> buildShape(i + 1) }

        private fun buildShape(height: Int): ShapeTemplate =
            ShapeTemplate.LayeredBuilder(MachineCasings.FROSTPROOF, buildLayers(height))
                .key('a', frostproof, casingFlags)
                .key('b', titaniumCasingPipe, HatchFlags.NO_HATCH)
                .key('c', titaniumMachinePipeCasing, HatchFlags.NO_HATCH)
                .key('d', frostproof, outputFlags)
                .build()

        /** The five cross-sections of the reference layout for a tower of `height` segments. */
        private fun buildLayers(height: Int): Array<Array<String>> {
            val rows = height + FIXED_ROWS
            val top = rows - 1

            // Back slice: casing band on the two bottom rows, the output spine above it and the
            // capped top left open.
            fun backFace() = Array(rows) { row ->
                when {
                    row <= 1 -> " aaa "
                    row == top -> "     "
                    else -> "  d  "
                }
            }

            // Side slices: casing floor, casing corners on the controller row, pipe band above.
            fun wall() = Array(rows) { row ->
                when (row) {
                    0 -> "aaaaa"
                    1 -> "abbba"
                    else -> " bbb "
                }
            }

            // Middle slice: a wall with the 'c' spine in the centre and 'd' outputs on both flanks.
            fun spine() = Array(rows) { row ->
                when {
                    row == 0 -> "aaaaa"
                    row == 1 -> "abcba"
                    row == top -> " bcb "
                    else -> "dbcbd"
                }
            }

            // Controller slice: '#' replaces the middle casing of the controller row.
            fun frontFace() = Array(rows) { row ->
                when {
                    row == 0 -> " aaa "
                    row == 1 -> " a#a "
                    row == top -> "     "
                    else -> "  d  "
                }
            }

            return arrayOf(backFace(), wall(), spine(), wall(), frontFace())
        }

        fun create(pos: BlockPos, state: BlockState): CryogenicFractionationTowerBlockEntity =
            CryogenicFractionationTowerBlockEntity(
                BEP(
                    SMFBlocks.CRYOGENIC_FRACTIONATION_TOWER_BLOCK_ENTITY.get() as BlockEntityType<*>,
                    pos,
                    state
                )
            )
    }
}
