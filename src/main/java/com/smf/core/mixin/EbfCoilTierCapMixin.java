package com.smf.core.mixin;

import aztech.modern_industrialization.machines.blockentities.multiblocks.ElectricBlastFurnaceBlockEntity;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * Raises the EBF's own EU/t cap to the active coil tier's cap.
 *
 * MI's EBF bans recipes above {@code getMaxRecipeEu()} (MI's multiblock tier: 128 EU/t plus
 * upgrades) as well as above the active tier's cap. That is fine for the two built-in tiers, whose
 * caps are 32 and 128, but it would silently neuter a higher tier: the superconductor tier's
 * recipes would be listed by REI and then refused by the machine. Taking the maximum of the two
 * leaves the built-in behaviour untouched (max(128, 32) and max(128, 128) are unchanged) and only
 * lifts the ceiling for tiers above MI's multiblock tier.
 *
 * The tier is read through {@link ActiveShapeAccessorMixin}, i.e. the same
 * {@code tiers.get(activeShape.getActiveShapeIndex())} the EBF itself uses in {@code banRecipe}.
 */
@Mixin(ElectricBlastFurnaceBlockEntity.class)
public abstract class EbfCoilTierCapMixin {

    @Inject(method = "getMaxRecipeEu", at = @At("RETURN"), cancellable = true)
    private void smfcore$capForCoilTier(CallbackInfoReturnable<Long> cir) {
        int index = ((ActiveShapeAccessorMixin) (Object) this).smfcore$activeShape().getActiveShapeIndex();
        long tierMax = ElectricBlastFurnaceBlockEntity.tiers.get(index).maxBaseEu();
        if (tierMax > cir.getReturnValue()) {
            cir.setReturnValue(tierMax);
        }
    }
}
