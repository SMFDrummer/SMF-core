package com.smf.core.blocks;

import com.smf.core.machines.multiblock.ActiveBlock;

import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.block.state.StateDefinition;
import net.minecraft.world.level.block.state.properties.BooleanProperty;

/**
 * A casing-like block that lights up while the multiblock machine around it runs a recipe.
 *
 * <p>GregTech gives its machine casings an {@code active} blockstate property and swaps the whole
 * model when it is set; the same trick is used here for the parts of a machine that read as
 * "working" rather than as decoration. Two things drive it:
 *
 * <ul>
 *   <li>Blocks the mod owns itself (the heat vent, the electrolytic cell) simply extend this class.
 *   <li>Modern Industrialization builds its coils as plain {@code Block}s — {@code
 *       PartTemplate#asColumnBlock} hands {@code Block::new} to the registry — so there is no
 *       property to flip. {@code MIBlockCoilMixin} swaps that constructor for this class on ids
 *       ending in {@code _coil}, which gives the coil an {@code active} state without touching the
 *       rest of MI's block registry.
 * </ul>
 *
 * <p>The state itself is never set by the block: {@link ActiveBlock} marks the block as a candidate,
 * and {@code CraftingMultiblockActiveMembersMixin} mirrors the controller's running flag onto every
 * member of an assembled multiblock. Every coil inside a running blast furnace, or every cell inside
 * a running electrolyzer, lights up on its own, and the same block placed loose stays cold.
 */
public class ActiveCasingBlock extends Block implements ActiveBlock {

    /** True while the machine this block belongs to is processing. */
    public static final BooleanProperty ACTIVE = BooleanProperty.create("active");

    public ActiveCasingBlock(Properties properties) {
        super(properties);
        this.registerDefaultState(this.stateDefinition.any().setValue(ACTIVE, false));
    }

    @Override
    protected void createBlockStateDefinition(StateDefinition.Builder<Block, BlockState> builder) {
        builder.add(ACTIVE);
    }

    @Override
    public BooleanProperty getActiveProperty() {
        return ACTIVE;
    }
}
