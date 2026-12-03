package com.smf.core.mixin;

import aztech.modern_industrialization.compat.kubejs.KubeJSProxy;
import aztech.modern_industrialization.machines.blockentities.multiblocks.ElectricBlastFurnaceBlockEntity;
import com.smf.core.mixinutil.SMFEbfTiers;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

import java.util.function.Consumer;

/**
 * Feeds the superconductor tier into MI's EBF tier registration when KubeJS is absent, i.e. when
 * {@code KubeJSProxy.instance} is this base no-op proxy. See {@link SMFEbfTiers}.
 */
@Mixin(KubeJSProxy.class)
public class EbfTierKubeJSProxyMixin {

    @Inject(method = "fireAddEbfTiersEvent", at = @At("TAIL"))
    private void smfcore$addSuperconductorTier(Consumer<ElectricBlastFurnaceBlockEntity.Tier> tierConsumer, CallbackInfo ci) {
        SMFEbfTiers.addSuperconductorTier(tierConsumer);
    }
}
