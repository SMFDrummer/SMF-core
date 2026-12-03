package com.smf.core.mixin;

import aztech.modern_industrialization.machines.blockentities.multiblocks.AbstractCraftingMultiblockBlockEntity;
import aztech.modern_industrialization.machines.components.ActiveShapeComponent;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.gen.Accessor;

/**
 * Exposes the protected {@code activeShape} of MI's crafting multiblocks.
 *
 * {@code @Shadow} cannot be used for it: @Shadow only resolves members declared in the target class
 * itself, and this field lives in {@code AbstractCraftingMultiblockBlockEntity}, so shadowing it on
 * a subclass fails at load time with "field was not located in the target class". An accessor mixin
 * targets the class that actually declares the field and is then reachable by casting, which also
 * lets the EBF cap read the selected tier instead of scanning the world for coil blocks.
 */
@Mixin(AbstractCraftingMultiblockBlockEntity.class)
public interface ActiveShapeAccessorMixin {

    @Accessor("activeShape")
    ActiveShapeComponent smfcore$activeShape();
}
