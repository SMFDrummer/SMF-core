package com.smf.core.mixin;

import aztech.modern_industrialization.machines.MachineBlockEntity;
import aztech.modern_industrialization.machines.blockentities.AbstractStorageMachineBlockEntity;
import aztech.modern_industrialization.machines.components.EnergyComponent;
import com.smf.core.machines.EnergyLevelFlag;

import net.minecraft.world.level.Level;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Unique;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/**
 * Turns the stored energy of the MI energy storage units into an eight-step level.
 * <p>
 * The front of a GregTech lapotronic battery is an eight-cell gauge that fills from the bottom up,
 * and the MI storage units are the blocks that should show it. Their energy buffer is a
 * {@code MachineComponent.ServerOnly}, so the level is computed here on the server and shipped to the
 * client through the block entity update packet (see {@code MachineBlockEntityActiveFlagMixin}); the
 * client-side copy only ever reads the number back out of NBT.
 * <p>
 * A {@code sync} is only requested when the level actually changes, so a storage unit that sits at a
 * steady charge sends nothing at all.
 */
@Mixin(AbstractStorageMachineBlockEntity.class)
public abstract class StorageUnitLevelMixin implements EnergyLevelFlag {

    @Unique
    private int smfcore$level = 0;

    @Override
    public int smfcore$getEnergyLevel() {
        return this.smfcore$level;
    }

    @Override
    public void smfcore$setEnergyLevel(int level) {
        this.smfcore$level = level;
    }

    @Inject(method = "tick", at = @At("TAIL"))
    private void smfcore$refreshEnergyLevel(CallbackInfo ci) {
        MachineBlockEntity self = (MachineBlockEntity) (Object) this;
        Level level = self.getLevel();
        if (level == null || level.isClientSide()) {
            return;
        }
        EnergyComponent energy = ((AbstractStorageMachineBlockEntity) (Object) this).getEnergyComponent();
        long capacity = energy.getCapacity();
        // Round the fill up so that a cell lights as soon as its twelfth is reached; an empty buffer
        // stays dark and a full one lights all eight cells. Double maths keeps the product from
        // overflowing on the creative-tier capacities.
        int target = capacity <= 0L ? 0 : (int) Math.min(8L, (long) Math.ceil(energy.getEu() * 8.0 / capacity));
        if (target != this.smfcore$level) {
            this.smfcore$level = target;
            self.sync(true);
        }
    }
}
