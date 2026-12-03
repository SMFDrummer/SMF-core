package com.smf.core.client.model.gauge;

import com.google.gson.JsonDeserializationContext;
import com.google.gson.JsonObject;
import com.google.gson.JsonParseException;

import net.minecraft.resources.ResourceLocation;
import net.neoforged.bus.api.IEventBus;
import net.neoforged.neoforge.client.event.ModelEvent;
import net.neoforged.neoforge.client.model.geometry.IGeometryLoader;

/**
 * Geometry loader for the energy gauge cube.
 * <p>
 * A model opts in with:
 * <pre>{@code
 * {
 *   "loader": "smfcore:energy_cube",
 *   "textures": {
 *     "side":   "modern_industrialization:block/machines/electric_storage/lv_side",
 *     "top":    "modern_industrialization:block/machines/electric_storage/lv_top",
 *     "bottom": "modern_industrialization:block/machines/electric_storage/lv_top"
 *   }
 * }
 * }</pre>
 * {@code side} has to be a vertical strip of 16x16 frames -- frame {@code n} with {@code n} lit gauge
 * cells -- and the frame count is read from the image height, so nothing has to be declared.
 */
public final class EnergyCubeModelLoader implements IGeometryLoader<EnergyCubeGeometry> {

    public static final ResourceLocation ID = ResourceLocation.fromNamespaceAndPath("smfcore", "energy_cube");
    public static final EnergyCubeModelLoader INSTANCE = new EnergyCubeModelLoader();

    private EnergyCubeModelLoader() {}

    /** Called from the client-only branch of {@code SMFCore}'s constructor. */
    public static void register(IEventBus modEventBus) {
        modEventBus.addListener((ModelEvent.RegisterGeometryLoaders event) -> event.register(ID, INSTANCE));
    }

    @Override
    public EnergyCubeGeometry read(JsonObject json, JsonDeserializationContext context) throws JsonParseException {
        return EnergyCubeGeometry.fromJson(json);
    }
}
