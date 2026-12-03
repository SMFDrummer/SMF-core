package com.smf.core.client

import com.smf.core.SMFCore
import net.minecraft.ChatFormatting
import net.minecraft.client.gui.screens.Screen
import net.minecraft.core.registries.BuiltInRegistries
import net.minecraft.network.chat.Component
import net.minecraft.resources.ResourceLocation
import net.minecraft.world.item.BlockItem
import net.neoforged.api.distmarker.Dist
import net.neoforged.bus.api.SubscribeEvent
import net.neoforged.fml.common.EventBusSubscriber
import net.neoforged.neoforge.event.entity.player.ItemTooltipEvent

/**
 * Adds the size-selection key hint to the large tank's tooltip.
 *
 * The tank registers three independent size lines (width, height and depth), but the shared multiblock GUI
 * template only holds a single pair of arrows, so the mouse button picks which line they step. Nothing in
 * the GUI can say so, and MI already prints "Stores N buckets of fluid per block in the structure" behind
 * the same shift gate, so the hint simply rides along with it - one grey line, no extra key to discover.
 */
@EventBusSubscriber(modid = SMFCore.ID, value = [Dist.CLIENT])
object MachineTooltipHandler {
    private val LARGE_TANK = ResourceLocation.fromNamespaceAndPath("modern_industrialization", "large_tank")

    @JvmStatic
    @SubscribeEvent
    fun onItemTooltip(event: ItemTooltipEvent) {
        if (!Screen.hasShiftDown()) return
        val item = event.itemStack.item as? BlockItem ?: return
        if (BuiltInRegistries.BLOCK.getKey(item.block) != LARGE_TANK) return
        event.toolTip.add(Component.translatable("tooltip.smfcore.large_tank_size_keys").withStyle(ChatFormatting.GRAY))
    }
}
