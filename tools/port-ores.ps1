#Requires -Version 5.1
<#
    Ports GregTech's ore look onto Modern Industrialization's ore blocks.

    How GregTech draws an ore (verified against GregTech-Modern 1.21 sources):

        api/block/MaterialBlock.java:80-87
            (state, reader, pos, tintIndex) -> block.material.getLayerARGB(tintIndex)
        api/data/chemical/material/Material#getLayerARGB(int)
            layerColor = getMaterialARGB(layerIndex)          -> colors[layer] | 0xFF000000

        client/model/runtimegen/OreBlockModelGenerator.java
            ORE_MODEL_NAME_FORMAT = "block/material_sets/%s/ores/%s/%s"      (iconSet, tagPrefix, iconType)
            every material of one iconSet shares one generated model; only the tint differs

        assets/gtceu/models/block/material_sets/dull/ore.json   (neoforge:composite)
            base_stone   -> the vanilla stone block model               render_type solid
            ore_texture  -> two elements on the same cube:
                              tintindex 0 -> layer0  material_sets/<set>/ore.png
                              tintindex 1 -> layer1  material_sets/<set>/ore_layer2.png
                            render_type translucent

    So the final pixels are: stone, then layer0 tinted with the primary colour (opaque greys ->
    solid ore spots), then layer1 tinted with the secondary colour over it (the soft, low-alpha
    fringe). Vanilla's tintindex multiplies the texture RGB by the tint RGB/255 and keeps the
    texture alpha, so the masks only ever carry grey + alpha -- all colour comes from the material.

    MI's ore models are a plain `cube_all` on a single 16x16 texture, so the same look is produced
    by baking those three layers into one 16x16 image. No model or blockstate change is needed and
    no Java colour provider has to exist, because the tint is already resolved at build time.

    Only ids that match GregTech character for character (bar the `deepslate_` prefix) are ported:
    `*_ore` and `deepslate_*_ore`. Anything else keeps MI's own art.

    Usage:
        tools\port-ores.ps1 -Discover              # list every MI ore with an exact GT counterpart
        tools\port-ores.ps1                        # port the ones in $Pending (review batch)
        tools\port-ores.ps1 -Name bauxite_ore      # port just this one
        tools\port-ores.ps1 -WhatIf                # report, write nothing
        tools\port-ores.ps1 -All                   # port every discovered ore (after approval)
#>
[CmdletBinding()]
param(
    [string[]] $Name,
    [switch] $WhatIf,
    [switch] $Discover,
    [switch] $All
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

$RepoRoot = Split-Path -Parent $PSScriptRoot
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$PackTex  = Join-Path $PackRoot 'assets/modern_industrialization/textures/block'

$MiModelDir = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/generated/resources/assets/modern_industrialization/models/block'
$GtMaterialDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials'
$GtMaskRoot = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/material_sets'
$GtDump    = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$VanillaDir = Join-Path $PSScriptRoot '_vanilla'
$BackupRoot = Join-Path $env:TEMP 'ores-before/pack/modern_industrialization/textures/block'

# Shared with the other two porters: US/UK spelling aliases and GregTech's 24-bit colour masking.
. (Join-Path $PSScriptRoot 'material-alias.ps1')

# Every stone an ore can sit in. GT names the tag prefix after the stone, e.g. `ore_deepslate`
# registers <material>_ore with the deepslate base, and the generated id becomes deepslate_<material>_ore.
$StoneBases = [ordered]@{
    'ore'           = @{ File = 'stone.png';               Model = 'minecraft:block/stone' }
    'ore_deepslate' = @{ File = 'deepslate.png';           Model = 'minecraft:block/deepslate' }
}

# The review batch: only what has been approved so far. `-All` widens this to everything -Discover
# reports, which is the point of the second pass once the look has been checked in game.
$Pending = @(
    'bauxite_ore'
    'deepslate_bauxite_ore'
)

# ---------------------------------------------------------------- material data

function Get-MaterialTable {
    # Pulls id / primary / secondary / icon set straight out of the GT java sources, so a material
    # that changes colour upstream is picked up without touching this script.
    $table = @{}
    $pattern = 'new Material\.Builder\(GTCEu\.id\("([a-z0-9_]+)"\)\)(?<body>[\s\S]*?)\.buildAndRegister\(\)'
    foreach ($file in Get-ChildItem $GtMaterialDir -File -Filter '*.java') {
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

            # Material.Builder defaults to DULL (Material.java:143), so an ore without .iconSet()
            # -- bauxite included -- draws from material_sets/dull.
            $iconSet = Get-MaterialIconSet $body

            # TagPrefix.ore is gated on hasOreProperty, so a material without .ore() never gets an
            # ore block in GregTech -- iridium and titanium are by-products there, for instance.
            $hasOre = $body -match '\.ore\(|OreProperty|PropertyKey\.ORE'

            $table[$id] = @{
                Id        = $id
                Primary   = $primary
                Secondary = $secondary
                IconSet   = $iconSet
                HasOre    = [bool] $hasOre
                Source    = $file.Name
            }
        }
    }
    return $table
}

function Split-OreId {
    # `deepslate_bauxite_ore` -> stone prefix `ore_deepslate`, material `bauxite`
    # `bauxite_ore`           -> stone prefix `ore`,             material `bauxite`
    param([string] $Id)
    if ($Id -match '^(deepslate)_(.+)_ore$') {
        return @{ Stone = 'ore_deepslate'; Material = $matches[2] }
    }
    if ($Id -match '^(.+)_ore$') {
        return @{ Stone = 'ore'; Material = $matches[1] }
    }
    return $null
}

# ---------------------------------------------------------------- imaging

function Read-Bitmap {
    param([string] $Path)
    $full = (Resolve-Path -LiteralPath $Path).Path
    return [System.Drawing.Bitmap]::FromFile($full)
}

function Save-Bitmap {
    # GDI+ keeps the source file open, and every target here is also a source elsewhere, so the
    # new image always lands in %TEMP% first and is moved into place afterwards.
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path)
    $temp = Join-Path $env:TEMP ('ore-' + [guid]::NewGuid().ToString('N') + '.png')
    $Bitmap.Save($temp, [System.Drawing.Imaging.ImageFormat]::Png)
    if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Force }
    Move-Item -LiteralPath $temp -Destination $Path
}

function Convert-Tint {
    # Vanilla tintindex: colour = texture * tint / 255, alpha untouched.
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
    # out = under * (1 - a) + over * a
    param([int[]] $Under, [int[]] $Over, [double] $Alpha)
    return @(
        [int][math]::Round($Under[0] * (1.0 - $Alpha) + $Over[0] * $Alpha),
        [int][math]::Round($Under[1] * (1.0 - $Alpha) + $Over[1] * $Alpha),
        [int][math]::Round($Under[2] * (1.0 - $Alpha) + $Over[2] * $Alpha)
    )
}

function New-OreTexture {
    param([string] $StoneFile, [string] $MaskDir, [int] $Primary, [int] $Secondary)

    $stonePath = Join-Path $VanillaDir $StoneFile
    $mask0Path = Join-Path $MaskDir 'ore.png'
    $mask1Path = Join-Path $MaskDir 'ore_layer2.png'
    foreach ($p in @($stonePath, $mask0Path, $mask1Path)) {
        if (-not (Test-Path -LiteralPath $p)) { throw "missing source: $p" }
    }

    $bmpStone = Read-Bitmap $stonePath
    $bmpMask0 = Read-Bitmap $mask0Path
    $bmpMask1 = Read-Bitmap $mask1Path
    try {
        if ($bmpStone.Width -ne 16 -or $bmpStone.Height -ne 16) { throw "$StoneFile is not 16x16" }
        if ($bmpMask0.Width -ne 16 -or $bmpMask0.Height -ne 16) { throw "ore.png is not 16x16" }
        if ($bmpMask1.Width -ne 16 -or $bmpMask1.Height -ne 16) { throw "ore_layer2.png is not 16x16" }

        $bmpOut = [System.Drawing.Bitmap]::new(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $spotPixels = 0
        $sparkPixels = 0
        $spotTones = @{}
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $s = $bmpStone.GetPixel($x, $y)
                $rgb = @($s.R, $s.G, $s.B)

                $m0 = $bmpMask0.GetPixel($x, $y)
                if ($m0.A -gt 0) {
                    $spotPixels++
                    $rgb = Blend-Over $rgb (Convert-Tint $m0 $Primary) ($m0.A / 255.0)
                    $key = '{0},{1},{2}' -f $rgb[0], $rgb[1], $rgb[2]
                    if (-not $spotTones.ContainsKey($key)) { $spotTones[$key] = 0 }
                    $spotTones[$key]++
                }

                $m1 = $bmpMask1.GetPixel($x, $y)
                if ($m1.A -gt 0) {
                    $sparkPixels++
                    $rgb = Blend-Over $rgb (Convert-Tint $m1 $Secondary) ($m1.A / 255.0)
                }

                $bmpOut.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $rgb[0], $rgb[1], $rgb[2]))
            }
        }
        return @{
            Bitmap   = $bmpOut
            Spot     = $spotPixels
            Sparkle  = $sparkPixels
            Tones    = $spotTones
            Original = @{ Stone = $bmpStone; Mask0 = $bmpMask0; Mask1 = $bmpMask1 }
        }
    }
    finally {
        # sources are disposed by the caller once the verification pass has read them back
    }
}

function Get-OreCandidates {
    param($Materials)
    $ids = @()
    foreach ($file in Get-ChildItem $MiModelDir -File -Filter '*_ore.json') {
        $id = $file.BaseName
        # rule: identical id on both sides (bar the deepslate_ prefix), plus the spelling aliases.
        # GregTech actually draws every ore from material_sets/<icon>/ore.png, so the deciding question
        # is whether it generates the block at all: material present and carrying .ore().
        $split = Split-OreId $id
        if ($null -eq $split) { continue }
        if (-not $StoneBases.Contains($split.Stone)) { continue }
        $key = Get-MaterialKey $Materials $split.Material
        if (-not $key) { continue }
        if (-not $Materials[$key].HasOre) { continue }
        $ids += $id
    }
    return ($ids | Sort-Object)
}

# ---------------------------------------------------------------- main

$materials = Get-MaterialTable
Write-Host ("materials parsed : {0} (primary/secondary colour + icon set)" -f $materials.Count)

if ($Discover) {
    $candidates = Get-OreCandidates $materials
    Write-Host ''
    Write-Host ("discovered {0} ore(s) with an exact GregTech counterpart:" -f $candidates.Count)
    foreach ($id in $candidates) {
        $split = Split-OreId $id
        $mat = $materials[$split.Material]
        $mark = if ($Pending -contains $id) { '*' } else { ' ' }
        Write-Host ("  {0} {1,-30} {2,-12} {3} / {4}" -f $mark, $id, $split.Material, $mat.Primary, $mat.Secondary)
    }
    $skipped = @()
    foreach ($file in Get-ChildItem $MiModelDir -File -Filter '*_ore.json') {
        if ($candidates -notcontains $file.BaseName) { $skipped += $file.BaseName }
    }
    Write-Host ''
    Write-Host ("kept on MI art ({0}): {1}" -f $skipped.Count, ($skipped -join ', '))
    Write-Host '(* = in the review batch; pass -All to port every candidate)'
    return
}

$targets = if ($PSBoundParameters.ContainsKey('Name') -and $Name.Count -gt 0) { $Name }
           elseif ($All) { Get-OreCandidates $materials }
           else { $Pending }

if ($targets.Count -eq 0) { throw 'nothing to do: no target ids' }

$written = 0
$failures = 0
foreach ($id in $targets) {
    $split = Split-OreId $id
    if ($null -eq $split) { Write-Host "== $id : not an ore id, skipping"; continue }
    $stone = $StoneBases[$split.Stone]
    if (-not $stone) { Write-Host "== $id : unsupported stone '$($split.Stone)', skipping"; continue }
    $key = Get-MaterialKey $materials $split.Material
    $mat = if ($key) { $materials[$key] } else { $null }
    if (-not $mat) { Write-Host "== $id : material '$($split.Material)' not found in GT sources, skipping"; continue }
    if (-not $mat.Primary) { Write-Host "== $id : material has no .color(), skipping"; continue }

    $prim = [Convert]::ToInt32($mat.Primary, 16)
    $sec  = if ($mat.Secondary) { [Convert]::ToInt32($mat.Secondary, 16) } else { $prim }
    # Walk the icon-set parent chain: diamond has ore.png of its own, but e.g. shiny does not and
    # has to borrow from metallic's child chain, exactly like the game does when it resolves
    # models/block/material_sets/<set>/ore.json.
    $maskSet = Resolve-IconSet $mat.IconSet 'ore.png' @($GtMaskRoot)
    if (-not $maskSet) { $maskSet = 'dull' }
    $maskDir = Join-Path $GtMaskRoot $maskSet

    Write-Host ''
    Write-Host "== $id"
    Write-Host ("   material   : {0} ({1})  icon set {2}" -f $key, $mat.Source, $mat.IconSet)
    Write-Host ("   tint       : primary #{0}  secondary #{1}" -f $mat.Primary, $mat.Secondary)
    Write-Host ("   stone      : {0}  ({1})" -f $stone.Model, $stone.File)

    $result = New-OreTexture -StoneFile $stone.File -MaskDir $maskDir -Primary $prim -Secondary $sec
    $outPath = Join-Path $PackTex "$id.png"

    # Sort-Object with a scriptblock silently fails on PowerShell 5.1, so the count travels with
    # the tone as a real property instead of being pulled out of a nested array.
    $toneList = @()
    foreach ($k in $result.Tones.Keys) {
        $toneList += [pscustomobject]@{ Key = $k; Count = $result.Tones[$k] }
    }
    $toneList = $toneList | Sort-Object -Property Count -Descending

    Write-Host ("   ore spots  : {0} px, {1} tone(s)" -f $result.Spot, $result.Tones.Count)
    foreach ($t in $toneList) { Write-Host ("                {0}  x{1}" -f $t.Key, $t.Count) }
    Write-Host ("   sparkle    : {0} px (secondary tint, keeps its own alpha)" -f $result.Sparkle)

    if ($WhatIf) {
        Write-Host ("   would write: {0}" -f ($outPath.Substring($PackRoot.Length + 1)))
        $result.Bitmap.Dispose()
        $result.Original.Stone.Dispose(); $result.Original.Mask0.Dispose(); $result.Original.Mask1.Dispose()
        continue
    }

    if (-not (Test-Path -LiteralPath $BackupRoot)) { New-Item -ItemType Directory -Path $BackupRoot -Force | Out-Null }
    if (Test-Path -LiteralPath $outPath) {
        $backup = Join-Path $BackupRoot "$id.png"
        if (-not (Test-Path -LiteralPath $backup)) { Copy-Item -LiteralPath $outPath -Destination $backup }
    }

    Save-Bitmap -Bitmap $result.Bitmap -Path $outPath
    $result.Bitmap.Dispose()

    # ---- verification: rebuild from the sources and compare against what actually landed
    $check = New-OreTexture -StoneFile $stone.File -MaskDir $maskDir -Primary $prim -Secondary $sec
    $reread = Read-Bitmap $outPath
    try {
        $mismatch = 0
        $stoneKept = 0
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $a = $check.Bitmap.GetPixel($x, $y)
                $b = $reread.GetPixel($x, $y)
                if ($a.ToArgb() -ne $b.ToArgb()) { $mismatch++ }
                if ($a.A -ne 255 -or $b.A -ne 255) { $mismatch++ }
                if ($check.Original.Mask0.GetPixel($x, $y).A -eq 0 -and
                    $check.Original.Mask1.GetPixel($x, $y).A -eq 0) { $stoneKept++ }
            }
        }
    }
    finally {
        $reread.Dispose()
        $check.Bitmap.Dispose()
        $check.Original.Stone.Dispose(); $check.Original.Mask0.Dispose(); $check.Original.Mask1.Dispose()
        $result.Original.Stone.Dispose(); $result.Original.Mask0.Dispose(); $result.Original.Mask1.Dispose()
    }

    $size = (Get-Item -LiteralPath $outPath).Length
    $md5 = (Get-FileHash -LiteralPath $outPath -Algorithm MD5).Hash
    Write-Host ("   wrote      : {0}  {1} B  {2}" -f ($outPath.Substring($PackRoot.Length + 1)), $size, $md5)
    Write-Host ("   verify     : {0} mismatch(es), {1} px keep the bare stone" -f $mismatch, $stoneKept)

    if ($mismatch -ne 0) { $failures++ } else { $written++ }
}

Write-Host ''
if ($failures -gt 0) {
    Write-Host ("ORE PORT FAILED: {0} written, {1} with mismatches" -f $written, $failures)
    exit 1
}
Write-Host ("ORE PORT DONE: {0} ore(s) baked from GregTech's stone + ore/layer2 masks{1}" -f $written, $(if ($WhatIf) { ' (what-if)' } else { '' }))

