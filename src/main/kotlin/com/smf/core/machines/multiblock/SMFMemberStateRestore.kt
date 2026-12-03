package com.smf.core.machines.multiblock

import aztech.modern_industrialization.machines.multiblocks.MultiblockMachineBlockEntity
import net.minecraft.core.BlockPos
import net.minecraft.server.MinecraftServer
import net.minecraft.server.level.ServerLevel
import net.minecraft.world.level.block.Block
import java.lang.ref.WeakReference
import java.util.concurrent.ConcurrentLinkedQueue

/**
 * Deferred reset of the member-block state owned by a multiblock machine (the `hidden` flag of
 * [HideableBlock]s and the `active` flag of [ActiveBlock]s).
 *
 * A controller's `setRemoved` also runs while a chunk unloads, and touching the level there is
 * fatal: `getBlockState` on a not-yet-loaded neighbour synchronously loads that chunk while the
 * chunk system is mid-unload (deadlock), and `setBlockAndUpdate` would additionally mutate the
 * block-entity map the unload is iterating (`removeBlockEntity` from `setRemoved`).
 *
 * `setRemoved` therefore only *records* the removal here, and the world writes happen on the next
 * server tick — a normal, unlocked context. An entry is dropped when the controller is still
 * present (a plain unload, the structure is still assembled) or when its chunk is gone, and every
 * target position is checked with `isLoaded` so this code never loads a chunk itself.
 */
object SMFMemberStateRestore {

    private class Pending(
        val level: WeakReference<ServerLevel>,
        val controller: BlockPos,
        val members: List<BlockPos>,
    )

    private val pending = ConcurrentLinkedQueue<Pending>()

    /** Records a controller removal and the member positions to reset. Never touches the level. */
    @JvmStatic
    fun enqueue(level: ServerLevel, controller: BlockPos, members: Collection<BlockPos>) {
        if (members.isEmpty()) {
            return
        }
        pending.add(Pending(WeakReference(level), controller.immutable(), members.map { it.immutable() }))
    }

    /** Applies the pending resets that are safe to apply. Called once per server tick. */
    @JvmStatic
    fun tick(server: MinecraftServer) {
        if (pending.isEmpty()) return
        val iterator = pending.iterator()
        while (iterator.hasNext()) {
            val entry = iterator.next()
            val level = entry.level.get()
            // Level gone (shutdown / dimension unload): nothing to do.
            if (level == null || level.server !== server) {
                iterator.remove()
                continue
            }
            // Chunk already unloaded, or the controller is still there (this was a chunk unload
            // rather than a real block removal): the structure is still assembled, leave the member
            // state alone and never load the chunk back.
            if (!level.isLoaded(entry.controller) ||
                level.getBlockEntity(entry.controller) is MultiblockMachineBlockEntity
            ) {
                iterator.remove()
                continue
            }
            for (pos in entry.members) {
                reset(level, pos)
            }
            iterator.remove()
        }
    }

    private fun reset(level: ServerLevel, pos: BlockPos) {
        // Only ever touch chunks that are already loaded.
        if (!level.isLoaded(pos)) {
            return
        }
        val state = level.getBlockState(pos)
        val block = state.block
        var target = state
        if (block is ActiveBlock && target.getValue(block.activeProperty)) {
            target = target.setValue(block.activeProperty, false)
        }
        if (block is HideableBlock && target.getValue(block.hiddenProperty)) {
            target = target.setValue(block.hiddenProperty, false)
        }
        if (state !== target) {
            // UPDATE_CLIENTS only: both properties are purely visual, and skipping neighbour
            // updates guarantees no neighbouring chunk can be loaded by this write.
            level.setBlock(pos, target, Block.UPDATE_CLIENTS)
        }
    }
}
