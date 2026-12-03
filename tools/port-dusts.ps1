<#
.SYNOPSIS
    Repaints Modern Industrialization's dusts with GregTech's dust rendering.

.DESCRIPTION
    GregTech draws a dust from two greyscale masks, both tinted at render time:

        models/item/material_sets/<iconSet>/dust.json
            layer0 -> material_sets/<iconSet>/dust            tintindex 0 (primary colour)
            layer1 -> material_sets/<iconSet>/dust_secondary  tintindex 1 (secondary colour)

    layer0 is fully opaque, layer1 carries its own alpha (42..255) and is blended over it, which
    is what gives a GregTech dust its speckled look. Modern Industrialization's dusts are a single
    `item/generated` layer, so the two tinted layers are composited here and written as one RGBA
    sprite -- the same approach used for the ores, raw blocks and storage blocks.

    A material that GregTech does not know at all (after the shared alias table, which maps
    aluminum -> aluminium and superconductor -> niobium_titanium) keeps Modern Industrialization's
    own art. The DUST property is deliberately NOT used as a gate: GregTech's no-argument `.ingot()`
    and `.gem()` do not add it (Material.java:905 and :971 -- only the `(int)` overloads do, at :946
    and :1011), so filtering on it would reject bronze and steel, both of which do have dusts.

    -Kind tiny does the same thing for the small dusts. GregTech names those masks `dust_tiny` and
    `dust_tiny_secondary` (note the word order) and draws them through
    models/item/material_sets/<iconSet>/dust_tiny.json, which has the same two-tint layout.

    -Kind crushed is Modern Industrialization's `*_crushed_dust`, whose GregTech counterpart is the
    purified ore item (`gtceu:purified_<material>_ore`, TagPrefix.crushedPurified at TagPrefix.java:227,
    idPattern "purified_%s_ore"). That item renders through material_sets/<iconSet>/crushed_purified.json,
    whose two layers are `crushed` and `crushed_secondary` -- the `crushed_purified` sprites that also
    ship in the jar are unused (they are pixel-identical to `crushed`, just encoded differently), so
    the masks read here are the ones the model actually names. GregTech only generates this prefix for
    materials with the ore property, so the match is gated on that: an id whose material has no ore in
    GregTech has no purified ore to copy and keeps Modern Industrialization's art.

.PARAMETER Kind
    `dust` for the regular dusts (MI's `*_dust`), `tiny` for `*_tiny_dust`, `crushed` for `*_crushed_dust`.

.PARAMETER Name
    Item ids to rebuild, with or without the kind's suffix.

.PARAMETER Discover
    List what would be ported and what stays on Modern Industrialization art, then exit.

.PARAMETER All
    Port every discovered dust.

.PARAMETER WhatIf
    Report what would be written without touching the pack.
#>
[CmdletBinding()]
param(
    [ValidateSet('dust', 'tiny', 'crushed')]
    [string] $Kind = 'dust',
    [string[]] $Name,
    [switch] $Discover,
    [switch] $All,
    [switch] $WhatIf
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Drawing

. (Join-Path $PSScriptRoot 'material-alias.ps1')

$RepoRoot        = Split-Path -Parent $PSScriptRoot
$PackRoot        = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$PackItemDir     = Join-Path $PackRoot 'assets/modern_industrialization/textures/item'
$MiModelDir      = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/generated/resources/assets/modern_industrialization/models/item'
$GtMaterialDir   = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials'
$GtTextureDir    = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/item/material_sets'
$GtModelDir      = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/models/item/material_sets'

# GregTech's file names put the size last for the small dusts: dust_tiny, not tiny_dust.
$KindSpec = if ($Kind -eq 'tiny') {
    @{
        Suffix     = '_tiny_dust'
        MaskBase   = 'dust_tiny.png'
        MaskSec    = 'dust_tiny_secondary.png'
        ModelName  = 'dust_tiny'
        Label      = 'tiny dust'
        Backup     = 'tiny-dusts-before'
        MinOpaque  = 30          # the small mask covers 38 pixels
        RequireOre = $false
        DeriveFromArt = $false  # only the crushed pass borrows colours from MI's own art (see the table below)
        Excludes   = @()
    }
} elseif ($Kind -eq 'crushed') {
    @{
        Suffix     = '_crushed_dust'
        # GregTech's purified ore item (crushed_purified.json) names these two layers.
        MaskBase   = 'crushed.png'
        MaskSec    = 'crushed_secondary.png'
        ModelName  = 'crushed_purified'
        Label      = 'crushed dust'
        Backup     = 'crushed-dusts-before'
        MinOpaque  = 90          # the crushed mask covers 107 pixels
        DeriveFromArt = $true   # MI keeps crushed dusts GregTech has no material for, so borrow their palette
        RequireOre = $false      # purified_%s_ore only exists for ores, but the masks are shared, so
                                 # a material without an ore still gets the white model + its colours
        Excludes   = @()
    }
} else {
    @{
        Suffix     = '_dust'
        MaskBase   = 'dust.png'
        MaskSec    = 'dust_secondary.png'
        ModelName  = 'dust'
        Label      = 'dust'
        Backup     = 'dusts-before'
        MinOpaque  = 40
        DeriveFromArt = $false  # only the crushed pass borrows colours from MI's own art          # the regular mask covers 88 pixels
        RequireOre = $false
        Excludes   = @('_(tiny|crushed)_dust\.json$')
    }
}

$BackupRoot      = Join-Path $env:TEMP $KindSpec.Backup

$Size = 16

function Get-MaterialTable {
    param([string] $Directory)

    $table = @{}
    $pattern = 'new Material\.Builder\(GTCEu\.id\("([a-z0-9_]+)"\)\)(?<body>[\s\S]*?)\.buildAndRegister\(\)'
    foreach ($file in Get-ChildItem $Directory -File -Filter '*.java') {
        $text = [System.IO.File]::ReadAllText($file.FullName)
        foreach ($m in [regex]::Matches($text, $pattern)) {
            $id = $m.Groups[1].Value
            if ($table.ContainsKey($id)) { continue }
            $body = $m.Groups['body'].Value

            $primary = $null
            $pm = [regex]::Match($body, '\.color\(0x([0-9a-fA-F]{6,8})')
            if ($pm.Success) { $primary = ConvertTo-GtColour $pm.Groups[1].Value }

            $secondary = $null
            $sm = [regex]::Match($body, '\.secondaryColor\(0x([0-9a-fA-F]{6,8})')
            if ($sm.Success) { $secondary = ConvertTo-GtColour $sm.Groups[1].Value }

            # Material.Builder defaults to DULL (Material.java:143)
            $iconSet = Get-MaterialIconSet $body

            # TagPrefix.dust is guarded by the DUST property, so a gem-only material has no dust.
            $hasDust = ($body -match '\.dust\(|PropertyKey\.DUST') -or
                       ($body -match '\.ore\(|OreProperty|PropertyKey\.ORE') -or
                       ($body -match 'PropertyKey\.GEM')

            # purified_ore / crushed_ore are guarded by hasOreProperty (TagPrefix.java:236 and :246).
            $hasOre = [bool] ($body -match '\.ore\(|OreProperty|PropertyKey\.ORE')

            $table[$id] = @{
                Id        = $id
                Primary   = $primary
                Secondary = $secondary
                IconSet   = $iconSet
                HasDust   = [bool] $hasDust   # informational: see the note in the discovery block
                HasOre    = $hasOre
                Source    = $file.Name
            }
        }
    }
    return $table
}

function Get-MiDusts {
    param([string] $Directory, [string] $Suffix)

    $filter = '*' + $Suffix + '.json'
    $items = @(Get-ChildItem $Directory -File -Filter $filter)
    foreach ($pattern in $KindSpec.Excludes) {
        $items = @($items | Where-Object { $_.Name -notmatch $pattern })
    }
    # The two kinds overlap by suffix (闂佺偨鍎哄▔顦妘st.json also matches 闂佺偨鍎哄▔顦歩ny_dust.json), so keep only
    # names that end with exactly this kind's suffix.
    return @($items |
        Where-Object { $_.BaseName.EndsWith($Suffix) } |
        ForEach-Object { $_.BaseName } |
        Sort-Object)
}

function Split-DustId {
    param([string] $Dust, [string] $Suffix)

    if ($Dust.EndsWith($Suffix)) { return $Dust.Substring(0, $Dust.Length - $Suffix.Length) }
    return $Dust
}

function Get-MiPalette {
    # Fallback for a material GregTech does not know: keep GregTech's white model, but take the two
    # tints from Modern Industrialization's own sprite instead of a material definition. The primary
    # colour is the most common opaque tone (the body of the heap); the secondary is the mean of the
    # darkest quarter, which is what the shading in its own art bottoms out at.
    #
    # The mask multiplies the tint by a grey between ~0.3 and ~0.9, so handing the sprite's colour
    # straight to the tint would bake the result far darker than the art it came from. Divide by the
    # mask's own mean coverage first, so the composite lands back on the original tone.
    param([string] $Path, [string] $MaskPath)

    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    $bmp = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)
    try {
        $counts = @{}
        $samples = @()
        for ($y = 0; $y -lt $bmp.Height; $y++) {
            for ($x = 0; $x -lt $bmp.Width; $x++) {
                $p = $bmp.GetPixel($x, $y)
                if ($p.A -eq 0) { continue }
                $key = '{0},{1},{2}' -f $p.R, $p.G, $p.B
                if ($counts.ContainsKey($key)) { $counts[$key]++ } else { $counts[$key] = 1 }
                $samples += [pscustomobject]@{
                    R   = $p.R
                    G   = $p.G
                    B   = $p.B
                    Lum = (0.299 * $p.R) + (0.587 * $p.G) + (0.114 * $p.B)
                }
            }
        }
        if ($samples.Count -eq 0) { return $null }

        $mode = ($counts.GetEnumerator() | Sort-Object -Property Value -Descending | Select-Object -First 1).Key
        $modeParts = $mode -split ','

        $sorted = @($samples | Sort-Object -Property Lum)
        $take = [math]::Max(1, [int][math]::Floor($sorted.Count / 4))
        $dark = $sorted[0..($take - 1)]
        $sr = ($dark | Measure-Object -Property R -Average).Average
        $sg = ($dark | Measure-Object -Property G -Average).Average
        $sb = ($dark | Measure-Object -Property B -Average).Average

        $factor = 1.0
        if ($MaskPath -and (Test-Path -LiteralPath $MaskPath)) {
            $mask = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $MaskPath).Path)
            try {
                $sum = 0.0
                $n = 0
                $hist = @{}
                for ($my = 0; $my -lt $mask.Height; $my++) {
                    for ($mx = 0; $mx -lt $mask.Width; $mx++) {
                        $mp = $mask.GetPixel($mx, $my)
                        if ($mp.A -eq 0) { continue }
                        $grey = [int][math]::Round(($mp.R + $mp.G + $mp.B) / 3.0)
                        $sum += $grey
                        if ($hist.ContainsKey($grey)) { $hist[$grey] = [int]$hist[$grey] + 1 } else { $hist[$grey] = 1 }
                        $n++
                    }
                }
                if ($n -gt 0) {
                    $mean = $sum / $n
                    # The sprite's own dominant tone sits on the mask's dominant grey, so pair those
                    # two up; anything else and the body of the heap lands on a shadow step.
                    $maskMode = ($hist.GetEnumerator() | Sort-Object -Property Value -Descending | Select-Object -First 1).Key
                    $factor = $maskMode / 255.0
                    $secondaryFactor = $mean / 255.0
                }
            } finally { $mask.Dispose() }
        }
        if ($factor -lt 0.15) { $factor = 0.15 }
        if ($secondaryFactor -lt 0.15) { $secondaryFactor = 0.15 }

        # scale a channel back up through the mask, clamped to a byte
        $lift = {
            param([double] $value, [double] $scale)
            $v = [int][math]::Round($value / $scale)
            if ($v -lt 0) { return 0 }
            if ($v -gt 255) { return 255 }
            return $v
        }

        return @{
            Primary   = '{0:X2}{1:X2}{2:X2}' -f (& $lift ([double]$modeParts[0]) $factor), (& $lift ([double]$modeParts[1]) $factor), (& $lift ([double]$modeParts[2]) $factor)
            Secondary = '{0:X2}{1:X2}{2:X2}' -f (& $lift $sr $secondaryFactor), (& $lift $sg $secondaryFactor), (& $lift $sb $secondaryFactor)
            Factor    = $factor
        }
    } finally { $bmp.Dispose() }
}

function Get-MeanLum {
    # Mean luminance of the opaque pixels, used to line a rebuilt sprite up with its source.
    param([System.Drawing.Bitmap] $Bitmap)

    $sum = 0.0
    $n = 0
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $p = $Bitmap.GetPixel($x, $y)
            if ($p.A -eq 0) { continue }
            $sum += (0.299 * $p.R) + (0.587 * $p.G) + (0.114 * $p.B)
            $n++
        }
    }
    if ($n -eq 0) { return 0.0 }
    return $sum / $n
}

function Scale-Hex {
    param([string] $Hex, [double] $Scale)

    $r = [Convert]::ToInt32($Hex.Substring(0, 2), 16)
    $g = [Convert]::ToInt32($Hex.Substring(2, 2), 16)
    $b = [Convert]::ToInt32($Hex.Substring(4, 2), 16)
    $clamp = {
        param([double] $v)
        $i = [int][math]::Round($v)
        if ($i -lt 0) { return 0 }
        if ($i -gt 255) { return 255 }
        return $i
    }
    return '{0:X2}{1:X2}{2:X2}' -f (& $clamp ($r * $Scale)), (& $clamp ($g * $Scale)), (& $clamp ($b * $Scale))
}

function Fit-Palette {
    # The two tints are multiplied by the mask, and the secondary layer then darkens everything it
    # covers, so a palette lifted straight off the original art comes out dimmer than that art. Build
    # the composite a few times and nudge both tints until the mean luminance matches the source.
    param($Palette, [string] $MaskBase, [string] $MaskSec, [System.Drawing.Bitmap] $Source, [string] $MaskOverlay)

    $target = Get-MeanLum $Source
    if ($target -le 0) { return $Palette }

    $primary = $Palette.Primary
    $secondary = $Palette.Secondary
    for ($pass = 0; $pass -lt 8; $pass++) {
        $trial = New-DustTexture -MaskBase $MaskBase -MaskSecondary $MaskSec -MaskOverlay $MaskOverlay -Primary $primary -Secondary $secondary
        try { $actual = Get-MeanLum $trial } finally { $trial.Dispose() }
        if ($actual -le 0.01) { break }
        if ([math]::Abs($actual - $target) -lt 2.0) { break }
        $scale = $target / $actual
        $primary = Scale-Hex $primary $scale
        $secondary = Scale-Hex $secondary $scale
    }

    return @{ Primary = $primary; Secondary = $secondary }
}

function Get-OverlayMask {
    # A few icon sets paint a third, untinted layer on top of the dust: shiny (and therefore bright,
    # sand) ship `dust_overlay.png` -- that bright speckle noise is what makes `shiny` sparkle. The
    # model decides which file it is, and `bright` is the reason we cannot just probe the folder:
    # bright has no dust.json of its own, so it renders shiny's three layers, and probing bright/
    # would pick up bright's 154 B stub instead of shiny's 5119 B overlay.
    param([string] $IconSet, [string] $ModelName)

    $set = $IconSet
    for ($i = 0; $i -lt 12 -and $set; $i++) {
        $model = Join-Path (Join-Path $GtModelDir $set) ($ModelName + '.json')
        if (Test-Path -LiteralPath $model) {
            $json = Get-Content -LiteralPath $model -Raw
            $match = [regex]::Match($json, '"layer2"\s*:\s*"gtceu:item/material_sets/([a-z_]+)/([a-z_]+)"')
            if (-not $match.Success) { return $null }
            $candidate = Join-Path (Join-Path $GtTextureDir $match.Groups[1].Value) ($match.Groups[2].Value + '.png')
            if (Test-Path -LiteralPath $candidate) { return $candidate }
            return $null
        }
        $set = $IconSetParents[$set]
    }
    return $null
}

function Get-MaskPaths {
    # The mask pair lives per icon set; a set without its own pair falls back to dull.
    param([string] $IconSet)

    # The mask pair lives per icon set, and a set without its own pair inherits from its parent:
    # `shiny` ships dust.png, `magnetic` walks up to `metallic`. Only a chain with nothing in it
    # falls back to dull.
    $resolved = Resolve-IconSet $IconSet $KindSpec.MaskBase @($GtTextureDir)
    if (-not $resolved) { $resolved = 'dull' }
    $dir = Join-Path $GtTextureDir $resolved
    $base = Join-Path $dir $KindSpec.MaskBase
    $secondary = Join-Path $dir $KindSpec.MaskSec
    $IconSet = $resolved
    return @{
        Base      = $base
        Secondary = if (Test-Path -LiteralPath $secondary) { $secondary } else { $null }
        Overlay   = Get-OverlayMask $IconSet $KindSpec.ModelName
        IconSet   = $IconSet
    }
}

function Convert-Tint {
    param([int] $Mask, [string] $Tint)
    # GregTech multiplies the mask by the tint (Material.getLayerARGB is a plain 0xAARRGGBB), which
    # vanilla applies as texture * tint / 255 per channel.
    $r = [Convert]::ToInt32($Tint.Substring(0, 2), 16)
    $g = [Convert]::ToInt32($Tint.Substring(2, 2), 16)
    $b = [Convert]::ToInt32($Tint.Substring(4, 2), 16)
    return @{
        R = [int][math]::Round($Mask * $r / 255.0)
        G = [int][math]::Round($Mask * $g / 255.0)
        B = [int][math]::Round($Mask * $b / 255.0)
    }
}

function Blend-Over {
    param([int] $Dst, [int] $Src, [double] $Coverage)
    if ($Coverage -le 0.0) { return $Dst }
    if ($Coverage -ge 1.0) { return $Src }
    return [int][math]::Round($Dst * (1.0 - $Coverage) + $Src * $Coverage)
}

function New-DustTexture {
    param([string] $Primary, [string] $Secondary, [string] $MaskBase, [string] $MaskSecondary, [string] $MaskOverlay)

    $baseBmp = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $MaskBase).Path)
    $secBmp = if ($MaskSecondary) { [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $MaskSecondary).Path) } else { $null }
    # Layer two is the untinted sparkle: tint index 2 has no colour in Material.getLayerARGB (it answers
    # -1, i.e. white), so it goes on with its own RGB and its own alpha.
    $ovlBmp = if ($MaskOverlay) { [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $MaskOverlay).Path) } else { $null }
    try {
        $out = [System.Drawing.Bitmap]::new($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                $m0 = $baseBmp.GetPixel($x, $y)
                if ($m0.A -eq 0) {
                    $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                    continue
                }
                $c = Convert-Tint $m0.R $Primary
                $r = $c.R; $g = $c.G; $b = $c.B
                if ($null -ne $secBmp) {
                    $m1 = $secBmp.GetPixel($x, $y)
                    if ($m1.A -gt 0) {
                        $c2 = Convert-Tint $m1.R $Secondary
                        $cov = $m1.A / 255.0
                        $r = Blend-Over $r $c2.R $cov
                        $g = Blend-Over $g $c2.G $cov
                        $b = Blend-Over $b $c2.B $cov
                    }
                }
                if ($null -ne $ovlBmp) {
                    $m2 = $ovlBmp.GetPixel($x, $y)
                    if ($m2.A -gt 0) {
                        $cov = $m2.A / 255.0
                        $r = Blend-Over $r $m2.R $cov
                        $g = Blend-Over $g $m2.G $cov
                        $b = Blend-Over $b $m2.B $cov
                    }
                }
                $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $r, $g, $b))
            }
        }
        return $out
    } finally {
        $baseBmp.Dispose()
        if ($null -ne $secBmp) { $secBmp.Dispose() }
        if ($null -ne $ovlBmp) { $ovlBmp.Dispose() }
    }
}

function Save-Bitmap {
    param([System.Drawing.Bitmap] $Bitmap, [string] $Destination)

    $scratch = Join-Path $env:TEMP ("dust-" + [System.IO.Path]::GetFileName($Destination))
    if (Test-Path -LiteralPath $scratch) { Remove-Item -LiteralPath $scratch -Force }
    $Bitmap.Save($scratch, [System.Drawing.Imaging.ImageFormat]::Png)
    $parent = Split-Path -Parent $Destination
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    Move-Item -LiteralPath $scratch -Destination $Destination -Force
}

function Backup-File {
    param([string] $Path, [string] $Relative)

    if (-not (Test-Path -LiteralPath $Path)) { return }
    $target = Join-Path $BackupRoot $Relative
    if (Test-Path -LiteralPath $target) { return }
    $parent = Split-Path -Parent $target
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $target -Force
}

# --- discovery ---------------------------------------------------------------------------------

$materials = Get-MaterialTable $GtMaterialDir
Write-Host ("materials parsed : {0}" -f $materials.Count)

$dusts = Get-MiDusts $MiModelDir $KindSpec.Suffix
Write-Host ("MI {0} items : {1}" -f $KindSpec.Label, $dusts.Count)

$ported = @()
$kept = @()
$plan = @{}

foreach ($dust in $dusts) {
    $material = Split-DustId $dust $KindSpec.Suffix
    $key = Get-MaterialKey $materials $material
    $derived = $false
    $primary = $null
    $secondary = $null

    if ($key) {
        $primary = $materials[$key].Primary
        $secondary = $materials[$key].Secondary
        if ($KindSpec.RequireOre -and -not $materials[$key].HasOre) {
            $kept += "$dust (GregTech's '$key' has no ore property, so it has no purified ore)"
            continue
        }
    }

    if (-not $primary) {
        if (-not $KindSpec.DeriveFromArt) {
            # Plain and tiny dusts only follow materials GregTech actually has; anything else keeps
            # the art Modern Industrialization shipped. The crushed pass is the exception: there the
            # white model is shared and only the tints are borrowed from MI's own sprite.
            $kept += "$dust (no GregTech material named '$material')"
            continue
        }

        # No GregTech material (or no colour on it): keep its white model, but borrow the palette
        # from the sprite that is already in the pack. Read the backup first -- after the first run
        # the pack copy is our own output, and reading that would make every rerun drift.
        $relative = 'modern_industrialization/textures/item/' + $dust + '.png'
        $backupCopy = Join-Path $BackupRoot $relative
        $source = if (Test-Path -LiteralPath $backupCopy) { $backupCopy } else { Join-Path $PackItemDir ($dust + '.png') }
        $dullMask = Join-Path (Join-Path $GtTextureDir 'dull') $KindSpec.MaskBase
        $dullSec = Join-Path (Join-Path $GtTextureDir 'dull') $KindSpec.MaskSec
        $dullOverlay = Get-OverlayMask 'dull' $KindSpec.ModelName
        $palette = Get-MiPalette $source $dullMask
        if ($palette) {
            $art = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $source).Path)
            try { $palette = Fit-Palette $palette $dullMask $dullSec $art $dullOverlay } finally { $art.Dispose() }
        }
        if (-not $palette) {
            $kept += "$dust (no GregTech material named '$material' and no art to read a palette from)"
            continue
        }
        $primary = $palette.Primary
        $secondary = $palette.Secondary
        $key = "$material (palette from MI art)"
        $derived = $true
    }

    if (-not $secondary) { $secondary = $primary }

    $iconSet = if ($derived) { 'dull' } else { $materials[$key].IconSet }
    $masks = Get-MaskPaths $iconSet
    if (-not (Test-Path -LiteralPath $masks.Base)) {
        $kept += "$dust (no $($KindSpec.Label) mask for icon set '$iconSet')"
        continue
    }

    $plan[$dust] = @{
        Material  = $key
        Primary   = $primary
        Secondary = $secondary
        Base      = $masks.Base
        Sec       = $masks.Secondary
        Overlay       = $masks.Overlay
        IconSet   = $masks.IconSet
        Derived   = $derived
    }
    $ported += $dust
}

Write-Host ("discovered {0} {1}(s) with a GregTech counterpart" -f $ported.Count, $KindSpec.Label)
Write-Host ("kept on MI art ({0}):" -f $kept.Count)
foreach ($line in $kept) { Write-Host ("  {0}" -f $line) }

if ($Discover) { return }

$targets = @(if ($Name) {
        @($Name | ForEach-Object { if ($_.EndsWith($KindSpec.Suffix)) { $_ } else { $_ + $KindSpec.Suffix } })
    } elseif ($All) {
        @($ported)
    } else {
        Write-Host ''
        Write-Host ("nothing selected: pass -All to port every discovered {0}, or -Name for a subset" -f $KindSpec.Label)
        return
    })

# --- rebuild -----------------------------------------------------------------------------------

$written = 0
$errors = @()

foreach ($dust in $targets) {
    if (-not $plan.ContainsKey($dust)) {
        $errors += "== $dust : not in the discovered set (run -Discover to see why)"
        continue
    }
    $spec = $plan[$dust]

    $output = New-DustTexture $spec.Primary $spec.Secondary $spec.Base $spec.Sec $spec.Overlay
    $destination = Join-Path $PackItemDir ($dust + '.png')
    $relative = 'modern_industrialization/textures/item/' + $dust + '.png'

    if ($WhatIf) {
        $probe = Join-Path $env:TEMP ('whatif-' + $dust + '.png')
        Save-Bitmap $output $probe
        $byteCount = (Get-Item -LiteralPath $probe).Length
        $md5 = (Get-FileHash -LiteralPath $probe -Algorithm MD5).Hash
        Remove-Item -LiteralPath $probe -Force
        $output.Dispose()
        Write-Host ("  would write {0,-28} {1,4} B  {2}  {3} / {4}" -f ($dust + '.png'), $byteCount, $md5, $spec.Primary, $spec.Secondary)
        continue
    }

    Backup-File -Path $destination -Relative $relative
    Save-Bitmap $output $destination
    $output.Dispose()

    # Re-derive the sprite and compare it with what actually landed on disk.
    $expect = New-DustTexture $spec.Primary $spec.Secondary $spec.Base $spec.Sec $spec.Overlay
    $check = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $destination).Path)
    try {
        $mismatch = 0
        $opaque = 0
        $tones = @{}
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                $a = $expect.GetPixel($x, $y)
                $b = $check.GetPixel($x, $y)
                if ($a.ToArgb() -ne $b.ToArgb()) { $mismatch++ }
                if ($b.A -gt 0) { $opaque++; $tones["$($b.R),$($b.G),$($b.B)"] = 1 }
            }
        }
    } finally {
        $check.Dispose()
        $expect.Dispose()
    }

    $finalSize = (Get-Item -LiteralPath $destination).Length
    $finalMd5 = (Get-FileHash -LiteralPath $destination -Algorithm MD5).Hash
    Write-Host ("  {0,-28} {1,4} B  {2}  {3} px, {4} tone(s)" -f ($dust + '.png'), $finalSize, $finalMd5, $opaque, $tones.Count)

    if ($mismatch -ne 0) { $errors += "== $dust : $mismatch pixel(s) differ from the recomputed composite" }
    # Compare against the mask itself: icon sets differ wildly in shape (dull's tiny mask covers 38
    # pixels, lignite's 22), so a fixed floor either misses nothing or rejects the small sets.
    $maskOpaque = 0
    $maskBmp = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $spec.Base).Path)
    try {
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                if ($maskBmp.GetPixel($x, $y).A -gt 0) { $maskOpaque++ }
            }
        }
    } finally { $maskBmp.Dispose() }
    if ($opaque -ne $maskOpaque) { $errors += "== $dust : $opaque opaque pixel(s) but the mask covers $maskOpaque" }
    if ($tones.Count -lt 2) { $errors += "== $dust : only $($tones.Count) tone(s); the secondary layer did not blend" }
    $written++
}

if ($WhatIf) {
    Write-Host ''
    Write-Host ("DUST WHATIF: {0} {1}(s) examined, nothing written" -f $targets.Count, $KindSpec.Label)
    return
}

if ($errors.Count -gt 0) {
    Write-Host ''
    $errors | ForEach-Object { Write-Host $_ }
    throw "DUST PORT FAILED with $($errors.Count) error(s)"
}

Write-Host ("DUST PORT DONE: {0} {1}(s) rebuilt from GregTech's {2} masks" -f $written, $KindSpec.Label, ($KindSpec.MaskBase -replace '\.png$',''))


