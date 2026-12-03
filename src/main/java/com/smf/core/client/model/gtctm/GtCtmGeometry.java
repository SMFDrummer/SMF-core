package com.smf.core.client.model.gtctm;

import com.google.gson.JsonObject;
import com.google.gson.JsonParseException;

import java.util.function.Function;

import net.minecraft.client.renderer.RenderType;
import net.minecraft.client.renderer.block.model.BakedQuad;
import net.minecraft.client.renderer.block.model.ItemOverrides;
import net.minecraft.client.renderer.texture.TextureAtlas;
import net.minecraft.client.renderer.texture.TextureAtlasSprite;
import net.minecraft.client.resources.model.BakedModel;
import net.minecraft.client.resources.model.Material;
import net.minecraft.client.resources.model.ModelBaker;
import net.minecraft.client.resources.model.ModelState;
import net.minecraft.core.Direction;
import net.minecraft.resources.ResourceLocation;
import net.neoforged.neoforge.client.ChunkRenderTypeSet;
import net.neoforged.neoforge.client.model.geometry.IGeometryBakingContext;
import net.neoforged.neoforge.client.model.geometry.IUnbakedGeometry;

/**
 * Unbaked side of the GregTech-style connected texture model.
 * <p>
 * JSON contract:
 * <ul>
 *   <li>{@code textures.all} (required) - the ordinary 16x16 texture, i.e. the "no neighbour connected"
 *       appearance. Its 2x2 quadrants are the fallback for edges that touch nothing.</li>
 *   <li>{@code textures.ctm} (optional) - the 32x32 connection sheet. Defaults to {@code all + "_ctm"}.</li>
 *   <li>{@code textures.particle} (optional) - break particle icon. Defaults to {@code all}.</li>
 *   <li>{@code textures.top} / {@code textures.bottom} (optional) - a different ordinary texture for
 *       the up / down face, each with its own sheet {@code top_ctm} / {@code bottom_ctm} (falling back
 *       to {@code top + "_ctm"}). GregTech casings frequently use a plainer cap than their sides.</li>
 *   <li>{@code textures.active} / {@code textures.active_ctm} (optional) - the same pair again for the
 *       <em>running</em> state. A machine casing is never given an {@code active} block state: the
 *       machine block entity reports {@code MachineModelClientData.isActive} instead, and this model
 *       picks the active pair whenever that flag is set. Without these two entries the model ignores
 *       the flag entirely, so every casing authored before this existed is unaffected.</li>
 *   <li>{@code textures.emissive} / {@code emissive_ctm} (optional) - a <em>second quad layer</em>
 *       stacked on the ordinary one and drawn with a full-bright lightmap, which is what makes a
 *       running coil glow in the dark. This is the loader's stand-in for GregTech's {@code
 *       cube_2_layer} second element: that one carries {@code neoforge_data {block_light: 15,
 *       sky_light: 15}} and {@code shade: false}, and NeoForge turns the pair into
 *       {@code QuadTransformers.applyingLightmap(15, 15)} on every vertex it bakes. The layer is
 *       always drawn, so a model that wants it only while running should be the one the
 *       {@code active=true} blockstate variant points at.</li>
 * </ul>
 * Anything else (rotation, display transforms) is not modelled; use a parent model if it is needed.
 */
public final class GtCtmGeometry implements IUnbakedGeometry<GtCtmGeometry> {

    private final Material baseMaterial;
    private final Material ctmMaterial;
    private final Material particleMaterial;
    private final Material topMaterial;
    private final Material topCtmMaterial;
    private final Material bottomMaterial;
    private final Material bottomCtmMaterial;
    private final Material activeMaterial;
    private final Material activeCtmMaterial;
    private final Material emissiveMaterial;
    private final Material emissiveCtmMaterial;
    private final ChunkRenderTypeSet renderTypes;

    private GtCtmGeometry(Material baseMaterial, Material ctmMaterial, Material particleMaterial,
                          Material topMaterial, Material topCtmMaterial,
                          Material bottomMaterial, Material bottomCtmMaterial,
                          Material activeMaterial, Material activeCtmMaterial,
                          Material emissiveMaterial, Material emissiveCtmMaterial,
                          ChunkRenderTypeSet renderTypes) {
        this.baseMaterial = baseMaterial;
        this.ctmMaterial = ctmMaterial;
        this.particleMaterial = particleMaterial;
        this.topMaterial = topMaterial;
        this.topCtmMaterial = topCtmMaterial;
        this.bottomMaterial = bottomMaterial;
        this.bottomCtmMaterial = bottomCtmMaterial;
        this.activeMaterial = activeMaterial;
        this.activeCtmMaterial = activeCtmMaterial;
        this.emissiveMaterial = emissiveMaterial;
        this.emissiveCtmMaterial = emissiveCtmMaterial;
        this.renderTypes = renderTypes;
    }

    /**
     * Maps the model JSON's {@code render_type} to the chunk layer the baked model reports. NeoForge
     * only applies {@code render_type} to models built from elements, so a loader-based model has to
     * carry the value across itself; without it anything with see-through pixels is drawn solid.
     */
    private static ChunkRenderTypeSet renderTypes(JsonObject json) {
        if (!json.has("render_type")) {
            return null;
        }
        String name = json.get("render_type").getAsString();
        return switch (name) {
            case "minecraft:solid" -> ChunkRenderTypeSet.of(RenderType.solid());
            case "minecraft:cutout" -> ChunkRenderTypeSet.of(RenderType.cutout());
            case "minecraft:cutout_mipped" -> ChunkRenderTypeSet.of(RenderType.cutoutMipped());
            case "minecraft:translucent" -> ChunkRenderTypeSet.of(RenderType.translucent());
            default -> throw new JsonParseException("smfcore:gt_ctm does not know render_type " + name);
        };
    }

    public static GtCtmGeometry fromJson(JsonObject json) {
        if (!json.has("textures")) {
            throw new JsonParseException("smfcore:gt_ctm needs a \"textures\" object with an \"all\" entry");
        }
        JsonObject textures = json.getAsJsonObject("textures");

        ResourceLocation baseId = resolve(textures, "all");
        if (baseId == null) {
            throw new JsonParseException("smfcore:gt_ctm needs \"textures.all\"");
        }
        ResourceLocation ctmId = resolve(textures, "ctm");
        if (ctmId == null) {
            ctmId = ResourceLocation.fromNamespaceAndPath(baseId.getNamespace(), baseId.getPath() + "_ctm");
        }
        ResourceLocation particleId = resolve(textures, "particle");
        if (particleId == null) {
            particleId = baseId;
        }
        ResourceLocation topId = resolve(textures, "top");
        ResourceLocation bottomId = resolve(textures, "bottom");
        ResourceLocation activeId = resolve(textures, "active");
        ResourceLocation emissiveId = resolve(textures, "emissive");
        return new GtCtmGeometry(
                material(baseId), material(ctmId), material(particleId),
                material(topId), material(withSheet(textures, topId, "top_ctm")),
                material(bottomId), material(withSheet(textures, bottomId, "bottom_ctm")),
                material(activeId), material(withSheet(textures, activeId, "active_ctm")),
                material(emissiveId), material(withSheet(textures, emissiveId, "emissive_ctm")),
                renderTypes(json));
    }

    /**
     * A cap only ever replaces the matching ordinary texture / sheet as a pair, so a missing explicit
     * sheet is derived the same way the main {@code ctm} entry is.
     */
    private static ResourceLocation withSheet(JsonObject textures, ResourceLocation id, String key) {
        if (id == null) {
            return null;
        }
        ResourceLocation explicit = resolve(textures, key);
        return explicit != null ? explicit
                : ResourceLocation.fromNamespaceAndPath(id.getNamespace(), id.getPath() + "_ctm");
    }

    private static Material material(ResourceLocation id) {
        return id == null ? null : new Material(TextureAtlas.LOCATION_BLOCKS, id);
    }

    private static ResourceLocation resolve(JsonObject textures, String key) {
        if (!textures.has(key)) {
            return null;
        }
        String value = textures.get(key).getAsString();
        for (int guard = 0; value.startsWith("#") && guard < 8; guard++) {
            String ref = value.substring(1);
            if (!textures.has(ref)) {
                throw new JsonParseException("smfcore:gt_ctm cannot resolve texture reference " + value);
            }
            value = textures.get(ref).getAsString();
        }
        if (value.startsWith("#")) {
            throw new JsonParseException("smfcore:gt_ctm texture reference loop on \"" + key + "\"");
        }
        return ResourceLocation.parse(value);
    }

    @Override
    public BakedModel bake(IGeometryBakingContext context, ModelBaker baker,
                           Function<Material, TextureAtlasSprite> spriteGetter, ModelState modelState,
                           ItemOverrides overrides) {
        TextureAtlasSprite base = spriteGetter.apply(this.baseMaterial);
        TextureAtlasSprite sheet = spriteGetter.apply(this.ctmMaterial);
        TextureAtlasSprite particle = spriteGetter.apply(this.particleMaterial);

        TextureAtlasSprite[] bases = new TextureAtlasSprite[6];
        TextureAtlasSprite[] sheets = new TextureAtlasSprite[6];
        java.util.Arrays.fill(bases, base);
        java.util.Arrays.fill(sheets, sheet);
        if (this.topMaterial != null) {
            bases[Direction.UP.ordinal()] = spriteGetter.apply(this.topMaterial);
            sheets[Direction.UP.ordinal()] = spriteGetter.apply(this.topCtmMaterial);
        }
        if (this.bottomMaterial != null) {
            bases[Direction.DOWN.ordinal()] = spriteGetter.apply(this.bottomMaterial);
            sheets[Direction.DOWN.ordinal()] = spriteGetter.apply(this.bottomCtmMaterial);
        }

        // The running-state pair replaces the main texture on every face that uses it; caps keep their
        // own pair because they are a different material altogether, not a different state.
        BakedQuad[][][] activeQuads = null;
        if (this.activeMaterial != null) {
            TextureAtlasSprite activeBase = spriteGetter.apply(this.activeMaterial);
            TextureAtlasSprite activeSheet = spriteGetter.apply(this.activeCtmMaterial);
            TextureAtlasSprite[] activeBases = new TextureAtlasSprite[6];
            TextureAtlasSprite[] activeSheets = new TextureAtlasSprite[6];
            java.util.Arrays.fill(activeBases, activeBase);
            java.util.Arrays.fill(activeSheets, activeSheet);
            if (this.topMaterial != null) {
                activeBases[Direction.UP.ordinal()] = bases[Direction.UP.ordinal()];
                activeSheets[Direction.UP.ordinal()] = sheets[Direction.UP.ordinal()];
            }
            if (this.bottomMaterial != null) {
                activeBases[Direction.DOWN.ordinal()] = bases[Direction.DOWN.ordinal()];
                activeSheets[Direction.DOWN.ordinal()] = sheets[Direction.DOWN.ordinal()];
            }
            activeQuads = GtCtmBakedModel.buildQuads(activeBases, activeSheets);
        }

        // The emissive pair is a second, coincident cube drawn after the ordinary one with a
        // full-bright lightmap. GregTech gets the same result from a second element carrying
        // neoforge_data {block_light: 15, sky_light: 15} and shade: false; see the class comment.
        BakedQuad[][][] emissiveQuads = null;
        if (this.emissiveMaterial != null) {
            TextureAtlasSprite emissiveBase = spriteGetter.apply(this.emissiveMaterial);
            TextureAtlasSprite emissiveSheet = spriteGetter.apply(this.emissiveCtmMaterial);
            TextureAtlasSprite[] emissiveBases = new TextureAtlasSprite[6];
            TextureAtlasSprite[] emissiveSheets = new TextureAtlasSprite[6];
            java.util.Arrays.fill(emissiveBases, emissiveBase);
            java.util.Arrays.fill(emissiveSheets, emissiveSheet);
            emissiveQuads = GtCtmBakedModel.buildQuads(emissiveBases, emissiveSheets, true);
        }

        return new GtCtmBakedModel(
                GtCtmBakedModel.buildQuads(bases, sheets),
                activeQuads,
                emissiveQuads,
                particle,
                context.useAmbientOcclusion(),
                context.isGui3d(),
                context.useBlockLight(),
                context.getTransforms(),
                this.renderTypes);
    }
}
