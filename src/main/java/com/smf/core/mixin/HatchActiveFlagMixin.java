package com.smf.core.mixin;

import aztech.modern_industrialization.machines.models.MachineModelClientData;
import aztech.modern_industrialization.machines.multiblocks.HatchBlockEntity;
import com.smf.core.machines.multiblock.MachineActiveFlag;

import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Unique;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * Makes a hatch report the running state of its multiblock.
 * <p>
 * {@code HatchBlockEntity.getMachineModelData()} builds a {@code MachineModelClientData} from the
 * matched casing and the orientation and then returns it -- it never calls {@code active(...)}, unlike
 * {@code GeneratorMultiblockBlockEntity} and {@code AbstractCraftingMultiblockBlockEntity} which both
 * do. A hatch therefore kept showing the idle casing while its machine was working, which is the bug
 * this mixin fixes: with {@code isActive} set, {@code smfcore:gt_ctm} swaps to the casing's
 * {@code active} texture pair.
 * <p>
 * The flag is written and read over MI's own block entity update tag by
 * {@link MachineBlockEntityActiveFlagMixin}, so nothing extra is sent that MI would not already send
 * when a hatch re-syncs.
 */
@Mixin(HatchBlockEntity.class)
public abstract class HatchActiveFlagMixin implements MachineActiveFlag {

    @Unique
    private boolean smfcore$active = false;

    @Override
    public boolean smfcore$isActive() {
        return this.smfcore$active;
    }

    @Override
    public void smfcore$setActive(boolean active) {
        this.smfcore$active = active;
    }

    @Inject(method = "getMachineModelData", at = @At("RETURN"), cancellable = true)
    private void smfcore$reportActive(CallbackInfoReturnable<MachineModelClientData> cir) {
        if (this.smfcore$active) {
            MachineModelClientData data = cir.getReturnValue();
            if (data != null) {
                cir.setReturnValue(data.active(true));
            }
        }
    }
}
