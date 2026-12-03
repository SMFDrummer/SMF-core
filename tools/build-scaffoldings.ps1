# smfcore scaffoldings  <-  gtceu:<material>_frame
#
# Reproduce GregTech's frame blocks exactly as the game draws them, for every scaffolding
# listed in $Table below.
#
# ASCII-only source (PowerShell 5.1 decodes BOM-less .ps1 as ANSI).
#
# ---------------------------------------------------------------------------
# How GregTech draws a frame  (measured from the mod, not assumed)
# ---------------------------------------------------------------------------
# A frame is a neoforge:composite of TWO layers, drawn base first then secondary on top
# ("item_render_order": ["base", "secondary"]):
#
#   base      parent gtceu:block/cube/tinted/all_0, render_type cutout
#             texture block/material_sets/dull/frame_gt.png
#   secondary parent gtceu:block/cube/tinted/all,   render_type translucent
#             texture block/material_sets/dull/frame_gt_secondary.png
#
# "tinted" means both layers are multiplied by the material colour, which comes from
# MaterialBlock.tintedColor() -> material.getLayerARGB(tintIndex) (api/block/MaterialBlock.java:80).
# Material.getLayerARGB reads colors[layerIndex] (api/data/chemical/material/Material.java:386),
# and Builder.secondaryColor writes colors[1] (Material.java:1136). So per material:
#
#   steel           layer0 0xa7a7a7   layer1 0x121c37   (FirstDegreeMaterials.java:626)
#   stainless_steel layer0 0xededfd   layer1 0x19191d   (FirstDegreeMaterials.java:610)
#   titanium        layer0 0xed8eea   layer1 0xff64bc   (ElementMaterials.java:859)
#
# Compounded metals are declared in FirstDegreeMaterials.java, pure elements in
# ElementMaterials.java; the colour reader searches both.
#
# The second layer is not a faint sheen: its texture (16x16, 167 non-transparent pixels,
# 46 tones, alpha 155..206 of 255) becomes a mostly-opaque, very dark film sitting on the
# base. That film is why a GregTech frame looks deep instead of washed out.
#
# Why the same two textures for every material: the model path is built by
# MaterialIconType.getBlockModelPath (MaterialIconType.java:196-227), which walks up the
# icon set's PARENT chain until a model file exists. Only dull/paper/powder/radioactive
# ship a frame_gt model, so every metal frame -- METALLIC steel and SHINY stainless alike
# -- resolves to material_sets/dull/frame_gt.json. The textures are shared; only the two
# tint colours differ. The script verifies that assumption below.
#
# Checked against the reference renders the GregTech_Refreshed pack ships at
# assets/gtceu/<material>_frame.png (128x128 3D isometric previews, not scaled textures).
# Rendering is a little darker than a flat face because the preview shades faces by about
# 0.65, and the flattened results reproduce the previews' dominant tones exactly:
#   steel      flatten mean 67.6   preview mean 44.0   ratio 1.54
#   stainless  flatten mean 91.0   preview mean 59.4   ratio 1.53
#   titanium   flatten mean 121.4  preview mean 79.1   ratio 1.53
#   preview tones 48,48,52 and 75,75,80 are produced by the stainless flatten at shade
#   1.00 with distance 0.0; every dominant titanium preview tone matches a flatten tone
#   within distance 0.3 at some shade in 0.36..0.95.
#
# Note that the secondary layer does not always darken: it is multiplied by
# secondaryColor, which is near-black for steel and stainless but a bright pink
# (0xff64bc) for titanium, so that frame comes out slightly darker yet far more
# saturated. The guard below therefore checks that the layer actually changed the image
# rather than that it made it darker.
#
# smfcore's scaffolding model is a plain cube_bottom_top with no tint index, so all of this
# has to be baked into the shipped pixels.
#
# ---------------------------------------------------------------------------
# What was wrong before
# ---------------------------------------------------------------------------
# 1. The pack shipped an athena:ctm override per scaffolding. Its five tiles repainted the
#    outer ring with 116,116,116 -- not one of GregTech's tones -- and its empty/center
#    slots were swapped relative to athena's real index assignment, so walls drew a border
#    across their middle. The requirement is "copy GregTech", so the override is gone.
# 2. The textures themselves were the raw, UNTINTED frame_gt.png, i.e. about twice as
#    bright as the block GregTech actually renders.
#
# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-scaffoldings.ps1
#   ... -Name stainless_steel_scaffolding
#   ... -WhatIf
#   ... -BaseOnly     bake the base layer alone (comparison / regression probe only)

[CmdletBinding()]
param(
    [string]$Name = '',
    [switch]$WhatIf,
    [switch]$BaseOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Drawing

$Root   = Split-Path $PSScriptRoot -Parent
$Pack   = Join-Path $Root 'run\resourcepacks\GregTech-Refreshed-SMF\assets\smfcore'
$SrcDir = Join-Path $Root '.refer\GregTech-Modern-1.21\src\main\resources\assets\gtceu\textures\block\material_sets\dull'
$SrcPng = Join-Path $SrcDir 'frame_gt.png'
$SecPng = Join-Path $SrcDir 'frame_gt_secondary.png'
$MsRoot = Join-Path $Root '.refer\GregTech-Modern-1.21\src\main\resources\assets\gtceu\models\block\material_sets'
$MatSrcs = @(
    (Join-Path $Root '.refer\GregTech-Modern-1.21\src\main\java\com\gregtechceu\gtceu\common\data\materials\FirstDegreeMaterials.java'),
    (Join-Path $Root '.refer\GregTech-Modern-1.21\src\main\java\com\gregtechceu\gtceu\common\data\materials\ElementMaterials.java')
)
$ModBs  = Join-Path $Root 'src\main\resources\assets\smfcore\blockstates'
$Backup = Join-Path $env:TEMP 'scaffold-before'

$WantMd5 = 'E247C18DC720BA3BEF2B38A36D897534'

# Scaffoldings this script owns. Nothing else may be added here: a table shared between
# tools is what once let one script overwrite items another script produced.
#
# Material is the GregTech material id; PrimaryHex / SecondaryHex are its color and
# secondaryColor. They are re-read from the mod source on every run and the build fails if
# they no longer match.
$Table = [ordered]@{
    'steel_scaffolding' = @{
        Material     = 'steel'
        PrimaryHex   = 0xA7A7A7
        SecondaryHex = 0x121C37
    }
    'stainless_steel_scaffolding' = @{
        Material     = 'stainless_steel'
        PrimaryHex   = 0xEDEDFD
        SecondaryHex = 0x19191D
    }
    'titanium_scaffolding' = @{
        Material     = 'titanium'
        PrimaryHex   = 0xED8EEA
        SecondaryHex = 0xFF64BC
    }
}

function Assert-True([bool]$Cond, [string]$Msg) {
    if (-not $Cond) { throw "ASSERT FAILED: $Msg" }
}

function Get-Md5([string]$Path) { return (Get-FileHash -Path $Path -Algorithm MD5).Hash }

function Mul-C([int]$v, [int]$c) { return [int][math]::Round($v * $c / 255.0) }
function Lum([int]$r, [int]$g, [int]$b) { return ($r * 0.299) + ($g * 0.587) + ($b * 0.114) }

function Read-MaterialColours([string]$MaterialId) {
    # Compounded metals live in FirstDegreeMaterials, pure elements in ElementMaterials.
    # Search both; the first file that declares the material wins.
    $pattern = 'GTCEu\.id\("' + [regex]::Escape($MaterialId) + '"\)'
    $block = $null
    foreach ($src in $MatSrcs) {
        if (-not (Test-Path $src)) { continue }
        $hits = @(Select-String -Path $src -Pattern $pattern -Context 0, 6)
        if ($hits.Count -gt 0) {
            $block = ($hits[0].Line + "`n" + (($hits[0].Context.PostContext) -join "`n"))
            break
        }
    }
    Assert-True ($null -ne $block) "could not find material $MaterialId in $($MatSrcs -join ', ')"

    $primary = $null
    $secondary = $null
    $iconSet = $null
    if ($block -match '\.color\(0x([0-9a-fA-F]{6})\)')          { $primary   = $Matches[1] }
    if ($block -match '\.secondaryColor\(0x([0-9a-fA-F]{6})\)') { $secondary = $Matches[1] }
    if ($block -match '\.iconSet\(([A-Z0-9_]+)\)')              { $iconSet   = $Matches[1] }
    return @{ Primary = $primary; Secondary = $secondary; IconSet = $iconSet }
}

Write-Host '=== source assertions ==='
Assert-True (Test-Path $SrcPng) "missing GT base $SrcPng"
Assert-True (Test-Path $SecPng) "missing GT secondary $SecPng"
Assert-True ((Get-Md5 $SrcPng) -eq $WantMd5) "GT frame_gt.png md5 is $((Get-Md5 $SrcPng)), expected $WantMd5"
Assert-True (Test-Path (Join-Path $MsRoot 'dull\frame_gt.json')) 'GT dull frame model missing'
Write-Host '  dull frame_gt.png + frame_gt_secondary.png present, base md5 unchanged'

$targets = @($Table.Keys)
if (-not [string]::IsNullOrWhiteSpace($Name)) {
    Assert-True ($Table.Contains($Name)) "unknown scaffolding '$Name'; known: $($Table.Keys -join ', ')"
    $targets = @($Name)
}

$baseSrc = New-Object System.Drawing.Bitmap($SrcPng)
$secSrc  = New-Object System.Drawing.Bitmap($SecPng)
Assert-True ($baseSrc.Width -eq 16 -and $baseSrc.Height -eq 16) 'base is not 16x16'
Assert-True ($secSrc.Width  -eq 16 -and $secSrc.Height  -eq 16) 'secondary is not 16x16'

$allOk = $true
$written = New-Object System.Collections.Generic.List[string]

foreach ($id in $targets) {
    $cfg = $Table[$id]
    Write-Host ''
    Write-Host "============================================================"
    Write-Host "  $id  <-  gtceu:$($cfg.Material)_frame"
    Write-Host "============================================================"

    $primary = @(
        [int]([Convert]::ToInt32(($cfg.PrimaryHex -shr 16) -band 0xFF, 10)),
        [int]([Convert]::ToInt32(($cfg.PrimaryHex -shr 8) -band 0xFF, 10)),
        [int]([Convert]::ToInt32($cfg.PrimaryHex -band 0xFF, 10))
    )
    $secondary = @(
        [int]([Convert]::ToInt32(($cfg.SecondaryHex -shr 16) -band 0xFF, 10)),
        [int]([Convert]::ToInt32(($cfg.SecondaryHex -shr 8) -band 0xFF, 10)),
        [int]([Convert]::ToInt32($cfg.SecondaryHex -band 0xFF, 10))
    )

    $hasMatSrc = @($MatSrcs | Where-Object { Test-Path $_ }).Count -gt 0
    Write-Host ''
    Write-Host '--- colours'
    if ($hasMatSrc) {
        $found = Read-MaterialColours $cfg.Material
        $expectP = '{0:x6}' -f $cfg.PrimaryHex
        $expectS = '{0:x6}' -f $cfg.SecondaryHex
        Assert-True ($found.Primary -eq $expectP) "material $($cfg.Material) now declares color 0x$($found.Primary), table has 0x$expectP; re-derive before building"
        Assert-True ($found.Secondary -eq $expectS) "material $($cfg.Material) now declares secondaryColor 0x$($found.Secondary), table has 0x$expectS"
        Write-Host ("  layer 0  0x{0}  = ({1},{2},{3})" -f $expectP, $primary[0], $primary[1], $primary[2])
        Write-Host ("  layer 1  0x{0}  = ({1},{2},{3})" -f $expectS, $secondary[0], $secondary[1], $secondary[2])
        if ($found.IconSet) {
            $setDir = Join-Path $MsRoot $found.IconSet.ToLowerInvariant()
            if ((Test-Path (Join-Path $setDir 'frame_gt.json')) -and $found.IconSet.ToLowerInvariant() -ne 'dull') {
                throw "material set '$($found.IconSet)' ships its own frame_gt model; the dull texture assumed here would be wrong"
            }
            Write-Host ("  iconSet  {0}  -> no own frame model, falls back to dull" -f $found.IconSet)
        }
    } else {
        Write-Host '  ! material source not found, using the colours from the table'
        Write-Host ("  layer 0  0x{0:x6}   layer 1  0x{1:x6}" -f $cfg.PrimaryHex, $cfg.SecondaryHex)
    }

    # ---------------------------------------------------------------- flatten
    $out = New-Object System.Drawing.Bitmap(16, 16)
    $holes = 0
    $overlayClear = 0
    $moved = 0
    $baseL = 0.0; $outL = 0.0
    $tones = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $b = $baseSrc.GetPixel($x, $y)
            if ($b.A -lt 8) {
                # Verified: the overlay never paints where the base is a hole, so the
                # silhouette is exactly the base's.
                $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                $holes++
                continue
            }

            $br = Mul-C $b.R $primary[0]
            $bg = Mul-C $b.G $primary[1]
            $bb = Mul-C $b.B $primary[2]
            $baseL += Lum $br $bg $bb
            $br0 = $br; $bg0 = $bg; $bb0 = $bb

            if (-not $BaseOnly) {
                $s = $secSrc.GetPixel($x, $y)
                if ($s.A -ge 8) {
                    $sr = Mul-C $s.R $secondary[0]
                    $sg = Mul-C $s.G $secondary[1]
                    $sb = Mul-C $s.B $secondary[2]
                    $a  = $s.A / 255.0
                    $br = [int][math]::Round($br * (1.0 - $a) + $sr * $a)
                    $bg = [int][math]::Round($bg * (1.0 - $a) + $sg * $a)
                    $bb = [int][math]::Round($bb * (1.0 - $a) + $sb * $a)
                } else {
                    $overlayClear++
                }
                if ([math]::Abs($br - $br0) -ge 2 -or [math]::Abs($bg - $bg0) -ge 2 -or [math]::Abs($bb - $bb0) -ge 2) {
                    $moved++
                }
            }

            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($b.A, $br, $bg, $bb))
            $outL += Lum $br $bg $bb
            $k = '{0},{1},{2}' -f $br, $bg, $bb
            if ($tones.ContainsKey($k)) { $tones[$k]++ } else { $tones[$k] = 1 }
        }
    }

    $opaque = 184
    $baseMean = $baseL / $opaque
    $outMean  = $outL / $opaque

    Write-Host ''
    Write-Host '--- flatten'
    Write-Host ("  layers baked    : {0}" -f $(if ($BaseOnly) { 'base only' } else { 'base + secondary' }))
    Write-Host ("  holes           : {0} px, silhouette = gtceu frame_gt" -f $holes)
    Write-Host ("  overlay clear   : {0} px stay at the bright base tone" -f $overlayClear)
    Write-Host ("  mean luminance  : base layer {0:N1}  ->  flattened {1:N1}" -f $baseMean, $outMean)
    Write-Host ("  distinct tones  : {0}" -f $tones.Count)
    $top = $tones.GetEnumerator() | Sort-Object { -$_.Value } | Select-Object -First 5
    Write-Host ("  most common     : {0}" -f (($top | ForEach-Object { '{0}x{1}' -f $_.Key, $_.Value }) -join '  '))
    Assert-True ($holes -eq 72) "expected 72 holes, got $holes"
    if (-not $BaseOnly) {
        # A frame identical to the base layer means the secondary film was skipped --
        # exactly the bug this script exists to prevent. The film does not always darken
        # (titanium's secondaryColor is a bright pink), so the test is on change, not on
        # brightness.
        Assert-True ($overlayClear -eq 17) "expected 17 overlay-clear pixels, got $overlayClear"
        if ($moved -lt 60) {
            throw ("the secondary layer only moved {0} pixel(s); the dark secondary layer was not applied" -f $moved)
        }
        Write-Host ("  layer changed   : {0} px differ from the base-only flatten" -f $moved)
    }

    # ---------------------------------------------------------------- targets
    $TexTargets = @(
        "$id.png",
        "${id}_top.png",
        "${id}_bottom.png",
        "${id}_side.png"
    )
    $PackTexDir = Join-Path $Pack 'textures\block'
    $PackBs     = Join-Path $Pack "blockstates\$id.json"
    $CtmDir     = Join-Path $PackTexDir "casings\$id"
    $ModBsFile  = Join-Path $ModBs "$id.json"
    Assert-True (Test-Path $ModBsFile) "missing mod blockstate $ModBsFile"

    $tmp = Join-Path $env:TEMP "scaffold-$id.png"
    if (-not $WhatIf) {
        if (Test-Path $tmp) { Remove-Item $tmp -Force }
        $out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    }

    Write-Host ''
    Write-Host '--- backup'
    if (-not $WhatIf) {
        if (-not (Test-Path $Backup)) { New-Item -ItemType Directory -Path $Backup -Force | Out-Null }
        foreach ($t in $TexTargets) {
            $p = Join-Path $PackTexDir $t
            # Only ever save the first copy: this directory is the rollback point from
            # before any of the scaffolding work, and re-running must not overwrite it.
            if ((Test-Path $p) -and -not (Test-Path (Join-Path $Backup $t))) {
                Copy-Item $p (Join-Path $Backup $t)
                Write-Host ("  saved {0}" -f $t)
            }
        }
        $bsBackup = Join-Path $Backup "$id.blockstate.json"
        if ((Test-Path $PackBs) -and -not (Test-Path $bsBackup)) {
            Copy-Item $PackBs $bsBackup
            Write-Host ("  saved {0}" -f (Split-Path $bsBackup -Leaf))
        }
    } else {
        Write-Host "  (WhatIf) would back up to $Backup"
    }

    Write-Host ''
    Write-Host '--- write'
    foreach ($t in $TexTargets) {
        $dest = Join-Path $PackTexDir $t
        if ($WhatIf) {
            Write-Host ("  (WhatIf) write flattened frame -> {0}" -f $t)
        } else {
            if (Test-Path $dest) { Remove-Item $dest -Force }
            Copy-Item $tmp $dest
            $written.Add($dest)
            Write-Host ("  {0,-44} {1} bytes" -f $t, (Get-Item $dest).Length)
        }
    }
    if ($WhatIf) {
        Write-Host ("  (WhatIf) copy blockstates/{0}.json -> pack" -f $id)
    } else {
        Copy-Item $ModBsFile $PackBs -Force
        $written.Add($PackBs)
        $txt = Get-Content $PackBs -Raw
        Assert-True ($txt -notmatch 'athena') 'blockstate still mentions athena'
        Write-Host ("  {0,-44} {1} bytes, plain variants" -f "blockstates/$id.json", (Get-Item $PackBs).Length)
    }

    Write-Host ''
    Write-Host '--- retire the CTM tiles (they painted a non-GregTech 116 ring)'
    if (Test-Path $CtmDir) {
        $tiles = @(Get-ChildItem $CtmDir -Recurse -File)
        if ($WhatIf) {
            Write-Host ("  (WhatIf) move {0} file(s) to {1}" -f $tiles.Count, $Backup)
        } else {
            $destDir = Join-Path $Backup ("ctm-" + $id)
            if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
            foreach ($f in $tiles) {
                $to = Join-Path $destDir $f.Name
                if (Test-Path $to) { Remove-Item $to -Force }
                Move-Item $f.FullName $to
            }
            Remove-Item $CtmDir -Recurse -Force
            Write-Host ("  moved {0} tile(s); directory removed" -f $tiles.Count)
        }
    } else {
        Write-Host '  already absent'
    }

    # ---------------------------------------------------------------- verify
    Write-Host ''
    Write-Host '--- verify'
    $ok = $true

    foreach ($t in $TexTargets) {
        $p = Join-Path $PackTexDir $t
        if (-not (Test-Path $p)) { Write-Host ("  MISSING {0}" -f $t); $ok = $false; continue }
        $v = New-Object System.Drawing.Bitmap($p)
        $bad = 0
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $e = $out.GetPixel($x, $y)
                $d = $v.GetPixel($x, $y)
                if ($d.A -ne $e.A -or $d.R -ne $e.R -or $d.G -ne $e.G -or $d.B -ne $e.B) { $bad++ }
            }
        }
        $v.Dispose()
        if ($bad -ne 0) { $ok = $false }
        Write-Host ("  {0,-44} {1}" -f $t, $(if ($bad -eq 0) { 'both layers baked, matches the computed flatten' } else { "DIFFERS in $bad pixel(s)" }))
    }

    $maskBad = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $b = $baseSrc.GetPixel($x, $y)
            $o = $out.GetPixel($x, $y)
            if (($b.A -lt 8) -ne ($o.A -lt 8)) { $maskBad++ }
        }
    }
    if ($maskBad -ne 0) { $ok = $false }
    Write-Host ("  {0,-44} {1}" -f 'silhouette vs gtceu frame_gt', $(if ($maskBad -eq 0) { '0 differing pixel(s)' } else { "DIFFERS in $maskBad pixel(s)" }))

    $bsTxt = Get-Content $PackBs -Raw
    $bsClean = ($bsTxt -notmatch 'athena') -and (-not (Test-Path $CtmDir))
    if (-not $bsClean) { $ok = $false }
    Write-Host ("  {0,-44} {1}" -f 'no athena override', $(if ($bsClean) { 'yes' } else { 'NO' }))

    if (-not $ok) { $allOk = $false }
    $out.Dispose()
}

$baseSrc.Dispose(); $secSrc.Dispose()

Write-Host ''
Write-Host '============================================================'
Write-Host ("files written this run: {0}" -f $written.Count)
if ($allOk) {
    Write-Host ("SCAFFOLDINGS DONE: {0}" -f ($targets -join ', '))
} else {
    if (-not $WhatIf) {
        Write-Host 'SCAFFOLDINGS INCOMPLETE'
        exit 1
    }
    Write-Host '(WhatIf preview: nothing written)'
}
