#Requires -Version 5.1
<#
    Ports GregTech's storage-block look onto Modern Industrialization's `*_block` blocks that carry a
    `#c:storage_blocks` (or `#c:storage_blocks/<material>`) tag.

    How GregTech draws a storage block (verified against GregTech-Modern 1.21 sources):

        api/data/tag/TagPrefix.java  block = new TagPrefix(GTCEu.id("block"))
            .idPattern("%s_block")                      -> gtceu:steel_block
            .defaultTagPath("storage_blocks/%s")
            .generationCondition(INGOT || GEM || FORCE_GENERATE_BLOCK)

        assets/gtceu/models/block/material_sets/dull/block.json
            {
              "parent": "block/block",
              "loader": "neoforge:composite",
              "children": {
                "base":      { "parent": "gtceu:block/cube/tinted/all_0", "render_type": "solid",
                               "textures": { "all": "gtceu:block/material_sets/dull/block" } },
                "secondary": { "parent": "gtceu:block/cube/tinted/all",   "render_type": "translucent",
                               "textures": { "all": "gtceu:block/material_sets/dull/block_secondary" } }
              },
              "item_render_order": [ "base", "secondary" ]
            }

        cube/tinted/all_0 -> one cube, every face tintindex 0   (primary colour)
        cube/tinted/all   -> cube/tinted/default, tintindex 1   (secondary colour)

    So a GregTech storage block is: a grey mask tinted with the material's primary colour, plus a second
    grey mask (with its own alpha) tinted with the secondary colour and drawn translucently on top.
    Vanilla's tintindex multiplies texture RGB by tint RGB/255 and keeps the texture alpha, so both
    masks only ever carry grey + alpha.

    MI's `*_block` models are a plain `cube_all` on one 16x16 texture, so the two layers are baked into
    a single opaque image here. Nothing else changes: no model, no blockstate, no Java.

    Only ids that match GregTech character for character (bar the `_block` suffix) AND whose GT
    material actually generates a block (INGOT/GEM/FORCE_GENERATE_BLOCK) are ported; `raw_*_block` is
    left to tools\port-raw-blocks.ps1. Everything else keeps MI art.

    Usage:
        tools\port-storage-blocks.ps1 -Discover                  # list every MI storage block with a GT twin
        tools\port-storage-blocks.ps1                            # port the review batch ($Pending)
        tools\port-storage-blocks.ps1 -Name steel_block          # port just this one
        tools\port-storage-blocks.ps1 -WhatIf                    # report, write nothing
        tools\port-storage-blocks.ps1 -All                       # port every discovered block
#>
[CmdletBinding()]
param(
    [string[]] $Name,
    [switch] $WhatIf,
    [switch] $Discover,
    [switch] $All,
    [switch] $Strict
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

$RepoRoot = Split-Path -Parent $PSScriptRoot
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$PackTex  = Join-Path $PackRoot 'assets/modern_industrialization/textures/block'

$MiModelDir    = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/generated/resources/assets/modern_industrialization/models/block'
$MiTagDir      = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/generated/resources/data/c/tags/block/storage_blocks'
$GtMaterialDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials'
$GtModelRoot   = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/models/block/material_sets'
$GtTexRoot     = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/material_sets'
$BackupRoot    = Join-Path $env:TEMP 'storage-blocks-before/pack/modern_industrialization/textures/block'

# The review batch. -All is what actually fills the pack.
$Pending = @(
    'steel_block'
    'lead_block'
    'tin_block'
)

# Shared with the other two porters: US/UK spelling aliases and GregTech's 24-bit colour masking.
# -Strict (below) makes the alias table inert, so only character-for-character ids are accepted.
. (Join-Path $PSScriptRoot 'material-alias.ps1')

# ---------------------------------------------------------------- material data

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

            # TagPrefix.block is guarded by INGOT || GEM || FORCE_GENERATE_BLOCK, so a dust-only
            # material (bauxite, salt, sulfur, sodium) never gets a storage block in GregTech.
            $hasBlock = ($body -match '\.ingot\(|PropertyKey\.INGOT') -or
                        ($body -match '\.gem\(|PropertyKey\.GEM') -or
                        ($body -match 'FORCE_GENERATE_BLOCK')

            $table[$id] = @{
                Id        = $id
                Primary   = $primary
                Secondary = $secondary
                IconSet   = $iconSet
                HasBlock  = [bool] $hasBlock
                Source    = $file.Name
            }
        }
    }
    return $table
}

function Get-TaggedStorageBlocks {
    # Every block MI puts in c:storage_blocks/<material>, minus the raw ore blocks handled elsewhere.
    if (-not (Test-Path -LiteralPath $MiTagDir)) { throw "missing tag directory: $MiTagDir" }
    $ids = @()
    foreach ($file in Get-ChildItem $MiTagDir -File -Filter '*.json') {
        $json = [System.IO.File]::ReadAllText($file.FullName)
        foreach ($m in [regex]::Matches($json, '"modern_industrialization:([a-z0-9_]+_block)"')) {
            $id = $m.Groups[1].Value
            if ($id -like 'raw_*') { continue }
            if ($ids -notcontains $id) { $ids += $id }
        }
    }
    return ($ids | Sort-Object)
}

function Resolve-BlockTemplate {
    # Returns the two mask texture names of material_sets/<set>/block.json plus the set that owns each.
    # The file is a neoforge:composite with children.base and children.secondary, so the two "all"
    # entries appear in that order; a set without a secondary mask yields only one.
    param([string] $IconSet)

    # A set without its own block.json inherits its parent's art (MaterialIconSet.java:13-36), so
    # `diamond` renders through `shiny` and `emerald` through `diamond`. `metallic` has no block
    # model anywhere in the chain, and that is the one that falls back to dull.
    $set = Resolve-IconSet $IconSet 'block.json' @($GtModelRoot)
    if (-not $set) { $set = 'dull' }
    $json = Join-Path $GtModelRoot "$set/block.json"
    if (-not (Test-Path -LiteralPath $json)) { return @{ Base = $null } }

    $raw = [System.IO.File]::ReadAllText($json)
    $hits = [regex]::Matches($raw, '"all"\s*:\s*"gtceu:block/material_sets/([a-z0-9_]+)/([a-z0-9_]+)"')
    if ($hits.Count -eq 0) { return @{ Base = $null } }

    $baseSet = $hits[0].Groups[1].Value
    $base    = $hits[0].Groups[2].Value
    $secSet  = $null
    $sec     = $null
    if ($hits.Count -ge 2) { $secSet = $hits[1].Groups[1].Value; $sec = $hits[1].Groups[2].Value }
    return @{ Base = $base; BaseSet = $baseSet; Secondary = $sec; SecondarySet = $secSet }
}

# A few icon sets override only the secondary mask, and radioactive's is a 16x256 animation. A
# flattened cube_all cannot show that, so fall back to the base set's static secondary and say so.
function Resolve-SecondaryMask {
    param([hashtable] $Template, [string] $TextureRoot)
    $path = $null
    $note = ''
    if ($Template.Secondary) {
        $candidate = Join-Path $TextureRoot "$($Template.SecondarySet)/$($Template.Secondary).png"
        if (Test-Path -LiteralPath $candidate) {
            $probe = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $candidate).Path)
            try { $flat = $probe.Width -eq 16 -and $probe.Height -eq 16 } finally { $probe.Dispose() }
            if ($flat) { $path = $candidate }
            else { $note = "$($Template.SecondarySet)/$($Template.Secondary).png is animated; using $($Template.BaseSet)/block_secondary.png" }
        }
    }
    if (-not $path -and $Template.BaseSet) {
        $fallback = Join-Path $TextureRoot "$($Template.BaseSet)/block_secondary.png"
        if (Test-Path -LiteralPath $fallback) { $path = $fallback }
    }
    return @{ Path = $path; Note = $note }
}

function Split-StorageBlockId {
    param([string] $Id)
    if ($Id -match '^(.+)_block$') { return $matches[1] }
    return $null
}

# ---------------------------------------------------------------- imaging

function Read-Bitmap {
    param([string] $Path)
    $full = (Resolve-Path -LiteralPath $Path).Path
    return [System.Drawing.Bitmap]::FromFile($full)
}

function Save-Bitmap {
    # GDI+ holds the source file open and the target is usually also a source, so the fresh image
    # lands in %TEMP% first and is moved into place afterwards.
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path)
    $temp = Join-Path $env:TEMP ('storageblock-' + [guid]::NewGuid().ToString('N') + '.png')
    $Bitmap.Save($temp, [System.Drawing.Imaging.ImageFormat]::Png)
    if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Force }
    Move-Item -LiteralPath $temp -Destination $Path
}

function Convert-Tint {
    # vanilla tintindex: colour = texture * tint / 255, alpha untouched
    param($Pixel, [int] $Tint)
    $tr = ($Tint -shr 16) -band 0xFF
    $tg = ($Tint -shr 8) -band 0xFF
    $tb = $Tint -band 0xFF
    return @(
        [int][math]::Round($Pixel.R * $tr / 255.0),
        [int][math]::Round($Pixel.G * $tg / 255.0),
        [int][math]::Round($Pixel.B * $tb / 255.0)
    )
}

function Blend-Over {
    param([int[]] $Under, [int[]] $Over, [double] $Alpha)
    return @(
        [int][math]::Round($Under[0] * (1.0 - $Alpha) + $Over[0] * $Alpha),
        [int][math]::Round($Under[1] * (1.0 - $Alpha) + $Over[1] * $Alpha),
        [int][math]::Round($Under[2] * (1.0 - $Alpha) + $Over[2] * $Alpha)
    )
}

function New-StorageBlockTexture {
    param([string] $BasePath, [string] $SecondaryPath, [int] $Primary, [int] $Secondary)

    if (-not (Test-Path -LiteralPath $BasePath)) { throw "missing source: $BasePath" }
    if ($SecondaryPath -and -not (Test-Path -LiteralPath $SecondaryPath)) { throw "missing source: $SecondaryPath" }

    $bmpBase = Read-Bitmap $BasePath
    $bmpSec = if ($SecondaryPath) { Read-Bitmap $SecondaryPath } else { $null }
    try {
        if ($bmpBase.Width -ne 16 -or $bmpBase.Height -ne 16) {
            throw "$([System.IO.Path]::GetFileName($BasePath)) is $($bmpBase.Width)x$($bmpBase.Height), expected 16x16"
        }
        if ($bmpSec -and ($bmpSec.Width -ne 16 -or $bmpSec.Height -ne 16)) {
            throw ("$([System.IO.Path]::GetFileName($SecondaryPath)) is {0}x{1} -- an animated sheet, which a " -f $bmpSec.Width, $bmpSec.Height) +
                  'cube_all MI model cannot show; refusing to flatten it'
        }

        $bmpOut = [System.Drawing.Bitmap]::new(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $tones = @{}
        $secPixels = 0
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $b = $bmpBase.GetPixel($x, $y)
                $rgb = Convert-Tint $b $Primary

                if ($bmpSec) {
                    $s = $bmpSec.GetPixel($x, $y)
                    if ($s.A -gt 0) {
                        $secPixels++
                        $rgb = Blend-Over $rgb (Convert-Tint $s $Secondary) ($s.A / 255.0)
                    }
                }

                $bmpOut.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $rgb[0], $rgb[1], $rgb[2]))

                $key = '{0},{1},{2}' -f $rgb[0], $rgb[1], $rgb[2]
                if (-not $tones.ContainsKey($key)) { $tones[$key] = 0 }
                $tones[$key]++
            }
        }
        return @{ Bitmap = $bmpOut; Tones = $tones; SecondaryPixels = $secPixels; Base = $bmpBase; Secondary = $bmpSec }
    }
    catch {
        $bmpBase.Dispose()
        if ($bmpSec) { $bmpSec.Dispose() }
        throw
    }
}


function Get-StorageBlockCandidates {
    param($Materials)

    $ids = @()
    foreach ($id in Get-TaggedStorageBlocks) {
        $material = Split-StorageBlockId $id
        if (-not $material) { continue }
        $key = Get-MaterialKey $Materials $material -Strict:$Strict
        if (-not $key) { continue }
        if (-not $Materials[$key].HasBlock) { continue }
        $tpl = Resolve-BlockTemplate $Materials[$key].IconSet
        if (-not $tpl.Base) { continue }
        $ids += $id
    }
    return ($ids | Sort-Object)
}

# ---------------------------------------------------------------- main

$materials = Get-MaterialTable $GtMaterialDir
Write-Host ("materials parsed : {0} (primary/secondary colour + icon set + ingot/gem)" -f $materials.Count)

$tagged = Get-TaggedStorageBlocks
Write-Host ("tagged *_block   : {0} (c:storage_blocks/*, raw blocks excluded)" -f $tagged.Count)

if ($Discover) {
    $candidates = Get-StorageBlockCandidates $materials
    Write-Host ''
    Write-Host ("discovered {0} storage block(s) with an exact GregTech counterpart:" -f $candidates.Count)
    foreach ($id in $candidates) {
        $material = Split-StorageBlockId $id
        $key = Get-MaterialKey $materials $material -Strict:$Strict
        $mat = $materials[$key]
        $tpl = Resolve-BlockTemplate $mat.IconSet
        $mark = if ($Pending -contains $id) { '*' } else { ' ' }
        Write-Host ("  {0} {1,-26} {2,-16} {3,-10} {4} / {5}   masks {6}+{7}" -f `
            $mark, $id, $key, $mat.IconSet, $mat.Primary, $mat.Secondary, $tpl.BaseSet, $tpl.SecondarySet)
    }

    $kept = @()
    foreach ($id in $tagged) {
        if ($candidates -notcontains $id) { $kept += $id }
    }
    Write-Host ''
    Write-Host ("kept on MI art ({0}):" -f $kept.Count)
    foreach ($id in $kept) {
        $material = Split-StorageBlockId $id
        $key = Get-MaterialKey $materials $material -Strict:$Strict
        if (-not $key) {
            Write-Host ("   {0,-26} no GregTech material named '{1}'" -f $id, $material)
        }
        elseif (-not $materials[$key].HasBlock) {
            Write-Host ("   {0,-26} GregTech material '{1}' has no ingot/gem flag, so it has no block" -f $id, $material)
        }
        else {
            Write-Host ("   {0,-26} no block template for icon set '{1}'" -f $id, $materials[$key].IconSet)
        }
    }
    Write-Host '(* = in the review batch; pass -All to port every candidate)'
    return
}

# The outer @() matters: an if/else assigned to a variable is unrolled, so a one-element list would
# come back as a bare string and .Count would blow up under Set-StrictMode.
$targets = @(if ($PSBoundParameters.ContainsKey('Name') -and @($Name).Count -gt 0) { @($Name) }
             elseif ($All) { @(Get-StorageBlockCandidates $materials) }
             else { @($Pending) })

if ($targets.Count -eq 0) { throw 'nothing to do: no target ids' }

$written = 0
$failures = 0
foreach ($id in $targets) {
    $material = Split-StorageBlockId $id
    if (-not $material) { Write-Host "== $id : not a *_block id, skipping"; continue }
    $key = Get-MaterialKey $materials $material -Strict:$Strict
    $mat = if ($key) { $materials[$key] } else { $null }
    if (-not $mat) { Write-Host "== $id : material '$material' not found in GT sources, skipping"; continue }
    if (-not $mat.HasBlock) { Write-Host "== $id : '$material' has no ingot/gem flag in GT, skipping"; continue }
    if (-not $mat.Primary) { Write-Host "== $id : material has no .color(), skipping"; continue }

    $tpl = Resolve-BlockTemplate $mat.IconSet
    if (-not $tpl.Base) { Write-Host "== $id : no block template for '$($mat.IconSet)', skipping"; continue }

    $basePath = Join-Path $GtTexRoot "$($tpl.BaseSet)/$($tpl.Base).png"
    $secMask = Resolve-SecondaryMask $tpl $GtTexRoot
    $secPath = $secMask.Path
    if ($secMask.Note) { Write-Host ("   note       : {0}" -f $secMask.Note) }

    $prim = [Convert]::ToInt32($mat.Primary, 16)
    $sec = if ($mat.Secondary) { [Convert]::ToInt32($mat.Secondary, 16) } else { $prim }

    Write-Host ''
    Write-Host "== $id"
    Write-Host ("   material   : {0} ({1})  icon set {2}" -f $key, $mat.Source, $mat.IconSet)
    Write-Host ("   tint       : primary #{0}  secondary #{1}" -f $mat.Primary, $(if ($mat.Secondary) { $mat.Secondary } else { $mat.Primary }))
    Write-Host ("   base       : {0}  ({1})" -f $tpl.Base, $tpl.BaseSet)
    Write-Host ("   secondary  : {0}  ({1})" -f $(if ($tpl.Secondary) { $tpl.Secondary } else { '<none>' }), $tpl.SecondarySet)

    $result = New-StorageBlockTexture -BasePath $basePath -SecondaryPath $secPath -Primary $prim -Secondary $sec

    $toneList = @()
    foreach ($k in $result.Tones.Keys) { $toneList += [pscustomobject]@{ Key = $k; Count = $result.Tones[$k] } }
    $toneList = $toneList | Sort-Object -Property Count -Descending

    Write-Host ("   tones      : {0} ({1} px carry the secondary layer)" -f $result.Tones.Count, $result.SecondaryPixels)
    # A tinted grey mask plus its translucent second layer lands on many distinct RGB triples, so the
    # dump is capped: the heaviest rows are what tells you the colour is right.
    $shown = 0
    foreach ($t in $toneList) {
        if ($shown -ge 12) { Write-Host ("                ... {0} more tone(s)" -f ($result.Tones.Count - $shown)); break }
        Write-Host ("                {0}  x{1}" -f $t.Key, $t.Count)
        $shown++
    }

    $outPath = Join-Path $PackTex "$id.png"
    if ($WhatIf) {
        Write-Host ("   would write: {0}" -f ($outPath.Substring($PackRoot.Length + 1)))
        $result.Bitmap.Dispose(); $result.Base.Dispose(); if ($result.Secondary) { $result.Secondary.Dispose() }
        continue
    }

    if (-not (Test-Path -LiteralPath $BackupRoot)) { New-Item -ItemType Directory -Path $BackupRoot -Force | Out-Null }
    if (Test-Path -LiteralPath $outPath) {
        $backup = Join-Path $BackupRoot "$id.png"
        if (-not (Test-Path -LiteralPath $backup)) { Copy-Item -LiteralPath $outPath -Destination $backup }
    }

    Save-Bitmap -Bitmap $result.Bitmap -Path $outPath
    $result.Bitmap.Dispose()
    $result.Base.Dispose(); if ($result.Secondary) { $result.Secondary.Dispose() }

    # ---- verification: rebuild from the masks and compare against what actually landed
    $check = New-StorageBlockTexture -BasePath $basePath -SecondaryPath $secPath -Primary $prim -Secondary $sec
    $reread = Read-Bitmap $outPath
    try {
        $mismatch = 0
        $opaque = 0
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $a = $check.Bitmap.GetPixel($x, $y)
                $b = $reread.GetPixel($x, $y)
                if ($a.ToArgb() -ne $b.ToArgb()) { $mismatch++ }
                if ($b.A -eq 255) { $opaque++ }
            }
        }
    }
    finally {
        $reread.Dispose(); $check.Bitmap.Dispose(); $check.Base.Dispose()
        if ($check.Secondary) { $check.Secondary.Dispose() }
    }

    $size = (Get-Item -LiteralPath $outPath).Length
    $md5 = (Get-FileHash -LiteralPath $outPath -Algorithm MD5).Hash
    Write-Host ("   wrote      : {0}  {1} B  {2}" -f ($outPath.Substring($PackRoot.Length + 1)), $size, $md5)
    Write-Host ("   verify     : {0} mismatch(es), {1}/256 px opaque" -f $mismatch, $opaque)

    if ($mismatch -ne 0 -or $opaque -ne 256) { $failures++ } else { $written++ }
}

Write-Host ''
if ($failures -gt 0) {
    Write-Host ("STORAGE BLOCK PORT FAILED: {0} written, {1} with problems" -f $written, $failures)
    exit 1
}
Write-Host ("STORAGE BLOCK PORT DONE: {0} block(s) baked from GregTech's block + block_secondary masks{1}" -f $written, $(if ($WhatIf) { ' (what-if)' } else { '' }))
