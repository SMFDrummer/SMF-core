package com.smf.core.mixin;

import aztech.modern_industrialization.machines.multiblocks.MultiblockMachineBlockEntity;
import aztech.modern_industrialization.machines.multiblocks.ShapeMatcher;
import aztech.modern_industrialization.machines.multiblocks.ShapeTemplate;
import com.smf.core.machines.multiblock.SMFMemberStateRestore;
import com.smf.core.machines.multiblock.SMFMultiblockBlockEntity;
import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.level.Level;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

import java.util.ArrayList;
import java.util.List;

/**
 * Resets the member-block state a removed MI multiblock controller owned (lit heat vents, in
 * particular) so a broken controller cannot leave a wall of vents glowing forever.
 *
 * The work is deferred to the next server tick through {@link SMFMemberStateRestore}: this method
 * also runs while a chunk unloads, and any level access there (reading a neighbour, or writing
 * through `setBlockAndUpdate`) would synchronously load that chunk back and deadlock the chunk
 * system. Only the member positions are computed here, which needs nothing but the shape template,
 * the controller position and its facing.
 *
 * SMF machines enqueue themselves in {@code SMFMultiblockBlockEntity#setRemoved} together with
 * their hidden-member flags, so they are skipped here to avoid a duplicate entry.
 */
@Mixin(MultiblockMachineBlockEntity.class)
public class MultiblockMachineRemovalMixin {

    @Inject(method = "setRemoved", at = @At("TAIL"))
    private void smfcore$resetMemberState(CallbackInfo ci) {
        MultiblockMachineBlockEntity self = (MultiblockMachineBlockEntity) (Object) this;
        if (self instanceof SMFMultiblockBlockEntity) {
            return;
        }
        Level level = self.getLevel();
        if (!(level instanceof ServerLevel serverLevel)) {
            return;
        }
        ShapeTemplate shape = self.getActiveShape();
        if (shape == null || shape.simpleMembers.isEmpty()) {
            return;
        }
        Direction facing = self.getOrientation().facingDirection;
        BlockPos controller = self.getBlockPos();
        List<BlockPos> members = new ArrayList<>(shape.simpleMembers.size());
        for (BlockPos templatePos : shape.simpleMembers.keySet()) {
            members.add(ShapeMatcher.toWorldPos(controller, facing, templatePos));
        }
        SMFMemberStateRestore.enqueue(serverLevel, controller, members);
    }
}
