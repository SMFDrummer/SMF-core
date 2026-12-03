# One-off probe: compare exact method descriptors of every mixin hook target between two MI jars.
# Read-only. Reports only descriptors that actually drift.
param(
    [string]$Version = "2.5.14",
    [string]$Old = "2.5.6"
)
$ErrorActionPreference = 'Stop'
$x = "$env:TEMP\mi-jars\x"

# class -> list of method names the SMF mixins hook; descriptors are compared verbatim
$targets = [ordered]@{
    'aztech.modern_industrialization.machines.MachineBlockEntity' = @('getUpdateTag', 'load', 'getModelData', 'sync', 'getTooltips')
    'aztech.modern_industrialization.machines.MachineBlock'       = @('useWithoutItem')
    'aztech.modern_industrialization.MIBlock'                     = @('block')
    'aztech.modern_industrialization.machines.guicomponents.SlotPanel$SlotType' = @('mayPlace')
    'aztech.modern_industrialization.machines.init.MultiblockMachines' = @('fusionReactor')
    'aztech.modern_industrialization.machines.multiblocks.ShapeMatcher' = @('rematch')
    'aztech.modern_industrialization.machines.multiblocks.HatchBlockEntity' = @('getMachineModelData', 'link')
    'aztech.modern_industrialization.machines.blockentities.multiblocks.ElectricBlastFurnaceBlockEntity' = @('getMaxRecipeEu')
    'aztech.modern_industrialization.machines.components.IsActiveComponent' = @('updateActive')
    'aztech.modern_industrialization.machines.blockentities.multiblocks.AbstractCraftingMultiblockBlockEntity' = @('tick')
    'aztech.modern_industrialization.machines.blockentities.multiblocks.GeneratorMultiblockBlockEntity' = @('tick')
    'aztech.modern_industrialization.machines.blockentities.AbstractStorageMachineBlockEntity' = @('tick')
    'aztech.modern_industrialization.machines.multiblocks.MultiblockMachineBlockEntity' = @('setRemoved')
    'aztech.modern_industrialization.compat.kubejs.KubeJSProxy' = @('fireAddEbfTiersEvent')
    'aztech.modern_industrialization.compat.kubejs.LoadedKubeJSProxy' = @('fireAddEbfTiersEvent')
    'aztech.modern_industrialization.client.machines.MachineBlockEntityRenderer' = @('getCachedQuad')
    'aztech.modern_industrialization.machines.models.MachineCasings' = @('createBlockImitation')
    'aztech.modern_industrialization.machines.recipe.MachineRecipe' = @('getTotalEu')
    'aztech.modern_industrialization.machines.recipe.MachineRecipe$ItemInput' = @('probability')
    'aztech.modern_industrialization.machines.recipe.MachineRecipe$ItemOutput' = @('probability')
}

function Get-Sigs {
    param([string]$Root, [string]$Cls)
    $rel = $Cls.Replace('.', '\') + '.class'
    $p = "$Root\$rel"
    if (-not (Test-Path $p)) { return $null }
    (& javap -p -s $p) -join "`n"
}

$drift = @()
foreach ($cls in $targets.Keys) {
    $a = Get-Sigs -Root "$x\$Old"     -Cls $cls
    $b = Get-Sigs -Root "$x\$Version" -Cls $cls
    if ($null -eq $a -or $null -eq $b) { $drift += "CLASS MISSING: $cls (old=$($null -ne $a) new=$($null -ne $b))"; continue }
    foreach ($m in $targets[$cls]) {
        # capture "name(args);" plus the following descriptor line
        $pa = [regex]::Matches($a, "(?m)^\s*[\w\s\.<>,\[\]\?\$]*?\b$([regex]::Escape($m))\(([^\)]*)\);\s*\r?\n\s*descriptor:\s*(\S+)")
        $pb = [regex]::Matches($b, "(?m)^\s*[\w\s\.<>,\[\]\?\$]*?\b$([regex]::Escape($m))\(([^\)]*)\);\s*\r?\n\s*descriptor:\s*(\S+)")
        if ($pb.Count -eq 0) { $drift += "METHOD GONE: $cls#$m"; continue }
        $sa = ($pa | ForEach-Object { "$($_.Groups[2].Value)->$($_.Groups[3].Value)" } | Sort-Object) -join ' ; '
        $sb = ($pb | ForEach-Object { "$($_.Groups[2].Value)->$($_.Groups[3].Value)" } | Sort-Object) -join ' ; '
        if ($sa -ne $sb) { $drift += "DRIFT: $cls#$m`n     $Old : $sa`n     $Version : $sb" }
    }
}

if ($drift.Count -eq 0) { Write-Host "DRIFT: none" } else { $drift | ForEach-Object { Write-Host $_ } }
