package com.smf.core.client.model.gauge;

import java.util.List;

import javax.annotation.Nullable;

import aztech.modern_industrialization.machines.models.MachineModelClientData;

import net.minecraft.client.renderer.block.model.BakedQuad;
import net.minecraft.client.renderer.block.model.ItemOverrides;
import net.minecraft.client.renderer.block.model.ItemTransforms;
import net.minecraft.client.renderer.texture.TextureAtlasSprite;
import net.minecraft.core.Direction;
import net.minecraft.util.Mth;
import net.minecraft.util.RandomSource;
import net.minecraft.world.level.block.state.BlockState;
import net.neoforged.neoforge.client.model.IDynamicBakedModel;
import net.neoforged.neoforge.client.model.data.ModelData;
import net.neoforged.neoforge.client.model.data.ModelProperty;

/**
 * A plain cube whose side texture is picked from an eight-step gauge strip.
 * <p>
 * GregTech's lapotronic batteries cycle an eight-cell window to look busy; here the same window is
 * repurposed as a real charge indicator: {@link #LEVEL} holds 0..8 and the matching frame of the
 * strip is drawn on all four sides, so a storage unit shows how full it is from the outside.
 * <p>
 * The level arrives through {@link ModelData}, put there by a mixin on
 * {@code MachineBlockEntity#getModelData()} -- a baked model cannot see the block entity itself.
 * <p>
 * The same {@code ModelData} also carries MI's {@link MachineModelClientData#KEY}, which is how the
 * wrench-selected output face reaches us: a storage unit can have its output side set exactly like a
 * hatch, and that face gets an extra badge quad in front of the body.
 */
public final class EnergyCubeBakedModel implements IDynamicBakedModel {

    /** 0..8, the number of lit gauge cells. */
    public static final ModelProperty<Integer> LEVEL = new ModelProperty<>();

    /** Indexed by {@link Direction#ordinal()}; every entry is a whole cube face. */
    private final BakedQuad[][] quads;

    /**
     * The wrench-selected output face badge, or {@code null} when the model declares no
     * {@code output} texture. It is a transparent overlay floated off the face, so it is drawn on top
     * of the body quad rather than instead of it.
     */
    private final @Nullable BakedQuad[] outputQuads;

    private final TextureAtlasSprite particle;
    private final boolean ambientOcclusion;
    private final boolean gui3d;
    private final boolean blockLight;
    private final ItemTransforms transforms;

    EnergyCubeBakedModel(BakedQuad[][] quads, @Nullable BakedQuad[] outputQuads, TextureAtlasSprite particle,
                         boolean ambientOcclusion, boolean gui3d, boolean blockLight, ItemTransforms transforms) {
        this.quads = quads;
        this.outputQuads = outputQuads;
        this.particle = particle;
        this.ambientOcclusion = ambientOcclusion;
        this.gui3d = gui3d;
        this.blockLight = blockLight;
        this.transforms = transforms;
    }

    /** Number of frames baked into {@link #quads}; the gauge always has nine (empty + 1..8 cells). */
    public int frameCount() {
        return this.quads.length;
    }

    @Override
    public List<BakedQuad> getQuads(@Nullable BlockState state, @Nullable Direction side, RandomSource rand,
                                    ModelData data, @Nullable net.minecraft.client.renderer.RenderType renderType) {
        if (side == null) {
            return List.of();
        }
        int level = 0;
        Integer published = data == null ? null : data.get(LEVEL);
        if (published != null) {
            level = Mth.clamp(published, 0, this.quads.length - 1);
        }
        BakedQuad body = this.quads[level][side.ordinal()];
        if (this.outputQuads == null || data == null) {
            return List.of(body);
        }
        // The wrench writes the chosen face into MI's own model data; the storage unit answers to the
        // wrench exactly like a hatch does, so the same badge marks it.
        MachineModelClientData machineData = data.get(MachineModelClientData.KEY);
        if (machineData == null || machineData.outputDirection != side) {
            return List.of(body);
        }
        return List.of(body, this.outputQuads[side.ordinal()]);
    }

    @Override
    public boolean useAmbientOcclusion() {
        return this.ambientOcclusion;
    }

    @Override
    public boolean isGui3d() {
        return this.gui3d;
    }

    @Override
    public boolean usesBlockLight() {
        return this.blockLight;
    }

    @Override
    public boolean isCustomRenderer() {
        return false;
    }

    /**
     * Cutout, always. The body is fully opaque, but the wrench badge is mostly transparent and a solid
     * pass would draw its transparent pixels as black.
     */
    @Override
    public net.neoforged.neoforge.client.ChunkRenderTypeSet getRenderTypes(BlockState state, RandomSource rand,
                                                                           ModelData data) {
        return net.neoforged.neoforge.client.ChunkRenderTypeSet.of(
                net.minecraft.client.renderer.RenderType.cutout());
    }

    @Override
    public TextureAtlasSprite getParticleIcon() {
        return this.particle;
    }

    @Override
    public ItemTransforms getTransforms() {
        return this.transforms;
    }

    @Override
    public ItemOverrides getOverrides() {
        return ItemOverrides.EMPTY;
    }
}
