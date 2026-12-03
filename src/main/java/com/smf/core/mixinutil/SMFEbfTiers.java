package com.smf.core.mixinutil;

import aztech.modern_industrialization.MI;
import aztech.modern_industrialization.machines.blockentities.multiblocks.ElectricBlastFurnaceBlockEntity;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.util.function.Consumer;

/**
 * Adds a superconductor tier to MI's electric blast furnace.
 *
 * MI opens its EBF tiers exactly for this: {@code ElectricBlastFurnaceBlockEntity}'s static
 * initializer fires {@code KubeJSProxy.instance.fireAddEbfTiersEvent(consumer)} right after adding
 * cupronickel (32 EU/t) and kanthal (128 EU/t) and *before* sorting the list, filling
 * {@code tiersByCoil} and building one shape per tier. Feeding a tier in at that point therefore
 * gets the whole integration for free: the shape, the {@code tiersByCoil} entry, the screwdriver
 * shape selection and MI's per-tier REI category.
 *
 * MI's own consumer rejects duplicates (same coil, same path or same EU cap), so a pack that
 * already added this tier through KubeJS is not an error - the tier is simply already present.
 */
public final class SMFEbfTiers {

    /** Tier cap for the superconductor coil; matches the value used by SMF's fritting furnace. */
    public static final long SUPERCONDUCTOR_MAX_EU = 512L;

    private static final Logger LOGGER = LoggerFactory.getLogger("smfcore");

    private static boolean injected = false;

    private SMFEbfTiers() {
    }

    public static void addSuperconductorTier(Consumer<ElectricBlastFurnaceBlockEntity.Tier> tierConsumer) {
        if (injected) {
            return;
        }
        injected = true;
        try {
            tierConsumer.accept(new ElectricBlastFurnaceBlockEntity.Tier(
                    MI.id("superconductor_coil"), SUPERCONDUCTOR_MAX_EU, "Superconductor"));
        } catch (RuntimeException e) {
            LOGGER.info("[SMF] EBF superconductor tier is already registered, leaving it untouched ({})", e.getMessage());
        }
    }
}
