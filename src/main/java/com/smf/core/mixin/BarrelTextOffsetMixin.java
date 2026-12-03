package com.smf.core.mixin;

import com.mojang.blaze3d.vertex.PoseStack;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Redirect;

/**
 * Companion to {@link BarrelIconOffsetMixin}: Modern Industrialization also draws the held item name and
 * the stored amount on every visible side, again at hardcoded offsets tuned for MI's own side art, whose
 * flat middle plate leaves the two text lines sitting just above and just below the contents icon.
 *
 * <p>On the GregTech drum texture there is no plate, so those two lines have to be laid out around the
 * icon instead of around a plate: the name sits in the middle of the upper rim band and the amount in
 * the middle of the lower one, which gives an even four way spacing of 0.08 block -- 0.08 of padding
 * above the name and below the amount, and 0.08 of clearance between each line and the centred eight
 * pixel icon (which spans block y 0.25 to 0.75).</p>
 *
 * <p>The translated values are in a -0.01 scaled text space, so 1 block equals 100 units. The four
 * {@code PoseStack.translate(double, double, double)} calls of {@code render} are, in order: the camera
 * offset, the name base, the name offset, the amount base and the amount offset (the per-block
 * {@code translate(int, int, int)} resolves to the {@code float} overload and does not take an
 * ordinal).</p>
 */
@Mixin(targets = "aztech.modern_industrialization.client.blocks.storage.barrel.DeferredBarrelTextRenderer")
public class BarrelTextOffsetMixin {
    /** Applied to the name's vertical offset, in the pre-scale space (1 block = 1.0). */
    private static final double NAME_DY = -0.01;
    /** Applied to the amount's vertical offset, in the pre-scale space (1 block = 1.0). */
    private static final double AMOUNT_DY = -0.0575;

    @Redirect(method = "render",
              at = @At(value = "INVOKE",
                       target = "Lcom/mojang/blaze3d/vertex/PoseStack;translate(DDD)V",
                       ordinal = 2))
    private static void smfcore$pullItemNameInside(PoseStack stack, double x, double y, double z) {
        stack.translate(x, y + NAME_DY, z);
    }

    @Redirect(method = "render",
              at = @At(value = "INVOKE",
                       target = "Lcom/mojang/blaze3d/vertex/PoseStack;translate(DDD)V",
                       ordinal = 4))
    private static void smfcore$pullAmountInside(PoseStack stack, double x, double y, double z) {
        stack.translate(x, y + AMOUNT_DY, z);
    }
}
