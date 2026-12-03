package com.smf.core.mixin;

import aztech.modern_industrialization.blocks.storage.tank.TankBlock;
import net.minecraft.world.item.context.BlockPlaceContext;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.block.state.StateDefinition;
import net.minecraft.world.level.block.state.properties.BlockStateProperties;
import net.minecraft.world.level.block.state.properties.DirectionProperty;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Unique;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * Gives Modern Industrialization's fluid tanks a horizontal facing, so the GregTech container
 * model that the resource pack puts on them can turn with the player like a GregTech machine.
 * <p>
 * Why this is a mixin on {@link Block} instead of on {@code TankBlock}: a block's state definition
 * is created inside the {@link Block} constructor (Block.java:192 calls
 * {@code this.createBlockStateDefinition}), and MI's tanks are built by two different call sites
 * ({@code TankPart.of} for the seven material tanks, {@code MIBlock:105} for the creative tank),
 * each with its own captured block-entity factory. Replacing the constructor - the trick used for
 * the coils - would throw that factory away. Injecting here instead keeps MI's constructor intact
 * and only adds the property.
 * <p>
 * The whitelist is simply {@code instanceof TankBlock}: MI builds exactly the eight tanks from that
 * class, and {@code large_tank} / {@code configurable_tank} are machines, not {@code TankBlock}s.
 * <p>
 * The four blockstate variants this property needs are shipped by smfcore at
 * {@code assets/modern_industrialization/blockstates/<tank>.json}, so a tank still rotates when the
 * resource pack is absent - it then just falls back to MI's own symmetric tank model.
 */
@Mixin(Block.class)
public abstract class TankFacingMixin {
    @Unique
    private static final DirectionProperty SMFCORE_FACING = BlockStateProperties.HORIZONTAL_FACING;

    @Inject(
            method = "createBlockStateDefinition(Lnet/minecraft/world/level/block/state/StateDefinition$Builder;)V",
            at = @At("HEAD"))
    private void smfcore$addTankFacing(StateDefinition.Builder<Block, BlockState> builder, CallbackInfo ci) {
        // Runs in the Block constructor through virtual dispatch, so `this` is already a TankBlock.
        if (smfcore$isTank()) {
            builder.add(SMFCORE_FACING);
        }
    }

    @Inject(
            method = "getStateForPlacement(Lnet/minecraft/world/item/context/BlockPlaceContext;)Lnet/minecraft/world/level/block/state/BlockState;",
            at = @At("HEAD"),
            cancellable = true)
    private void smfcore$placeTankFacing(BlockPlaceContext context, CallbackInfoReturnable<BlockState> cir) {
        if (!smfcore$isTank()) {
            return;
        }
        BlockState state = ((Block) (Object) this).defaultBlockState();
        if (state.hasProperty(SMFCORE_FACING)) {
            // The glass is on the north face, so face the player: opposite of where they are looking.
            cir.setReturnValue(state.setValue(SMFCORE_FACING, context.getHorizontalDirection().getOpposite()));
        }
    }

    @Unique
    private boolean smfcore$isTank() {
        return (Object) this instanceof TankBlock;
    }
}
