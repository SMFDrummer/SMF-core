package com.smf.core.machines

import aztech.modern_industrialization.machines.BEP
import aztech.modern_industrialization.machines.blockentities.multiblocks.ElectricCraftingMultiblockBlockEntity
import aztech.modern_industrialization.machines.models.MachineCasings
import aztech.modern_industrialization.machines.multiblocks.HatchFlags
import aztech.modern_industrialization.machines.multiblocks.HatchTypes
import aztech.modern_industrialization.machines.multiblocks.ShapeTemplate
import aztech.modern_industrialization.machines.multiblocks.SimpleMember
import com.smf.core.SMFCore
import com.smf.core.blocks.SMFBlocks
import net.minecraft.core.BlockPos
import net.minecraft.resources.ResourceLocation
import net.minecraft.world.level.block.entity.BlockEntityType
import net.minecraft.world.level.block.state.BlockState

/**
 * Hyper Pressure Reactor, laid out after GregTech's **Industrial Autoclave** (`MTEMultiAutoclave`).
 *
 * The reference is a 7 (wide) x 7 (tall) x 9 (deep) pressure vessel: a full stainless shell with
 * glass window bands near the floor and the ceiling, a PTFE frame cage around the middle two
 * columns, a fluid-pipe spine and an item-pipe spine crossing the centre, and a heating coil run
 * along the ceiling. The controller sits in the middle of the floor row on the player-facing face.
 *
 * ### Letter map (GregTech -> this mod)
 *
 * | GT | GT block | count | here |
 * |---|---|---|---|
 * | `A` | Pressure Containment Casing (hatch adder) | 152 | `modern_industrialization:clean_stainless_steel_machine_casing`, all hatches |
 * | `B` | any tiered glass | 42 | `smfcore:tempered_glass`, no hatch |
 * | `C` | PTFE frame | 42 | `smfcore:stainless_steel_scaffolding`, no hatch |
 * | `D` | fluid pipe casing (tiered) | 14 | `smfcore:stainless_steel_machine_pipe_casing`, no hatch |
 * | `E` | item pipe casing (tiered) | 7 | `smfcore:titanium_machine_pipe_casing`, no hatch |
 * | `F` | heating coil | 7 | `modern_industrialization:cupronickel_coil`, no hatch |
 *
 * Everything except `A` is a **placeholder without hatch capability**: GregTech's tiered pipe
 * casings and coil grant parallel / EU-efficiency bonuses that have no MI counterpart, so they are
 * deliberately inert here. Only the `A` shell takes hatches, which is exactly where GT puts them.
 *
 * ### Axis conversion
 *
 * GregTech writes `transpose(String[][])` in `checkPiece` order — `[c][b][a]`, `b = 0` is the
 * **top**, `c = 0` is **closest to the player** and the controller sits at `(a=3, b=6, c=0)`.
 * MI's `LayeredBuilder` reads `layers[i][j][k]` with `x = k - kController`,
 * `y = j - jController` and `z = -(i - iController)`, so the arrays below are
 * `c` reversed (`i = 8 - c`, controller in the last layer so the hull extends away from the
 * player), `b` reversed (`j = 6 - b`, row 0 = controller floor) and `a` straight through.
 */
class HyperPressureReactorBlockEntity(bep: BEP) :
    ElectricCraftingMultiblockBlockEntity(
        bep,
        ResourceLocation.fromNamespaceAndPath(SMFCore.ID, ID),
        SHAPE,
        SMFMachines.HYPER_PRESSURE_REACTOR_RECIPE_TYPE
    ) {

    companion object {
        const val ID = "hyper_pressure_reactor"

        /** GregTech's `A`: item in/out, fluid in/out and energy in hatches. */
        private val mainHatchFlags: HatchFlags = HatchFlags.Builder()
            .with(
                HatchTypes.ITEM_INPUT, HatchTypes.ITEM_OUTPUT,
                HatchTypes.FLUID_INPUT, HatchTypes.FLUID_OUTPUT,
                HatchTypes.ENERGY_INPUT
            )
            .build()

        private val shell: SimpleMember = SimpleMember.forBlockId(
            ResourceLocation.fromNamespaceAndPath("modern_industrialization", "clean_stainless_steel_machine_casing")
        )

        /** GregTech's `B`, the glass bands. */
        private val window: SimpleMember = SimpleMember.forBlock(SMFBlocks.TEMPERED_GLASS)

        /** GregTech's `C`, the PTFE frame cage. */
        private val frame: SimpleMember = SimpleMember.forBlock(SMFBlocks.STAINLESS_STEEL_SCAFFOLDING)

        /** GregTech's `D`, the fluid pipe spine. */
        private val fluidSpine: SimpleMember = SimpleMember.forBlock(SMFBlocks.STAINLESS_STEEL_MACHINE_PIPE_CASING)

        /** GregTech's `E`, the item pipe spine. */
        private val itemSpine: SimpleMember = SimpleMember.forBlock(SMFBlocks.TITANIUM_MACHINE_PIPE_CASING)

        /** GregTech's `F`, the heating coil run. */
        private val coil: SimpleMember = SimpleMember.forBlockId(
            ResourceLocation.fromNamespaceAndPath("modern_industrialization", "cupronickel_coil")
        )

        val SHAPE: ShapeTemplate = ShapeTemplate.LayeredBuilder(
            MachineCasings.CLEAN_STAINLESS_STEEL,
            arrayOf(
                // i = 0 -- GregTech c = 8, the far end of the vessel.
                arrayOf("A AAA A", "AABBBAA", "ABBBBBA", "ABBBBBA", "ABBBBBA", " ABBBA ", "  AAA  "),
                // i = 1 -- c = 7, the glass band and frame ring closing the far end.
                arrayOf("  AAA  ", " AA AA ", "A C C A", "ACDEDCA", "A C C A", " AA AA ", "  AFA  "),
                // i = 2..6 -- c = 6..2, the straight body: frame cage + both pipe spines + coil.
                arrayOf("  AAA  ", " A   A ", "A C C A", "ACDEDCA", "A C C A", " A   A ", "  AFA  "),
                arrayOf("  AAA  ", " A   A ", "A C C A", "ACDEDCA", "A C C A", " A   A ", "  AFA  "),
                arrayOf("  AAA  ", " A   A ", "A C C A", "ACDEDCA", "A C C A", " A   A ", "  AFA  "),
                arrayOf("  AAA  ", " A   A ", "A C C A", "ACDEDCA", "A C C A", " A   A ", "  AFA  "),
                arrayOf("  AAA  ", " A   A ", "A C C A", "ACDEDCA", "A C C A", " A   A ", "  AFA  "),
                // i = 7 -- c = 1, the near glass band, mirroring the far one.
                arrayOf("  AAA  ", " AA AA ", "A C C A", "ACDEDCA", "A C C A", " AA AA ", "  AFA  "),
                // i = 8 -- c = 0, the player-facing face with the controller in the floor row.
                arrayOf("A A#A A", "AABBBAA", "ABBBBBA", "ABBBBBA", "ABBBBBA", " ABBBA ", "  AAA  ")
            )
        )
            .key('A', shell, mainHatchFlags)
            .key('B', window, HatchFlags.NO_HATCH)
            .key('C', frame, HatchFlags.NO_HATCH)
            .key('D', fluidSpine, HatchFlags.NO_HATCH)
            .key('E', itemSpine, HatchFlags.NO_HATCH)
            .key('F', coil, HatchFlags.NO_HATCH)
            .build()

        fun create(pos: BlockPos, state: BlockState): HyperPressureReactorBlockEntity =
            HyperPressureReactorBlockEntity(
                BEP(
                    SMFBlocks.HYPER_PRESSURE_REACTOR_BLOCK_ENTITY.get() as BlockEntityType<*>,
                    pos,
                    state
                )
            )
    }
}
