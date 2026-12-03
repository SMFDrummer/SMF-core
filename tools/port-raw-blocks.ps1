#Requires -Version 5.1
<#
    Ports GregTech's "block of raw ore" look onto Modern Industrialization's raw ore blocks.

    How GregTech draws a raw ore block (verified against GregTech-Modern 1.21 sources):

        api/data/tag/TagPrefix.java:206-215
            rawOreBlock = new TagPrefix(GTCEu.id("raw_ore_block"))
                .idPattern("raw_%s_block")                       -> gtceu:raw_lead_block
                .generationCondition(hasOreProperty);            -> only materials with .ore()

        assets/gtceu/models/block/material_sets/dull/raw_ore_block.json
            {
              "parent": "gtceu:block/cube_2_layer/tinted_both/all_translucent",
              "textures": {
                "bot_all": "gtceu:block/material_sets/dull/raw_ore_block",
                "top_all": "gtceu:block/material_sets/dull/raw_ore_block_secondary"
              }
            }

        cube_2_layer/tinted_both/default.json is two full cubes on the same box:
            bot_* faces -> tintindex 0   (primary colour)
            top_* faces -> tintindex 1   (secondary colour)

    So a raw ore block is: an opaque grey rock mask tinted with the material's primary colour, plus a
    second grey mask -- the same rock with alpha 37..255 -- tinted with the secondary colour and drawn
    translucently on top. Vanilla's tintindex multiplies texture RGB by tint RGB/255 and keeps the
    texture alpha, so both masks only ever carry grey + alpha.

    MI's raw ore models are a plain `cube_all` on one 16x16 texture, so the two layers are baked into
    a single opaque image here. Nothing else changes: no model, no blockstate, no Java.

    Icon sets may inherit: material_sets/radioactive/raw_ore_block.json only overrides `top_all` and
    points its parent at material_sets/metallic/raw_ore_block.json, so the parent chain is walked and
    the missing layer is taken from the ancestor. Animated masks (a sheet taller than 16 px, e.g. the
    16x256 radioactive secondary) are refused instead of silently flattened.

    Only ids that match GregTech character for character (bar the raw_/_block affixes) AND whose GT
    material actually generates a raw ore block (`.ore()`) are ported. Everything else keeps MI art.

    Usage:
        tools\port-raw-blocks.ps1 -Discover                 # list every MI raw block with a GT twin
        tools\port-raw-blocks.ps1                           # port the review batch ($Pending)
        tools\port-raw-blocks.ps1 -Name raw_lead_block      # port just this one
        tools\port-raw-blocks.ps1 -WhatIf                   # report, write nothing
        tools\port-raw-blocks.ps1 -All                      # port every discovered block
#>
[CmdletBinding()]
param(
    [string[]] $Name,
    [switch] $WhatIf,
    [switch] $Discover,
    [switch] $All,

    # How much of the secondary (vein) layer to keep, 0..1. 1.0 is what GregTech itself draws: the
    # two-layer model blends 'raw_ore_block_secondary' over 'raw_ore_block' with the mask's own alpha.
    # GregTech renders both layers with render_type 'translucent', so in game the block reads a touch
    # lighter than that baked composite; lower this to 0.8 and the baked face moves toward the bright
    # base layer by the same amount. Nothing else in the pipeline changes.
    [ValidateRange(0.0, 1.0)]
    [double] $SecondaryAlpha = 1.0
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

# Copied out of the param block so the helper functions can read it without caring about scoping.
$SecondaryAlphaScale = $SecondaryAlpha

$RepoRoot = Split-Path -Parent $PSScriptRoot
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$PackTex  = Join-Path $PackRoot 'assets/modern_industrialization/textures/block'

$MiModelDir    = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/generated/resources/assets/modern_industrialization/models/block'
$GtMaterialDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials'
$GtModelRoot   = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/models/block/material_sets'
$GtTexRoot     = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/material_sets'
$BackupRoot    = Join-Path $env:TEMP 'raw-blocks-before/pack/modern_industrialization/textures/block'

# Shared with the other two porters: US/UK spelling aliases and GregTech's 24-bit colour masking.
. (Join-Path $PSScriptRoot 'material-alias.ps1')

# The review batch. Empty on purpose: the first pass ported nothing until the look was checked, and
# -All is what actually fills the pack.
$Pending = @(
    'raw_lead_block'
    'raw_nickel_block'
    'raw_platinum_block'
    'raw_silver_block'
    'raw_tin_block'
)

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

            # TagPrefix.rawOreBlock is guarded by hasOreProperty, so a material without .ore() never
            # gets a raw ore block in GregTech at all -- titanium and tungsten, for instance, are
            # by-products there.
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

function Split-RawBlockId {
    param([string] $Id)
    if ($Id -match '^raw_(.+)_block$') { return $matches[1] }
    return $null
}

function Resolve-RawTemplate {
    # Walks the parent chain of material_sets/<set>/raw_ore_block.json and returns the two texture
    # names plus the icon set that actually holds each one.
    param([string] $IconSet)

    $bot = $null
    $botSet = $null
    $top = $null
    $topSet = $null

    $set = $IconSet
    for ($guard = 0; $guard -lt 8; $guard++) {
        $json = Join-Path $GtModelRoot "$set/raw_ore_block.json"
        if (-not (Test-Path -LiteralPath $json)) { break }
        $raw = [System.IO.File]::ReadAllText($json)

        $bm = [regex]::Match($raw, '"bot_all"\s*:\s*"gtceu:block/material_sets/([a-z0-9_]+)/([a-z0-9_]+)"')
        if ($bm.Success -and -not $bot) { $botSet = $bm.Groups[1].Value; $bot = $bm.Groups[2].Value }

        $tm = [regex]::Match($raw, '"top_all"\s*:\s*"gtceu:block/material_sets/([a-z0-9_]+)/([a-z0-9_]+)"')
        if ($tm.Success -and -not $top) { $topSet = $tm.Groups[1].Value; $top = $tm.Groups[2].Value }

        $pm = [regex]::Match($raw, '"parent"\s*:\s*"gtceu:block/material_sets/([a-z0-9_]+)/raw_ore_block"')
        if (-not $pm.Success) { break }
        $set = $pm.Groups[1].Value
    }

    return @{ Bottom = $bot; BottomSet = $botSet; Top = $top; TopSet = $topSet }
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
    $temp = Join-Path $env:TEMP ('rawblock-' + [guid]::NewGuid().ToString('N') + '.png')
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

function New-RawBlockTexture {
    param([string] $BottomPath, [string] $TopPath, [int] $Primary, [int] $Secondary)

    foreach ($p in @($BottomPath, $TopPath)) {
        if (-not (Test-Path -LiteralPath $p)) { throw "missing source: $p" }
    }

    $bmpBot = Read-Bitmap $BottomPath
    $bmpTop = Read-Bitmap $TopPath
    try {
        if ($bmpBot.Width -ne 16 -or $bmpBot.Height -ne 16) {
            throw "$([System.IO.Path]::GetFileName($BottomPath)) is $($bmpBot.Width)x$($bmpBot.Height), expected 16x16"
        }
        if ($bmpTop.Width -ne 16 -or $bmpTop.Height -ne 16) {
            throw ("$([System.IO.Path]::GetFileName($TopPath)) is {0}x{1} -- an animated sheet, which a " -f $bmpTop.Width, $bmpTop.Height) +
                  'cube_all MI model cannot show; refusing to flatten it'
        }

        $bmpOut = [System.Drawing.Bitmap]::new(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $tones = @{}
        $topPixels = 0
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $b = $bmpBot.GetPixel($x, $y)
                $rgb = Convert-Tint $b $Primary

                $t = $bmpTop.GetPixel($x, $y)
                if ($t.A -gt 0) {
                    $topPixels++
                    $coverage = $t.A / 255.0
                    if ($SecondaryAlphaScale -lt 1.0) { $coverage = $coverage * $SecondaryAlphaScale }
                    $rgb = Blend-Over $rgb (Convert-Tint $t $Secondary) $coverage
                }

                $bmpOut.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $rgb[0], $rgb[1], $rgb[2]))

                $key = '{0},{1},{2}' -f $rgb[0], $rgb[1], $rgb[2]
                if (-not $tones.ContainsKey($key)) { $tones[$key] = 0 }
                $tones[$key]++
            }
        }
        return @{ Bitmap = $bmpOut; Tones = $tones; TopPixels = $topPixels; Bottom = $bmpBot; Top = $bmpTop }
    }
    catch {
        $bmpBot.Dispose()
        $bmpTop.Dispose()
        throw
    }
}

function Get-RawBlockCandidates {
    param($Materials)
    $ids = @()
    foreach ($file in Get-ChildItem $MiModelDir -File -Filter 'raw_*_block.json') {
        $id = $file.BaseName
        $material = Split-RawBlockId $id
        if (-not $material) { continue }
        $key = Get-MaterialKey $Materials $material
        if (-not $key) { continue }
        if (-not $Materials[$key].HasOre) { continue }
        $tpl = Resolve-RawTemplate $Materials[$key].IconSet
        if (-not $tpl.Bottom -or -not $tpl.Top) { continue }
        $ids += $id
    }
    return ($ids | Sort-Object)
}

# ---------------------------------------------------------------- main

$materials = Get-MaterialTable $GtMaterialDir
Write-Host ("materials parsed : {0} (primary/secondary colour + icon set + .ore())" -f $materials.Count)

if ($Discover) {
    $candidates = Get-RawBlockCandidates $materials
    Write-Host ''
    Write-Host ("discovered {0} raw block(s) with an exact GregTech counterpart:" -f $candidates.Count)
    foreach ($id in $candidates) {
        $material = Split-RawBlockId $id
        $key = Get-MaterialKey $materials $material
        $mat = $materials[$key]
        $tpl = Resolve-RawTemplate $mat.IconSet
        $mark = if ($Pending -contains $id) { '*' } else { ' ' }
        Write-Host ("  {0} {1,-26} {2,-10} {3,-10} {4} / {5}   masks {6}+{7}" -f `
            $mark, $id, $key, $mat.IconSet, $mat.Primary, $mat.Secondary, $tpl.BottomSet, $tpl.TopSet)
    }

    $kept = @()
    foreach ($file in Get-ChildItem $MiModelDir -File -Filter 'raw_*_block.json') {
        if ($candidates -notcontains $file.BaseName) { $kept += $file.BaseName }
    }
    Write-Host ''
    Write-Host ("kept on MI art ({0}): {1}" -f $kept.Count, ($kept -join ', '))
    foreach ($id in $kept) {
        $material = Split-RawBlockId $id
        $key = Get-MaterialKey $materials $material
        if (-not $key) {
            Write-Host ("   {0,-26} no GregTech material named '{1}'" -f $id, $material)
        }
        elseif (-not $materials[$key].HasOre) {
            Write-Host ("   {0,-26} GregTech material '{1}' has no .ore(), so it has no raw block" -f $id, $key)
        }
        else {
            Write-Host ("   {0,-26} no raw_ore_block template for icon set '{1}'" -f $id, $materials[$key].IconSet)
        }
    }
    Write-Host '(* = in the review batch; pass -All to port every candidate)'
    return
}

# The outer @() matters: an if/else assigned to a variable is unrolled, so a one-element list would
# come back as a bare string and .Count would blow up under Set-StrictMode.
$targets = @(if ($PSBoundParameters.ContainsKey('Name') -and @($Name).Count -gt 0) { @($Name) }
             elseif ($All) { @(Get-RawBlockCandidates $materials) }
             else { @($Pending) })

if ($targets.Count -eq 0) { throw 'nothing to do: no target ids' }

$written = 0
$failures = 0
foreach ($id in $targets) {
    $material = Split-RawBlockId $id
    if (-not $material) { Write-Host "== $id : not a raw block id, skipping"; continue }
    $key = Get-MaterialKey $materials $material
    $mat = if ($key) { $materials[$key] } else { $null }
    if (-not $mat) { Write-Host "== $id : material '$material' not found in GT sources, skipping"; continue }
    if (-not $mat.HasOre) { Write-Host "== $id : '$key' has no .ore() in GT, skipping"; continue }
    if (-not $mat.Primary) { Write-Host "== $id : material has no .color(), skipping"; continue }

    $tpl = Resolve-RawTemplate $mat.IconSet
    if (-not $tpl.Bottom -or -not $tpl.Top) { Write-Host "== $id : no raw_ore_block template for '$($mat.IconSet)', skipping"; continue }

    $botPath = Join-Path $GtTexRoot "$($tpl.BottomSet)/$($tpl.Bottom).png"
    $topPath = Join-Path $GtTexRoot "$($tpl.TopSet)/$($tpl.Top).png"

    $prim = [Convert]::ToInt32($mat.Primary, 16)
    $sec = if ($mat.Secondary) { [Convert]::ToInt32($mat.Secondary, 16) } else { $prim }

    Write-Host ''
    Write-Host "== $id"
    Write-Host ("   material   : {0} ({1})  icon set {2}" -f $material, $mat.Source, $mat.IconSet)
    Write-Host ("   tint       : primary #{0}  secondary #{1}" -f $mat.Primary, $(if ($mat.Secondary) { $mat.Secondary } else { $mat.Primary }))
    Write-Host ("   bottom     : {0}  ({1})" -f $tpl.Bottom, $tpl.BottomSet)
    Write-Host ("   top        : {0}  ({1})" -f $tpl.Top, $tpl.TopSet)

    $result = New-RawBlockTexture -BottomPath $botPath -TopPath $topPath -Primary $prim -Secondary $sec

    $toneList = @()
    foreach ($k in $result.Tones.Keys) { $toneList += [pscustomobject]@{ Key = $k; Count = $result.Tones[$k] } }
    $toneList = $toneList | Sort-Object -Property Count -Descending

    Write-Host ("   tones      : {0} ({1} px carry the secondary layer)" -f $result.Tones.Count, $result.TopPixels)
    foreach ($t in $toneList) { Write-Host ("                {0}  x{1}" -f $t.Key, $t.Count) }

    $outPath = Join-Path $PackTex "$id.png"
    if ($WhatIf) {
        Write-Host ("   would write: {0}" -f ($outPath.Substring($PackRoot.Length + 1)))
        $result.Bitmap.Dispose(); $result.Bottom.Dispose(); $result.Top.Dispose()
        continue
    }

    if (-not (Test-Path -LiteralPath $BackupRoot)) { New-Item -ItemType Directory -Path $BackupRoot -Force | Out-Null }
    if (Test-Path -LiteralPath $outPath) {
        $backup = Join-Path $BackupRoot "$id.png"
        if (-not (Test-Path -LiteralPath $backup)) { Copy-Item -LiteralPath $outPath -Destination $backup }
    }

    Save-Bitmap -Bitmap $result.Bitmap -Path $outPath
    $result.Bitmap.Dispose()
    $result.Bottom.Dispose(); $result.Top.Dispose()

    # ---- verification: rebuild from the masks and compare against what actually landed
    $check = New-RawBlockTexture -BottomPath $botPath -TopPath $topPath -Primary $prim -Secondary $sec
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
        $reread.Dispose(); $check.Bitmap.Dispose(); $check.Bottom.Dispose(); $check.Top.Dispose()
    }

    $size = (Get-Item -LiteralPath $outPath).Length
    $md5 = (Get-FileHash -LiteralPath $outPath -Algorithm MD5).Hash
    Write-Host ("   wrote      : {0}  {1} B  {2}" -f ($outPath.Substring($PackRoot.Length + 1)), $size, $md5)
    Write-Host ("   verify     : {0} mismatch(es), {1}/256 px opaque" -f $mismatch, $opaque)

    if ($mismatch -ne 0 -or $opaque -ne 256) { $failures++ } else { $written++ }
}

Write-Host ''
if ($failures -gt 0) {
    Write-Host ("RAW BLOCK PORT FAILED: {0} written, {1} with problems" -f $written, $failures)
    exit 1
}
Write-Host ("RAW BLOCK PORT DONE: {0} block(s) baked from GregTech's raw_ore_block + secondary masks{1}" -f $written, $(if ($WhatIf) { ' (what-if)' } else { '' }))
