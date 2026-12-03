package com.smf.core.mixin;

import aztech.modern_industrialization.machines.MachineBlockEntity;
import com.smf.core.machines.EnergyLevelFlag;
import com.smf.core.machines.multiblock.MachineActiveFlag;

import net.minecraft.core.HolderLookup;
import net.minecraft.nbt.CompoundTag;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * Carries {@link MachineActiveFlag} across MI's block entity update packet.
 * <p>
 * MI's machines sync by rebuilding their model data on the client: {@code getUpdateTag} writes a
 * {@code remesh} marker plus every component's {@code writeClientNbt}, and the client's
 * {@code load(CompoundTag, HolderLookup.Provider, boolean)} takes the {@code readClientNbt} path when
 * that marker is present and then asks for a fresh model data rebuild. Our flag has to ride the same
 * packet, otherwise a hatch would be lit on the server but still idle on the client.
 * <p>
 * Both hooks are harmless on machines that do not implement the flag: the {@code instanceof} guard
 * skips them, so no extra NBT is ever written for anything but hatches.
 */
@Mixin(MachineBlockEntity.class)
public class MachineBlockEntityActiveFlagMixin {

    @Inject(method = "getUpdateTag(Lnet/minecraft/core/HolderLookup$Provider;)Lnet/minecraft/nbt/CompoundTag;",
            at = @At("TAIL"))
    private void smfcore$writeActiveFlag(HolderLookup.Provider registries, CallbackInfoReturnable<CompoundTag> cir) {
        if ((Object) this instanceof MachineActiveFlag flag) {
            cir.getReturnValue().putBoolean("smfcore_active", flag.smfcore$isActive());
        }
        if ((Object) this instanceof EnergyLevelFlag flag) {
            cir.getReturnValue().putInt("smfcore_energy_level", flag.smfcore$getEnergyLevel());
        }
    }

    @Inject(method = "load(Lnet/minecraft/nbt/CompoundTag;Lnet/minecraft/core/HolderLookup$Provider;Z)V",
            at = @At("TAIL"))
    private void smfcore$readActiveFlag(CompoundTag tag, HolderLookup.Provider registries, boolean isUpgradingMachine,
                                        CallbackInfo ci) {
        if ((Object) this instanceof MachineActiveFlag flag && tag.contains("smfcore_active")) {
            flag.smfcore$setActive(tag.getBoolean("smfcore_active"));
        }
        if ((Object) this instanceof EnergyLevelFlag flag && tag.contains("smfcore_energy_level")) {
            flag.smfcore$setEnergyLevel(tag.getInt("smfcore_energy_level"));
        }
    }
}
