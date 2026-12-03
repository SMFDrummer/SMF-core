package com.smf.core.client.model.gtctm;

import com.google.gson.JsonDeserializationContext;
import com.google.gson.JsonObject;
import com.google.gson.JsonParseException;

import net.minecraft.resources.ResourceLocation;
import net.neoforged.bus.api.IEventBus;
import net.neoforged.neoforge.client.event.ModelEvent;
import net.neoforged.neoforge.client.model.geometry.IGeometryLoader;

/**
 * Geometry loader that reproduces GregTech's 32x32 connected-texture layout.
 * <p>
 * A model JSON opts in with:
 * <pre>{@code
 * {
 *   "loader": "smfcore:gt_ctm",
 *   "textures": {
 *     "all": "gtceu:block/casings/solid/machine_casing_solid_steel",
 *     "ctm": "gtceu:block/casings/solid/machine_casing_solid_steel_ctm"
 *   }
 * }
 * }</pre>
 * {@code ctm} is optional and defaults to {@code all + "_ctm"}, which is the naming convention GTCEu
 * itself uses for every connected texture it ships.
 * <p>
 * The 32x32 sheet is a 4x4 grid of 8x8 cells; the 16x16 base texture is a 2x2 grid of 8x8 quadrants.
 * See {@link GtCtmBakedModel} for the cell selection rule.
 * <p>
 * This is an independent re-implementation of the on-disk format, not a port of GregTech's code
 * (GTCEu's CTM package is derived from Chisel's CTM and is GPL-2.0-or-later).
 */
public final class GtCtmModelLoader implements IGeometryLoader<GtCtmGeometry> {

    public static final ResourceLocation ID = ResourceLocation.fromNamespaceAndPath("smfcore", "gt_ctm");
    public static final GtCtmModelLoader INSTANCE = new GtCtmModelLoader();

    private GtCtmModelLoader() {}

    /** Called from the client-only branch of {@code SMFCore}'s constructor. */
    public static void register(IEventBus modEventBus) {
        modEventBus.addListener((ModelEvent.RegisterGeometryLoaders event) -> event.register(ID, INSTANCE));
    }

    @Override
    public GtCtmGeometry read(JsonObject json, JsonDeserializationContext context) throws JsonParseException {
        // Model JSONs are parsed again on every resource reload: a good moment to drop cached surfaces.
        GtCtmSurface.clear();
        return GtCtmGeometry.fromJson(json);
    }
}
