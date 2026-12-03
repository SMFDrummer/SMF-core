package com.smf.core.mixin;

import java.util.function.Function;

import aztech.modern_industrialization.MIBlock;
import com.smf.core.blocks.ActiveCasingBlock;
import com.smf.core.blocks.FacingCasingBlock;

import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.state.BlockBehaviour;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * Gives Modern Industrialization's coils an {@code active} blockstate property.
 *
 * MI registers every part block through {@code MIBlock#block(englishName, id, params)}, which only
 * stores a {@code Function<Properties, Block>} in the params; the block itself is constructed later,
 * when the deferred registry fires. That is why the property cannot be added from
 * {@code Block#createBlockStateDefinition} — at that point nothing identifies the block as a coil.
 * This hook runs earlier, while the id is still in hand, and replaces the constructor with
 * {@link ActiveCasingBlock} (which declares the property) for ids ending in {@code _coil}.
 *
 * The constructor is replaced outright rather than wrapped: MI only ever hands coils
 * {@code Block::new}, and calling the original just to inspect its result would build a second,
 * never-registered Block instance -- NeoForge files every constructed block as an intrusive
 * registry holder and {@code MappedRegistry#freeze} then aborts with
 * "Some intrusive holders were not registered".
 */
@Mixin(MIBlock.class)
public class MIBlockCoilMixin {

    @SuppressWarnings({"unchecked", "rawtypes"})
    @Inject(method = "block(Ljava/lang/String;Ljava/lang/String;Laztech/modern_industrialization/MIBlock$BlockDefinitionParams;)Laztech/modern_industrialization/definition/BlockDefinition;",
            at = @At("HEAD"))
    private static void smfcore$giveCoilsAnActiveState(String englishName, String id,
            MIBlock.BlockDefinitionParams params, CallbackInfoReturnable<?> cir) {
        if (id == null) {
            return;
        }
        // Coils glow while their machine burns; the plasma-handling casing animates its conduit
        // pattern while the plasma turbine produces; the fusion chamber wall lights its coil ring
        // while the fusion reactor runs. All three need the same "active" blockstate property, so
        // all three are handed the same block class here.
        if (id.endsWith("_coil") || id.equals("plasma_handling_iridium_machine_casing")
                || id.equals("fusion_chamber")) {
            Function<BlockBehaviour.Properties, Block> replacement = ActiveCasingBlock::new;
            params.ctor = (Function) replacement;
            return;
        }
        // Machine hulls carry GregTech's red energy ring on one face, so they need to remember
        // which way they were placed. MI never gives them a facing property.
        if (id.endsWith("_machine_hull")) {
            Function<BlockBehaviour.Properties, Block> replacement = FacingCasingBlock::new;
            params.ctor = (Function) replacement;
        }
    }
}
