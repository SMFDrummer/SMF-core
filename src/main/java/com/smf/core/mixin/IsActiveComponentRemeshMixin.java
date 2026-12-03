package com.smf.core.mixin;

import aztech.modern_industrialization.machines.MachineBlockEntity;
import aztech.modern_industrialization.machines.components.IsActiveComponent;

import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Redirect;

/**
 * Makes a machine ask for a remesh when its running state flips.
 * <p>
 * {@link IsActiveComponent#updateActive(boolean, MachineBlockEntity)} calls {@code be.sync(false)}.
 * That {@code false} becomes the {@code remesh} flag of the block entity update tag, and on the client
 * {@code MachineBlockEntity.load(...)} only calls {@code WorldHelper.forceChunkRemesh(...)} and
 * {@code requestModelDataUpdate()} when that flag is set. Without the flag the cached
 * {@code ModelData} of the block keeps reporting the old {@code isActive}, so a baked casing model
 * keeps showing its idle textures even though the machine is running.
 * <p>
 * The built-in overlay faces never showed the problem because {@code MachineBlockEntityRenderer} reads
 * the component directly every frame. A casing that swaps to a pair of {@code active} textures -- which
 * is what {@code smfcore:gt_ctm} does -- goes through {@code ModelData} instead, and that copy was stale.
 * <p>
 * Passing {@code true} here just opts the active flag into the remesh path MI already has; the extra
 * chunk rebuild happens once per start and once per stop, not every tick.
 */
@Mixin(IsActiveComponent.class)
public class IsActiveComponentRemeshMixin {

    @Redirect(method = "updateActive",
            at = @At(value = "INVOKE",
                    target = "Laztech/modern_industrialization/machines/MachineBlockEntity;sync(Z)V"))
    private void smfcore$remeshOnActiveChange(MachineBlockEntity machine, boolean forceRemesh) {
        machine.sync(true);
    }
}
