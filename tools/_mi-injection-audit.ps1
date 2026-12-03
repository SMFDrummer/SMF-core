# One-off probe: for every @Inject/@Redirect/@ModifyArg in the SMF mixins, confirm that
#   (a) the enclosing method exists in the target class with the expected descriptor, and
#   (b) when the injection point is an INVOKE, the host method body still contains that call.
# A missing (b) is a hard startup failure because smfcore.mixins.json sets defaultRequire = 1.
# Read-only.
param(
    [string]$Version = "2.5.14"
)
$ErrorActionPreference = 'Stop'
$x = "$env:TEMP\mi-jars\x\$Version"
$mixinDir = "D:\IdeaProjects\SMF-core\src\main\java\com\smf\core\mixin"

# mixin file -> target binary class
$targetOf = @{
    'ActiveShapeAccessorMixin'              = 'aztech.modern_industrialization.machines.blockentities.multiblocks.AbstractCraftingMultiblockBlockEntity'
    'CrafterComponentMixin'                 = 'aztech.modern_industrialization.machines.components.CrafterComponent'
    'CraftingMultiblockActiveMembersMixin'  = 'aztech.modern_industrialization.machines.blockentities.multiblocks.AbstractCraftingMultiblockBlockEntity'
    'EbfCoilTierCapMixin'                   = 'aztech.modern_industrialization.machines.blockentities.multiblocks.ElectricBlastFurnaceBlockEntity'
    'EbfTierKubeJSProxyMixin'               = 'aztech.modern_industrialization.compat.kubejs.KubeJSProxy'
    'EbfTierLoadedKubeJSProxyMixin'         = 'aztech.modern_industrialization.compat.kubejs.LoadedKubeJSProxy'
    'GeneratorMultiblockActiveMembersMixin' = 'aztech.modern_industrialization.machines.blockentities.multiblocks.GeneratorMultiblockBlockEntity'
    'HatchActiveFlagMixin'                  = 'aztech.modern_industrialization.machines.multiblocks.HatchBlockEntity'
    'IsActiveComponentRemeshMixin'          = 'aztech.modern_industrialization.machines.components.IsActiveComponent'
    'MachineBlockEntityActiveFlagMixin'     = 'aztech.modern_industrialization.machines.MachineBlockEntity'
    'MachineBlockMixin'                     = 'aztech.modern_industrialization.machines.MachineBlock'
    'MIBlockCoilMixin'                      = 'aztech.modern_industrialization.MIBlock'
    'MultiblockMachineRemovalMixin'         = 'aztech.modern_industrialization.machines.multiblocks.MultiblockMachineBlockEntity'
    'MultiblockMachinesFusionCasingMixin'   = 'aztech.modern_industrialization.machines.init.MultiblockMachines'
    'ShapeMatcherMixin'                     = 'aztech.modern_industrialization.machines.multiblocks.ShapeMatcher'
    'SlotTypeMixin'                         = 'aztech.modern_industrialization.machines.guicomponents.SlotPanel$SlotType'
    'StorageUnitLevelMixin'                 = 'aztech.modern_industrialization.machines.blockentities.AbstractStorageMachineBlockEntity'
}

function Convert-DescToJavap {
    # Lfoo/bar/Baz; -> foo.bar.Baz   (only for the owner, used in a javap comment grep)
    param([string]$desc)
    $owner = ($desc -split '\(')[0]
    $owner = $owner -replace '^L', '' -replace ';$', ''
    return $owner.Replace('/', '.')
}

$problems = @()
$checked = 0

foreach ($name in ($targetOf.Keys | Sort-Object)) {
    $cls = $targetOf[$name]
    $rel = $cls.Replace('.', '\') + '.class'
    $p = "$x\$rel"
    if (-not (Test-Path $p)) { $problems += "TARGET CLASS MISSING: $cls ($name)"; continue }
    $bc = (& javap -p -c $p) -join "`n"
    $sigS = (& javap -p -s $p) -join "`n"
    $sig = (& javap -p $p) -join "`n"

    $src = Get-Content (Join-Path $mixinDir "$name.java") -Raw
    $flat = $src -replace "\r?\n\s*", " "

    # every method = "..." occurrence
    foreach ($m in [regex]::Matches($flat, 'method\s*=\s*"([^"]+)"')) {
        $methodSpec = $m.Groups[1].Value
        $checked++
        $mName = ($methodSpec -split '\(')[0]
        if ($sig -notmatch "(?m)\b$([regex]::Escape($mName))\s*\(") {
            $problems += "HOST METHOD MISSING: $name -> $cls#$methodSpec"
            continue
        }
        # full descriptor given -> verify the descriptor javap -s reports for that member
        if ($methodSpec -match '^(.*)\((.*)\)(.)$') {
            $wantName = $Matches[1]
            $wantDesc = "(" + $Matches[2] + ")" + $Matches[3]
            $found = [regex]::Matches($sigS, "(?m)^\s*[\w\s\.<>,\[\]\?\$]*?\b$([regex]::Escape($wantName))\([^\)]*\);\s*\r?\n\s*descriptor:\s*(\S+)")
            $descs = $found | ForEach-Object { $_.Groups[1].Value }
            if ($descs.Count -eq 0) {
                $problems += "HOST METHOD MISSING (desc form): $name -> $cls#$methodSpec"
            } elseif ($descs -notcontains $wantDesc) {
                $problems += "HOST DESCRIPTOR CHANGED: $name -> $cls#$methodSpec  (jar has: $($descs -join ' | '))"
            }
        }
    }

    # every INVOKE target = "L...;" occurrence
    foreach ($t in [regex]::Matches($flat, 'target\s*=\s*"(L[^"]+)"')) {
        $invoke = $t.Groups[1].Value
        $checked++
        # Lowner;name(args)ret
        if ($invoke -notmatch '^L([^;]+);([^(]+)\((.*)\)(.+)$') { continue }
        $ownerBin = $Matches[1].Replace('/', '.')
        $invName  = $Matches[2]
        $argPart  = $Matches[3]
        $retPart  = $Matches[4]

        # MI owner must exist in jar (MC owners are outside this jar and unchanged)
        if ($ownerBin.StartsWith('aztech.')) {
            $oRel = $ownerBin.Replace('.', '\') + '.class'
            if (-not (Test-Path "$x\$oRel")) {
                $problems += "INVOKE OWNER MISSING: $name -> $ownerBin#$invName"
                continue
            }
            $oSig = (& javap -p "$x\$oRel") -join "`n"
            if ($oSig -notmatch "(?m)\b$([regex]::Escape($invName))\s*\(") {
                $problems += "INVOKE MEMBER MISSING: $name -> $ownerBin#$invName"
                continue
            }
        }
        # the host class bytecode must still reference owner.name
        $ownerSlash = $Matches[1]
        $needle = "$ownerSlash.$invName"
        if ($bc -notmatch [regex]::Escape($needle)) {
            $problems += "INVOKE CALL GONE FROM HOST: $name -> $needle (host $cls)"
        }
    }
}

Write-Host "MI $Version injection-point audit  ($checked points inspected)"
if ($problems.Count -eq 0) { Write-Host "PROBLEMS: none" } else { $problems | Sort-Object -Unique | ForEach-Object { Write-Host "  $_" } }
