package com.smf.core.mixin;

import aztech.modern_industrialization.client.machines.MachineBlockEntityRenderer;
import aztech.modern_industrialization.client.machines.models.MachineBakedModel;
import aztech.modern_industrialization.client.util.ModelHelper;
import aztech.modern_industrialization.machines.models.MachineModelClientData;

import net.minecraft.client.renderer.block.model.BakedQuad;
import net.minecraft.client.renderer.texture.TextureAtlasSprite;
import net.minecraft.core.Direction;
import net.neoforged.neoforge.client.model.pipeline.QuadBakingVertexConsumer;

import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Shadow;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * Lets machines without a facing direction show their running overlay.
 * <p>
 * MI draws the idle overlay on every face from the baked model ({@code getSprite(..., false)}, hard coded),
 * and layers the {@code *_active} variants on top from this block-entity renderer. The renderer bails out
 * outright when the machine has no facing:
 *
 * <pre>
 *     var facing = data.frontDirection;
 *     if (data.frontDirection == null) {
 *         return null;
 *     }
 * </pre>
 *
 * A machine registered with {@code OrientationComponent.Params.noFacing(...)} - the single-block diesel
 * generators among them - therefore never gets its {@code top_active} quad painted, so a running machine
 * keeps a dead lid.
 * <p>
 * The baked model already falls back to {@code Direction.NORTH} for exactly this case
 * ({@code Objects.requireNonNullElse(data.frontDirection, Direction.NORTH)}), so we do the same here and
 * only take over when the facing is missing. Machines that do have a facing keep MI's cached path untouched,
 * and any face whose {@code *_active} sprite is not declared in the model still resolves to no quad.
 * <p>
 * Client only: this class lives in the {@code client} list of {@code smfcore.mixins.json}.
 */
@Mixin(MachineBlockEntityRenderer.class)
public abstract class MachineBERFrontlessActiveMixin {

    @Shadow
    private MachineBakedModel model;

    @Inject(method = "getCachedQuad", at = @At("HEAD"), cancellable = true)
    private void smfcore$activeOverlaysWithoutFacing(MachineModelClientData data, Direction side,
            CallbackInfoReturnable<BakedQuad> cir) {
        if (data.frontDirection != null || this.model == null) {
            // MI's own path: machines with a facing, and the first frame before the model is resolved.
            return;
        }

        TextureAtlasSprite sprite = MachineBakedModel.getSprite(this.model.getSprites(data.casing), side,
                Direction.NORTH, true);
        if (sprite == null) {
            cir.setReturnValue(null);
            return;
        }

        // Same depth MI uses for its active overlays, so this quad sits in front of the idle one.
        cir.setReturnValue(ModelHelper.bakeSprite(new QuadBakingVertexConsumer(), side, sprite,
                -2 * MachineBakedModel.Z_OFFSET));
    }
}
