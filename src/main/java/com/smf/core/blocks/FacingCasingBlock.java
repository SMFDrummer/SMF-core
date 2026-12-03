package com.smf.core.blocks;

import net.minecraft.core.Direction;
import net.minecraft.world.item.context.BlockPlaceContext;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.Mirror;
import net.minecraft.world.level.block.Rotation;
import net.minecraft.world.level.block.state.BlockBehaviour;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.block.state.StateDefinition;
import net.minecraft.world.level.block.state.properties.BlockStateProperties;
import net.minecraft.world.level.block.state.properties.DirectionProperty;

/**
 * A casing block that remembers which way it faces, so the decorated front can look at the player
 * who placed it.
 *
 * <p>GregTech's machine hulls carry a red energy ring on one face only; MI's hulls have no facing
 * property at all, which would pin that ring to the north face forever. The block class is swapped
 * in from {@code MIBlockCoilMixin}, while MI still has the block id in hand -- the block itself is
 * built later, by the deferred registry, and by then nothing identifies it as a hull.
 *
 * <p>FACING is {@code HORIZONTAL_FACING}, so the top and bottom faces never rotate and the model
 * maps its {@code north} texture to the front. Placement mirrors the tanks: the front points back
 * at the player, i.e. {@code getOpposite()} of the direction the player is looking.
 */
public class FacingCasingBlock extends Block {
    public static final DirectionProperty FACING = BlockStateProperties.HORIZONTAL_FACING;

    public FacingCasingBlock(BlockBehaviour.Properties properties) {
        super(properties);
        this.registerDefaultState(this.stateDefinition.any().setValue(FACING, Direction.NORTH));
    }

    @Override
    protected void createBlockStateDefinition(StateDefinition.Builder<Block, BlockState> builder) {
        builder.add(FACING);
    }

    @Override
    public BlockState getStateForPlacement(BlockPlaceContext context) {
        return this.defaultBlockState().setValue(FACING, context.getHorizontalDirection().getOpposite());
    }

    @Override
    protected BlockState rotate(BlockState state, Rotation rotation) {
        return state.setValue(FACING, rotation.rotate(state.getValue(FACING)));
    }

    @Override
    protected BlockState mirror(BlockState state, Mirror mirror) {
        return state.rotate(mirror.getRotation(state.getValue(FACING)));
    }
}
