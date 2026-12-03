package com.smf.core.mixin;

import aztech.modern_industrialization.compat.kubejs.LoadedKubeJSProxy;
import aztech.modern_industrialization.machines.blockentities.multiblocks.ElectricBlastFurnaceBlockEntity;
import com.smf.core.mixinutil.SMFEbfTiers;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

import java.util.function.Consumer;

/**
 * Same as {@link EbfTierKubeJSProxyMixin} for the KubeJS-loaded proxy: this override replaces the
 * base no-op and does not call super, so the tier has to be fed in here as well when KubeJS is
 * installed. The injection runs after the KubeJS scripts, so script-registered tiers win and a
 * duplicate registration is swallowed by {@link SMFEbfTiers}.
 */
@Mixin(LoadedKubeJSProxy.class)
public class EbfTierLoadedKubeJSProxyMixin {

    @Inject(method = "fireAddEbfTiersEvent", at = @At("TAIL"))
    private void smfcore$addSuperconductorTier(Consumer<ElectricBlastFurnaceBlockEntity.Tier> tierConsumer, CallbackInfo ci) {
        SMFEbfTiers.addSuperconductorTier(tierConsumer);
    }
}
