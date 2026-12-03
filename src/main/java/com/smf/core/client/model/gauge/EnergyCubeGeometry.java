package com.smf.core.client.model.gauge;

import com.google.gson.JsonObject;
import com.google.gson.JsonParseException;

import java.util.function.Function;

import javax.annotation.Nullable;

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
import net.neoforged.neoforge.client.model.geometry.IGeometryBakingContext;
import net.neoforged.neoforge.client.model.geometry.IUnbakedGeometry;
import net.neoforged.neoforge.client.model.pipeline.QuadBakingVertexConsumer;

/**
 * Unbaked side of the energy gauge cube.
 * <p>
 * {@code side} is a vertical strip of 16x16 frames: frame {@code n} shows {@code n} lit cells, so the
 * model carries one whole cube per frame and picks the right one at render time from
 * {@link EnergyCubeBakedModel#LEVEL}. {@code top} and {@code bottom} are ordinary single textures
 * (GregTech's battery uses the same image for both).
 * <p>
 * {@code output} is optional: an overlay drawn on whichever face the wrench picked as the output side.
 * A storage unit answers to the wrench like any other MI machine, so the chosen face gets the energy
 * output badge the hatch of the matching tier already uses. It is a thin quad floated just off the
 * cube -- the texture is mostly transparent, so it has to sit <em>on</em> the body rather than replace
 * it, which also means the model needs {@code render_type: minecraft:cutout}.
 */
public final class EnergyCubeGeometry implements IUnbakedGeometry<EnergyCubeGeometry> {

    /**
     * How far the badge floats off its face. MI uses {@code 3 * Z_OFFSET} with
     * {@code Z_OFFSET = 5e-4}; the same distance keeps the quad in front of the body without breaking
     * the compact vertex format some renderers use.
     */
    private static final float OVERLAY_OFFSET = 1.5e-3F;

    /** Face normals, indexed by {@link Direction#ordinal()}, for pushing the badge outwards. */
    private static final float[][] NORMALS = {
            { 0, -1, 0 }, { 0, 1, 0 }, { 0, 0, -1 }, { 0, 0, 1 }, { -1, 0, 0 }, { 1, 0, 0 },
    };

    /**
     * Cube corners in vanilla {@code FaceInfo} order, indexed by {@link Direction#ordinal()}:
     * DOWN, UP, NORTH, SOUTH, WEST, EAST. Each vertex is {@code {x, y, z, s, t}} with positions and
     * texture coordinates in [0, 1].
     */
    private static final float[][][] CUBE = {
            { { 0, 0, 1, 0, 0 }, { 0, 0, 0, 0, 1 }, { 1, 0, 0, 1, 1 }, { 1, 0, 1, 1, 0 } },
            { { 0, 1, 0, 0, 0 }, { 0, 1, 1, 0, 1 }, { 1, 1, 1, 1, 1 }, { 1, 1, 0, 1, 0 } },
            { { 1, 1, 0, 0, 0 }, { 1, 0, 0, 0, 1 }, { 0, 0, 0, 1, 1 }, { 0, 1, 0, 1, 0 } },
            { { 0, 1, 1, 0, 0 }, { 0, 0, 1, 0, 1 }, { 1, 0, 1, 1, 1 }, { 1, 1, 1, 1, 0 } },
            { { 0, 1, 0, 0, 0 }, { 0, 0, 0, 0, 1 }, { 0, 0, 1, 1, 1 }, { 0, 1, 1, 1, 0 } },
            { { 1, 1, 1, 0, 0 }, { 1, 0, 1, 0, 1 }, { 1, 0, 0, 1, 1 }, { 1, 1, 0, 1, 0 } },
    };

    private final Material sideMaterial;
    private final Material topMaterial;
    private final Material bottomMaterial;
    private final Material particleMaterial;
    private final @Nullable Material outputMaterial;

    private EnergyCubeGeometry(Material sideMaterial, Material topMaterial, Material bottomMaterial,
                               Material particleMaterial, @Nullable Material outputMaterial) {
        this.sideMaterial = sideMaterial;
        this.topMaterial = topMaterial;
        this.bottomMaterial = bottomMaterial;
        this.particleMaterial = particleMaterial;
        this.outputMaterial = outputMaterial;
    }

    public static EnergyCubeGeometry fromJson(JsonObject json) {
        if (!json.has("textures")) {
            throw new JsonParseException("smfcore:energy_cube needs a textures object");
        }
        JsonObject textures = json.getAsJsonObject("textures");
        ResourceLocation sideId = resolve(textures, "side");
        if (sideId == null) {
            throw new JsonParseException("smfcore:energy_cube needs a side texture");
        }
        ResourceLocation topId = resolve(textures, "top");
        ResourceLocation bottomId = resolve(textures, "bottom");
        ResourceLocation particleId = resolve(textures, "particle");
        ResourceLocation outputId = resolve(textures, "output");
        return new EnergyCubeGeometry(material(sideId), material(topId), material(bottomId),
                material(particleId != null ? particleId : sideId), material(outputId));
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
                throw new JsonParseException("smfcore:energy_cube cannot resolve texture reference " + value);
            }
            value = textures.get(ref).getAsString();
        }
        if (value.startsWith("#")) {
            throw new JsonParseException("smfcore:energy_cube texture reference loop on \"" + key + "\"");
        }
        return ResourceLocation.parse(value);
    }

    @Override
    public BakedModel bake(IGeometryBakingContext context, ModelBaker baker,
                           Function<Material, TextureAtlasSprite> spriteGetter, ModelState modelState,
                           ItemOverrides overrides) {
        TextureAtlasSprite side = spriteGetter.apply(this.sideMaterial);
        TextureAtlasSprite top = this.topMaterial != null ? spriteGetter.apply(this.topMaterial) : side;
        TextureAtlasSprite bottom = this.bottomMaterial != null ? spriteGetter.apply(this.bottomMaterial) : side;
        TextureAtlasSprite particle = spriteGetter.apply(this.particleMaterial);

        int width = side.contents().width();
        int frames = Math.max(1, side.contents().height() / Math.max(1, width));

        BakedQuad[][] quads = new BakedQuad[frames][6];
        for (int level = 0; level < frames; level++) {
            for (int f = 0; f < 6; f++) {
                boolean cap = f == Direction.UP.ordinal() || f == Direction.DOWN.ordinal();
                TextureAtlasSprite sprite = f == Direction.UP.ordinal() ? top
                        : f == Direction.DOWN.ordinal() ? bottom : side;
                quads[level][f] = buildQuad(f, sprite, cap ? 0 : level, cap ? 1 : frames, 0.0F);
            }
        }

        BakedQuad[] outputQuads = null;
        if (this.outputMaterial != null) {
            TextureAtlasSprite output = spriteGetter.apply(this.outputMaterial);
            outputQuads = new BakedQuad[6];
            for (int f = 0; f < 6; f++) {
                outputQuads[f] = buildQuad(f, output, 0, 1, OVERLAY_OFFSET);
            }
        }
        return new EnergyCubeBakedModel(quads, outputQuads, particle,
                context.useAmbientOcclusion(), context.isGui3d(), context.useBlockLight(),
                context.getTransforms());
    }

    /**
     * One whole cube face. {@code frame} / {@code frames} select the vertical slice of an animated
     * strip; ordinary 16x16 textures pass {@code 0} and {@code 1}. {@code outward} floats the quad off
     * the cube along the face normal, which is how the output badge avoids fighting the body for depth.
     */
    private static BakedQuad buildQuad(int f, TextureAtlasSprite sprite, int frame, int frames, float outward) {
        float v0 = frame / (float) frames;
        float v1 = (frame + 1) / (float) frames;
        float[] ss = { 0.0F, 0.0F, 1.0F, 1.0F };
        float[] ts = { 0.0F, 1.0F, 1.0F, 0.0F };

        Direction direction = Direction.values()[f];
        QuadBakingVertexConsumer builder = new QuadBakingVertexConsumer();
        builder.setSprite(sprite);
        builder.setDirection(direction);
        builder.setTintIndex(-1);
        builder.setShade(true);
        builder.setHasAmbientOcclusion(true);
        for (int i = 0; i < 4; i++) {
            float s = ss[i];
            float t = ts[i];
            float[] pos = posAt(f, s, t);
            builder.addVertex(pos[0] + NORMALS[f][0] * outward,
                    pos[1] + NORMALS[f][1] * outward,
                    pos[2] + NORMALS[f][2] * outward);
            // TextureAtlasSprite#getU/#getV take a fraction of the sprite, not a pixel offset.
            builder.setUv(sprite.getU(s), sprite.getV(v0 + t * (v1 - v0)));
            builder.setColor(255, 255, 255, 255);
            builder.setUv2(0, 0);
        }
        return builder.bakeQuad();
    }

    /** Bilinear position on a face for texture coordinates {@code (s, t)} in [0, 1]. */
    private static float[] posAt(int f, float s, float t) {
        float x = 0.0F;
        float y = 0.0F;
        float z = 0.0F;
        for (float[] vert : CUBE[f]) {
            float ws = s * vert[3] + (1.0F - s) * (1.0F - vert[3]);
            float wt = t * vert[4] + (1.0F - t) * (1.0F - vert[4]);
            float w = ws * wt;
            x += w * vert[0];
            y += w * vert[1];
            z += w * vert[2];
        }
        return new float[] { x, y, z };
    }
}
