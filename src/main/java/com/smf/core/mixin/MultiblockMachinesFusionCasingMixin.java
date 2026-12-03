package com.smf.core.mixin;

import aztech.modern_industrialization.machines.init.MultiblockMachines;
import aztech.modern_industrialization.machines.multiblocks.SimpleMember;
import net.minecraft.resources.ResourceLocation;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Shadow;
import org.spongepowered.asm.mixin.Unique;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.ModifyArg;

/**
 * Builds the fusion reactor's shell out of our own {@code smfcore:fusion_casing} instead of MI's
 * {@code highly_advanced_machine_hull}.
 *
 * <p>{@code MultiblockMachines.fusionReactor()} fills the 15x15x15 shell with two members: the hull
 * for the plain wall sections and the fusion chamber for the corner columns. Every hull block is
 * added through one of the two {@code ShapeTemplate.Builder#add} overloads, always with the same
 * {@code highlyAdvancedHull} object, so rewriting that single argument rewrites the whole wall and
 * leaves the chambers, the hatch flags and every coordinate untouched.</p>
 *
 * <p>{@code highlyAdvancedHull} is a field used by that one shape and nothing else — verified by
 * grepping the jar sources: it only appears at its declaration, in the fusion reactor builder, and
 * in the assignment that fills it in. So this cannot leak into another multiblock.</p>
 *
 * <p>The member matches by block id rather than by a block supplier so the shape can be built
 * during MI's static initialisation, long before any registry lookup happens; the id is only
 * resolved when a shape is actually matched against the world. As a consequence a reactor that was
 * already built out of hulls no longer forms — that is intended, the walls are a different block
 * now.</p>
 */
@Mixin(MultiblockMachines.class)
public abstract class MultiblockMachinesFusionCasingMixin {

    @Shadow
    private static SimpleMember highlyAdvancedHull;

    @Unique
    private static final SimpleMember SMFCORE_FUSION_CASING =
            SimpleMember.forBlockId(ResourceLocation.fromNamespaceAndPath("smfcore", "fusion_casing"));

    @Unique
    private static final String SMFCORE_ADD_PLAIN =
            "Laztech/modern_industrialization/machines/multiblocks/ShapeTemplate$Builder;"
                    + "add(IIILaztech/modern_industrialization/machines/multiblocks/SimpleMember;)"
                    + "Laztech/modern_industrialization/machines/multiblocks/ShapeTemplate$Builder;";

    @Unique
    private static final String SMFCORE_ADD_FLAGGED =
            "Laztech/modern_industrialization/machines/multiblocks/ShapeTemplate$Builder;"
                    + "add(IIILaztech/modern_industrialization/machines/multiblocks/SimpleMember;"
                    + "Laztech/modern_industrialization/machines/multiblocks/HatchFlags;)"
                    + "Laztech/modern_industrialization/machines/multiblocks/ShapeTemplate$Builder;";

    @ModifyArg(method = "fusionReactor",
            at = @At(value = "INVOKE", target = SMFCORE_ADD_PLAIN),
            index = 3)
    private static SimpleMember smfcore$fusionWall(SimpleMember member) {
        return member == highlyAdvancedHull ? SMFCORE_FUSION_CASING : member;
    }

    @ModifyArg(method = "fusionReactor",
            at = @At(value = "INVOKE", target = SMFCORE_ADD_FLAGGED),
            index = 3)
    private static SimpleMember smfcore$fusionWallWithFlags(SimpleMember member) {
        return member == highlyAdvancedHull ? SMFCORE_FUSION_CASING : member;
    }
}
