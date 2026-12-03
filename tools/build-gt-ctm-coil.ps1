<#
    build-gt-ctm-coil.ps1

    Gives Modern Industrialization's heating coils GregTech's connected texture sheet
    PLUS GregTech's "lit" look while the machine runs.

    GregTech draws a running coil as two layers: the casing itself and a `_bloom` sheet
    stacked on top with a full-bright lightmap. Modern Industrialization's coil is a plain
    Block with no block entity, so it can never own a tinted second layer. This script
    therefore BAKES the bloom into the lit texture: the inactive model samples the plain
    sheet, the active model samples base+bloom and sheet+bloom pre-composited pixel by
    pixel. On top of that the active model wires GregTech's own `_bloom` sheets up as
    `textures.emissive` / `emissive_ctm`, so the glow survives total darkness.

    The emissive layer IS GregTech's `_bloom` file, byte for byte -- not a recoloured copy.
    Two things follow, and both matter:

      1. Main pass. GregTech draws that second layer on the CUTOUT layer with blending off,
         so every pixel with alpha >= 0.1 writes its RGB straight into the framebuffer; on
         the winding (and only there -- the casing sheet is 256/256 opaque) that is what the
         player sees. Keeping the file verbatim makes the main pass match GregTech exactly.
         A lift toward white, or a composite over the casing, gets it visibly wrong: the
         first washes the mid-tones out (the "translucent white film" defect), the second
         drags the colour toward the casing's dark brown.

      2. Bloom pass. The blur-and-add halo is NOT reimplemented here. GregTech's own post
         chain is already running (`bloom.type: UNREAL` in gtceu.yaml), and it decides what
         to bloom by reading a `gtceu.bloom` flag out of each texture's `.png.mcmeta`
         (`TextureMetadataHelper.hasBloom`). So this script writes `<tex>.png.mcmeta` with
         `{"gtceu": {"bloom": true}}` next to both bloom sheets, and GregTech blurs them for
         us. Writing our own glow copy would only lose the graded 128/192 alphas that carry
         the halo weight -- those are exactly what `Write-BloomMcmeta` preserves.

    Note that `emissiveTexturesHaveBloom` is false in the local config, which disables
    GregTech's fallback "anything with a full-bright lightmap blooms" rule. The explicit
    per-texture flag above is therefore load-bearing, not a nicety.

    The `active` property itself comes from the mod, not from this pack:
      - com.smf.core.blocks.CoilBlock declares it,
      - MIBlockCoilMixin substitutes that constructor for MI ids ending in `_coil`,
      - CraftingMultiblockActiveMembersMixin flips it for as long as the controller runs,
      - the blockstate lives in src/main/resources/assets/modern_industrialization/blockstates.

    Three models have to exist for one coil, and all three are written here:
      smfcore:block/coil/<id>                 what the two blockstate variants point at,
      smfcore:block/coil/<id>_lit             same block, bloom baked in,
      modern_industrialization:item/<id>     the held item.
    The last one is the one people forget. MI datagen ships
    models/item/<id>.json = {"parent": "modern_industrialization:block/<id>"}, a cube_column
    model, and this script deletes that block model along with MI's _top/_side textures. Left
    alone, the item then falls back to MI's original column look. Pointing the item at the CTM
    model instead does not work either: NeoForge bakes an item model from the parent's element
    list, and a model that declares a `loader` reports an EMPTY element list, so the item would
    render as nothing. Hence a plain cube_all item model.

    Only coils produced by THIS script live in $Table.

    Usage:
        powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-gt-ctm-coil.ps1
        powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-gt-ctm-coil.ps1 -Name kanthal_coil
        powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-gt-ctm-coil.ps1 -WhatIf
#>
[CmdletBinding()]
param(
    [string]$Name = '',
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

Add-Type -AssemblyName System.Drawing

$RepoRoot   = Split-Path -Parent $PSScriptRoot
$PackRoot   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$MiAssets   = Join-Path $PackRoot 'assets/modern_industrialization'
$SmfAssets  = Join-Path $PackRoot 'assets/smfcore'
$ModState   = Join-Path $RepoRoot 'src/main/resources/assets/modern_industrialization/blockstates'
$GtRoot     = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$BackupRoot = Join-Path $env:TEMP 'gt-ctm-coil-before/pack'

$Table = [ordered]@{
    'cupronickel_coil' = @{
        GtBase       = 'block/casings/coils/machine_coil_cupronickel'
        BaseMd5      = 'DA52DB8A6EFC178A11B55AD23DA1F537'
        SheetMd5     = 'B4ECB69FF5245648C75A3A347BB88D1F'
        BloomMd5     = '3E69422C6A84710989B59547850314D5'
        BloomCtmMd5  = 'C75FB228A70336D085F5E6CA46E97700'
    }
    'kanthal_coil' = @{
        GtBase       = 'block/casings/coils/machine_coil_kanthal'
        BaseMd5      = '506BDBB5439C392548574B1FE8EE1BB8'
        SheetMd5     = 'ADD101BCC0747E28CAEF4D6D3C9987DD'
        BloomMd5     = 'F4F7E3A7560C86B0043AB9AD7B9CD258'
        BloomCtmMd5  = 'EA9DFE4ED8D8E459C02A36B7CE13284D'
    }
    'superconductor_coil' = @{
        GtBase       = 'block/casings/fusion/superconducting_coil'
        BaseMd5      = '45082AEBEC9B84AAA3431EBAAF31D3DC'
        SheetMd5     = '3A0579C82FE4DBA4C1B8BEC863B2F60D'
        BloomMd5     = '8E4FD3E01BE80C42D5F862E63D18BB33'
        BloomCtmMd5  = 'C0C65B9500F371D0A7BFB34DC5BA6BB2'
    }
}

function Assert-File {
    param([string]$Path, [string]$What)
    if (-not (Test-Path -LiteralPath $Path)) { throw "$What not found: $Path" }
}

function Backup-File {
    param([string]$Path, [string]$Rel)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $dest = Join-Path $BackupRoot $Rel
    if (Test-Path -LiteralPath $dest) { return }   # never overwrite a rollback copy
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $dest -Force
}

function New-CtmModel {
    # Texture namespace is load-bearing: a gtceu: texture carries a
    # {"gtceu":{"connection_texture":...}} .mcmeta and GregTech replaces the whole baked
    # model with its own wrapper, which drops the ModelData MI hands down.
    #
    # $RenderType is only written when given. The idle model stays on the vanilla default (solid,
    # every pixel opaque); the lit model MUST declare cutout_mipped, because its emissive layer is
    # 0-alpha outside the bloom footprint and a solid layer would draw those pixels pure black.
    param([string]$BaseId, [string]$SheetId, [string]$GlowId = '', [string]$RenderType = '')
    $nl = "`r`n"
    $tex = New-Object System.Collections.ArrayList
    [void]$tex.Add("    `"all`": `"modern_industrialization:block/$BaseId`"")
    [void]$tex.Add("    `"particle`": `"modern_industrialization:block/$BaseId`"")
    [void]$tex.Add("    `"ctm`": `"modern_industrialization:block/$SheetId`"")
    if ($GlowId -ne '') {
        [void]$tex.Add("    `"emissive`": `"modern_industrialization:block/$GlowId`"")
        [void]$tex.Add("    `"emissive_ctm`": `"modern_industrialization:block/${GlowId}_ctm`"")
    }
    $s  = "{${nl}"
    $s += "  `"parent`": `"minecraft:block/block`",${nl}"
    $s += "  `"loader`": `"smfcore:gt_ctm`",${nl}"
    if ($RenderType -ne '') {
        $s += "  `"render_type`": `"$RenderType`",${nl}"
    }
    $s += "  `"textures`": {${nl}"
    $s += ($tex -join (",${nl}")) + "${nl}"
    $s += "  }${nl}"
    $s += "}${nl}"
    return $s
}

function New-ItemCubeModel {
    # Deliberately NOT the gt_ctm model. A model that declares a `loader` reports an empty
    # element list, and NeoForge bakes item models from the parent's elements, so an item that
    # inherits a custom-geometry model bakes to nothing and disappears from the hand and the
    # inventory. A plain cube_all keeps the vanilla display transforms and samples the same
    # GregTech texture.
    param([string]$Id)
    $nl = "`r`n"
    $s  = "{${nl}"
    $s += "  `"parent`": `"minecraft:block/cube_all`",${nl}"
    $s += "  `"textures`": {${nl}"
    $s += "    `"all`": `"modern_industrialization:block/$Id`"${nl}"
    $s += "  }${nl}"
    $s += "}${nl}"
    return $s
}

function New-ActiveBlockstate {
    # Two variants, because the coil block now declares an `active` property. A single ""
    # variant (what the old athena pipeline wrote) would no longer cover the block.
    param([string]$Id)
    $nl = "`r`n"
    $s  = "{${nl}"
    $s += "  `"variants`": {${nl}"
    $s += "    `"active=false`": { `"model`": `"smfcore:block/coil/$Id`" },${nl}"
    $s += "    `"active=true`": { `"model`": `"smfcore:block/coil/${Id}_lit`" }${nl}"
    $s += "  }${nl}"
    $s += "}${nl}"
    return $s
}

function Write-BloomMcmeta {
    # GregTech picks what its bloom post-process blurs by reading a `gtceu.bloom` flag out of the
    # texture's own `.png.mcmeta` (`TextureMetadataHelper.hasBloom`, which resolves a sprite to
    # `textures/<path>.png` and asks the resource manager for that `.png.mcmeta`). A resource pack
    # therefore only has to declare this section to hand GregTech an arbitrary texture -- vanilla
    # ignores the unknown section, because `ResourceMetadata.fromJsonStream` only ever asks a
    # registered serialiser for its own section name and silently drops the rest.
    #
    # `bloom` alone, deliberately NOT `connection_texture`: declaring a connection texture would
    # make GregTech slice the quad into CTM quadrants, and there is no 32x32 sheet to slice a 16x16
    # bloom from. Without it `CTM_SPRITE_CACHE` has no entry for the sprite, so `CTMMeshBuilder`
    # hands our quads back untouched even though the model itself gets wrapped (the wrap is decided
    # by "does any scraped texture carry GT metadata", and `bloom` alone is enough for that).
    param([string]$PngPath)
    $json  = "{`r`n"
    $json += "  `"gtceu`": {`r`n"
    $json += "    `"bloom`": true`r`n"
    $json += "  }`r`n"
    $json += "}`r`n"
    $out = "$PngPath.mcmeta"
    [System.IO.File]::WriteAllText($out, $json, $utf8)
    return $out
}

function Read-BloomSection {
    # Reads back the `gtceu` section of a texture's mcmeta. Returns $null when there is no mcmeta at
    # all or it carries no `gtceu` section; `Bloom` is the tri-state flag, `Connection` the
    # connection texture (empty when absent, which is the state this script insists on).
    param([string]$PngPath)
    $p = "$PngPath.mcmeta"
    if (-not (Test-Path -LiteralPath $p)) { return $null }
    $obj = ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8))
    $names = @($obj.PSObject.Properties | ForEach-Object { $_.Name })
    if ($names -notcontains 'gtceu') { return $null }
    $g = $obj.gtceu
    $gNames = @($g.PSObject.Properties | ForEach-Object { $_.Name })
    $bloom = $false
    if ($gNames -contains 'bloom') { $bloom = [bool]$g.bloom }
    $conn = ''
    if ($gNames -contains 'connection_texture') { $conn = [string]$g.connection_texture }
    return @{ Bloom = $bloom; Connection = $conn }
}

function Get-BloomProfile {
    # Reports what a bloom sheet marks, so the log can show the graded alpha survived the copy.
    # `Covered` counts pixels at any alpha, `Histogram` the per-alpha counts. GregTech's cupronickel
    # bloom is a255=81 / a192=38 / a128=49 / a0=88, and those intermediate steps ARE the halo weight
    # in the bloom target (its blend is add/srcalpha). Flattening them to 255 -- which the previous
    # build did -- leaves the winding bright but makes the halo weigh as much as the core.
    param([string]$Path)
    $img = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)
    $hist = @{}
    $covered = 0
    $lum = 0.0
    for ($y = 0; $y -lt $img.Height; $y++) {
        for ($x = 0; $x -lt $img.Width; $x++) {
            $p = $img.GetPixel($x, $y)
            if ($p.A -eq 0) { continue }
            $covered++
            $lum += 0.299 * $p.R + 0.587 * $p.G + 0.114 * $p.B
            if ($hist.ContainsKey($p.A)) { $hist[$p.A] = $hist[$p.A] + 1 } else { $hist[$p.A] = 1 }
        }
    }
    $img.Dispose()
    $parts = @()
    foreach ($k in ($hist.Keys | Sort-Object)) { $parts += "a$k=$($hist[$k])" }
    $avg = if ($covered -gt 0) { [int][math]::Round($lum / $covered) } else { 0 }
    return @{ Covered = $covered; Lum = $avg; Histogram = ($parts -join ' ') }
}

function Composite-Over {
    # out = bloom over base, straight alpha. Base is opaque so the result stays opaque.
    param([string]$BasePath, [string]$BloomPath, [string]$OutPath)
    $imgBase  = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $BasePath).Path)
    $imgBloom = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $BloomPath).Path)
    if ($imgBase.Width -ne $imgBloom.Width -or $imgBase.Height -ne $imgBloom.Height) {
        $w = $imgBase.Width; $h = $imgBase.Height
        $imgBase.Dispose(); $imgBloom.Dispose()
        throw "bloom is $($imgBloom.Width)x$($imgBloom.Height) but base is $($w)x$($h)"
    }
    $w = $imgBase.Width
    $h = $imgBase.Height
    $imgOut = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $changed = 0
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $pb = $imgBase.GetPixel($x, $y)
            $pl = $imgBloom.GetPixel($x, $y)
            $a  = $pl.A / 255.0
            if ($a -le 0.0) { $imgOut.SetPixel($x, $y, $pb); continue }
            $r = [int][math]::Round($pl.R * $a + $pb.R * (1.0 - $a))
            $g = [int][math]::Round($pl.G * $a + $pb.G * (1.0 - $a))
            $b = [int][math]::Round($pl.B * $a + $pb.B * (1.0 - $a))
            if ([math]::Abs($r - $pb.R) + [math]::Abs($g - $pb.G) + [math]::Abs($b - $pb.B) -ge 3) { $changed++ }
            $imgOut.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $r, $g, $b))
        }
    }
    $imgBase.Dispose()
    $imgBloom.Dispose()
    $tmp = "$OutPath.new"
    $imgOut.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    $imgOut.Dispose()
    Move-Item -LiteralPath $tmp -Destination $OutPath -Force
    return $changed
}

# --- sanity: the mod must own the blockstate before the pack stops shipping one ---
function Assert-ModBlockstate {
    param([string]$Id)
    $p = Join-Path $ModState "$Id.json"
    if (-not (Test-Path -LiteralPath $p)) {
        throw "the mod does not ship a blockstate for '$Id' ($p); run this script only after the CoilBlock property exists"
    }
    $text = Get-Content -LiteralPath $p -Raw
    foreach ($needle in @('active=false', 'active=true', "smfcore:block/coil/$Id", "smfcore:block/coil/${Id}_lit")) {
        if ($text -notmatch [regex]::Escape($needle)) { throw "mod blockstate for '$Id' is missing '$needle'" }
    }
}

$targets = @()
if ($Name -ne '') {
    if (-not $Table.Contains($Name)) { throw "unknown coil '$Name'; known: $($Table.Keys -join ', ')" }
    $targets = @($Name)
} else {
    $targets = @($Table.Keys)
}

$utf8 = New-Object System.Text.UTF8Encoding($false)
$errors = New-Object System.Collections.ArrayList

foreach ($id in $targets) {
    $spec = $Table[$id]
    $gtBase  = Join-Path $GtRoot ("textures/$($spec.GtBase).png")
    $gtSheet = Join-Path $GtRoot ("textures/$($spec.GtBase)_ctm.png")
    $gtBloom = Join-Path $GtRoot ("textures/$($spec.GtBase)_bloom.png")
    $gtBloomCtm = Join-Path $GtRoot ("textures/$($spec.GtBase)_bloom_ctm.png")
    Assert-File $gtBase     'GregTech coil texture'
    Assert-File $gtSheet    'GregTech coil CTM sheet'
    Assert-File $gtBloom    'GregTech coil bloom'
    Assert-File $gtBloomCtm 'GregTech coil bloom sheet'

    $hBase  = (Get-FileHash -LiteralPath $gtBase     -Algorithm MD5).Hash
    $hSheet = (Get-FileHash -LiteralPath $gtSheet    -Algorithm MD5).Hash
    $hBloom = (Get-FileHash -LiteralPath $gtBloom    -Algorithm MD5).Hash
    $hBloomC= (Get-FileHash -LiteralPath $gtBloomCtm -Algorithm MD5).Hash
    if ($hBase   -ne $spec.BaseMd5)     { throw "base changed for '$id': $hBase" }
    if ($hSheet  -ne $spec.SheetMd5)    { throw "sheet changed for '$id': $hSheet" }
    if ($hBloom  -ne $spec.BloomMd5)    { throw "bloom changed for '$id': $hBloom" }
    if ($hBloomC -ne $spec.BloomCtmMd5) { throw "bloom sheet changed for '$id': $hBloomC" }

    $texDir   = Join-Path $MiAssets 'textures/block'
    $bsPath   = Join-Path $MiAssets "blockstates/$id.json"
    $oldModel = Join-Path $MiAssets "models/block/$id.json"
    $ctmDir   = Join-Path $MiAssets "textures/block/casings/$id"
    $mdlDir   = Join-Path $SmfAssets 'models/block/coil'
    $basePng  = Join-Path $texDir "$id.png"
    $sheetPng = Join-Path $texDir "${id}_ctm.png"
    $bloomPng = Join-Path $texDir "${id}_bloom.png"
    $bloomCtmPng = Join-Path $texDir "${id}_bloom_ctm.png"
    $litPng   = Join-Path $texDir "${id}_lit.png"
    $litCtmPng= Join-Path $texDir "${id}_lit_ctm.png"
    $bloomMeta    = "$bloomPng.mcmeta"
    $bloomCtmMeta = "$bloomCtmPng.mcmeta"
    # Superseded products from the previous build, removed below. They were a hand-made copy of the
    # bloom with flattened alpha; GregTech's own file is both more faithful and, once it carries the
    # mcmeta flag, a real bloom source.
    $staleGlow    = Join-Path $texDir "${id}_glow.png"
    $staleGlowCtm = Join-Path $texDir "${id}_glow_ctm.png"
    $mdlPath  = Join-Path $mdlDir "$id.json"
    $litMdlPath = Join-Path $mdlDir "${id}_lit.json"
    $itemDir    = Join-Path $MiAssets 'models/item'
    $itemModelPath = Join-Path $itemDir "$id.json"

    Write-Host ""
    Write-Host "== $id"
    Write-Host "   GT base : $($spec.GtBase).png"
    Write-Host "   GT bloom: $($spec.GtBase)_bloom.png"

    if ($WhatIf) {
        Write-Host "   [whatif] would write models $mdlPath, $litMdlPath and the item model $itemModelPath"
        Write-Host "   [whatif] would copy base/sheet/bloom sheets into $texDir"
        Write-Host "   [whatif] would composite lit variants ${id}_lit.png / ${id}_lit_ctm.png"
        Write-Host "   [whatif] would wire ${id}_bloom.png / ${id}_bloom_ctm.png as the emissive layer"
        Write-Host "   [whatif] would write $bloomMeta and $bloomCtmMeta with {`"gtceu`":{`"bloom`":true}}"
        Write-Host "   [whatif] would delete the superseded ${id}_glow.png / ${id}_glow_ctm.png"
        Write-Host "   [whatif] would rewrite pack blockstate $bsPath and delete the athena leftovers"
        if (Test-Path -LiteralPath $ctmDir) { Write-Host "   [whatif] would remove athena tiles in $ctmDir" }
        continue
    }

    Assert-ModBlockstate $id

    # Read the bloom profile before anything is written: `Covered` is the footprint the emissive layer
    # has to keep, and `Histogram` proves the graded alphas survived the copy -- those are the halo
    # weights in GregTech's bloom target, so flattening them is a real (if subtle) defect.
    $bloomProfile    = Get-BloomProfile $gtBloom
    $bloomCtmProfile = Get-BloomProfile $gtBloomCtm

    foreach ($p in @($bsPath, $oldModel, $itemModelPath, $basePng, $sheetPng, $bloomPng, $bloomCtmPng, $litPng, $litCtmPng, $bloomMeta, $bloomCtmMeta, $staleGlow, $staleGlowCtm, $mdlPath, $litMdlPath)) {
        $rel = $p.Substring($PackRoot.Length).TrimStart('\', '/') -replace '\\', '/'
        Backup-File $p $rel
    }
    foreach ($d in @($texDir, $mdlDir, $itemDir)) {
        if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
    }

    Copy-Item -LiteralPath $gtBase  -Destination $basePng  -Force
    Copy-Item -LiteralPath $gtSheet -Destination $sheetPng -Force
    Copy-Item -LiteralPath $gtBloom -Destination $bloomPng -Force
    Copy-Item -LiteralPath $gtBloomCtm -Destination $bloomCtmPng -Force

    $litChanged    = Composite-Over $basePng  $bloomPng    $litPng
    $litCtmChanged = Composite-Over $sheetPng $bloomCtmPng $litCtmPng

    # Hand GregTech's bloom post-process these two sheets. This is the whole halo: the quads carrying
    # these sprites get copied into the bloom render target, blurred by `bloom_unreal.json` and added
    # back over the frame by `unreal_composite.fsh`. Nothing about it can be baked into a PNG -- the
    # blur radius and the add are post-process, and the only lever a resource pack has is the flag.
    $bloomMetaWritten    = Write-BloomMcmeta $bloomPng
    $bloomCtmMetaWritten = Write-BloomMcmeta $bloomCtmPng

    # The blockstate is the one thing that MUST be right in both layers: the pack copy wins over
    # every mod, so it is what the game actually loads; the mod copy keeps coils working without
    # the pack. Both are generated from this one function.
    [System.IO.File]::WriteAllText($bsPath, (New-ActiveBlockstate $id), $utf8)
    [System.IO.File]::WriteAllText($mdlPath,    (New-CtmModel $id "${id}_ctm"),        $utf8)
    [System.IO.File]::WriteAllText($litMdlPath, (New-CtmModel "${id}_lit" "${id}_lit_ctm" "${id}_bloom" 'minecraft:cutout_mipped'), $utf8)

    # The held item must NOT go through the custom-geometry model. NeoForge bakes an item model
    # by taking BlockModel#getElements() of the parent, and a model that declares a `loader`
    # returns an EMPTY element list (BlockModel.java: `if (customData.hasCustomGeometry()) return
    # Collections.emptyList();`), so the item would render as nothing. A plain cube_all item model
    # samples the same GregTech texture and keeps the vanilla display transforms.
    [System.IO.File]::WriteAllText($itemModelPath, (New-ItemCubeModel $id), $utf8)

    # Nothing references MI's cube_column textures any more (the pack model above wins), so the
    # athena slices and the _top/_side/_bottom trio are dead weight.
    $deadFiles = @()
    if (Test-Path -LiteralPath $ctmDir) {
        $deadFiles += @(Get-ChildItem -LiteralPath $ctmDir -Recurse -File)
    }
    foreach ($dead in @("$id`_top.png", "$id`_side.png", "$id`_bottom.png")) {
        $p = Join-Path $texDir $dead
        if (Test-Path -LiteralPath $p) { $deadFiles += @(Get-Item -LiteralPath $p) }
    }
    foreach ($f in $deadFiles) {
        $rel = $f.FullName.Substring($PackRoot.Length).TrimStart('\', '/') -replace '\\', '/'
        Backup-File $f.FullName $rel
        Remove-Item -LiteralPath $f.FullName -Force
    }
    if (Test-Path -LiteralPath $ctmDir) { Remove-Item -LiteralPath $ctmDir -Recurse -Force }

    # The previous build shipped a hand-made `<id>_glow` pair next to these. Their alpha was flattened
    # to 0/255, which threw away the halo weighting, and they are now unreferenced, so they go.
    foreach ($stale in @($staleGlow, $staleGlowCtm)) {
        if (Test-Path -LiteralPath $stale) { Remove-Item -LiteralPath $stale -Force }
    }

    # --- verification ---
    $bsText = Get-Content -LiteralPath $bsPath -Raw
    foreach ($needle in @('active=false', 'active=true', "smfcore:block/coil/$id", "smfcore:block/coil/${id}_lit")) {
        if ($bsText -notmatch [regex]::Escape($needle)) { [void]$errors.Add("$id : blockstate is missing '$needle'") }
    }
    if ($bsText -match 'athena') { [void]$errors.Add("$id : blockstate still mentions athena") }
    if ($bsText -match 'modern_industrialization:block/') { [void]$errors.Add("$id : blockstate still points at an MI-namespace model") }
    foreach ($pair in @(@($mdlPath, "$id"), @($litMdlPath, "${id}_lit"))) {
        $text = Get-Content -LiteralPath $pair[0] -Raw
        if ($text -notmatch '"smfcore:gt_ctm"') { [void]$errors.Add("$id : $($pair[1]) is not using the smfcore:gt_ctm loader") }
        if ($text -match 'gtceu:') { [void]$errors.Add("$id : $($pair[1]) samples a gtceu: texture; GregTech would replace the model and MI would lose its front direction") }
        if ($text -notmatch '"parent"') { [void]$errors.Add("$id : $($pair[1]) has no parent, so the hand/GUI transforms are lost") }
    }
    # The item model must be a plain cube, NOT the custom-geometry model: a loader model reports
    # an empty element list, and item baking follows the parent's elements, so inheriting the CTM
    # model would make the held item vanish.
    $itemText = Get-Content -LiteralPath $itemModelPath -Raw
    if ($itemText -match 'smfcore:gt_ctm') { [void]$errors.Add("$id : models/item/$id.json routes the item through smfcore:gt_ctm, which bakes to no quads at all") }
    if ($itemText -notmatch [regex]::Escape('minecraft:block/cube_all')) { [void]$errors.Add("$id : models/item/$id.json is not a plain cube_all") }
    if ($itemText -notmatch [regex]::Escape("modern_industrialization:block/$id")) { [void]$errors.Add("$id : models/item/$id.json does not sample modern_industrialization:block/$id") }
    if ($itemText -match 'gtceu:') { [void]$errors.Add("$id : models/item/$id.json samples a gtceu: texture") }
    if ((Get-FileHash -LiteralPath $litPng -Algorithm MD5).Hash -eq $spec.BaseMd5) {
        [void]$errors.Add("$id : the lit texture is identical to the base, the bloom was not composited") }
    if ($litChanged -lt 8)  { [void]$errors.Add("$id : only $litChanged pixel(s) changed when compositing the bloom") }
    if ($litCtmChanged -lt 8) { [void]$errors.Add("$id : only $litCtmChanged pixel(s) changed when compositing the bloom sheet") }

    # The halo is not in any PNG this script writes: it is GregTech's bloom post-process, and the only
    # lever a pack has over it is the `gtceu.bloom` flag. So verify the flag, and verify that the copy
    # kept the bloom's graded alpha -- flattening it would still look lit, but the halo would weigh the
    # same as the core and the whole thing would read as a flat glow instead of a bloom.
    foreach ($pair in @(@($bloomPng, $gtBloom, $bloomMeta, $bloomProfile), @($bloomCtmPng, $gtBloomCtm, $bloomCtmMeta, $bloomCtmProfile))) {
        $pngPath = $pair[0]; $gtPath = $pair[1]; $metaPath = $pair[2]; $profile = $pair[3]
        if (-not (Test-Path -LiteralPath $metaPath)) {
            [void]$errors.Add("$id : $(Split-Path -Leaf $metaPath) was not written; GregTech would not bloom it")
            continue
        }
        # Byte identity with GregTech's own file is the whole point: the main pass writes this RGB
        # straight to the framebuffer, so any re-encode is a colour change waiting to happen.
        if ((Get-FileHash -LiteralPath $pngPath -Algorithm MD5).Hash -ne (Get-FileHash -LiteralPath $gtPath -Algorithm MD5).Hash) {
            [void]$errors.Add("$id : $(Split-Path -Leaf $pngPath) is not byte-identical to GregTech's $(Split-Path -Leaf $gtPath)")
        }
        $sect = Read-BloomSection $pngPath
        if ($null -eq $sect) {
            [void]$errors.Add("$id : $(Split-Path -Leaf $metaPath) has no gtceu section")
        } else {
            if (-not $sect.Bloom) { [void]$errors.Add("$id : $(Split-Path -Leaf $metaPath) does not set gtceu.bloom=true") }
            if ($sect.Connection -ne '') {
                [void]$errors.Add("$id : $(Split-Path -Leaf $metaPath) declares connection_texture '$($sect.Connection)'; GregTech would then slice this sheet into CTM quadrants and there is no matching 32x32 table")
            }
        }
        $nowProfile = Get-BloomProfile $pngPath
        if ($nowProfile.Covered -ne $profile.Covered) {
            [void]$errors.Add("$id : $(Split-Path -Leaf $pngPath) covers $($nowProfile.Covered) px but GregTech's bloom covers $($profile.Covered)")
        }
        if ($nowProfile.Histogram -ne $profile.Histogram) {
            [void]$errors.Add("$id : $(Split-Path -Leaf $pngPath) alpha histogram [$($nowProfile.Histogram)] differs from GregTech's [$($profile.Histogram)]; the graded halo weights must survive verbatim")
        }
    }

    $litText = Get-Content -LiteralPath $litMdlPath -Raw
    if ($litText -notmatch [regex]::Escape('minecraft:cutout_mipped')) {
        [void]$errors.Add("$id : the lit model has no render_type, so its 0-alpha emissive pixels would render black") }
    if ($litText -notmatch [regex]::Escape("`"emissive`"") -or $litText -notmatch [regex]::Escape("`"emissive_ctm`"")) {
        [void]$errors.Add("$id : the lit model does not declare the emissive texture pair") }
    if ($litText -notmatch [regex]::Escape("modern_industrialization:block/${id}_bloom`"")) {
        [void]$errors.Add("$id : the lit model's emissive texture is not GregTech's own ${id}_bloom sheet") }
    $idleText = Get-Content -LiteralPath $mdlPath -Raw
    if ($idleText -match [regex]::Escape("`"emissive`"")) {
        [void]$errors.Add("$id : the idle model declares an emissive layer; an idle coil must not glow") }
    if ($idleText -match [regex]::Escape('render_type')) {
        [void]$errors.Add("$id : the idle model declares a render_type; it was fully opaque and must stay on the default layer") }
    foreach ($stale in @($staleGlow, $staleGlowCtm)) {
        if (Test-Path -LiteralPath $stale) { [void]$errors.Add("$id : $(Split-Path -Leaf $stale) is still in the pack; it was superseded by the bloom sheet itself") }
    }

    Write-Host "   model      : $((Get-Item -LiteralPath $mdlPath).Length) B  + lit $((Get-Item -LiteralPath $litMdlPath).Length) B  + item $((Get-Item -LiteralPath $itemModelPath).Length) B"
    Write-Host "   textures   : base $((Get-Item -LiteralPath $basePng).Length) B / sheet $((Get-Item -LiteralPath $sheetPng).Length) B"
    Write-Host "   bloom      : $((Get-Item -LiteralPath $bloomPng).Length) B [$($bloomProfile.Histogram)] / sheet $((Get-Item -LiteralPath $bloomCtmPng).Length) B [$($bloomCtmProfile.Histogram)]"
    Write-Host "   bloom meta : $((Get-Item -LiteralPath $bloomMeta).Length) B + $((Get-Item -LiteralPath $bloomCtmMeta).Length) B, gtceu.bloom=true, no connection_texture"
    Write-Host "   lit        : $((Get-Item -LiteralPath $litPng).Length) B ($litChanged px) / sheet $((Get-Item -LiteralPath $litCtmPng).Length) B ($litCtmChanged px)"
    Write-Host "   emissive   : ${id}_bloom.png + ${id}_bloom_ctm.png, wired into the lit model"
    Write-Host "   removed    : $($deadFiles.Count) athena file(s) + stale glow pair"
}

Write-Host ""
if ($WhatIf) { Write-Host 'WHATIF DONE (nothing written)'; exit 0 }

if ($errors.Count -gt 0) {
    foreach ($e in $errors) { Write-Host "x $e" }
    Write-Host 'GT CTM COIL FAILED'
    exit 1
}
Write-Host "GT CTM COIL DONE: $($targets.Count) coil(s) now read GregTech's sheets, with bloom baked into the lit state"
exit 0
