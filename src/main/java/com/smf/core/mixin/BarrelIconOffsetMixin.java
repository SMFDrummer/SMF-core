package com.smf.core.mixin;

import com.mojang.blaze3d.vertex.PoseStack;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Redirect;

/**
 * Modern Industrialization draws the contents icon of a barrel on each visible horizontal side, at a
 * hardcoded offset that was tuned for MI's own side art. That texture has a flat plate across the middle
 * where the icon and the two text lines sit. The GregTech drum texture used by this pack has no such
 * plate: it has a rim along the top and bottom, a hoop just inside each rim, and a six pixel tall stave
 * field between them. An eight pixel icon centred at y = 0.5625 therefore overruns the hoop above it.
 *
 * <p>The icon is placed by the second {@code PoseStack.translate(double, double, double)} call of
 * {@code BarrelRenderer#render}, after {@code scale(0.5)}. Its y of 1.125 puts the centre at block
 * y = 0.5625, so 1.0 puts it at 0.5, dead centre of the drum's stave field.</p>
 */
@Mixin(targets = "aztech.modern_industrialization.client.blocks.storage.barrel.BarrelRenderer")
public class BarrelIconOffsetMixin {
    /** Offset applied to the icon's y, in the half scale space the icon is drawn in. */
    private static final double ICON_DY = -0.125;

    @Redirect(method = "render",
              at = @At(value = "INVOKE",
                       target = "Lcom/mojang/blaze3d/vertex/PoseStack;translate(DDD)V",
                       ordinal = 1))
    private void smfcore$centreBarrelIcon(PoseStack stack, double x, double y, double z) {
        stack.translate(x, y + ICON_DY, z);
    }
}
