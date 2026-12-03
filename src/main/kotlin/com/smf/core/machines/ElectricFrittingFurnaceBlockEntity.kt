package com.smf.core.machines

import aztech.modern_industrialization.MI
import aztech.modern_industrialization.machines.BEP
import aztech.modern_industrialization.machines.blockentities.multiblocks.AbstractElectricCraftingMultiblockBlockEntity
import aztech.modern_industrialization.machines.components.OverdriveComponent
import aztech.modern_industrialization.machines.components.OrientationComponent
import aztech.modern_industrialization.machines.components.UpgradeComponent
import aztech.modern_industrialization.machines.guicomponents.ShapeSelection
import aztech.modern_industrialization.machines.guicomponents.SlotPanel
import aztech.modern_industrialization.machines.init.MachineTier
import aztech.modern_industrialization.machines.models.MachineCasing
import aztech.modern_industrialization.machines.models.MachineCasings
import aztech.modern_industrialization.machines.multiblocks.HatchFlags
import aztech.modern_industrialization.machines.multiblocks.HatchTypes
import aztech.modern_industrialization.machines.multiblocks.ShapeTemplate
import aztech.modern_industrialization.machines.multiblocks.SimpleMember
import aztech.modern_industrialization.machines.recipe.MachineRecipe
import aztech.modern_industrialization.machines.recipe.MachineRecipeType
import com.smf.core.SMFCore
import com.smf.core.blocks.SMFBlocks
import net.minecraft.core.BlockPos
import net.minecraft.network.chat.Component
import net.minecraft.resources.ResourceLocation
import net.minecraft.world.level.block.entity.BlockEntityType
import net.minecraft.world.level.block.state.BlockState

/**
 * Electric fritting furnace, built like MI's electric blast furnace: one multiblock shape per heating
 * coil tier, a shape selection line in the GUI (and the screwdriver) to pick the tier, and recipes
 * gated by that tier's EU/t cap.
 *
 * This extends [AbstractElectricCraftingMultiblockBlockEntity] rather than MI's concrete
 * `ElectricCraftingMultiblockBlockEntity`, because the latter hard-wires a single shape template
 * while the abstract parent takes a `ShapeTemplate[]`. The component setup below mirrors MI's
 * `ElectricCraftingMultiblockBlockEntity` (upgrades, overdrive, slot panel) and then adds the tier
 * selection the EBF has.
 */
class ElectricFrittingFurnaceBlockEntity(bep: BEP) :
    AbstractElectricCraftingMultiblockBlockEntity(
        bep,
        ResourceLocation.fromNamespaceAndPath(SMFCore.ID, ID),
        OrientationComponent.Params(false, false, false),
        SHAPE_VARIANTS.toTypedArray()
    ) {

    /**
     * Heating coil tier. The tier is not read from the world: MI matches only the *selected* shape,
     * and each shape demands one specific coil, so the selected index is the tier - exactly how the
     * EBF derives `tiers.get(activeShape.getActiveShapeIndex())`.
     */
    enum class CoilTier(private val coilName: String, val maxEu: Long, val englishName: String) {
        CUPRONICKEL("cupronickel_coil", 32L, "Cupronickel"),
        KANTHAL("kanthal_coil", 128L, "Kanthal"),
        SUPERCONDUCTOR("superconductor_coil", 512L, "Superconductor");

        val coilId: ResourceLocation get() = MI.id(coilName)

        /** Coil path, used as the REI category suffix and structure alternative like MI's EBF. */
        val categorySuffix: String get() = coilName

        /** Name shown in the GUI's shape selection line, mirroring MI's `ebf_tier.<coil>` keys. */
        val displayName: Component get() = Component.translatable("fritting_tier.${SMFCore.ID}.$coilName")

        companion object {
            fun byBlockId(blockId: ResourceLocation): CoilTier? = entries.firstOrNull { it.coilId == blockId }
        }
    }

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
        // The tier list in the "select multiblock shape" panel, as on the EBF. MI only matches the
        // selected shape, so picking a tier means the structure must contain that tier's coil.
        // Selection is GUI-only: `incrementShape` is called from the ShapeSelection click handler
        // and nowhere else in MI, so there is no screwdriver shortcut to mirror.
        registerGuiComponent(
            ShapeSelection(
                object : ShapeSelection.Behavior {
                    override fun handleClick(clickedLine: Int, delta: Int) {
                        activeShape.incrementShape(this@ElectricFrittingFurnaceBlockEntity, delta)
                    }

                    override fun getCurrentIndex(line: Int): Int = activeShape.activeShapeIndex
                },
                ShapeSelection.LineInfo(CoilTier.entries.map { it.displayName }, true)
            )
        )
    }

    /** Tier of the currently selected shape. */
    val coilTier: CoilTier get() = CoilTier.entries[activeShape.activeShapeIndex]

    override fun recipeType(): MachineRecipeType = SMFMachines.ELECTRIC_FRITTING_FURNACE_RECIPE_TYPE

    override fun getBaseRecipeEu(): Long = MachineTier.MULTIBLOCK.baseEu.toLong()

    /**
     * MI's multiblock tier caps at 128 EU/t (+ upgrades), which would also ban the superconductor
     * tier's recipes, so raise the machine cap to the selected coil tier's own cap.
     */
    override fun getMaxRecipeEu(): Long =
        maxOf(MachineTier.MULTIBLOCK.maxEu + upgrades.addMaxEUPerTick, coilTier.maxEu)

    override fun isOverdriving(): Boolean = overdrive.shouldOverdrive()

    /** MI's EBF equivalent: recipes above the selected coil tier never get selected. */
    override fun banRecipe(recipe: MachineRecipe): Boolean = recipe.eu > coilTier.maxEu

    companion object {
        const val ID = "electric_fritting_furnace"

        private val itemIoEnergyFlags: HatchFlags = HatchFlags.Builder()
            .with(HatchTypes.ITEM_INPUT, HatchTypes.ITEM_OUTPUT, HatchTypes.ENERGY_INPUT)
            .build()

        private val SHAPE_LAYERS: Array<Array<String>> = arrayOf(
            // depth 0 - far end: cut corners
            arrayOf(" aaa ", " bbb ", " ccc ", " bbb ", " aaa "),
            // depth 1 - body: coils and vents sit in the left and right walls
            arrayOf("aaaaa", "b   b", "c   c", "b   b", "aaaaa"),
            // depth 2
            arrayOf("aaaaa", "b   b", "c   c", "b   b", "aaaaa"),
            // depth 3
            arrayOf("aaaaa", "b   b", "c   c", "b   b", "aaaaa"),
            // depth 4 - front end: cut corners, controller at the bottom centre
            arrayOf(" a#a ", " bbb ", " ccc ", " bbb ", " aaa ")
        )

        /**
         * Block id of the shell casing: our own high temperature smelting casing, i.e. the same
         * block the controller itself is dressed in (`models/block/electric_fritting_furnace.json`
         * puts it in the model's `casing` slot). Wall and machine are one material, after GT's
         * `high_temperature_smelting_casing` body.
         */
        const val CASING_ID = "high_temperature_smelting_machine_casing"

        /**
         * MI resolves a casing key to its shell model at
         * `assets/<namespace>/models/machine_casing/<path>.json`, so this has to be the *block* id
         * in our namespace, registered through `MachineCasings.createBlockImitation` in
         * [SMFMachines.init] before this class's companion object is first touched - `get` throws
         * for an unknown key.
         */
        private val casing: MachineCasing = MachineCasings.get(SMFCore.id(CASING_ID))

        /**
         * One shape per heating coil tier, each demanding its own coil. REI lists them as three
         * separate structures - a tag member would have lumped all three coils into one entry,
         * because `MultiblockCategory` builds an entry's materials from the members' preview states.
         *
         * 5 wide x 5 tall x 5 deep sintering furnace: heating coils and heat vents wrapping a high
         * temperature smelting casing shell, after GT's multiblock look.
         *
         * `casing` is also the template's hatch casing: a hatch set into the wall reports it to the
         * client and renders that panel, so it must be the same shell the rest of the machine wears.
         *
         * AXES: `ShapeTemplate.LayeredBuilder#build` maps a definition as
         * `add(kAdjusted, jAdjusted, -iAdjusted, ...)`, i.e. the OUTER array is the DEPTH axis, the
         * ROWS inside one layer are the HEIGHT axis and the CHARACTERS are the WIDTH axis; getting
         * that wrong makes a tall machine lie on its side. Every entry is one depth slice written
         * bottom-up.
         *
         * DIRECTION: MI's own machines (`ShapeTemplate.Builder#add3by3` builds the body at z = 0..2
         * and `build()` drops the controller's own position) put the body at POSITIVE z of the
         * controller, so the controller belongs in the LAST slice - a controller in slice 0 would
         * grow the machine out of its own front face. Slice 4 is therefore the front face, with the
         * controller at its bottom centre.
         *
         * The blank corners in the two end slices are deliberate and must stay blank: they are blind
         * notches (casing on both of their flanks, never open into the 3x3 chamber), and together
         * with the filled middle slices they cut the four vertical edges of the outline, turning the
         * box into a pseudo cylinder. Filling them in squares the machine off again.
         */
        private fun shapeForCoil(coilId: ResourceLocation): ShapeTemplate =
            ShapeTemplate.LayeredBuilder(casing, SHAPE_LAYERS)
                // Hatch freedom: the whole shell (floor, ceiling and corner posts) takes item/energy hatches.
                .key('a', SimpleMember.forBlock(SMFBlocks.HIGH_TEMPERATURE_SMELTING_MACHINE_CASING), itemIoEnergyFlags)
                .key('b', SimpleMember.forBlockId(coilId), HatchFlags.NO_HATCH)
                .key('c', SimpleMember.forBlock(SMFBlocks.HEAT_VENT), HatchFlags.NO_HATCH)
                .build()

        /** The machine's shapes, in [CoilTier] order: index == tier index. Also registered for REI. */
        val SHAPE_VARIANTS: List<ShapeTemplate> = CoilTier.entries.map { shapeForCoil(it.coilId) }

        fun create(pos: BlockPos, state: BlockState): ElectricFrittingFurnaceBlockEntity =
            ElectricFrittingFurnaceBlockEntity(
                BEP(
                    SMFBlocks.ELECTRIC_FRITTING_FURNACE_BLOCK_ENTITY.get() as BlockEntityType<*>,
                    pos,
                    state
                )
            )
    }
}
