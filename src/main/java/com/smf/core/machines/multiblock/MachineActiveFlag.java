package com.smf.core.machines.multiblock;

/**
 * Carried (through a mixin) by machine block entities that must report the running state of the
 * multiblock they belong to, even though they have no {@code active} block state of their own.
 * <p>
 * Machine casings are plain blocks: the shell of a multiblock is built from hundreds of identical
 * casing blocks and a single "active" block state on them would have to be written by the machine.
 * The hatches are the awkward case -- they are <em>not</em> part of the shape's member list, they only
 * learn the multiblock's casing through {@code HatchBlockEntity.link(MachineCasing)}, and their own
 * {@code getMachineModelData} never sets {@code isActive}. This flag is what the multiblock drivers
 * ({@code CraftingMultiblockActiveMembersMixin}, {@code GeneratorMultiblockActiveMembersMixin}) write
 * so that a hatch's casing model can show its running texture.
 */
public interface MachineActiveFlag {

    boolean smfcore$isActive();

    void smfcore$setActive(boolean active);
}
