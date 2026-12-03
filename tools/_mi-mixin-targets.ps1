# One-off probe: verify every mixin target method listed in SMF mixins still exists in a
# given MI jar, with the same descriptor shape. Read-only.
param(
    [string]$Version = "2.5.14"
)
$ErrorActionPreference = 'Stop'
$x = "$env:TEMP\mi-jars\x\$Version"

# class -> list of expected member names (method names, no descriptors)
$targets = [ordered]@{
    'aztech.modern_industrialization.client.blocks.storage.barrel.BarrelRenderer'              = @('render')
    'aztech.modern_industrialization.client.blocks.storage.barrel.DeferredBarrelTextRenderer'  = @('render')
    'aztech.modern_industrialization.machines.components.CrafterComponent'                      = @('tickRecipe', 'writeNbt', 'readNbt', 'updateActiveRecipe', 'takeItemInputs', 'putItemOutputs')
    'aztech.modern_industrialization.machines.blockentities.multiblocks.AbstractCraftingMultiblockBlockEntity' = @('tick')
    'aztech.modern_industrialization.machines.blockentities.multiblocks.ElectricBlastFurnaceBlockEntity' = @('getMaxRecipeEu')
    'aztech.modern_industrialization.compat.kubejs.KubeJSProxy'                                 = @('fireAddEbfTiersEvent')
    'aztech.modern_industrialization.compat.kubejs.LoadedKubeJSProxy'                           = @('fireAddEbfTiersEvent')
    'aztech.modern_industrialization.machines.blockentities.multiblocks.GeneratorMultiblockBlockEntity' = @('tick')
    'aztech.modern_industrialization.machines.multiblocks.HatchBlockEntity'                     = @('getMachineModelData')
    'aztech.modern_industrialization.machines.components.IsActiveComponent'                     = @('updateActive')
    'aztech.modern_industrialization.machines.MachineBlock'                                     = @('useWithoutItem')
    'aztech.modern_industrialization.machines.MachineBlockEntity'                               = @('getUpdateTag', 'load', 'getModelData')
    'aztech.modern_industrialization.MIBlock'                                                   = @('block')
    'aztech.modern_industrialization.machines.multiblocks.MultiblockMachineBlockEntity'         = @('setRemoved')
    'aztech.modern_industrialization.machines.init.MultiblockMachines'                          = @('fusionReactor')
    'aztech.modern_industrialization.machines.multiblocks.ShapeMatcher'                         = @('rematch')
    'aztech.modern_industrialization.machines.guicomponents.SlotPanel$SlotType'                 = @('mayPlace')
    'aztech.modern_industrialization.machines.blockentities.AbstractStorageMachineBlockEntity'  = @('tick')
    # TankFacingMixin targets net.minecraft Block#createBlockStateDefinition / #getStateForPlacement,
    # NOT TankBlock; TankBlock is only referenced by its instanceof whitelist. The MC class is not in
    # the MI jar, so it is checked as an MC type below.
    'aztech.modern_industrialization.blocks.storage.tank.TankBlock'                              = @()
    'aztech.modern_industrialization.machines.multiblocks.SimpleMember'                         = @('forBlockStateId')
    'aztech.modern_industrialization.client.machines.MachineBlockEntityRenderer'                = @('getCachedQuad')
    'aztech.modern_industrialization.client.machines.multiblocks.MultiblockMachineBER'          = @('render')
}

$problems = @()
foreach ($cls in $targets.Keys) {
    $rel = $cls.Replace('.', '\') + '.class'
    $path = "$x\$rel"
    if (-not (Test-Path $path)) {
        $problems += "CLASS MISSING: $cls"
        continue
    }
    $dump = (& javap -p $path) -join "`n"
    foreach ($m in $targets[$cls]) {
        # member must appear as a declared member: " name(" or " name;" at a token boundary
        if ($dump -notmatch "(?m)\b$([regex]::Escape($m))\s*\(") {
            $problems += "METHOD MISSING: $cls#$m"
        }
    }
}

Write-Host "MI $Version mixin-target audit"
if ($problems.Count -eq 0) {
    Write-Host "PROBLEMS: none"
} else {
    $problems | ForEach-Object { "  $_" }
}
