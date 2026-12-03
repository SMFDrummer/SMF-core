package com.smf.core.client.model.gtctm;

import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

import net.minecraft.client.Minecraft;
import net.minecraft.core.BlockPos;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.resources.ResourceLocation;
import net.minecraft.world.level.BlockAndTintGetter;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.entity.BlockEntity;
import net.minecraft.world.level.block.state.BlockState;

import aztech.modern_industrialization.client.machines.models.MachineBakedModel;
import aztech.modern_industrialization.machines.MachineBlockEntity;
import aztech.modern_industrialization.machines.models.MachineModelClientData;
import aztech.modern_industrialization.machines.models.MachineCasing;

/**
 * Answers one question for the connected-texture loader: <em>which casing surface does this block
 * present?</em>
 *
 * <p>Two blocks join only when they present the same surface. For an ordinary block that is simply
 * its registry id, so plain casings join plain casings of their own kind. Machines are the reason
 * this class exists: a multiblock controller and every hatch bolted onto it have to look like the
 * casing they are built out of, not like themselves &mdash; otherwise the machine shell would never
 * connect to the casing wall it is embedded in.
 *
 * <p>The surface of a machine comes from Modern Industrialization itself:
 *
 * <ul>
 *   <li>a hatch that is already part of a formed multiblock reports the casing the shape matcher
 *       linked it to ({@code HatchBlockEntity.getMachineModelData()}), which by default is the
 *       controller's casing but may be a different one for special structures &mdash; exactly the
 *       behaviour we want, and it comes for free;</li>
 *   <li>anything else falls back to the casing baked into its model, which is what
 *       {@code MachineBakedModel.getBaseCasing()} exposes.</li>
 * </ul>
 *
 * <p>Results are cached per block because the model-derived answer cannot change without the block
 * models being baked again; {@link #clear()} is wired to that event.
 */
public final class GtCtmSurface {
    private static final Map<Block, ResourceLocation> BY_BLOCK = new ConcurrentHashMap<>();

    private GtCtmSurface() {
    }

    /** Drops the cache. Called whenever block models are baked again (resource reload). */
    public static void clear() {
        BY_BLOCK.clear();
    }

    /**
     * The casing surface presented at {@code pos}, or {@code null} when the block cannot be resolved
     * to anything (the caller then treats the neighbour as dissimilar).
     */
    public static ResourceLocation keyOf(BlockAndTintGetter level, BlockPos pos, BlockState state) {
        BlockEntity be = level.getBlockEntity(pos);
        if (be instanceof MachineBlockEntity machine) {
            MachineModelClientData data = machine.getMachineModelData();
            if (data != null && data.casing != null) {
                return surfaceOf(data.casing);
            }
        }
        return byBlock(state.getBlock());
    }

    /**
     * Reduces a Modern Industrialization casing to the block it stands for.
     *
     * <p>{@code MachineCasing.key} is not always a block id. Most casings are block imitations and
     * use their block id as the key ({@code heatproof_machine_casing}, {@code frostproof_machine_casing},
     * ...), but a few are keyed by the material name instead &mdash; steel is
     * {@code modern_industrialization:steel}, bronze is {@code modern_industrialization:bronze} &mdash;
     * while the block you actually place is {@code steel_machine_casing} / {@code bronze_machine_casing}.
     * Comparing those keys against a neighbour's registry id never matches, so a multiblock built out
     * of steel casings would leave a seam around itself. When the key is not a real block, fall back to
     * the block the casing imitates, which is exactly the one players build the walls from.
     */
    private static ResourceLocation surfaceOf(MachineCasing casing) {
        if (BuiltInRegistries.BLOCK.containsKey(casing.key)) {
            return casing.key;
        }
        if (casing.imitatedBlock != null) {
            Block imitated = casing.imitatedBlock.get();
            if (imitated != null) {
                ResourceLocation id = BuiltInRegistries.BLOCK.getKey(imitated);
                if (id != null) {
                    return id;
                }
            }
        }
        return casing.key;
    }

    private static ResourceLocation byBlock(Block block) {
        ResourceLocation cached = BY_BLOCK.get(block);
        if (cached != null) {
            return cached;
        }
        ResourceLocation key = computeByBlock(block);
        BY_BLOCK.put(block, key);
        return key;
    }

    private static ResourceLocation computeByBlock(Block block) {
        try {
            MachineBakedModel machine = asMachineModel(block);
            if (machine != null) {
                MachineCasing casing = machine.getBaseCasing();
                if (casing != null) {
                    return surfaceOf(casing);
                }
            }
        } catch (RuntimeException ignored) {
            // Models are not available yet (early resource reload); fall back to the block id.
        }
        return BuiltInRegistries.BLOCK.getKey(block);
    }

    private static MachineBakedModel asMachineModel(Block block) {
        var shaper = Minecraft.getInstance().getBlockRenderer().getBlockModelShaper();
        var model = shaper.getBlockModel(block.defaultBlockState());
        return model instanceof MachineBakedModel machine ? machine : null;
    }
}
