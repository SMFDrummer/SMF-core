<#
    Machine casing pipes rebuilt on GregTech white models.

    Two white models
    ----------------
    'vent'    computer_heat_vent louvre panel (bronze only).
    'robust'  robust tungstensteel casing -- block gtceu:robust_machine_casing,
              textures casings/solid/machine_casing_robust_tungstensteel{,_ctm}.png.
              It is a cube_all, so one base + one sheet cover all six faces, and
              its 32x32 sheet already carries all sixteen cells (rows 2..3 differ
              from rows 0..1 by 124 and 128 px), so nothing has to be patched.

    What this keeps from GregTech (vent model)
    ------------------------------------------
    The 32x32 CTM sheet is GregTech's own file, used verbatim, EXCEPT for the
    eight cells that GregTech never drew.  Measured on
    computer_heat_vent_side_ctm.png:

        cell(2,0) == cell(0,0)   -> 0 differing pixels
        cell(3,0) == cell(1,0)   -> 0 differing pixels
        cell(2,1) vs cell(0,1)   -> 2 differing pixels
        cell(3,1) vs cell(1,1)   -> 3 differing pixels

    GregTech's cell layout (see docs/gt-ctm.md) is

        sheet row    = verticalQuadrant   + 2 * (horizontal neighbour joined)
        sheet column = horizontalQuadrant + 2 * (vertical   neighbour joined)

    so rows 2..3 are the "the neighbour on my left/right is connected" cells,
    and they are literally copies of rows 0..1 -- the louvre panel therefore
    keeps its raised frame in the middle of a sideways pipe run.

    This script leaves every other cell untouched and only rebuilds those eight:
    copy the matching unjoined cell, then dissolve the 2px frame on the outer
    horizontal edge by pulling the interior pixels outward.  The panel still
    looks like GregTech's panel, but a horizontal run no longer shows frames.

    The top/bottom sheet (computer_heat_vent_top_bot_ctm.png) already has all
    sixteen distinct cells, so it is copied verbatim.

    Colouring
    ---------
    Each white model is greyscale.  Each casing adopts the colour ramp of a
    GregTech reference texture: its luminance is mapped onto that reference's
    sorted palette, so the panel structure survives while the hue matches the
    casing.  Base and sheet always share one luminance window (taken from the
    16x16 base) so a pixel keeps its colour across both.  The palettes are
    unchanged when the white model is swapped, which is what keeps every pipe's
    colour identical to the previous build.

    Notes
    -----
    - Only files produced by THIS script are listed in $Table.  Never merge these
      entries into build-plain-casing.ps1 or build-gt-ctm-casing.ps1: those assert
      "verbatim copy of GregTech" and would overwrite the generated sheets.
    - The model is a plain cube (parent minecraft:block/block) sampling the white
      model on all six faces.  The vent model additionally overrides top/bottom
      to the end cap, which gives cube_column semantics while still going
      through smfcore:gt_ctm.  The robust model needs no cap override.
    - A loader model cannot serve as an item model (BlockModel#getElements()
      returns an empty list for custom geometry), so models/item/<id>.json is a
      plain cube_column (vent) or cube_all (robust).
#>
param(
    [string]$Name = '',
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$RepoRoot = Split-Path $PSScriptRoot -Parent
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$GtRoot   = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$GtMod    = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu'

$BackupRoot = Join-Path $env:TEMP 'pipe-casing-ctm-before/pack'
$TexRel     = 'textures/block/pipe_casing'
$OldTexRel  = 'textures/block/vent_pipe'

# GregTech's louvre panel (computer_heat_vent).  Still used by bronze.
$VentBase        = 'textures/block/casings/hpca/computer_heat_vent_side.png'
$VentBaseMd5     = 'DB459F936D5EE2B199C655BA41C1BBAD'
$VentSheet       = 'textures/block/casings/hpca/computer_heat_vent_side_ctm.png'
$VentSheetMd5    = '31D1645CA9EC169F83FBE76793ECA177'
$VentTop         = 'textures/block/casings/hpca/computer_heat_vent_top_bot.png'
$VentTopMd5      = 'B754B324440FB76827DDF53A89A0DEF0'
$VentTopSheet    = 'textures/block/casings/hpca/computer_heat_vent_top_bot_ctm.png'
$VentTopSheetMd5 = 'FFB4661C9F36D83D1F72D6F6821317D3'

# GregTech's robust tungstensteel casing (block gtceu:robust_machine_casing).
# It is a cube_all, so one base + one sheet cover all six faces, and the sheet
# already carries all sixteen cells (rows 2..3 differ from rows 0..1 by 124 and
# 128 px), which means nothing has to be patched for the second axis.
$RobustBase     = 'textures/block/casings/solid/machine_casing_robust_tungstensteel.png'
$RobustBaseMd5  = '3F2B2CBF10EE163AD63DBA3B9984B27A'
$RobustSheet    = 'textures/block/casings/solid/machine_casing_robust_tungstensteel_ctm.png'
$RobustSheetMd5 = '4C560712FD43F0CA44281784C55678CA'

# The robust casing whitemodel has a thick black frame, and the metal pipe ramps
# begin at GregTech's own near-black outline tones (16,16,16 / 28,28,28 /
# 41,41,41).  Mapping the whitemodel literally therefore paints that frame black,
# which reads much heavier than GregTech's own pipe casings.  Lifting the low end
# by a third keeps the frame dark-but-legible without reordering the ramp.
# Set to 0.0 to get the literal, unlifted mapping back.
$RobustDarkLift = 0.34

# id -> how to colour it.
#   Palette / PaletteMd5  gtceu texture whose colour ramp is adopted
#   PaletteIn             'gt' (default) or 'pack' -- where that texture lives
#   PaletteTint           optional hex; the ramp is built from Palette after
#                         multiplying by this colour (used for nuclear alloy,
#                         which must match the tinted blastproof casing)
#   Colour                hex; build a synthetic ramp instead of reading a texture
#   DarkLift              optional 0..1; overrides $RobustDarkLift for this casing only
#   WhiteModel            'vent'   = GregTech computer_heat_vent louvre panel
#                         'robust' = GregTech robust tungstensteel casing
$Table = [ordered]@{
    'bronze_machine_casing_pipe' = @{
        Material   = 'bronze'
        Palette    = 'textures/block/casings/steam/bronze/side.png'
        PaletteMd5 = 'C2B025441FC5EEDAA8EF90E84F6F45BC'
        WhiteModel = 'vent'
        Short      = 'bronze'
    }
    'steel_machine_casing_pipe' = @{
        Material   = 'steel'
        Palette    = 'textures/block/casings/pipe/machine_casing_pipe_steel.png'
        PaletteMd5 = 'CB44E2201ED3523067796DA4A3E50878'
        # DarkLift 0: GregTech's own pipe texture runs from 16,16,16 up to 133,128,123, and those
        # deep grooves are what makes it read as steel. Lifting the ramp (the 0.34 default) squashed
        # the result into 51..133 -- flat grey, which is exactly the complaint this fixes.
        DarkLift   = 0.0
        WhiteModel = 'robust'
        Short      = 'steel'
    }
    'stainless_steel_machine_casing_pipe' = @{
        Material   = 'tungstensteel'
        Palette    = 'textures/block/casings/pipe/machine_casing_pipe_tungstensteel.png'
        PaletteMd5 = '53B6E4794A4BAD02E00666BAD24557CF'
        WhiteModel = 'robust'
        Short      = 'stainless_steel'
    }
    'titanium_machine_casing_pipe' = @{
        Material   = 'titanium'
        Palette    = 'textures/block/casings/pipe/machine_casing_pipe_titanium.png'
        PaletteMd5 = '1B069887C7044942D5F5B4F82754DB97'
        WhiteModel = 'robust'
        Short      = 'titanium'
    }
    'iridium_machine_casing_pipe' = @{
        # GregTech ships no iridium pipe casing, so the ramp comes straight from
        # the iridium material colour (ElementMaterials.java: Iridium .color(0x99FEDE)).
        Material   = 'iridium'
        Colour     = 0x99FEDE
        WhiteModel = 'robust'
        Short      = 'iridium'
    }
    'nuclear_alloy_machine_casing_pipe' = @{
        # Must read as the same material as modern_industrialization:nuclear_casing, so the ramp comes
        # from the very texture that casing is built out of (build-gt-ctm-casing.ps1 pins its base to
        # block/casings/gcym/corrosion_proof_casing with this exact MD5).  Only the colour is adopted --
        # the relief still comes from the robust whitemodel, so the pipe keeps its own shape.
        Material   = 'nuclear_alloy'
        Palette    = 'textures/block/casings/gcym/corrosion_proof_casing.png'
        PaletteMd5 = 'D34EB11AD53F0940B6BA63409EDDBFF6'
        # Literal mapping: this casing's own outline is already near-black (32,34,23), so lifting the
        # dark end would only turn the ramp into a lighter, washed-out neighbour of the casing.
        DarkLift   = 0.0
        WhiteModel = 'robust'
        Short      = 'nuclear_alloy'
    }
}

$Utf8 = New-Object System.Text.UTF8Encoding($false)

function Assert-Md5 {
    param([string]$Path, [string]$Expected)
    if (-not (Test-Path -LiteralPath $Path)) { throw "missing source: $Path" }
    $actual = (Get-FileHash -LiteralPath $Path -Algorithm MD5).Hash
    if ($actual -ne $Expected) { throw "MD5 mismatch for $Path`n  expected $Expected`n  actual   $actual" }
}

function Backup-File {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $rel = $Path.Substring($PackRoot.Length).TrimStart('\', '/')
    $dest = Join-Path $BackupRoot $rel
    if (Test-Path -LiteralPath $dest) { return }
    $dir = Split-Path $dest -Parent
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $dest
}

function Save-Png {
    param($Bitmap, [string]$Path)
    $tmp = Join-Path $env:TEMP ('vpc-' + [guid]::NewGuid().ToString('N') + '.png')
    $Bitmap.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    $dir = Split-Path $Path -Parent
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -LiteralPath $tmp -Destination $Path -Force
    Remove-Item -LiteralPath $tmp -Force
}

function Get-Tones {
    param($Bitmap)
    $map = @{}
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $key = '{0},{1},{2}' -f $c.R, $c.G, $c.B
            if ($map.ContainsKey($key)) { $map[$key]++ } else { $map[$key] = 1 }
        }
    }
    return $map
}

# Sorted dark -> bright colour ramp built from a reference texture.
function Get-Ramp {
    param($Bitmap)
    $tones = Get-Tones $Bitmap
    $list = @()
    foreach ($key in $tones.Keys) {
        $p = $key.Split(',')
        $r = [int]$p[0]; $g = [int]$p[1]; $b = [int]$p[2]
        $list += [pscustomobject]@{ R = $r; G = $g; B = $b; Lum = (0.299 * $r + 0.587 * $g + 0.114 * $b) }
    }
    return @($list | Sort-Object -Property Lum)
}

function Get-RampColour {
    param($Ramp, [double]$t)
    if ($t -lt 0) { $t = 0 }
    if ($t -gt 1) { $t = 1 }
    $n = $Ramp.Count
    if ($n -eq 1) { return $Ramp[0] }
    $pos = $t * ($n - 1)
    $i = [int][math]::Floor($pos)
    if ($i -ge $n - 1) { return $Ramp[$n - 1] }
    $f = $pos - $i
    $a = $Ramp[$i]; $b = $Ramp[$i + 1]
    return [pscustomobject]@{
        R = [int][math]::Round($a.R + ($b.R - $a.R) * $f)
        G = [int][math]::Round($a.G + ($b.G - $a.G) * $f)
        B = [int][math]::Round($a.B + ($b.B - $a.B) * $f)
    }
}

function Get-LumRange {
    param($Bitmap)
    $lo = [double]::MaxValue
    $hi = [double]::MinValue
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $l = 0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B
            if ($l -lt $lo) { $lo = $l }
            if ($l -gt $hi) { $hi = $l }
        }
    }
    return @($lo, $hi)
}

# Multiply a texture by a colour, the way GregTech's block colour multiplies a
# greyscale casing texture.
function Tint-Bitmap {
    param($Source, [int]$Rgb)
    $tr = (($Rgb -shr 16) -band 0xFF) / 255.0
    $tg = (($Rgb -shr 8) -band 0xFF) / 255.0
    $tb = ($Rgb -band 0xFF) / 255.0
    $out = New-Object System.Drawing.Bitmap($Source.Width, $Source.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $Source.Height; $y++) {
        for ($x = 0; $x -lt $Source.Width; $x++) {
            $c = $Source.GetPixel($x, $y)
            $r = [int][math]::Round($c.R * $tr)
            $g = [int][math]::Round($c.G * $tg)
            $b = [int][math]::Round($c.B * $tb)
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
        }
    }
    return $out
}

# A ramp built from a single material colour: the same 40%..100% brightness band
# the storage blocks use, so a lone colour still gives the panel some depth.
function Get-SyntheticRamp {
    param([int]$Rgb)
    $r = ($Rgb -shr 16) -band 0xFF
    $g = ($Rgb -shr 8) -band 0xFF
    $b = $Rgb -band 0xFF
    $list = @()
    for ($i = 0; $i -lt 8; $i++) {
        $s = 0.40 + 0.60 * ($i / 7.0)
        $rr = [int][math]::Round($r * $s)
        $gg = [int][math]::Round($g * $s)
        $bb = [int][math]::Round($b * $s)
        $list += [pscustomobject]@{ R = $rr; G = $gg; B = $bb; Lum = (0.299 * $rr + 0.587 * $gg + 0.114 * $bb) }
    }
    return @($list | Sort-Object -Property Lum)
}

# Paint a whitemodel with a foreign colour ramp inside an explicit luminance window.
#
# -DarkLift squeezes the result towards the bright end of the ramp: t becomes
# $DarkLift + (1 - $DarkLift) * t.  The robust casing whitemodel carries a thick
# black frame, and the reference ramps of the metal pipes start at GregTech's own
# near-black outline tones (16,16,16 / 28,28,28 / 41,41,41), so an unlifted map
# turns that whole frame black -- far heavier than GregTech's own pipe casings
# look.  Lifting by a third keeps the frame readable and leaves the palette order
# intact, which is what the colour match depends on.
function Convert-ToPalette {
    param($Source, $Ramp, [double]$Lo, [double]$Hi, [double]$DarkLift = 0.0)
    $w = $Source.Width
    $h = $Source.Height
    $span = $Hi - $Lo
    if ($span -le 0) { $span = 1 }
    $out = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $c = $Source.GetPixel($x, $y)
            if ($c.A -eq 0) { $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
            $t = ((0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B) - $Lo) / $span
            if ($t -lt 0) { $t = 0 }
            if ($t -gt 1) { $t = 1 }
            if ($DarkLift -gt 0) { $t = $DarkLift + (1.0 - $DarkLift) * $t }
            $col = Get-RampColour $Ramp $t
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $col.R, $col.G, $col.B))
        }
    }
    return $out
}

# Rebuild the eight cells GregTech never drew (sheet rows 2..3).  GregTech's own
# pixels are kept everywhere; only the 2px frame on the outer horizontal edge of
# those eight cells is dissolved by pulling the interior pixels outward, which is
# what GregTech itself does when it opens an edge (it shifts a band, never
# repaints the cell).
function Patch-HSheet {
    param($Sheet)
    $out = New-Object System.Drawing.Bitmap($Sheet)
    $frame = 2
    for ($vq = 0; $vq -le 1; $vq++) {
        for ($hq = 0; $hq -le 1; $hq++) {
            for ($vv = 0; $vv -le 1; $vv++) {
                $dstRow = $vq + 2
                $col = $hq + 2 * $vv
                for ($y = 0; $y -lt 8; $y++) {
                    if ($hq -eq 0) {
                        for ($x = 0; $x -lt $frame; $x++) {
                            $out.SetPixel($col * 8 + $x, $dstRow * 8 + $y, $Sheet.GetPixel($col * 8 + $x + $frame, $dstRow * 8 + $y))
                        }
                    } else {
                        for ($x = 0; $x -lt $frame; $x++) {
                            $out.SetPixel($col * 8 + (7 - $x), $dstRow * 8 + $y, $Sheet.GetPixel($col * 8 + (7 - $x - $frame), $dstRow * 8 + $y))
                        }
                    }
                }
            }
        }
    }
    # Make the sideways seam exact: in a horizontal run the block on the left
    # shows its right half (col hq=1, outer column x=7) and the block on the
    # right shows its left half (col hq=0, outer column x=0).  Copy the left
    # cell's opened column across so the two abutting blocks show the same
    # column of louvre instead of two columns that merely look similar.
    for ($vq = 0; $vq -le 1; $vq++) {
        for ($vv = 0; $vv -le 1; $vv++) {
            $dstRow = $vq + 2
            $colL = 0 + 2 * $vv
            $colR = 1 + 2 * $vv
            for ($y = 0; $y -lt 8; $y++) {
                $out.SetPixel($colR * 8 + 7, $dstRow * 8 + $y, $out.GetPixel($colL * 8 + 0, $dstRow * 8 + $y))
            }
        }
    }
    return $out
}

function New-PipeModel {
    param([string]$Id, [string]$Short, [string]$WhiteModel)
    $tex = "modern_industrialization:block/pipe_casing/$Short"
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('{')
    [void]$sb.AppendLine('    "parent": "minecraft:block/block",')
    [void]$sb.AppendLine('    "loader": "smfcore:gt_ctm",')
    [void]$sb.AppendLine('    "textures": {')
    if ($WhiteModel -eq 'vent') {
        [void]$sb.AppendLine('        "all": "' + $tex + '_side",')
        [void]$sb.AppendLine('        "particle": "' + $tex + '_side",')
        [void]$sb.AppendLine('        "ctm": "' + $tex + '_side_ctm",')
        [void]$sb.AppendLine('        "top": "' + $tex + '_top",')
        [void]$sb.AppendLine('        "top_ctm": "' + $tex + '_top_ctm",')
        [void]$sb.AppendLine('        "bottom": "' + $tex + '_top",')
        [void]$sb.AppendLine('        "bottom_ctm": "' + $tex + '_top_ctm"')
    } else {
        [void]$sb.AppendLine('        "all": "' + $tex + '_all",')
        [void]$sb.AppendLine('        "particle": "' + $tex + '_all",')
        [void]$sb.AppendLine('        "ctm": "' + $tex + '_all_ctm"')
    }
    [void]$sb.AppendLine('    }')
    [void]$sb.Append('}')
    return $sb.ToString()
}

function New-ItemModel {
    param([string]$Short, [string]$WhiteModel)
    $base = 'modern_industrialization:block/pipe_casing/' + $Short
    if ($WhiteModel -eq 'vent') {
        # GregTech's computer_heat_vent item model is its block model, i.e. a
        # cube_column whose end caps are the vent face and whose sides are the
        # louvre.  A plain cube_all would wrongly louvre the top and bottom too.
        return '{' + "`n" + '    "parent": "minecraft:block/cube_column",' + "`n" + '    "textures": {' + "`n" +
               '        "end": "' + $base + '_top",' + "`n" +
               '        "side": "' + $base + '_side"' + "`n" + '    }' + "`n" + '}'
    }
    # robust_machine_casing is a cube_all, so the item is a cube_all as well.
    return '{' + "`n" + '    "parent": "minecraft:block/cube_all",' + "`n" + '    "textures": {' + "`n" +
           '        "all": "' + $base + '_all"' + "`n" + '    }' + "`n" + '}'
}

function New-Blockstate {
    param([string]$Id)
    return '{' + "`n" + '    "variants": {' + "`n" + '        "": {' + "`n" +
           '            "model": "modern_industrialization:block/' + $Id + '"' + "`n" +
           '        }' + "`n" + '    }' + "`n" + '}'
}

$bmpVentBase = $null
$bmpVentTop = $null
$bmpVentSheet = $null
$bmpVentTopSheet = $null
$bmpRobustBase = $null
$bmpRobustSheet = $null
foreach ($id in $Table.Keys) {
    if ($Name -ne '' -and $Name -ne $id) { continue }
    $spec = $Table[$id]
    $white = $spec['WhiteModel']

    if ($white -eq 'vent' -and $null -eq $bmpVentBase) {
        Assert-Md5 (Join-Path $GtMod $VentBase)     $VentBaseMd5
        Assert-Md5 (Join-Path $GtMod $VentSheet)    $VentSheetMd5
        Assert-Md5 (Join-Path $GtMod $VentTop)      $VentTopMd5
        Assert-Md5 (Join-Path $GtMod $VentTopSheet) $VentTopSheetMd5
        $bmpVentBase     = [System.Drawing.Bitmap]::FromFile((Join-Path $GtMod $VentBase))
        $bmpVentTop      = [System.Drawing.Bitmap]::FromFile((Join-Path $GtMod $VentTop))
        $bmpVentSheet    = Patch-HSheet ([System.Drawing.Bitmap]::FromFile((Join-Path $GtMod $VentSheet)))
        $bmpVentTopSheet = [System.Drawing.Bitmap]::FromFile((Join-Path $GtMod $VentTopSheet))
    }
    if ($white -eq 'robust' -and $null -eq $bmpRobustBase) {
        Assert-Md5 (Join-Path $GtRoot $RobustBase)  $RobustBaseMd5
        Assert-Md5 (Join-Path $GtRoot $RobustSheet) $RobustSheetMd5
        $bmpRobustBase  = [System.Drawing.Bitmap]::FromFile((Join-Path $GtRoot $RobustBase))
        $bmpRobustSheet = [System.Drawing.Bitmap]::FromFile((Join-Path $GtRoot $RobustSheet))
    }

    if ($spec.Contains('Colour') -and $spec.Colour -ne '') {
        $ramp = Get-SyntheticRamp ([int]$spec.Colour)
        $palDesc = ('material colour #{0:X6}' -f [int]$spec.Colour)
    } else {
        $palRoot = $GtRoot
        if ($spec.Contains('PaletteIn')) {
            switch ($spec.PaletteIn) {
                'pack'   { $palRoot = Join-Path $PackRoot 'assets/modern_industrialization' }
                'modern' { $palRoot = $GtMod }
            }
        }
        Assert-Md5 (Join-Path $palRoot $spec.Palette) $spec.PaletteMd5
        $palette = [System.Drawing.Bitmap]::FromFile((Join-Path $palRoot $spec.Palette))
        if ($spec.Contains('PaletteTint') -and $spec.PaletteTint -ne '') {
            $tinted = Tint-Bitmap $palette ([int]$spec.PaletteTint)
            $ramp = Get-Ramp $tinted
            $tinted.Dispose()
            $palDesc = ('{0} x #{1:X6}' -f $spec.Palette, [int]$spec.PaletteTint)
        } else {
            $ramp = Get-Ramp $palette
            $palDesc = $spec.Palette
        }
        $palette.Dispose()
    }
    if ($ramp.Count -lt 2) { throw "palette for $id has fewer than 2 tones ($($ramp.Count)); cannot build a ramp" }

    $short = $spec.Short
    $assets = Join-Path $PackRoot 'assets/modern_industrialization'
    $texDir = Join-Path $assets $TexRel

    $bsOut   = Join-Path $assets "blockstates/$id.json"
    $mdlOut  = Join-Path $assets "models/block/$id.json"
    $itemOut = Join-Path $assets "models/item/$id.json"

    if ($white -eq 'vent') {
        $range       = Get-LumRange $bmpVentBase
        $baseOut     = Join-Path $texDir "${short}_side.png"
        $sheetOut    = Join-Path $texDir "${short}_side_ctm.png"
        $capOut      = Join-Path $texDir "${short}_top.png"
        $capSheetOut = Join-Path $texDir "${short}_top_ctm.png"
        $stale       = @((Join-Path $texDir "${short}_all.png"), (Join-Path $texDir "${short}_all_ctm.png"))
        $whiteDesc   = "$VentBase (louvre panel)"
    } else {
        $range       = Get-LumRange $bmpRobustBase
        $baseOut     = Join-Path $texDir "${short}_all.png"
        $sheetOut    = Join-Path $texDir "${short}_all_ctm.png"
        $capOut      = ''
        $capSheetOut = ''
        $stale       = @((Join-Path $texDir "${short}_side.png"), (Join-Path $texDir "${short}_side_ctm.png"),
                         (Join-Path $texDir "${short}_top.png"),  (Join-Path $texDir "${short}_top_ctm.png"))
        $whiteDesc   = "$RobustBase (robust casing)"
    }

    Write-Host ''
    Write-Host "== $id  (whitemodel: $white, palette: $palDesc, $($ramp.Count) tones)"
    if ($WhatIf) {
        Write-Host "   would tint $whiteDesc -> $(Split-Path $baseOut -Leaf) + $(Split-Path $sheetOut -Leaf)"
        if ($white -eq 'vent') { Write-Host "   would tint $VentTop -> $(Split-Path $capOut -Leaf) + $(Split-Path $capSheetOut -Leaf)" }
        Write-Host "   would write blockstates/$id.json (plain variants)"
        Write-Host "   would write models/block/$id.json (smfcore:gt_ctm) and models/item/$id.json"
        Write-Host "   would delete textures/block/casings/$id/ and textures/block/${id}{.png,_top.png,_side.png,_bottom.png}"
        foreach ($p in $stale) { if (Test-Path -LiteralPath $p) { Write-Host "   would remove stale $(Split-Path $p -Leaf)" } }
        continue
    }

    if ($white -eq 'vent') {
        $outBase     = Convert-ToPalette $bmpVentBase      $ramp $range[0] $range[1]
        $outSheet    = Convert-ToPalette $bmpVentSheet     $ramp $range[0] $range[1]
        $outCap      = Convert-ToPalette $bmpVentTop       $ramp $range[0] $range[1]
        $outCapSheet = Convert-ToPalette $bmpVentTopSheet  $ramp $range[0] $range[1]
    } else {
        # A casing may ask for the literal ramp (DarkLift 0) when its reference texture already uses a
        # near-black outline, in which case the lift would only wash the whole ramp out.
        $lift = if ($spec.Contains('DarkLift')) { [double]$spec.DarkLift } else { $RobustDarkLift }
        $outBase     = Convert-ToPalette $bmpRobustBase    $ramp $range[0] $range[1] $lift
        $outSheet    = Convert-ToPalette $bmpRobustSheet   $ramp $range[0] $range[1] $lift
        $outCap      = $null
        $outCapSheet = $null
    }

    foreach ($p in @($baseOut, $sheetOut, $capOut, $capSheetOut, $bsOut, $mdlOut, $itemOut,
                     (Join-Path $assets "textures/block/$id.png"), (Join-Path $assets "textures/block/${id}_top.png"),
                     (Join-Path $assets "textures/block/${id}_side.png"), (Join-Path $assets "textures/block/${id}_bottom.png"))) {
        if ($p -ne '') { Backup-File $p }
    }

    Save-Png $outBase  $baseOut
    Save-Png $outSheet $sheetOut
    if ($white -eq 'vent') {
        Save-Png $outCap      $capOut
        Save-Png $outCapSheet $capSheetOut
    }
    foreach ($p in $stale) {
        if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force }
    }

    [System.IO.File]::WriteAllText($bsOut, (New-Blockstate $id), $Utf8)
    [System.IO.File]::WriteAllText($mdlOut, (New-PipeModel $id $short $white), $Utf8)
    [System.IO.File]::WriteAllText($itemOut, (New-ItemModel $short $white), $Utf8)

    $removed = 0
    foreach ($p in @((Join-Path $assets "textures/block/$id.png"), (Join-Path $assets "textures/block/${id}_top.png"),
                     (Join-Path $assets "textures/block/${id}_side.png"), (Join-Path $assets "textures/block/${id}_bottom.png"))) {
        if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force; $removed++ }
    }
    $ctmDir = Join-Path $assets "textures/block/casings/$id"
    if (Test-Path -LiteralPath $ctmDir) {
        $removed += @(Get-ChildItem -LiteralPath $ctmDir -Recurse -File).Count
        Remove-Item -LiteralPath $ctmDir -Recurse -Force
    }

    # ---- verification -------------------------------------------------------
    $errs = New-Object System.Collections.Generic.List[string]

    $chkBase  = [System.Drawing.Bitmap]::FromFile($baseOut)
    $chkSheet = [System.Drawing.Bitmap]::FromFile($sheetOut)
    if ($chkBase.Width -ne 16 -or $chkBase.Height -ne 16) { $errs.Add("base is $($chkBase.Width)x$($chkBase.Height), expected 16x16") }
    if ($chkSheet.Width -ne 32 -or $chkSheet.Height -ne 32) { $errs.Add("sheet is $($chkSheet.Width)x$($chkSheet.Height), expected 32x32") }
    $chkBase.Dispose(); $chkSheet.Dispose()

    if ($white -eq 'vent') {
        # GregTech's own cells must survive untouched: the ONLY pixels allowed to
        # differ from the source sheet are the outer horizontal bands of the eight
        # rebuilt cells (rows 2..3).  Compare the patched but still untinted sheet,
        # so the tint step cannot mask a structural drift.
        $gtSheet = [System.Drawing.Bitmap]::FromFile((Join-Path $GtMod $VentSheet))
        $outside = 0
        $bandDiff = 0
        for ($y = 0; $y -lt 32; $y++) {
            for ($x = 0; $x -lt 32; $x++) {
                $row = [int][math]::Floor($y / 8)
                $col = [int][math]::Floor($x / 8)
                $lx = $x % 8
                $rebuilt = ($row -ge 2)
                $inBand = if ($col % 2 -eq 0) { $lx -lt 2 } else { $lx -ge 6 }
                if ($bmpVentSheet.GetPixel($x, $y).ToArgb() -eq $gtSheet.GetPixel($x, $y).ToArgb()) { continue }
                if ($rebuilt -and $inBand) { $bandDiff++ } else { $outside++ }
            }
        }
        if ($outside -gt 0) { $errs.Add("$outside pixel(s) of GregTech's own sheet were altered outside the eight rebuilt cells") }
        if ($bandDiff -lt 32) { $errs.Add("only $bandDiff px changed: the horizontal frame was not dissolved") }
        $gtSheet.Dispose()
        $note = "GregTech louvre sheet preserved; $bandDiff px changed across the 8 rebuilt cells"
    } else {
        # The robust casing sheet already carries all sixteen cells, so the output
        # has to be a pure recolour of it: nothing rebuilt, nothing invented.
        $note = 'GregTech robust casing sheet recoloured 1:1 (no cells rebuilt)'
        if ((Get-Item -LiteralPath $sheetOut).Length -lt 400) { $errs.Add('robust sheet output looks truncated') }
    }

    $bsText = [System.IO.File]::ReadAllText($bsOut)
    if ($bsText -match 'athena') { $errs.Add('blockstate still mentions athena') }
    if ($bsText -notmatch "modern_industrialization:block/$id") { $errs.Add('blockstate does not point at the block model') }

    $mdlText = [System.IO.File]::ReadAllText($mdlOut)
    if ($mdlText -notmatch '"smfcore:gt_ctm"') { $errs.Add('block model is not a gt_ctm model') }
    if ($white -eq 'vent') {
        foreach ($key in @('all', 'particle', 'ctm', 'top', 'top_ctm', 'bottom', 'bottom_ctm')) {
            if ($mdlText -notmatch "`"$key`"") { $errs.Add("block model is missing the '$key' texture slot") }
        }
    } else {
        foreach ($key in @('all', 'particle', 'ctm')) {
            if ($mdlText -notmatch "`"$key`"") { $errs.Add("block model is missing the '$key' texture slot") }
        }
        foreach ($key in @('top', 'top_ctm', 'bottom', 'bottom_ctm')) {
            if ($mdlText -match "`"$key`"") { $errs.Add("robust white model still carries the '$key' slot") }
        }
    }
    if ($mdlText -match 'gtceu:') {
        $errs.Add('block model references gtceu: textures -- GregTech would hijack the baked model and MI would lose MachineModelClientData')
    }

    $itemText = [System.IO.File]::ReadAllText($itemOut)
    if ($itemText -match 'gt_ctm') { $errs.Add('item model uses the custom loader (items would render empty)') }
    if ($white -eq 'vent') {
        if ($itemText -notmatch 'minecraft:block/cube_column') { $errs.Add('item model is not a plain cube_column like GregTech''s item model') }
        if ($itemText -notmatch "pipe_casing/$short`_top") { $errs.Add('item model does not use the vent face on its end caps') }
        if ($itemText -notmatch "pipe_casing/$short`_side") { $errs.Add('item model does not use the louvre on its sides') }
    } else {
        if ($itemText -notmatch 'minecraft:block/cube_all') { $errs.Add('robust item model is not a plain cube_all') }
        if ($itemText -notmatch "pipe_casing/$short`_all") { $errs.Add('robust item model does not sample the casing texture') }
    }

    if ($errs.Count -gt 0) {
        Write-Host '   FAILED'
        foreach ($e in $errs) { Write-Host "     - $e" }
        throw "pipe casing verification failed for $id"
    }

    Write-Host ("   blockstate : {0} B" -f (Get-Item -LiteralPath $bsOut).Length)
    Write-Host ("   model      : {0} B" -f (Get-Item -LiteralPath $mdlOut).Length)
    Write-Host ("   item       : {0} B" -f (Get-Item -LiteralPath $itemOut).Length)
    Write-Host ("   {0,-10} : {1} B  + sheet {2} B" -f (Split-Path $baseOut -Leaf), (Get-Item -LiteralPath $baseOut).Length, (Get-Item -LiteralPath $sheetOut).Length)
    if ($white -eq 'vent') {
        Write-Host ("   {0,-10} : {1} B  + sheet {2} B" -f (Split-Path $capOut -Leaf), (Get-Item -LiteralPath $capOut).Length, (Get-Item -LiteralPath $capSheetOut).Length)
    }
    Write-Host ("   removed    : {0} file(s)" -f $removed)
    Write-Host ("   {0}" -f $note)
}

foreach ($bmp in @($bmpVentBase, $bmpVentTop, $bmpVentSheet, $bmpVentTopSheet, $bmpRobustBase, $bmpRobustSheet)) {
    if ($null -ne $bmp) { $bmp.Dispose() }
}

if ($WhatIf) { Write-Host ''; Write-Host 'PIPE CASING CTM (dry run)' }
else { Write-Host ''; Write-Host 'PIPE CASING CTM DONE: five pipes on the robust casing whitemodel, bronze still on the louvre panel' }
