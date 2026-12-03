# One-off probe: verify every @At INVOKE target symbol referenced by SMF mixins still exists
# in the given MI jar. Read-only.
param(
    [string]$Version = "2.5.14"
)
$ErrorActionPreference = 'Stop'
$x = "$env:TEMP\mi-jars\x\$Version"

# owner binary name -> member name(s) that must exist
$symbols = @(
    @{ Owner = 'aztech.modern_industrialization.machines.recipe.MachineRecipe'; Name = 'getTotalEu'; Desc = '()J' },
    @{ Owner = 'aztech.modern_industrialization.machines.recipe.MachineRecipe$ItemInput'; Name = 'probability'; Desc = '()D' },
    @{ Owner = 'aztech.modern_industrialization.machines.recipe.MachineRecipe$ItemOutput'; Name = 'probability'; Desc = '()D' },
    @{ Owner = 'aztech.modern_industrialization.machines.MachineBlockEntity'; Name = 'sync'; Desc = '(Z)V' },
    @{ Owner = 'aztech.modern_industrialization.machines.multiblocks.HatchBlockEntity'; Name = 'link'; Desc = '(Laztech/modern_industrialization/machines/models/MachineCasing;)V' },
    @{ Owner = 'com.mojang.blaze3d.vertex.PoseStack'; Name = 'translate'; Desc = '(DDD)V' },
    @{ Owner = 'aztech.modern_industrialization.machines.models.MachineCasing'; Name = 'createBlockImitation'; Desc = $null }
)

$problems = @()
foreach ($s in $symbols) {
    $rel = $s.Owner.Replace('.', '\') + '.class'
    $path = "$x\$rel"
    if (-not (Test-Path $path)) { $problems += "OWNER MISSING: $($s.Owner)"; continue }
    $dump = (& javap -p -s $path) -join "`n"
    if ($dump -notmatch "(?m)\b$([regex]::Escape($s.Name))\s*\(") {
        $problems += "MEMBER MISSING: $($s.Owner)#$($s.Name)"
        continue
    }
    if ($s.Desc) {
        $esc = [regex]::Escape($s.Desc)
        if ($dump -notmatch "descriptor:\s*$esc") {
            $problems += "DESCRIPTOR DRIFT: $($s.Owner)#$($s.Name) expected $($s.Desc)"
        }
    }
}

Write-Host "MI $Version @At symbol audit"
if ($problems.Count -eq 0) { Write-Host "PROBLEMS: none" } else { $problems | ForEach-Object { "  $_" } }
