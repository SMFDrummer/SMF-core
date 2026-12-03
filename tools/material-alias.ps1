#Requires -Version 5.1
<#
    Shared between the three batch porters:
        tools\port-ores.ps1           (MI <material>_ore / deepslate_<material>_ore)
        tools\port-raw-blocks.ps1     (MI raw_<material>_block)
        tools\port-storage-blocks.ps1 (MI <material>_block with c:storage_blocks/*)

    Two things live here.

    1. $MaterialAliases - one name per material when the two mods call the same thing differently.

       Modern Industrialization is American throughout, GregTech is British/IUPAC throughout, and
       both spellings of these element names are correct English:

           aluminum     (US, Webster)     vs  aluminium   (UK, IUPAC standard since 1990)
           sulfur       (US, IUPAC 1990)  vs  sulphur     (UK)

       The same metal, the same colours, the same generated block - so they are treated as one item
       here. One entry is not about spelling at all: MI's `superconductor` is GregTech's
       `niobium_titanium`, because that alloy is what GregTech's superconducting coil is made of.
       Nothing else is folded together: `lignite_coal` vs `lignite`, or `uranium` vs `uranium_238`,
       are different names for different things and must NOT be aliased. Keeping the table explicit
       (rather than guessing at string similarity) is what makes that distinction safe, so add
       entries one at a time with a reason.

    2. ConvertTo-GtColour - GregTech writes colours as 0xRRGGBB, but aluminium carries a seven-digit
       literal, 0x756ac9c (ElementMaterials.java). Java stores that as an int and Material packs it
       with `| 0xFF000000`, so the tint that actually reaches the renderer is the low 24 bits,
       0x56AC9C. Masking here keeps our bake identical to what the game shows instead of silently
       reading the first six digits.
#>

$MaterialAliases = @{
    # MI id          = GregTech id
    'aluminum'       = 'aluminium'
    # Not a spelling variant: GregTech's superconducting coil is built from niobium-titanium
    # (GTBlocks.SUPERCONDUCTING_COIL, casings/fusion/superconducting_coil), so MI's generic
    # `superconductor` material has exactly one GregTech counterpart to borrow colours from.
    'superconductor' = 'niobium_titanium'
    # MI's plutonium is the reactor-grade metal; GregTech only carries the separated isotopes and
    # 239 is the fissile one every MI recipe is modelled on.
    'plutonium'      = 'plutonium_239'
}

function ConvertTo-GtColour {
    param([string] $Hex)

    if ([string]::IsNullOrWhiteSpace($Hex)) { return $null }
    $value = [Convert]::ToInt64($Hex, 16) -band 0xFFFFFF
    return ('{0:X6}' -f $value)
}

function Get-MaterialKey {
    # Maps an MI material name onto a GregTech one: identical, or through $MaterialAliases.
    # Returns $null when GregTech has neither, which is the caller's cue to keep MI's own art.
    param($Materials, [string] $Material, [switch] $Strict)

    if ($Materials.ContainsKey($Material)) { return $Material }
    if (-not $Strict -and $MaterialAliases.ContainsKey($Material)) {
        $alias = $MaterialAliases[$Material]
        if ($Materials.ContainsKey($alias)) { return $alias }
    }
    return $null
}


# --- icon sets ---------------------------------------------------------------------------------
#
# MaterialIconSet.java:13-36. A set that ships no model (or mask) of its own walks up to its parent
# until one exists, and that parent's art is what the game draws. Monazite is the easy example: it
# is `.iconSet(DIAMOND)`, `diamond` has no block.png, so the real block is drawn from `shiny`.
# Reading every material as `dull` therefore bakes the wrong white model for a third of the list.
$IconSetParents = @{
    'metallic'       = $null
    'magnetic'       = 'metallic'
    'shiny'          = 'metallic'
    'bright'         = 'shiny'
    'diamond'        = 'shiny'
    'emerald'        = 'diamond'
    'gem_horizontal' = 'emerald'
    'gem_vertical'   = 'emerald'
    'ruby'           = 'emerald'
    'opal'           = 'ruby'
    'glass'          = 'ruby'
    'netherstar'     = 'glass'
    'fine'           = $null
    'sand'           = 'fine'
    'wood'           = 'fine'
    'rough'          = 'fine'
    'flint'          = 'rough'
    'lignite'        = 'rough'
    'quartz'         = 'rough'
    'certus'         = 'quartz'
    'lapis'          = 'quartz'
    'fluid'          = $null
    'radioactive'    = 'metallic'
    'dull'           = $null
}

function Get-MaterialIconSet {
    # `.iconSet(DIAMOND)` in the sources - the constant is statically imported, so the
    # `MaterialIconSet.` prefix is optional and matching only the prefixed form silently
    # resolved every material to dull.
    param([string] $Body)

    $m = [regex]::Match($Body, '\.iconSet\(\s*(?:MaterialIconSet\.)?([A-Z0-9_]+)\s*\)')
    if ($m.Success) { return $m.Groups[1].Value.ToLowerInvariant() }
    return 'dull'
}

function Resolve-IconSet {
    # Walks the parent chain until a set actually carries $MaskName under one of $Roots.
    # Returns $null when nothing matches, which lets the caller decide the fallback.
    param([string] $IconSet, [string] $MaskName, [string[]] $Roots)

    $set = $IconSet
    for ($i = 0; $i -lt 12 -and $set; $i++) {
        foreach ($root in $Roots) {
            if (Test-Path -LiteralPath (Join-Path (Join-Path $root $set) $MaskName)) { return $set }
        }
        $set = $IconSetParents[$set]
    }
    return $null
}
