package com.smf.core.mixin;

import aztech.modern_industrialization.machines.MachineBlockEntity;
import aztech.modern_industrialization.machines.blockentities.multiblocks.AbstractCraftingMultiblockBlockEntity;
import aztech.modern_industrialization.machines.components.IsActiveComponent;
import aztech.modern_industrialization.machines.multiblocks.ShapeMatcher;
import aztech.modern_industrialization.machines.multiblocks.ShapeTemplate;
import com.smf.core.machines.multiblock.ActiveBlock;
import com.smf.core.machines.multiblock.MachineActiveFlag;
import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.world.level.Level;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.block.state.properties.BooleanProperty;
import org.spongepowered.asm.mixin.Final;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Shadow;
import org.spongepowered.asm.mixin.Unique;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

import java.util.ArrayList;
import java.util.List;

/**
 * Lights up the "active" member blocks of a crafting multiblock while it runs a recipe.
 *
 * MI already computes exactly that state every tick — {@code AbstractCraftingMultiblockBlockEntity#tick}
 * feeds {@code crafter.tickRecipe()} into its {@code IsActiveComponent} — so this hooks the tail of
 * that same tick and mirrors it onto every member block implementing {@link ActiveBlock} (the heat
 * vent). Hooking here instead of in an SMF block entity means machines registered from KubeJS
 * (which are plain MI multiblocks) are covered as well.
 *
 * Only state *transitions* touch the world: the positions that were lit are remembered, so a
 * running-but-unchanged machine costs a single boolean comparison per tick, and turning off clears
 * exactly the blocks this machine lit (a shape change cannot strand a glowing vent). The very first
 * tick after a load always rescans, because a vent that was lit when its chunk unloaded is restored
 * from disk still lit while this block entity has no memory of lighting it.
 */
@Mixin(AbstractCraftingMultiblockBlockEntity.class)
public class CraftingMultiblockActiveMembersMixin {

    /**
     * MI's own "is this machine processing right now" flag, written a few instructions earlier in
     * the same tick. Read through a shadow instead of {@code getMachineModelData()} so nothing
     * client-side is touched on the server.
     */
    @Shadow
    @Final
    private IsActiveComponent isActive;

    @Unique
    private Boolean smfcore$lastActive = null;

    @Unique
    private final List<BlockPos> smfcore$litMembers = new ArrayList<>();

    @Inject(method = "tick", at = @At("TAIL"))
    private void smfcore$syncActiveMembers(CallbackInfo ci) {
        AbstractCraftingMultiblockBlockEntity self = (AbstractCraftingMultiblockBlockEntity) (Object) this;
        Level level = self.getLevel();
        if (level == null || level.isClientSide) {
            return;
        }

        boolean first = smfcore$lastActive == null;
        boolean active = this.isActive.isActive;
        if (!first && smfcore$lastActive == active) {
            return;
        }
        smfcore$lastActive = active;

        if (active || first) {
            smfcore$applyToMembers(self, level, active);
        } else {
            for (BlockPos pos : smfcore$litMembers) {
                smfcore$setActive(level, pos, false);
            }
            smfcore$litMembers.clear();
            smfcore$applyToHatches(self, level, self.getActiveShape(), false);
        }
    }

    /** Walks the machine's member positions and sets every active-capable block to {@code active}. */
    @Unique
    private void smfcore$applyToMembers(AbstractCraftingMultiblockBlockEntity self, Level level, boolean active) {
        smfcore$litMembers.clear();
        ShapeTemplate shape = self.getActiveShape();
        if (shape == null) {
            return;
        }
        Direction facing = self.getOrientation().facingDirection;
        BlockPos controller = self.getBlockPos();
        for (BlockPos templatePos : shape.simpleMembers.keySet()) {
            BlockPos pos = ShapeMatcher.toWorldPos(controller, facing, templatePos);
            // Never load a chunk from here; a member outside the loaded area simply stays untouched.
            if (!level.isLoaded(pos)) {
                continue;
            }
            if (smfcore$setActive(level, pos, active) && active) {
                smfcore$litMembers.add(pos.immutable());
            }
        }
        smfcore$applyToHatches(self, level, shape, active);
    }

    /**
     * Tells the machine's hatches whether it is running.
     * <p>
     * A hatch is not a member block: it is matched through {@code shape.hatchFlags} and only learns the
     * multiblock's casing when {@code HatchBlockEntity.link} is called, so the member walk above never
     * reaches it. {@code HatchBlockEntity.getMachineModelData} also never sets {@code isActive}, which
     * left every item/fluid/energy hatch showing its idle casing texture while the machine worked.
     * {@link com.smf.core.mixin.HatchActiveFlagMixin} reports the flag and
     * {@link MachineBlockEntityActiveFlagMixin} carries it to the client; the re-sync is forced so the
     * client rebuilds the model data, otherwise the texture would only change on the next reload.
     */
    @Unique
    private void smfcore$applyToHatches(AbstractCraftingMultiblockBlockEntity self, Level level,
                                        ShapeTemplate shape, boolean active) {
        if (shape == null || shape.hatchFlags.isEmpty()) {
            return;
        }
        Direction facing = self.getOrientation().facingDirection;
        BlockPos controller = self.getBlockPos();
        for (BlockPos templatePos : shape.hatchFlags.keySet()) {
            BlockPos pos = ShapeMatcher.toWorldPos(controller, facing, templatePos);
            if (!level.isLoaded(pos)) {
                continue;
            }
            if (level.getBlockEntity(pos) instanceof MachineActiveFlag flag && flag.smfcore$isActive() != active) {
                flag.smfcore$setActive(active);
                if (level.getBlockEntity(pos) instanceof MachineBlockEntity machine) {
                    machine.sync(true);
                }
            }
        }
    }

    /** Returns true if the block at {@code pos} is an active-capable member block. */
    @Unique
    private boolean smfcore$setActive(Level level, BlockPos pos, boolean active) {
        if (!level.isLoaded(pos)) {
            return false;
        }
        BlockState state = level.getBlockState(pos);
        if (!(state.getBlock() instanceof ActiveBlock activeBlock)) {
            return false;
        }
        BooleanProperty property = activeBlock.getActiveProperty();
        if (state.getValue(property) != active) {
            // UPDATE_CLIENTS only: purely visual, and skipping neighbour updates keeps this write
            // from pulling a neighbouring chunk in.
            level.setBlock(pos, state.setValue(property, active), Block.UPDATE_CLIENTS);
        }
        return true;
    }
}
