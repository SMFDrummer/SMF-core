package com.smf.core.client.bloom;

import com.mojang.blaze3d.systems.RenderSystem;
import com.mojang.blaze3d.vertex.BufferBuilder;
import com.mojang.blaze3d.vertex.VertexBuffer;

import net.minecraft.core.SectionPos;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.lang.reflect.Field;
import java.util.Map;

/**
 * Reaches into GregTech's safe-mode bloom caches without linking against GregTech.
 *
 * <p>GregTech is not a dependency of this mod, so nothing here may import a {@code gtceu} type or be
 * compiled against one. The three tables are {@code public static} fields of
 * {@code BloomRenderer$SafeMode}, so plain {@link Class#getField} finds them, and everything degrades
 * to a no-op when the mod is absent or the fields have moved.</p>
 *
 * <p>The one operation exposed is "throw away the bloom geometry cached for a section that no longer
 * has any", which is what GregTech's own {@code SafeMode.invalidateSectionData} does with the sort
 * state and the uploaded buffer. That method is package-private and only called on chunk unload, so
 * it cannot be reached from here and is reproduced instead.</p>
 *
 * <p>What the three tables mean, and why they answer "does this section still have bloom":</p>
 * <ul>
 *   <li>{@code BLOOM_BUFFER_BUILDERS} — filled by {@code getOrStartBloomBuffer}, whose only caller is
 *       the supplier {@code SectionCompilerMixin} installs, and that supplier runs only for quads
 *       {@code BloomRenderer.copyBloomQuad} accepted as emissive. So an entry exists for a section
 *       exactly while a rebuild is painting bloom geometry into it, and {@code finishBloomBuffer}
 *       removes it again once the mesh is uploaded.</li>
 *   <li>{@code BLOOM_BUFFER_SORT_STATES} — written by {@code finishBloomBuffer} for every section that
 *       did emit bloom, and cleared only by {@code invalidateSectionData} / {@code invalidateLevelData}.
 *       It is therefore the durable record of "this section has had bloom".</li>
 *   <li>{@code BLOOM_BUFFERS} — the uploaded {@code VertexBuffer} per section, drawn unconditionally
 *       by {@code drawBlockBloom}, which skips only {@code isInvalid()} buffers.</li>
 * </ul>
 */
public final class GtBloomSafeModeAccess {

    private static final Logger LOGGER = LoggerFactory.getLogger("smfcore");

    private static final String SAFE_MODE = "com.gregtechceu.gtceu.client.bloom.BloomRenderer$SafeMode";

    private static Field bufferBuildersField;

    private static Field sortStatesField;

    private static Field buffersField;

    /** Guards lazy resolution; the tables themselves are concurrent maps. */
    private static volatile boolean resolved;

    private GtBloomSafeModeAccess() {
    }

    /**
     * Drops the cached bloom geometry of {@code sectionPos} if the rebuild that just finished emitted
     * nothing for it.
     *
     * <p>Called at the head of {@code SafeMode.bakeBloomChunkBuffers}, which runs at the tail of every
     * section rebuild on a chunk worker thread. "No builder for this section" at that moment means
     * "this rebuild painted no bloom", and anything left in the caches is a halo whose owner is gone.</p>
     *
     * <p>The removal is queued on the render thread rather than performed here, and it is queued
     * without first testing whether a buffer currently exists. Both choices are about ordering:
     * {@code finishBloomBuffer} queues the upload of a freshly baked section through
     * {@link RenderSystem#recordRenderCall} from this same worker thread, and
     * {@code RenderSystem.replayQueue} drains that queue in submission order. A section that emitted
     * bloom in one rebuild and nothing in the next therefore gets its upload first and this removal
     * second, even though no buffer existed yet at the instant this method ran. Testing for the buffer
     * now would skip exactly that halo, which is the common case — toggling an {@code active} block off
     * right after turning it on. Closing on the render thread is separately required: a
     * {@code VertexBuffer.close()} issues GL deletes.</p>
     */
    public static void dropStaleBuffer(SectionPos sectionPos) {
        if (!resolved) {
            resolve();
        }
        if (!resolved) {
            return;
        }
        try {
            @SuppressWarnings("unchecked")
            Map<SectionPos, BufferBuilder> builders =
                    (Map<SectionPos, BufferBuilder>) bufferBuildersField.get(null);
            if (builders == null) {
                return;
            }
            if (builders.containsKey(sectionPos)) {
                // This rebuild painted bloom geometry; GregTech's own bake path replaces the buffer.
                return;
            }

            @SuppressWarnings("unchecked")
            Map<SectionPos, Object> sortStates = (Map<SectionPos, Object>) sortStatesField.get(null);
            @SuppressWarnings("unchecked")
            Map<SectionPos, VertexBuffer> buffers = (Map<SectionPos, VertexBuffer>) buffersField.get(null);
            // Nothing was ever emitted for this section, so there is nothing that could be stale. This
            // keeps the guard free for the overwhelming majority of sections, which never hold bloom.
            boolean everHadBloom = sortStates != null && sortStates.containsKey(sectionPos);
            if (!everHadBloom && (buffers == null || !buffers.containsKey(sectionPos))) {
                return;
            }
            RenderSystem.recordRenderCall(() -> dropNow(sectionPos));
        } catch (ReflectiveOperationException | LinkageError e) {
            // GregTech changed shape under us: leave its caches alone rather than break chunk meshing.
            resolved = false;
        }
    }

    /** Render-thread half of {@link #dropStaleBuffer}. */
    private static void dropNow(SectionPos sectionPos) {
        try {
            @SuppressWarnings("unchecked")
            Map<SectionPos, Object> sortStates = (Map<SectionPos, Object>) sortStatesField.get(null);
            if (sortStates != null) {
                sortStates.remove(sectionPos);
            }

            @SuppressWarnings("unchecked")
            Map<SectionPos, VertexBuffer> buffers = (Map<SectionPos, VertexBuffer>) buffersField.get(null);
            VertexBuffer stale = buffers == null ? null : buffers.remove(sectionPos);
            if (stale != null) {
                stale.close();
            }
        } catch (ReflectiveOperationException | LinkageError e) {
            resolved = false;
        }
    }

    private static synchronized void resolve() {
        if (resolved) {
            return;
        }
        Class<?> safeMode;
        try {
            safeMode = Class.forName(SAFE_MODE);
        } catch (ClassNotFoundException | LinkageError e) {
            // No GregTech installed: the normal case for a bare Modern Industrialization pack.
            return;
        }
        try {
            bufferBuildersField = safeMode.getField("BLOOM_BUFFER_BUILDERS");
            sortStatesField = safeMode.getField("BLOOM_BUFFER_SORT_STATES");
            buffersField = safeMode.getField("BLOOM_BUFFERS");
            resolved = true;
            LOGGER.info("[SMF] GregTech bloom stale-halo guard active");
        } catch (NoSuchFieldException | LinkageError e) {
            // GregTech is here but its bloom caches moved: stay silent in game, be explicit in the log.
            LOGGER.warn("[SMF] GregTech bloom stale-halo guard inactive: {}", e.toString());
        }
    }
}
