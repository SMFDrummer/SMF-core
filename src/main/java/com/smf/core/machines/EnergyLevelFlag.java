package com.smf.core.machines;

/**
 * Carried (through a mixin) by the block entities that have to show their stored energy on the block
 * itself, as a number of filled cells out of eight.
 * <p>
 * Modern Industrialization keeps {@code EnergyComponent} server-only on purpose -- the GUI energy bar
 * is fed by its own packet -- so the client-side block entity never learns how full the buffer is.
 * The value therefore travels with the block entity update packet instead (see
 * {@code MachineBlockEntityActiveFlagMixin}), exactly like the multiblock active flag does.
 * <p>
 * The level is 0..8: cell {@code n} is lit once the buffer is at least {@code n * 12.5%} full.
 */
public interface EnergyLevelFlag {

    int smfcore$getEnergyLevel();

    void smfcore$setEnergyLevel(int level);
}
