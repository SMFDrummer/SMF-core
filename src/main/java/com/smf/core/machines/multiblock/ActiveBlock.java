package com.smf.core.machines.multiblock;

import net.minecraft.world.level.block.state.properties.BooleanProperty;

/**
 * A block that can be switched to its "active" look while the multiblock machine it belongs to is
 * running a recipe.
 *
 * Mirrors {@link HideableBlock}: the block only declares the property, and the machine side decides
 * when it flips (see {@code CraftingMultiblockActiveMembersMixin}). Any block implementing this is
 * picked up automatically once it is part of an assembled machine — no per-shape flag needed, which
 * is what lets machines registered from KubeJS (plain MI multiblocks) light their members up too.
 */
public interface ActiveBlock {
    /** The blockstate property flipped while the machine runs. */
    BooleanProperty getActiveProperty();
}
