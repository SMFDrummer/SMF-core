package com.smf.core.mixin;

import com.smf.core.client.bloom.GtBloomSafeModeAccess;

import net.minecraft.core.SectionPos;

import com.mojang.blaze3d.vertex.VertexSorting;

import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Pseudo;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/**
 * Clears GregTech's stale bloom geometry for a chunk section that stopped having any.
 *
 * <p>The safe-mode bloom backend keeps one {@code VertexBuffer} per chunk section in
 * {@code SafeMode.BLOOM_BUFFERS} and paints all of them unconditionally: {@code drawBlockBloom}
 * walks the entire map and only skips buffers that are {@code isInvalid()} or carry no format. That
 * side never learns whether a section still holds a single bloom quad.</p>
 *
 * <p>The map is refreshed only by {@code SafeMode.bakeBloomChunkBuffers}, which runs at the tail of
 * every section rebuild and bails out <em>before</em> touching the buffer when the rebuild produced
 * no bloom geometry:</p>
 *
 * <pre>
 *     BufferBuilder builder = BLOOM_BUFFER_BUILDERS.get(sectionPos);
 *     if (builder == null || !((BufferBuilderAccessor) builder).isBuilding()) return;   // &lt;-- here
 *     MeshData mesh = builder.build();
 *     if (mesh == null) return;
 *     finishBloomBuffer(sectionPos, mesh, builder, vertexSorting);
 * </pre>
 *
 * <p>An entry can reach {@code BLOOM_BUFFER_BUILDERS} only via
 * {@code SafeMode.getOrStartBloomBuffer}, whose only caller is the supplier installed by
 * {@code SectionCompilerMixin}, and that supplier runs only for quads
 * {@code copyBloomQuad} accepted as emissive. So "no builder for the section" means exactly "this
 * rebuild emitted no bloom", and whatever sits in {@code BLOOM_BUFFERS} is a leftover from an
 * earlier rebuild.</p>
 *
 * <p>Consequences of that leftover, all observed in game: an {@code active} block toggled off keeps
 * its halo floating in mid air; the halo survives an F3+T reload, because
 * {@code deinitPostShaders} only drops the post chain and not these maps; it survives breaking the
 * block; it disappears only when some other block in the same section turns emissive, which
 * re-uploads the buffer with just the new quad; and only a level unload clears it, through
 * {@code invalidateLevelData}. Our coils and GregTech's own coil bloom are affected alike, and a
 * stale copy of our layer drawn over a live GregTech coil looks like that coil's glow having
 * died.</p>
 *
 * <p>The work is delegated to {@link GtBloomSafeModeAccess}, which reaches the three tables by
 * reflection. GregTech is not a dependency of this mod and must not become one: the target is named
 * as a string and the mixin is {@link Pseudo}, so a bare Modern Industrialization install never
 * resolves the target and skips it silently.</p>
 *
 * <p>{@code require = 0} on purpose. This is a repair of somebody else's renderer, not a feature of
 * ours: if a GregTech update renames the method, the guard should go quiet rather than abort the
 * client on a mixin failure.</p>
 */
@Pseudo
@Mixin(targets = "com.gregtechceu.gtceu.client.bloom.BloomRenderer$SafeMode")
public abstract class GtBloomStaleHaloMixin {

    @Inject(method = "bakeBloomChunkBuffers", at = @At("HEAD"), require = 0)
    private static void smfcore$dropStaleHalo(SectionPos sectionPos, VertexSorting vertexSorting, CallbackInfo ci) {
        GtBloomSafeModeAccess.dropStaleBuffer(sectionPos);
    }
}
