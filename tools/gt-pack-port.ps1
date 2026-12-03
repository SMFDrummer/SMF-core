# Helpers for building the GregTech Refreshed pack as a reskin of CTMI.
#
# Dot-sourced by build-gt-pack.ps1.

[CmdletBinding()]
param(
    [string]$RepoRoot = '',
    [switch]$Clean
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Web.Extensions

if ([string]::IsNullOrWhiteSpace($RepoRoot)) {
    $here = $PSScriptRoot
    if ([string]::IsNullOrWhiteSpace($here)) { $here = Split-Path -Parent $MyInvocation.MyCommand.Definition }
    $RepoRoot = Split-Path -Parent $here
}
$RepoRoot = (Resolve-Path $RepoRoot).Path

$GtRoot   = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures'
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
# The CTMI reference root is the namespace container itself (assets/), so callers join
# a namespace onto it directly rather than adding another "assets" segment.
$RefRoot  = Join-Path $RepoRoot '.refer/CTMI/assets'

if (-not (Test-Path $GtRoot))   { throw "GregTech reference not found: $GtRoot" }
if (-not (Test-Path $RefRoot))  { throw "CTMI reference not found: $RefRoot" }
if (-not (Test-Path $PackRoot)) { throw "Pack root not found: $PackRoot" }

$script:JsonSer = New-Object System.Web.Script.Serialization.JavaScriptSerializer
$script:JsonSer.MaxJsonLength = [int]::MaxValue

if ($Clean) {
    $assets = Join-Path $PackRoot 'assets'
    if (Test-Path $assets) { Remove-Item -LiteralPath $assets -Recurse -Force }
    Write-Host 'Cleaned assets/.'
}

# ---------------------------------------------------------------- basics

function Get-GtTexture {
    param([Parameter(Mandatory)][string]$Rel)
    $p = Join-Path $GtRoot $Rel
    if (Test-Path $p) { return $p }
    return $null
}

function Copy-Texture {
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Namespace,
        [Parameter(Mandatory)][string]$RelDest
    )
    if (-not $Source -or -not (Test-Path $Source)) { return $false }
    $dest = Join-Path $PackRoot "assets/$Namespace/$RelDest"
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -LiteralPath $Source -Destination $dest -Force
    return $true
}

# ---------------------------------------------------------------- tile generation

<#
  Build the five-tile athena:ctm set for one casing from a single GregTech texture.

  athena's simplified CTM needs exactly five tiles per block. The index assignment is NOT
  the order the keys are listed in; it comes from athena's own bytecode
  (CtmUtils.parseCtmMaterials in athena-neoforge-1.21.1-4.0.6.jar, verified with javap)
  and matches CTMI:

      index 0  particle    neither side connects -> border on all four edges
      index 1  empty       all eight connect    -> NO border (this is the interior tile)
      index 2  center      both sides, no diagonal -> no border + corner nubs
      index 3  vertical    up/down connect      -> border on left and right only
      index 4  horizontal  left/right connect   -> border on top and bottom only

  CtmUtils.getTexture(first, second, firstSecond) disassembles to
      if (first && second) return firstSecond ? 1 : 2;
      if (first)           return 3;
      if (second)          return 4;
      return 0;
  and ConnectedBlockModel takes a single-quad fast path through texture index 1 whenever
  all eight neighbours connect. So tile 1 MUST be the borderless one: get that wrong and
  every fully surrounded block draws a border, which puts the frame in the middle of a
  wall instead of around its outside.

  GregTech supplies the pixels, but its own edge bevel is neutralised first -- solid_steel
  runs Top=118 / Bottom=58 / Left=122 / Right=56, and that bevel is louder than the seam,
  which would otherwise leave all five tiles looking alike.
#>
function New-GtCtmSet {
    param(
        [Parameter(Mandatory)][string]$GtBase,
        [Parameter(Mandatory)][string]$OutDir,
        # Emit the up/down groups (tiles 5..14) as well. Required when the consuming
        # blockstate is CTMI's nested three-group form, which addresses those indices.
        [switch]$IncludeUpDown,
        # The CTMI directory these tiles replace, when there is one. It supplies the frame
        # count for animated sets and the .mcmeta files that declare the animation.
        [string]$CtmiTileDir = ''
    )

    $size = 16
    $gt = [System.Drawing.Bitmap]::FromFile($GtBase)
    if ($gt.Width -ne $size -or $gt.Height -ne $size) {
        $gt.Dispose()
        throw "GregTech base is not 16x16: $GtBase"
    }

    # How many frames does the set animates over? CTMI ships animated tiles as vertical strips
    # (16 wide, 16*frames tall) with a companion .mcmeta. Reproducing only the first frame
    # would silently flatten the animation, so the strip height is measured and every frame is
    # written.
    $frames = 1
    if ($CtmiTileDir -and (Test-Path $CtmiTileDir)) {
        $probe = Join-Path $CtmiTileDir '0.png'
        if (-not (Test-Path $probe)) {
            $probe = Get-ChildItem $CtmiTileDir -File -Filter '*.png' -ErrorAction SilentlyContinue |
                     Select-Object -First 1 -ExpandProperty FullName
        }
        if ($probe -and (Test-Path $probe)) {
            $pi = [System.Drawing.Image]::FromFile($probe)
            if ($pi.Width -eq 16 -and $pi.Height -gt 16 -and ($pi.Height % 16) -eq 0) {
                $frames = [int]($pi.Height / 16)
            }
            $pi.Dispose()
        }
    }

    # Neutral edge tone: the base's interior mean.
    $iR = 0; $iG = 0; $iB = 0; $n = 0
    for ($y = 4; $y -le 11; $y++) {
        for ($x = 4; $x -le 11; $x++) {
            $c = $gt.GetPixel($x, $y)
            $iR += $c.R; $iG += $c.G; $iB += $c.B; $n++
        }
    }
    $iR = [int]($iR / $n); $iG = [int]($iG / $n); $iB = [int]($iB / $n)

    # ------------------------------------------------------------------------
    # KNOWN DEFECT, deliberately not fixed here yet.
    #
    # The loop below writes tiles by iterating $slots.Keys in insertion order:
    #     file 0 = empty   file 1 = vertical   file 2 = horizontal
    #     file 3 = center  file 4 = particle
    #
    # but athena reads them as (see the header of this function):
    #     file 0 = particle   file 1 = empty   file 2 = center
    #     file 3 = vertical   file 4 = horizontal
    #
    # So every set this function has produced is mis-slotted -- in particular file 1 is a
    # left/right-bordered tile where athena expects the borderless interior tile, which is
    # why walls show a frame through their middle. The fix is to reorder this table to
    # particle, empty, center, vertical, horizontal.
    #
    # It is left as-is because reordering regenerates the CTM set of every casing in the
    # pack (MI and SMF Core), and that has not been signed off in game. Reorder it only
    # together with an in-game check of a wall, and expect ~65 sets to change.
    # ------------------------------------------------------------------------
    $slots = [ordered]@{
        empty      = @{ Top = $true;  Bottom = $true;  Left = $true;  Right = $true  }
        vertical   = @{ Top = $false; Bottom = $false; Left = $true;  Right = $true  }
        horizontal = @{ Top = $true;  Bottom = $true;  Left = $false; Right = $false }
        center     = @{ Top = $false; Bottom = $false; Left = $false; Right = $false }
        particle   = @{ Top = $true;  Bottom = $true;  Left = $true;  Right = $true  }
    }

    if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }

    # Clear any previously written tiles first. CTMI sometimes ships a larger set than this
    # pack generates (a 10- or 15-tile set versus our 5), and a leftover high-index tile
    # would be dead weight that no blockstate references. Stale .mcmeta files are removed for
    # the same reason: a metadata file with no texture beside it is dead weight too.
    Get-ChildItem $OutDir -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -eq '.png' -or $_.Name -like '*.png.mcmeta' } |
        Remove-Item -Force -ErrorAction SilentlyContinue

    # Face groups. "default" is mandatory; up/down are optional refinements that CTMI adds
    # for blocks whose top and bottom faces should differ from the sides. Each group is
    # tonally separated so the faces stay distinguishable when they are emitted.
    $groups = @(@{ name = 'default'; tone = 1.00 })
    if ($IncludeUpDown) {
        $groups += @{ name = 'up';   tone = 1.12 }
        $groups += @{ name = 'down'; tone = 0.86 }
    }

    $index = 0
    foreach ($group in $groups) {
      $tone = $group.tone
      foreach ($slot in $slots.Keys) {
        $s = $slots[$slot]
        # A frame count above 1 means the source set is animated, so the output is written as
        # a strip of the same height rather than a single frame.
        $bmp = New-Object System.Drawing.Bitmap $size, ($size * $frames), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

        for ($f = 0; $f -lt $frames; $f++) {
            $baseY = $f * $size
            for ($y = 0; $y -lt $size; $y++) {
                for ($x = 0; $x -lt $size; $x++) {
                    $c = $gt.GetPixel($x, $y)
                    $r = [math]::Min(255, [int]($c.R * $tone))
                    $g = [math]::Min(255, [int]($c.G * $tone))
                    $b = [math]::Min(255, [int]($c.B * $tone))

                    $onEdge = ($x -eq 0) -or ($y -eq 0) -or ($x -eq ($size - 1)) -or ($y -eq ($size - 1))
                    if ($onEdge) {
                        $r = $iR; $g = $iG; $b = $iB

                        $seamed = (($y -eq 0 -and $s.Top) -or
                                   ($y -eq ($size - 1) -and $s.Bottom) -or
                                   ($x -eq 0 -and $s.Left) -or
                                   ($x -eq ($size - 1) -and $s.Right))
                        if ($seamed) {
                            $r = [int]($r * 0.55); $g = [int]($g * 0.55); $b = [int]($b * 0.55)
                        } else {
                            $r = [math]::Min(255, [int]($r * 1.10))
                            $g = [math]::Min(255, [int]($g * 1.10))
                            $b = [math]::Min(255, [int]($b * 1.10))
                        }
                    }
                    $bmp.SetPixel($x, $baseY + $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
                }
            }
        }

        $outTile = Join-Path $OutDir "$index.png"
        $bmp.Save($outTile, [System.Drawing.Imaging.ImageFormat]::Png)
        $bmp.Dispose()

        # Carry the animation declaration across. Without it the strip keeps its frames but
        # nothing tells the game to cycle them, so the tile renders as one frozen frame and
        # reports no error at all.
        if ($frames -gt 1 -and $CtmiTileDir) {
            $srcMeta = Join-Path $CtmiTileDir "$index.png.mcmeta"
            if (Test-Path $srcMeta) {
                Copy-Item -LiteralPath $srcMeta -Destination "$outTile.mcmeta" -Force
            } elseif (Test-Path (Join-Path $CtmiTileDir '0.png.mcmeta')) {
                # The source set may declare the animation only once; reuse that declaration.
                Copy-Item -LiteralPath (Join-Path $CtmiTileDir '0.png.mcmeta') -Destination "$outTile.mcmeta" -Force
            }
        }

        $index++
      }
    }
    $gt.Dispose()
    return $index
}

<#
  Write the five-key athena:ctm blockstate for a casing.

  Only the five slots are declared. athena reads the side faces from this group and reuses
  it for up/down, which is exactly what CTMI does for its five-tile casings.
#>
function Write-CtmBlockstate {
    param(
        [Parameter(Mandatory)][string]$Namespace,
        [Parameter(Mandatory)][string]$CasingId,
        [Parameter(Mandatory)][string]$ModelRef,
        [Parameter(Mandatory)][string]$TileRoot = 'block/casings',
        [string]$TileFolder = ''
    )

    # Tiles may live in a differently named folder than the block id; fall back to the id.
    if ([string]::IsNullOrWhiteSpace($TileFolder)) { $TileFolder = $CasingId }
    $t = "$Namespace`:$TileRoot/$TileFolder/ctm"
    $bs = [ordered]@{
        variants        = [ordered]@{ '' = [ordered]@{ model = $ModelRef } }
        'athena:loader' = 'athena:ctm'
        ctm_textures    = [ordered]@{
            center     = "$t/3"
            empty      = "$t/0"
            horizontal = "$t/2"
            particle   = "$t/4"
            vertical   = "$t/1"
        }
    }

    $path = Join-Path $PackRoot "assets/$Namespace/blockstates/$CasingId.json"
    $dir = Split-Path -Parent $path
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }

    # Emit with the same key order CTMI uses, so the files stay easy to compare.
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('{')
    [void]$sb.AppendLine('  "variants": {')
    [void]$sb.AppendLine('    "": {')
    [void]$sb.AppendLine("      `"model`": `"$ModelRef`"")
    [void]$sb.AppendLine('    }')
    [void]$sb.AppendLine('  },')
    [void]$sb.AppendLine('  "athena:loader": "athena:ctm",')
    [void]$sb.AppendLine('  "ctm_textures": {')
    [void]$sb.AppendLine("    `"center`": `"$t/3`",")
    [void]$sb.AppendLine("    `"empty`": `"$t/0`",")
    [void]$sb.AppendLine("    `"horizontal`": `"$t/2`",")
    [void]$sb.AppendLine("    `"particle`": `"$t/4`",")
    [void]$sb.AppendLine("    `"vertical`": `"$t/1`"")
    [void]$sb.AppendLine('  }')
    [void]$sb.AppendLine('}')
    [System.IO.File]::WriteAllText($path, $sb.ToString())
}

# ---------------------------------------------------------------- resolvers

<#
  Generate one casing: the five CTM tiles plus the five-key blockstate, and refresh the
  flat face textures the casing's model samples.
#>
function Write-GtCasing {
    param(
        [Parameter(Mandatory)][string]$Namespace,
        [Parameter(Mandatory)][string]$CasingId,
        [Parameter(Mandatory)][string]$GtRel,
        [string]$TileRoot = 'block/casings'
    )

    $gtPath = Get-GtTexture "$GtRel.png"
    if (-not $gtPath) { return }

    # Tiles go exactly where the blockstate points. CTMI uses two layouts, and the folder is
    # not always the block id (aluminum_tesla_winding -> aluminum_tesla), so both the folder
    # and the ctm/ subdirectory come from the blockstate itself.
    $loc = Get-CtmTileLocation -Namespace $Namespace -CasingId $CasingId
    $tileBase = Join-Path $PackRoot "assets/$Namespace/textures/$TileRoot/$($loc.Folder)"
    $outDir = if ($loc.SubDir) { Join-Path $tileBase $loc.SubDir } else { $tileBase }

    # The CTMI directory this casing's tiles replace, if any. It supplies the frame count for
    # animated sets and the .mcmeta files that declare the animation.
    $ctmiTileDir = Join-Path $RefRoot "$Namespace/textures/$TileRoot/$($loc.Folder)"
    if ($loc.SubDir) { $ctmiTileDir = Join-Path $ctmiTileDir $loc.SubDir }
    if (-not (Test-Path $ctmiTileDir)) { $ctmiTileDir = '' }

    # If the blockstate is CTMI's nested three-group form it addresses tiles 5..14 (the up and
    # down groups) as well as 0..4, so the full set has to be generated or those references
    # dangle.
    $nested = Test-BlockstateUsesUpDown -Namespace $Namespace -CasingId $CasingId
    if ($nested) {
        [void](New-GtCtmSet -GtBase $gtPath -OutDir $outDir -IncludeUpDown -CtmiTileDir $ctmiTileDir)
    } else {
        [void](New-GtCtmSet -GtBase $gtPath -OutDir $outDir -CtmiTileDir $ctmiTileDir)
    }

    # A model may sample this casing's tiles flat (casings/<folder>/0..2 as its top, side and
    # bottom faces) while the generated blockstate addresses them in the nested layout. Both
    # can be true for the same casing -- EI's large_configurable_chest is exactly that -- so
    # Copy-TilesForFlatModels mirrors the nested set flat once the models are in place.

    # Flat face textures: models reference block/<id>, block/<id>_top and _bottom. Fill
    # whichever the pack's models actually ask for, so no face falls back to MI's pixels.
    foreach ($suf in @('', '_top', '_bottom', '_side')) {
        Copy-Texture -Source $gtPath -Namespace $Namespace -RelDest "textures/block/$CasingId$suf.png" | Out-Null
    }

    # Blockstate: keep CTMI's file verbatim when it exists, because it already carries the
    # right loader, key set and tile paths. Only synthesise one when CTMI has none.
    $refBs = Join-Path $RefRoot "$Namespace/blockstates/$CasingId.json"
    if (Test-Path $refBs) {
        $destBs = Join-Path $PackRoot "assets/$Namespace/blockstates/$CasingId.json"
        $bd = Split-Path -Parent $destBs
        if (-not (Test-Path $bd)) { New-Item -ItemType Directory -Path $bd -Force | Out-Null }
        Copy-Item -LiteralPath $refBs -Destination $destBs -Force
    } else {
        $modelRef = Get-ModModelRef -Namespace $Namespace -CasingId $CasingId
        Write-CtmBlockstate -Namespace $Namespace -CasingId $CasingId -ModelRef $modelRef `
            -TileRoot $TileRoot -TileFolder $loc.Folder
    }

    # Return nothing: callers count tiles themselves, and a stray value would leak into the
    # pipeline and print as "True".
    return
}

<#
  Where does this casing's blockstate expect its tiles?

  CTMI uses two layouts:
    textures/block/casings/<folder>/ctm/<n>.png   (a ctm/ subdirectory; MI casings)
    textures/block/casings/<folder>/<n>.png       (flat; EI tesla windings and similar)

  Returns a hashtable with the folder and the relative directory the tiles belong in.
#>
function Get-CtmTileLocation {
    param(
        [Parameter(Mandatory)][string]$Namespace,
        [Parameter(Mandatory)][string]$CasingId
    )

    $bs = Join-Path $RefRoot "$Namespace/blockstates/$CasingId.json"
    if (Test-Path $bs) {
        $raw = [System.IO.File]::ReadAllText($bs)
        # Nested layout: .../casings/<folder>/ctm/<n>
        $m = [regex]::Match($raw, ':[^"]*?/casings/([^/"]+)/ctm/\d+')
        if ($m.Success) {
            return @{ Folder = $m.Groups[1].Value; SubDir = 'ctm' }
        }
        # Flat layout: .../casings/<folder>/<n>
        $m2 = [regex]::Match($raw, ':[^"]*?/casings/([^/"]+)/\d+"')
        if ($m2.Success) {
            return @{ Folder = $m2.Groups[1].Value; SubDir = '' }
        }
    }

    # No blockstate of its own. This pack generates a nested athena:ctm blockstate for such a
    # casing (see Write-GtCasing), and that blockstate addresses <folder>/ctm/<n>. So the
    # tiles belong in the nested layout regardless of how the mod's own model samples them.
    #
    # EI's large_configurable_chest is the tricky case: its *model* reads flat
    # casings/large_configurable_chest/0..2, while the blockstate this pack writes uses the
    # nested form. Write-GtCasing mirrors the tiles flat as well when it detects that, so a
    # single folder serves both.
    return @{ Folder = $CasingId; SubDir = 'ctm' }
}

<#
  Mirror nested CTM tiles into the flat layout wherever a model asks for them.

  A casing can be addressed two ways at once: the blockstate this pack generates reads
  <folder>/ctm/0..4, while a model reads <folder>/0..2 as its top, side and bottom faces.
  EI's large_configurable_chest does exactly this, so its tiles are written in both places.

  Runs after the models are copied, because the models are what get inspected.
#>
function Copy-TilesForFlatModels {
    $mirrored = 0
    $assetsRoot = Join-Path $PackRoot 'assets'
    if (-not (Test-Path $assetsRoot)) { return 0 }

    foreach ($nsDir in (Get-ChildItem $assetsRoot -Directory)) {
        $ns = $nsDir.Name
        $casingsDir = Join-Path $nsDir.FullName 'textures/block/casings'
        if (-not (Test-Path $casingsDir)) { continue }

        foreach ($casingDir in (Get-ChildItem $casingsDir -Directory)) {
            $ctmDir = Join-Path $casingDir.FullName 'ctm'
            $flat0 = Join-Path $casingDir.FullName '0.png'
            # Only act when the nested set exists and the flat one does not.
            if (-not (Test-Path (Join-Path $ctmDir '0.png'))) { continue }
            if (Test-Path $flat0) { continue }

            # Does any model reference this folder's tiles flat?
            $pat = '/casings/' + [regex]::Escape($casingDir.Name) + '/\d+"'
            $wanted = $false
            foreach ($root in @((Join-Path $nsDir.FullName 'models'),
                                (Join-Path $RepoRoot "src/main/resources/assets/$ns/models"))) {
                if (-not (Test-Path $root)) { continue }
                foreach ($m in (Get-ChildItem $root -Recurse -File -Filter '*.json' -ErrorAction SilentlyContinue)) {
                    if ([regex]::IsMatch([System.IO.File]::ReadAllText($m.FullName), $pat)) { $wanted = $true; break }
                }
                if ($wanted) { break }
            }
            if (-not $wanted) { continue }

            for ($i = 0; $i -le 4; $i++) {
                $src = Join-Path $ctmDir "$i.png"
                if (Test-Path $src) {
                    Copy-Item -LiteralPath $src -Destination (Join-Path $casingDir.FullName "$i.png") -Force
                    $mirrored++
                }
            }
        }
    }
    return $mirrored
}

<#
  Locate a model that samples this casing's tiles, searching the pack, CTMI and the mod's own
  resources. Used when a casing has no blockstate of its own.
#>
function Find-CasingModel {
    param(
        [Parameter(Mandatory)][string]$Namespace,
        [Parameter(Mandatory)][string]$CasingId
    )
    $roots = @(
        (Join-Path $PackRoot "assets/$Namespace/models"),
        (Join-Path $RefRoot  "$Namespace/models"),
        (Join-Path $RepoRoot "src/main/resources/assets/$Namespace/models")
    )
    foreach ($root in $roots) {
        if (-not (Test-Path $root)) { continue }
        foreach ($m in (Get-ChildItem $root -Recurse -File -Filter '*.json' -ErrorAction SilentlyContinue)) {
            $raw = [System.IO.File]::ReadAllText($m.FullName)
            if ($raw -match [regex]::Escape("/casings/$CasingId/")) { return $m.FullName }
        }
    }
    return $null
}

<#
  Does this casing's blockstate address the up/down tile groups (indices 5..14)?

  CTMI uses two blockstate shapes: a flat five-key form that needs only tiles 0..4, and a
  nested "default"/"up"/"down" form whose up and down groups point at 5..14. Generating only
  five tiles for the nested form leaves those references dangling.
#>
function Test-BlockstateUsesUpDown {
    param(
        [Parameter(Mandatory)][string]$Namespace,
        [Parameter(Mandatory)][string]$CasingId
    )
    $bs = Join-Path $RefRoot "$Namespace/blockstates/$CasingId.json"
    if (-not (Test-Path $bs)) { return $false }
    $raw = [System.IO.File]::ReadAllText($bs)
    # Any reference to ctm/5 .. ctm/14 means the up/down groups are in use.
    return [bool][regex]::IsMatch($raw, '/ctm/(1[0-4]|[5-9])"')
}

<#
  Find the CTM tile directory a casing's blockstate actually references.

  CTMI's tile folders do not always match the block id: the blockstate for
  "aluminum_tesla_winding" points at tiles under "aluminum_tesla", and
  "polished_silver_machine_casing" points at "polished_silver". Generating tiles under the
  block id would leave the referenced directory empty and strand the real tiles as orphans,
  so the destination is read back out of the blockstate.
#>
function Get-CtmTileFolder {    param(
        [Parameter(Mandatory)][string]$Namespace,
        [Parameter(Mandatory)][string]$CasingId
    )

    $bs = Join-Path $RefRoot "$Namespace/blockstates/$CasingId.json"
    if (Test-Path $bs) {
        $raw = [System.IO.File]::ReadAllText($bs)
        # First casings/<folder>/ctm/<n> reference in the file, e.g.
        # "extended_industrialization:block/casings/aluminum_tesla/3" -> "aluminum_tesla".
        $m = [regex]::Match($raw, ':[^"]*?/casings/([^/"]+)/ctm/\d+')
        if ($m.Success) { return $m.Groups[1].Value }
        # Flat form: .../casings/<folder>/<n>
        $m2 = [regex]::Match($raw, ':[^"]*?/casings/([^/"]+)/\d+"')
        if ($m2.Success) { return $m2.Groups[1].Value }
    }
    return $CasingId
}

<#
  Read the model reference the mod's own blockstate uses.

  Emitting an empty or guessed model ref makes the blockstate inert -- the game renders the
  block from the mod's model, athena never reads the file, and the CTM silently does
  nothing. So this always resolves through the mod's own resources first.
#>
function Get-ModModelRef {
    param(
        [Parameter(Mandatory)][string]$Namespace,
        [Parameter(Mandatory)][string]$CasingId
    )

    foreach ($p in @(
        (Join-Path $RepoRoot "src/main/resources/assets/$Namespace/blockstates/$CasingId.json"),
        (Join-Path $RepoRoot "src/generated/resources/assets/$Namespace/blockstates/$CasingId.json"),
        (Join-Path $RefRoot  "$Namespace/blockstates/$CasingId.json")
    )) {
        if (-not (Test-Path $p)) { continue }
        $m = [regex]::Match([System.IO.File]::ReadAllText($p), '"model"\s*:\s*"([^"]+)"')
        if ($m.Success) { return $m.Groups[1].Value }
    }
    return "$Namespace`:block/$CasingId"
}

<#
  Which GregTech texture should supply the pixels for a casing's CTM tiles?
#>
function Resolve-GtCasingSource {
    param(
        [Parameter(Mandatory)][string]$Namespace,
        [Parameter(Mandatory)][string]$Casing
    )
    if ($script:MiCasings.Contains($Casing)) { return $script:MiCasings[$Casing] }
    return $null
}

<#
  Best-effort GregTech counterpart for a flat (non-CTM) texture the models reference,
  e.g. "steel_machine_casing_top" -> the solid steel casing.
#>
function Resolve-GtFlatTexture {
    param(
        [Parameter(Mandatory)][string]$Namespace,
        [Parameter(Mandatory)][string]$Leaf
    )
    $stem = $Leaf -replace '_top$','' -replace '_bottom$','' -replace '_side$',''
    # OrderedDictionary exposes Contains, not ContainsKey.
    if ($script:MiCasings.Contains($stem))          { return $script:MiCasings[$stem] }
    if ($script:EiCasings.Contains($stem))          { return $script:EiCasings[$stem] }
    if ($script:SmfCasings.Contains($stem))         { return $script:SmfCasings[$stem] }
    return $null
}

# ---------------------------------------------------------------- planning

<#
  Enumerate every CTM tile CTMI ships, with the destination path it must keep.

  Both CTMI layouts are covered:
     textures/block/casings/<casing>/ctm/<n>.png   (a ctm/ subdirectory)
     textures/block/casings/<casing>/<n>.png       (flat, e.g. tesla windings)

  Keeping the destination identical to the source is what preserves the index ordering:
  CTMI's blockstates are copied verbatim, so tile N must stay tile N.
#>
function Get-CtmiTilePlan {
    $plan = New-Object System.Collections.Generic.List[object]

    foreach ($nsDir in (Get-ChildItem $RefRoot -Directory)) {
        $casingsDir = Join-Path $nsDir.FullName 'textures/block/casings'
        if (-not (Test-Path $casingsDir)) { continue }

        foreach ($casingDir in (Get-ChildItem $casingsDir -Directory)) {
            $ctmDir = Join-Path $casingDir.FullName 'ctm'
            if (Test-Path $ctmDir) {
                foreach ($t in (Get-ChildItem $ctmDir -File -Filter '*.png')) {
                    $plan.Add([pscustomobject]@{
                        Namespace  = $nsDir.Name
                        Casing     = $casingDir.Name
                        Index      = [int]([System.IO.Path]::GetFileNameWithoutExtension($t.Name))
                        SourcePath = $t.FullName
                        PackRel    = "textures/block/casings/$($casingDir.Name)/ctm/$($t.Name)"
                    })
                }
            } else {
                # Flat layout: numbered pngs directly inside the casing directory.
                foreach ($t in (Get-ChildItem $casingDir.FullName -File -Filter '*.png')) {
                    if ($t.BaseName -notmatch '^\d+$') { continue }
                    $plan.Add([pscustomobject]@{
                        Namespace  = $nsDir.Name
                        Casing     = $casingDir.Name
                        Index      = [int]$t.BaseName
                        SourcePath = $t.FullName
                        PackRel    = "textures/block/casings/$($casingDir.Name)/$($t.Name)"
                    })
                }
            }
        }
    }
    return $plan
}

# ---------------------------------------------------------------- integrity checks

<#
  Delete any PNG inside a ctm/ directory that no blockstate references.

  CTMI ships sets of varying size (5, 7, 10 or 15 tiles) while this pack generates five per
  casing, so copying CTMI's tree can leave high-index tiles behind that nothing points at.
#>
function Remove-UnreferencedTiles {
    # Collect references from blockstates AND models. Some casing tiles are addressed only by
    # a model: EI's large_steel_crate model samples casings/large_configurable_chest/0..2 as
    # its top/side/bottom faces, and no blockstate mentions them.
    $referenced = New-Object 'System.Collections.Generic.HashSet[string]'
    $jsonRoot = Join-Path $PackRoot 'assets'
    # Include any JSON that sits in a "blockstates" or "models" directory OR anywhere beneath
    # one. Both shapes occur: blockstates are direct children of blockstates/, while models
    # are nested (models/block/, models/machine_casing/). Anchoring the pattern either at the
    # end of the path (misses nested models) or requiring a trailing separator (misses
    # blockstates) silently drops references, and this prune would then delete live tiles.
    foreach ($bs in (Get-ChildItem $jsonRoot -Recurse -File -Filter '*.json' -ErrorAction SilentlyContinue |
                     Where-Object { $_.DirectoryName -match '[\\/](blockstates|models)([\\/]|$)' })) {
        $raw = [System.IO.File]::ReadAllText($bs.FullName)
        foreach ($m in [regex]::Matches($raw, '"([a-z0-9_]+):([^"]+)"')) {
            [void]$referenced.Add("$($m.Groups[1].Value)/$($m.Groups[2].Value)")
        }
    }

    $removed = 0
    # Walk tile files in both layouts: inside a ctm/ directory, and numbered files sitting
    # directly in a casing folder (EI's flat layout).
    $candidateDirs = @()
    $asRoot = Join-Path $PackRoot 'assets'
    foreach ($d in (Get-ChildItem $asRoot -Recurse -Directory -ErrorAction SilentlyContinue)) {
        if ($d.Name -eq 'ctm') { $candidateDirs += $d; continue }
        # A casing folder directly under .../textures/block/casings/.
        if ($d.Parent -and $d.Parent.Name -eq 'casings') { $candidateDirs += $d }
    }

    foreach ($dir in $candidateDirs) {
        $ns = (($dir.FullName -split '[\\/]assets[\\/]')[1] -split '[\\/]')[0]
        $nsRoot = Join-Path $PackRoot "assets/$ns"

        foreach ($f in (Get-ChildItem $dir.FullName -File -Filter '*.png' -ErrorAction SilentlyContinue)) {
            # In a casing folder only the numbered tiles are CTM tiles; other files there
            # (side/top/bottom faces) are referenced by models, not blockstates.
            if ($dir.Name -ne 'ctm' -and $f.BaseName -notmatch '^\d+$') { continue }

            # Namespace-relative path without the extension or the "textures/" prefix, e.g.
            # "textures/block/casings/steel/ctm/3" -> "<ns>/block/casings/steel/ctm/3".
            $rel = $f.FullName.Substring($nsRoot.Length).TrimStart('\','/') -replace '\\','/'
            $rel = $rel -replace '^textures/','' -replace '\.png$',''

            if (-not $referenced.Contains("$ns/$rel")) {
                Remove-Item -LiteralPath $f.FullName -Force
                $removed++
            }
        }
    }
    return $removed
}

<#
  Verify every blockstate's "variants.model" resolves somewhere the game can see it:
  this pack, CTMI, the MI jar, the companion mods, or this mod's own resources.

  An unresolvable reference makes the blockstate inert -- the game renders the block from
  the mod's own model, athena never reads the file, and the CTM silently does nothing.
#>
function Test-CtmTilesResolve {
    <# Return every ctm_textures reference that has no matching PNG in the pack. #>
    $missing = New-Object System.Collections.Generic.List[string]
    foreach ($bs in (Get-ChildItem (Join-Path $PackRoot 'assets') -Recurse -File -Filter '*.json' -ErrorAction SilentlyContinue |
                     Where-Object { $_.DirectoryName -match 'blockstates$' })) {
        $o = $script:JsonSer.DeserializeObject([System.IO.File]::ReadAllText($bs.FullName))
        if ($o -isnot [System.Collections.IDictionary]) { continue }
        if (-not $o.ContainsKey('ctm_textures')) { continue }
        $ct = $o['ctm_textures']
        if ($ct -isnot [System.Collections.IDictionary]) { continue }

        foreach ($k in @($ct.Keys)) {
            $v = $ct[$k]
            $refs = @()
            if ($v -is [string]) { $refs += $v }
            elseif ($v -is [System.Collections.IDictionary]) {
                foreach ($k2 in @($v.Keys)) { $refs += $v[$k2] }
            }
            foreach ($r in $refs) {
                if ($r -isnot [string]) { continue }
                $p = $r -split ':', 2
                if ($p.Count -ne 2) { $missing.Add($r); continue }
                if (-not (Test-Path (Join-Path $PackRoot "assets/$($p[0])/textures/$($p[1]).png"))) {
                    $missing.Add("$($bs.Name): $r")
                }
            }
        }
    }
    return $missing
}

function Test-AllBlockstateModels {
    $jarEntries = New-Object 'System.Collections.Generic.HashSet[string]'

    $jarPaths = @()
    $mi = Get-ChildItem "$env:USERPROFILE\.m2\repository\aztech\Modern-Industrialization" `
            -Recurse -Filter 'Modern-Industrialization-*.jar' -ErrorAction SilentlyContinue |
          Sort-Object Name -Descending | Select-Object -First 1
    if ($mi) { $jarPaths += $mi.FullName }
    foreach ($m in @('extended-industrialization','industrialization_overdrive')) {
        $j = Get-ChildItem (Join-Path $RepoRoot 'run/mods') -File -ErrorAction SilentlyContinue |
             Where-Object { $_.Name -match $m } | Select-Object -First 1
        if ($j) { $jarPaths += $j.FullName }
    }
    if ($jarPaths.Count -gt 0) {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        foreach ($jp in $jarPaths) {
            $z = [System.IO.Compression.ZipFile]::OpenRead($jp)
            foreach ($e in $z.Entries) { [void]$jarEntries.Add($e.FullName) }
            $z.Dispose()
        }
    }

    $broken = New-Object System.Collections.Generic.List[string]
    $bsRoot = Join-Path $PackRoot 'assets'
    foreach ($bs in (Get-ChildItem $bsRoot -Recurse -File -Filter '*.json' -ErrorAction SilentlyContinue |
                     Where-Object { $_.DirectoryName -match 'blockstates$' })) {
        $o = $script:JsonSer.DeserializeObject([System.IO.File]::ReadAllText($bs.FullName))
        if ($o -isnot [System.Collections.IDictionary]) { continue }
        if (-not $o.ContainsKey('variants')) { continue }
        $vars = $o['variants']
        if ($vars -isnot [System.Collections.IDictionary]) { continue }

        foreach ($k in @($vars.Keys)) {
            $e = $vars[$k]
            if ($e -isnot [System.Collections.IDictionary]) { continue }
            if (-not $e.ContainsKey('model')) { continue }
            $ref = $e['model']
            if ($ref -isnot [string] -or $ref -notmatch ':') { continue }
            $parts = $ref -split ':', 2
            $ns = $parts[0]; $path = $parts[1]
            if ($ns -eq 'minecraft') { continue }

            $ok = (Test-Path (Join-Path $PackRoot "assets/$ns/models/$path.json")) -or
                  (Test-Path (Join-Path $RefRoot  "$ns/models/$path.json")) -or
                  (Test-Path (Join-Path $RepoRoot "src/main/resources/assets/$ns/models/$path.json")) -or
                  (Test-Path (Join-Path $RepoRoot "src/generated/resources/assets/$ns/models/$path.json")) -or
                  $jarEntries.Contains("assets/$ns/models/$path.json")
            if (-not $ok) { $broken.Add("$($bs.Name): $ref") }
        }
    }
    return $broken
}

<#
  CTMI's models reference some textures CTMI does not ship. Those fall back to the mod's
  own (non-GregTech) pixels. Where a GregTech counterpart exists, fill the gap so the
  reskin is not patchy.
#>
function Fill-MissingModelTextures {
    $needed = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($m in (Get-ChildItem (Join-Path $PackRoot 'assets') -Recurse -File -Filter '*.json' -ErrorAction SilentlyContinue |
                    Where-Object { $_.DirectoryName -match '\\models\\' })) {
        try { $o = $script:JsonSer.DeserializeObject([System.IO.File]::ReadAllText($m.FullName)) } catch { continue }
        if ($o -isnot [System.Collections.IDictionary]) { continue }
        if (-not $o.ContainsKey('textures')) { continue }
        $tb = $o['textures']
        if ($tb -isnot [System.Collections.IDictionary]) { continue }
        foreach ($k in @($tb.Keys)) {
            $v = $tb[$k]
            if ($v -isnot [string]) { continue }
            if ($v -notmatch '^[a-z0-9_]+:') { continue }
            [void]$needed.Add($v)
        }
    }

    $filled = 0
    foreach ($r in $needed) {
        $parts = $r -split ':', 2
        $ns = $parts[0]; $path = $parts[1]
        if (Test-Path (Join-Path $PackRoot "assets/$ns/textures/$path.png")) { continue }

        # Prefer CTMI's own art when it has it (keeps the MI look for non-casing parts).
        $ctmi = Join-Path $RefRoot "$ns/textures/$path.png"
        if (Test-Path $ctmi) {
            Copy-Texture -Source $ctmi -Namespace $ns -RelDest "textures/$path.png" | Out-Null
            $filled++
            continue
        }

        # Otherwise try a GregTech counterpart named after the casing.
        $leaf = Split-Path $path -Leaf
        $gtGuess = Resolve-GtFlatTexture -Namespace $ns -Leaf $leaf
        if ($gtGuess) {
            $src = Get-GtTexture "$gtGuess.png"
            if ($src) {
                Copy-Texture -Source $src -Namespace $ns -RelDest "textures/$path.png" | Out-Null
                $filled++
            }
        }
    }
    return $filled
}
