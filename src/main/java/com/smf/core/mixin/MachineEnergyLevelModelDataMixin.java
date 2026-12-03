package com.smf.core.mixin;

import aztech.modern_industrialization.machines.MachineBlockEntity;
import com.smf.core.client.model.gauge.EnergyCubeBakedModel;
import com.smf.core.machines.EnergyLevelFlag;

import net.neoforged.neoforge.client.model.data.ModelData;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * Publishes the storage-unit charge level into {@link ModelData} so a baked model can read it.
 * <p>
 * Quads cannot see a block entity, and MI's model-data object only carries its own casing/overlay
 * fields, so the eight-step gauge level has to ride along as an extra property. The method is
 * {@code final} on MI's side, but an injection at {@code RETURN} can still replace the value.
 * <p>
 * Client only: this only ever runs while models are being resolved for rendering, and the property
 * type lives in a client package.
 */
@Mixin(MachineBlockEntity.class)
public class MachineEnergyLevelModelDataMixin {

    @Inject(method = "getModelData()Lnet/neoforged/neoforge/client/model/data/ModelData;",
            at = @At("RETURN"), cancellable = true)
    private void smfcore$publishEnergyLevel(CallbackInfoReturnable<ModelData> cir) {
        if ((Object) this instanceof EnergyLevelFlag flag) {
            // derive() keeps MI's own key, which its machine model reads back out to pick overlays.
            cir.setReturnValue(cir.getReturnValue().derive()
                    .with(EnergyCubeBakedModel.LEVEL, flag.smfcore$getEnergyLevel())
                    .build());
        }
    }
}
