package com.smf.core.client.model.gtctm;

import java.util.ArrayList;
import java.util.List;

import javax.annotation.Nullable;

import aztech.modern_industrialization.machines.models.MachineModelClientData;

import net.minecraft.client.renderer.ItemBlockRenderTypes;
import net.minecraft.client.renderer.LightTexture;
import net.minecraft.client.renderer.RenderType;
import net.minecraft.client.renderer.block.model.BakedQuad;
import net.minecraft.client.renderer.block.model.ItemOverrides;
import net.minecraft.client.renderer.block.model.ItemTransforms;
import net.minecraft.client.renderer.texture.TextureAtlasSprite;
import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.core.Vec3i;
import net.minecraft.resources.ResourceLocation;
import net.minecraft.util.RandomSource;
import net.minecraft.world.level.BlockAndTintGetter;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.state.BlockState;
import net.neoforged.neoforge.client.ChunkRenderTypeSet;
import net.neoforged.neoforge.client.model.IDynamicBakedModel;
import net.neoforged.neoforge.client.model.data.ModelData;
import net.neoforged.neoforge.client.model.data.ModelProperty;
import net.neoforged.neoforge.client.model.pipeline.QuadBakingVertexConsumer;

/**
 * Baked model reproducing GregTech's connected texture format.
 * <p>
 * <b>Sheet layout.</b> The 32x32 connection sheet is a 4x4 grid of 8x8 cells. The ordinary 16x16
 * texture is a 2x2 grid of 8x8 quadrants. Each face is cut into four quadrants (row 0 = top,
 * row 1 = bottom; col 0 = left, col 1 = right); every quadrant independently picks one 8x8 cell.
 * <p>
 * For a quadrant, let {@code h} / {@code v} be whether the neighbouring block on that quadrant's
 * horizontal / vertical side is the same block, and {@code d} whether the diagonal corner is:
 * <pre>
 *   !h &amp;&amp; !v        -&gt; ordinary texture, quadrant (row, col)      -- both sides free, full frame
 *   h &amp;&amp; v &amp;&amp; d     -&gt; sheet cell (row,     col)                -- fully interior, no frame
 *   h &amp;&amp; v &amp;&amp; !d    -&gt; sheet cell (row + 2, col + 2)            -- corner piece
 *   h &amp;&amp; !v        -&gt; sheet cell (row + 2, col)                -- top / bottom frame
 *   !h &amp;&amp; v        -&gt; sheet cell (row,     col + 2)            -- left / right frame
 * </pre>
 * In other words the sheet <em>row</em> index is {@code verticalQuadrant + 2 * h} and the
 * <em>column</em> index is {@code horizontalQuadrant + 2 * v}. That is exactly what
 * {@code TextureConnections.fillSubmaps} produces: {@code submapMap[x][y]} groups its outer index
 * by TOP/BOTTOM (vertical) and its inner index by LEFT/RIGHT (horizontal), the chosen coordinate is
 * stored in {@code submapCache[x][y]}, and {@code Submap.X4[a][b] = fromPixelScale(4, 4, 4 * b, 4 * a)}
 * makes the first array index the pixel row and the second the pixel column.
 * Cells keep the same orientation as the quadrant, so no flipping is required.
 * <p>
 * Note this is deliberately <em>not</em> the interpretation used by Athena's five-tile loader: there
 * the "empty" tile is the interior tile, whereas here the four sheet cells 0..1 x 0..1 are interior
 * and the ordinary texture carries the full frame.
 * <p>
 * Connectivity is queried per face and per quadrant from {@link #getModelData}, because quads cannot
 * see the world. The result is packed into a {@code long}: 6 faces x 8 neighbour slots. Neighbour
 * slots per face are ordered -u, +u, -v, +v, (-u,-v), (+u,-v), (-u,+v), (+u,+v) where u/v are the
 * world axes that the face's texture s/t coordinates increase along.
 */
public final class GtCtmBakedModel implements IDynamicBakedModel {

    /** Packed connectivity bits; see the class comment for the slot order. */
    public static final ModelProperty<Long> CONNECTIONS = new ModelProperty<>();

    /**
     * Set when the block entity owning this block reports itself as running. Machine casings have no
     * {@code active} block state (a single casing block serves a whole multiblock shell), so the
     * running state has to travel through {@code MachineModelClientData.isActive} instead.
     */
    public static final ModelProperty<Boolean> ACTIVE = new ModelProperty<>();

    /**
     * Bits 48..53 of {@link #CONNECTIONS}: the block directly behind each face presents the same
     * surface, so that face is never visible. Indexed by {@link Direction#ordinal()}.
     */
    private static final long[] HIDDEN_BIT = {
            1L << 48, 1L << 49, 1L << 50, 1L << 51, 1L << 52, 1L << 53
    };

    /**
     * Cube corners in vanilla {@link net.minecraft.client.renderer.FaceInfo} order, indexed by
     * {@link Direction#ordinal()}: DOWN, UP, NORTH, SOUTH, WEST, EAST. Each vertex is
     * {@code {x, y, z, s, t}} with positions in [0, 1] and texture coordinates in [0, 1].
     */
    private static final float[][][] CUBE = {
            // DOWN
            { { 0, 0, 1, 0, 0 }, { 0, 0, 0, 0, 1 }, { 1, 0, 0, 1, 1 }, { 1, 0, 1, 1, 0 } },
            // UP
            { { 0, 1, 0, 0, 0 }, { 0, 1, 1, 0, 1 }, { 1, 1, 1, 1, 1 }, { 1, 1, 0, 1, 0 } },
            // NORTH
            { { 1, 1, 0, 0, 0 }, { 1, 0, 0, 0, 1 }, { 0, 0, 0, 1, 1 }, { 0, 1, 0, 1, 0 } },
            // SOUTH
            { { 0, 1, 1, 0, 0 }, { 0, 0, 1, 0, 1 }, { 1, 0, 1, 1, 1 }, { 1, 1, 1, 1, 0 } },
            // WEST
            { { 0, 1, 0, 0, 0 }, { 0, 0, 0, 0, 1 }, { 0, 0, 1, 1, 1 }, { 0, 1, 1, 1, 0 } },
            // EAST
            { { 1, 1, 1, 0, 0 }, { 1, 0, 1, 0, 1 }, { 1, 0, 0, 1, 1 }, { 1, 1, 0, 1, 0 } },
    };

    /** Per face, the eight neighbour offsets in slot order. */
    private static final Vec3i[][] SLOTS = new Vec3i[6][8];

    static {
        for (int f = 0; f < 6; f++) {
            Vec3i u = axisVector(uAxisOf(f));
            Vec3i v = axisVector(vAxisOf(f));
            SLOTS[f][0] = negate(u);
            SLOTS[f][1] = u;
            SLOTS[f][2] = negate(v);
            SLOTS[f][3] = v;
            SLOTS[f][4] = add(negate(u), negate(v));
            SLOTS[f][5] = add(u, negate(v));
            SLOTS[f][6] = add(negate(u), v);
            SLOTS[f][7] = add(u, v);
        }
    }

    private final BakedQuad[][][] quads;
    /** The same table built from the {@code active} texture pair, or {@code null} when the model has none. */
    private final BakedQuad[][][] activeQuads;
    /**
     * A second, coincident table drawn on top of whichever of the two above is in use, with a
     * full-bright lightmap baked into every vertex. {@code null} when the model has no
     * {@code emissive} texture pair.
     */
    private final BakedQuad[][][] emissiveQuads;
    private final TextureAtlasSprite particle;
    private final boolean ambientOcclusion;
    private final boolean gui3d;
    private final boolean blockLight;
    private final ItemTransforms transforms;
    /**
     * Render types declared by the model JSON's {@code render_type}, or {@code null} to keep the
     * vanilla default. A loader-based model never receives the JSON {@code render_type}, so glass
     * and anything else with see-through pixels has to carry the layer itself.
     */
    private final ChunkRenderTypeSet renderTypes;

    GtCtmBakedModel(BakedQuad[][][] quads, BakedQuad[][][] activeQuads, BakedQuad[][][] emissiveQuads,
                    TextureAtlasSprite particle,
                    boolean ambientOcclusion, boolean gui3d, boolean blockLight,
                    ItemTransforms transforms, ChunkRenderTypeSet renderTypes) {
        this.quads = quads;
        this.activeQuads = activeQuads;
        this.emissiveQuads = emissiveQuads;
        this.particle = particle;
        this.ambientOcclusion = ambientOcclusion;
        this.gui3d = gui3d;
        this.blockLight = blockLight;
        this.transforms = transforms;
        this.renderTypes = renderTypes;
    }

    @Override
    public ChunkRenderTypeSet getRenderTypes(BlockState state, RandomSource rand, ModelData data) {
        if (this.renderTypes != null) {
            return this.renderTypes;
        }
        return ItemBlockRenderTypes.getRenderLayers(state);
    }

    // ------------------------------------------------------------------ quad construction

    /**
     * Builds every face / quadrant / connection-state combination up front:
     * {@code [face][quadrant][(h ? 1 : 0) | (v ? 2 : 0) | (d ? 4 : 0)]}.
     * <p>
     * One texture pair per face, indexed by {@link Direction#ordinal()}. GregTech casings routinely
     * use a different ordinary texture and sheet for their caps than for their sides (the computer
     * casing is one), so the loader lets a model override {@code top} / {@code bottom} independently.
     */
    static BakedQuad[][][] buildQuads(TextureAtlasSprite[] bases, TextureAtlasSprite[] sheets) {
        return buildQuads(bases, sheets, false);
    }

    /**
     * @param emissive when {@code true}, every vertex is written with a full-bright packed lightmap
     *                 ({@code LightTexture.pack(15, 15)}), which is what NeoForge's
     *                 {@code QuadTransformers.applyingLightmap(15, 15)} does to GregTech's second
     *                 {@code cube_2_layer} element. The packed value is combined with world light by
     *                 {@code IVertexConsumerExtension.applyBakedLighting} using {@code Math.max}, so a
     *                 full-bright quad stays lit inside a dark chunk.
     */
    static BakedQuad[][][] buildQuads(TextureAtlasSprite[] bases, TextureAtlasSprite[] sheets, boolean emissive) {
        BakedQuad[][][] out = new BakedQuad[6][4][8];
        for (int f = 0; f < 6; f++) {
            for (int q = 0; q < 4; q++) {
                int row = q >> 1;
                int col = q & 1;
                for (int s = 0; s < 8; s++) {
                    out[f][q][s] = buildQuad(f, row, col, (s & 1) != 0, (s & 2) != 0, (s & 4) != 0,
                            bases[f], sheets[f], emissive);
                }
            }
        }
        return out;
    }

    private static BakedQuad buildQuad(int f, int row, int col, boolean h, boolean v, boolean d,
                                       TextureAtlasSprite base, TextureAtlasSprite sheet, boolean emissive) {
        TextureAtlasSprite sprite;
        int cellX;
        int cellY;
        if (!h && !v) {
            sprite = base;
            cellX = col * 8;
            cellY = row * 8;
        } else if (h && v && d) {
            sprite = sheet;
            cellX = col * 8;
            cellY = row * 8;
        } else if (h && v) {
            sprite = sheet;
            cellX = (col + 2) * 8;
            cellY = (row + 2) * 8;
        } else if (h) {
            // Vertical edge is joined, so only the free top/bottom edge keeps its frame.
            sprite = sheet;
            cellX = col * 8;
            cellY = (row + 2) * 8;
        } else {
            // Horizontal edge is joined, so only the free left/right edge keeps its frame.
            sprite = sheet;
            cellX = (col + 2) * 8;
            cellY = row * 8;
        }

        float sa = col * 0.5F;
        float sb = sa + 0.5F;
        float ta = row * 0.5F;
        float tb = ta + 0.5F;

        float[] ss = { sa, sa, sb, sb };
        float[] ts = { ta, tb, tb, ta };

        // TextureAtlasSprite.getU(float) expects a fraction of the sprite, not a pixel offset, so the
        // cell rect has to be normalised by the sprite's own frame size (16 for the base texture,
        // 32 for the connection sheet). Animated textures are vertical strips, so their source image
        // is taller than one frame; frames are square here, which makes the width the frame size on
        // both axes and keeps the cell maths correct for animated sheets too.
        int spriteWidth = sprite.contents().width();
        int spriteHeight = spriteWidth;
        float u0 = cellX / (float) spriteWidth;
        float v0 = cellY / (float) spriteHeight;
        float du = 8.0F / spriteWidth;
        float dv = 8.0F / spriteHeight;

        Direction direction = Direction.values()[f];
        QuadBakingVertexConsumer builder = new QuadBakingVertexConsumer();
        builder.setSprite(sprite);
        builder.setDirection(direction);
        builder.setTintIndex(-1);
        // GregTech's second layer says "shade": false, and the flag costs nothing to match: shading
        // would darken a face by its orientation, which is exactly what an emissive layer must not do.
        builder.setShade(!emissive);
        builder.setHasAmbientOcclusion(true);
        // LightTexture.pack(15, 15) == 0xF0 | (0xF0 << 20). setUv2 writes the two 16-bit halves into
        // the single packed lightmap integer of the BLOCK vertex format, so this is byte-for-byte what
        // QuadTransformers.applyingLightmap does to GregTech's second layer. The renderer then takes
        // Math.max of this and the world light, so the layer never darkens.
        int packedLight = emissive ? LightTexture.pack(15, 15) : 0;
        int lightLow = packedLight & 0xFFFF;
        int lightHigh = (packedLight >>> 16) & 0xFFFF;
        for (int i = 0; i < 4; i++) {
            float[] pos = posAt(f, ss[i], ts[i]);
            builder.addVertex(pos[0], pos[1], pos[2]);
            builder.setUv(sprite.getU(u0 + (ss[i] == sb ? du : 0.0F)),
                          sprite.getV(v0 + (ts[i] == tb ? dv : 0.0F)));
            builder.setColor(255, 255, 255, 255);
            builder.setUv2(lightLow, lightHigh);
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

    // ------------------------------------------------------------------ face frame helpers

    private static float[] cornerAt(float[][] face, float s, float t) {
        for (float[] vert : face) {
            if (vert[3] == s && vert[4] == t) {
                return new float[] { vert[0], vert[1], vert[2] };
            }
        }
        throw new IllegalStateException("no cube corner at s=" + s + ", t=" + t);
    }

    private static Direction uAxisOf(int f) {
        float[] a = cornerAt(CUBE[f], 0.0F, 0.0F);
        float[] b = cornerAt(CUBE[f], 1.0F, 0.0F);
        return dirFromDelta(b[0] - a[0], b[1] - a[1], b[2] - a[2]);
    }

    private static Direction vAxisOf(int f) {
        float[] a = cornerAt(CUBE[f], 0.0F, 0.0F);
        float[] b = cornerAt(CUBE[f], 0.0F, 1.0F);
        return dirFromDelta(b[0] - a[0], b[1] - a[1], b[2] - a[2]);
    }

    private static Direction dirFromDelta(float dx, float dy, float dz) {
        float ax = Math.abs(dx);
        float ay = Math.abs(dy);
        float az = Math.abs(dz);
        if (ax >= ay && ax >= az) {
            return dx > 0 ? Direction.EAST : Direction.WEST;
        }
        if (ay >= az) {
            return dy > 0 ? Direction.UP : Direction.DOWN;
        }
        return dz > 0 ? Direction.SOUTH : Direction.NORTH;
    }

    private static Vec3i axisVector(Direction direction) {
        return new Vec3i(direction.getStepX(), direction.getStepY(), direction.getStepZ());
    }

    private static Vec3i negate(Vec3i v) {
        return new Vec3i(-v.getX(), -v.getY(), -v.getZ());
    }

    private static Vec3i add(Vec3i a, Vec3i b) {
        return new Vec3i(a.getX() + b.getX(), a.getY() + b.getY(), a.getZ() + b.getZ());
    }

    // ------------------------------------------------------------------ BakedModel

    @Override
    public List<BakedQuad> getQuads(@Nullable BlockState state, @Nullable Direction side, RandomSource random,
                                    ModelData data, @Nullable RenderType renderType) {
        if (side == null) {
            // Every face carries a cullface, so nothing belongs in the unculled pass.
            return List.of();
        }
        int f = side.ordinal();
        Long stored = data.get(CONNECTIONS);
        long bits = stored == null ? 0L : stored;
        if ((bits & HIDDEN_BIT[f]) != 0L) {
            // The neighbour in this direction presents the same surface, so this face is buried
            // between the two of them. Vanilla culls that too; without it a wall of tempered glass
            // would draw its frame twice on every seam.
            return List.of();
        }
        BakedQuad[][][] table = this.quads;
        if (this.activeQuads != null && Boolean.TRUE.equals(data.get(ACTIVE))) {
            table = this.activeQuads;
        }
        BakedQuad[][] perFace = table[f];
        BakedQuad[][] emissiveFace = this.emissiveQuads == null ? null : this.emissiveQuads[f];
        List<BakedQuad> out = new ArrayList<>(emissiveFace == null ? 4 : 8);
        for (int q = 0; q < 4; q++) {
            int row = q >> 1;
            int col = q & 1;
            int hSlot = col == 0 ? 0 : 1;
            int vSlot = row == 0 ? 2 : 3;
            int dSlot = (col == 0 ? 4 : 5) + (row == 0 ? 0 : 2);
            boolean h = (bits & (1L << (f * 8 + hSlot))) != 0L;
            boolean v = (bits & (1L << (f * 8 + vSlot))) != 0L;
            boolean d = (bits & (1L << (f * 8 + dSlot))) != 0L;
            int index = (h ? 1 : 0) | (v ? 2 : 0) | (d ? 4 : 0);
            out.add(perFace[q][index]);
            if (emissiveFace != null) {
                // Same connection state, same cell, second layer: the glass of a running coil sits
                // exactly on top of the ordinary surface.
                out.add(emissiveFace[q][index]);
            }
        }
        return out;
    }

    @Override
    public ModelData getModelData(BlockAndTintGetter level, BlockPos pos, BlockState state, ModelData data) {
        if (level == null) {
            return data;
        }
        Block block = state.getBlock();
        ResourceLocation self = null;
        long bits = 0L;
        for (int f = 0; f < 6; f++) {
            Vec3i[] slots = SLOTS[f];
            for (int s = 0; s < 8; s++) {
                BlockPos neighbourPos = pos.offset(slots[s]);
                BlockState neighbour = level.getBlockState(neighbourPos);
                boolean joined;
                if (neighbour.getBlock() == block) {
                    // Fast path: a wall of a single block needs no surface lookup.
                    joined = true;
                } else if (neighbour.isAir()) {
                    joined = false;
                } else {
                    if (self == null) {
                        self = GtCtmSurface.keyOf(level, pos, state);
                    }
                    joined = self != null && self.equals(GtCtmSurface.keyOf(level, neighbourPos, neighbour));
                }
                if (joined) {
                    bits |= 1L << (f * 8 + s);
                }
            }
        }
        // Bits 48..53: the block directly behind each face shares this surface, so the face cannot
        // be seen at all. Eight bits per face are already spent on the in-plane neighbours, and the
        // perpendicular one is a different question -- hence a separate six-bit field.
        for (int f = 0; f < 6; f++) {
            Direction dir = Direction.values()[f];
            BlockPos neighbourPos = pos.relative(dir);
            BlockState neighbour = level.getBlockState(neighbourPos);
            boolean joined;
            if (neighbour.getBlock() == block) {
                joined = true;
            } else if (neighbour.isAir()) {
                joined = false;
            } else {
                if (self == null) {
                    self = GtCtmSurface.keyOf(level, pos, state);
                }
                joined = self != null && self.equals(GtCtmSurface.keyOf(level, neighbourPos, neighbour));
            }
            if (joined) {
                bits |= HIDDEN_BIT[f];
            }
        }

        // A machine casing never carries an "active" block state: the shell of a multiblock is made of
        // plain casing blocks, so the running state arrives in the machine model data instead. Note the
        // incoming data is kept intact -- MI's own model reads its key back out of whatever this method
        // returns to pick its overlays, so dropping it would break every machine face.
        MachineModelClientData machine = data.get(MachineModelClientData.KEY);
        boolean active = machine != null && machine.isActive && this.activeQuads != null;
        if (bits == 0L && !active) {
            return data;
        }
        ModelData.Builder builder = data.derive();
        if (bits != 0L) {
            builder.with(CONNECTIONS, bits);
        }
        if (active) {
            builder.with(ACTIVE, Boolean.TRUE);
        }
        return builder.build();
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
