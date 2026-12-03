package com.smf.core.mixin;

import java.util.ArrayList;
import java.util.List;

import aztech.modern_industrialization.machines.MachineBlockEntity;
import aztech.modern_industrialization.machines.blockentities.multiblocks.GeneratorMultiblockBlockEntity;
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

/**
 * Lights up the {@code active} casing blocks of a generator multiblock while it actually produces.
 *
 * The plasma turbine is a {@link GeneratorMultiblockBlockEntity}, not a crafting multiblock, so
 * {@code CraftingMultiblockActiveMembersMixin} never sees it. That machine is also the reason this
 * mixin exists at all: its shell is made of the plasma-handling iridium casing, whose active state
 * animates the conduit pattern in the middle of the texture.
 *
 * Unlike the crafting variant this walks the whole bounding box of the shape instead of only its
 * {@code simpleMembers}. A turbine declares just a ring of sixteen member positions; everything else
 * in its volume is the default hatch casing, and both are the very same block, so limiting the walk
 * to the explicit members would light a scattered ring inside a dark shell.
 *
 * Only state transitions touch the world, and every write is {@code UPDATE_CLIENTS} because this is
 * purely visual.
 */
@Mixin(GeneratorMultiblockBlockEntity.class)
public class GeneratorMultiblockActiveMembersMixin {

    @Shadow
    @Final
    private IsActiveComponent isActiveComponent;

    @Unique
    private Boolean smfcore$lastActive = null;

    @Unique
    private final List<BlockPos> smfcore$litMembers = new ArrayList<>();

    @Inject(method = "tick", at = @At("TAIL"))
    private void smfcore$syncActiveMembers(CallbackInfo ci) {
        GeneratorMultiblockBlockEntity self = (GeneratorMultiblockBlockEntity) (Object) this;
        Level level = self.getLevel();
        if (level == null || level.isClientSide) {
            return;
        }

        boolean first = smfcore$lastActive == null;
        boolean active = this.isActiveComponent.isActive;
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

    @Unique
    private void smfcore$applyToMembers(GeneratorMultiblockBlockEntity self, Level level, boolean active) {
        smfcore$litMembers.clear();
        ShapeTemplate shape = self.getActiveShape();
        if (shape == null || shape.simpleMembers.isEmpty()) {
            return;
        }

        int minX = Integer.MAX_VALUE, minY = Integer.MAX_VALUE, minZ = Integer.MAX_VALUE;
        int maxX = Integer.MIN_VALUE, maxY = Integer.MIN_VALUE, maxZ = Integer.MIN_VALUE;
        for (BlockPos templatePos : shape.simpleMembers.keySet()) {
            minX = Math.min(minX, templatePos.getX());
            minY = Math.min(minY, templatePos.getY());
            minZ = Math.min(minZ, templatePos.getZ());
            maxX = Math.max(maxX, templatePos.getX());
            maxY = Math.max(maxY, templatePos.getY());
            maxZ = Math.max(maxZ, templatePos.getZ());
        }

        Direction facing = self.getOrientation().facingDirection;
        BlockPos controller = self.getBlockPos();
        for (int x = minX; x <= maxX; x++) {
            for (int y = minY; y <= maxY; y++) {
                for (int z = minZ; z <= maxZ; z++) {
                    BlockPos pos = ShapeMatcher.toWorldPos(controller, facing, new BlockPos(x, y, z));
                    // Never load a chunk from here; a member outside the loaded area simply stays untouched.
                    if (!level.isLoaded(pos)) {
                        continue;
                    }
                    if (smfcore$setActive(level, pos, active) && active) {
                        smfcore$litMembers.add(pos.immutable());
                    }
                }
            }
        }
        smfcore$applyToHatches(self, level, shape, active);
    }

    /**
     * Tells the machine's hatches whether it is running, so that a hatch's casing model can switch to
     * the {@code active} texture pair. Hatches are matched through {@code shape.hatchFlags} rather than
     * the member list, and their own model data never sets {@code isActive}, so both sides need help:
     * {@link com.smf.core.mixin.HatchActiveFlagMixin} reports the flag and
     * {@link MachineBlockEntityActiveFlagMixin} ships it with the block entity update packet.
     */
    @Unique
    private void smfcore$applyToHatches(GeneratorMultiblockBlockEntity self, Level level,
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

    /** Returns true if the block at {@code pos} is an active-capable block. */
    @Unique
    private boolean smfcore$setActive(Level level, BlockPos pos, boolean active) {
        BlockState state = level.getBlockState(pos);
        if (!(state.getBlock() instanceof ActiveBlock activeBlock)) {
            return false;
        }
        BooleanProperty property = activeBlock.getActiveProperty();
        if (state.getValue(property) != active) {
            level.setBlock(pos, state.setValue(property, active), Block.UPDATE_CLIENTS);
        }
        return true;
    }
}
