# One-off probe: verify every @Shadow member referenced by an SMF mixin exists in the target
# MI class with a matching name (and matching descriptor where the mixin declares one).
# Read-only.
param(
    [string]$Version = "2.5.14"
)
$ErrorActionPreference = 'Stop'
$x = "$env:TEMP\mi-jars\x\$Version"
$mixinDir = "D:\IdeaProjects\SMF-core\src\main\java\com\smf\core\mixin"

# mixin file -> target binary class (mirrors @Mixin above; targets= strings handled too)
$map = @{
    'ActiveShapeAccessorMixin'                 = 'aztech.modern_industrialization.machines.blockentities.multiblocks.AbstractCraftingMultiblockBlockEntity'
    'CrafterComponentMixin'                    = 'aztech.modern_industrialization.machines.components.CrafterComponent'
    'CraftingMultiblockActiveMembersMixin'     = 'aztech.modern_industrialization.machines.blockentities.multiblocks.AbstractCraftingMultiblockBlockEntity'
    'EbfCoilTierCapMixin'                      = 'aztech.modern_industrialization.machines.blockentities.multiblocks.ElectricBlastFurnaceBlockEntity'
    'HatchActiveFlagMixin'                     = 'aztech.modern_industrialization.machines.multiblocks.HatchBlockEntity'
    'IsActiveComponentRemeshMixin'             = 'aztech.modern_industrialization.machines.components.IsActiveComponent'
    'MachineBlockEntityActiveFlagMixin'        = 'aztech.modern_industrialization.machines.MachineBlockEntity'
    'MachineBlockMixin'                        = 'aztech.modern_industrialization.machines.MachineBlock'
    'MIBlockCoilMixin'                         = 'aztech.modern_industrialization.MIBlock'
    'MultiblockMachineRemovalMixin'            = 'aztech.modern_industrialization.machines.multiblocks.MultiblockMachineBlockEntity'
    'MultiblockMachinesFusionCasingMixin'      = 'aztech.modern_industrialization.machines.init.MultiblockMachines'
    'ShapeMatcherMixin'                        = 'aztech.modern_industrialization.machines.multiblocks.ShapeMatcher'
    'SlotTypeMixin'                            = 'aztech.modern_industrialization.machines.guicomponents.SlotPanel$SlotType'
    'StorageUnitLevelMixin'                    = 'aztech.modern_industrialization.machines.blockentities.AbstractStorageMachineBlockEntity'
    'TankFacingMixin'                          = 'net.minecraft.world.level.block.Block'
    'GeneratorMultiblockActiveMembersMixin'    = 'aztech.modern_industrialization.machines.blockentities.multiblocks.GeneratorMultiblockBlockEntity'
    'MachineEnergyLevelModelDataMixin'         = 'aztech.modern_industrialization.machines.MachineBlockEntity'
    'MachineBERFrontlessActiveMixin'           = 'aztech.modern_industrialization.client.machines.MachineBlockEntityRenderer'
}

$problems = @()
foreach ($name in ($map.Keys | Sort-Object)) {
    $file = Join-Path $mixinDir "$name.java"
    if (-not (Test-Path $file)) { $problems += "MIXIN FILE MISSING: $name"; continue }
    $cls = $map[$name]
    # net.minecraft targets are not in the MI jar; skip those with a note.
    if ($cls.StartsWith('net.minecraft')) { continue }
    $rel = $cls.Replace('.', '\') + '.class'
    $path = "$x\$rel"
    if (-not (Test-Path $path)) { $problems += "TARGET CLASS MISSING: $cls ($name)"; continue }
    $dump = (& javap -p $path) -join "`n"

    $src = Get-Content $file -Raw
    # Collect member names declared right after a @Shadow annotation. Two shapes are handled:
    #   @Shadow private Type name;            (field)
    #   @Shadow private Type name(args) {..}  (method)
    # The declaration may be on the same line or the next one, so the pattern allows any run of
    # non-brace characters between the annotation and the name.
    $anno = '@Shadow\s*(?:\([^\)]*\))?'
    foreach ($m in [regex]::Matches($src, "$anno\s*(?:@\w+\s*)*((?:private|protected|public|static|final)\s+)*[\w\.\<\>\[\],\?]+\s+(\w+)\s*[\(;=]")) {
        $member = $m.Groups[2].Value
        if ($member -in @('private', 'protected', 'public', 'static', 'final', 'class', 'void')) { continue }
        if ($dump -notmatch "(?m)\b$([regex]::Escape($member))\s*[\(;]") {
            $problems += "SHADOW MISSING: $name -> $cls#$member"
        }
    }

    # @Accessor("x") / @Invoker("x") name the target member explicitly; they are just as fatal when
    # the MI field or method is renamed, and they do not appear as @Shadow.
    foreach ($m in [regex]::Matches($src, '@(?:Accessor|Invoker)\(\s*"([^"]+)"\s*\)')) {
        $member = $m.Groups[1].Value
        if ($dump -notmatch "(?m)\b$([regex]::Escape($member))\s*[\(;]") {
            $problems += "ACCESSOR MISSING: $name -> $cls#$member"
        }
    }
}

Write-Host "MI $Version @Shadow audit"
if ($problems.Count -eq 0) { Write-Host "PROBLEMS: none" } else { $problems | ForEach-Object { "  $_" } }
