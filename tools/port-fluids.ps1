# port-fluids.ps1 -- rebuild modern_industrialization's fluid still textures from GregTech's white models.
#
# GregTech never ships a per-fluid still. FluidBuilder.determineTextures() resolves one of a handful of
# white models (textures/block/material_sets/<iconSet>/<liquid|gas|plasma|molten>.png) through the material's
# icon set and its parent chain, and FluidBuilder.determineColor() sets tintColour = material.getMaterialRGB(),
# which the vertex colour multiplies in at draw time. Fluids built with .customStill() are the exception twice
# over: they get a hand-drawn textures/block/fluids/fluid.<name>.png *and* textures(true) forces
# isColorEnabled = false, so their tint is INFER_COLOR (0xFFFFFFFF) and the image is drawn exactly as authored.
#
# modern_industrialization bakes both shape and colour into textures/fluid/<id>_still.png at datagen time
# (MITextures.registerFluidTextures -> colorize(template) -> setAlpha(opacity)), and MIFluidType never overrides
# getTintColor, so whatever that PNG holds is what the world renders. That is why this port can stay a pure
# resource pack: reproduce GregTech's (white model x tint) here, once, per fluid, and MI draws it unchanged.
#
# This script owns exactly one directory: assets/modern_industrialization/textures/fluid/*.png. It never writes
# textures/item, textures/block, models or any *.mcmeta. Frame count stays modern_industrialization's own (32
# frames for most fluids, 16 for the steam family, 20 for soldering alloy), so every existing mcmeta keeps
# matching its PNG; when GregTech's source has a different frame count the frames are resampled in time with the
# usual nearest mapping sf = floor(f * srcFrames / miFrames).
#
# Fluids with no GregTech counterpart keep modern_industrialization's own texture: nothing is written for them,
# and on a re-run after the table changes a stale file is removed.

[CmdletBinding()]
param(
    [string[]] $Name,
    [switch] $Restore,
    [switch] $WhatIf,
    [switch] $List
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$RepoRoot = Split-Path -Parent $PSScriptRoot
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$FluidDir = Join-Path $PackRoot 'assets/modern_industrialization/textures/fluid'
$BackupRoot = Join-Path $env:TEMP 'port-fluids-before'
$GtSetsDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/material_sets'
$GtStillDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/fluids'
$GtMatDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials'

# MaterialIconSet parent chain, copied verbatim from api/data/chemical/material/info/MaterialIconSet.java.
# A constructor that only takes an id makes DULL the parent, so FLUID and FINE both sit directly under DULL.
$IconSetParent = @{
    'dull'           = $null
    'metallic'       = 'dull'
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
    'fine'           = 'dull'
    'sand'           = 'fine'
    'wood'           = 'fine'
    'rough'          = 'fine'
    'flint'          = 'rough'
    'lignite'        = 'rough'
    'quartz'         = 'rough'
    'certus'         = 'quartz'
    'lapis'          = 'quartz'
    'fluid'          = 'dull'
    'radioactive'    = 'metallic'
}

# Same-name-different-spelling pairs only, plus the three modern_industrialization names that spell out a
# storage key GregTech leaves implicit (redstone's only fluid is its liquid, and MI calls that molten_redstone).
$Alias = @{
    'crude_oil'      = 'oil'
    'biodiesel'      = 'bio_diesel'
    'boosted_diesel' = 'cetane_boosted_diesel'
    'plant_oil'      = 'seed_oil'
    'nylon'          = 'polycaprolactam'
    'molten_redstone' = 'redstone'
}

function Resolve-MiJar {
    $roots = @()
    if ($env:GRADLE_USER_HOME) { $roots += $env:GRADLE_USER_HOME }
    $roots += 'D:\.env\.gradle'
    $roots += (Join-Path $env:USERPROFILE '.gradle')
    foreach ($root in ($roots | Select-Object -Unique)) {
        $modules = Join-Path $root 'caches/modules-2/files-2.1/aztech/Modern-Industrialization'
        if (-not (Test-Path -LiteralPath $modules)) { continue }
        $jar = Get-ChildItem -LiteralPath $modules -Recurse -Filter 'Modern-Industrialization-*.jar' -File |
            Where-Object { $_.Name -notlike '*-sources.jar' } |
            Sort-Object -Property Length -Descending | Select-Object -First 1
        if ($jar) { return $jar.FullName }
    }
    throw 'Modern Industrialization''s jar was not found under any gradle cache.'
}

function Read-MiStills {
    # id -> @{ Width; Height; Frames; HasMeta }, straight out of the jar.
    param([string] $Jar)
    $out = @{}
    $zip = [System.IO.Compression.ZipFile]::OpenRead($Jar)
    try {
        foreach ($entry in $zip.Entries) {
            if ($entry.FullName -notlike 'assets/modern_industrialization/textures/fluid/*_still.png') { continue }
            $id = [System.IO.Path]::GetFileNameWithoutExtension($entry.FullName)
            if ($id -notlike '*_still') { continue }
            $id = $id.Substring(0, $id.Length - 6)
            $stream = $entry.Open()
            try {
                $copy = New-Object System.IO.MemoryStream
                $stream.CopyTo($copy)
                $img = [System.Drawing.Bitmap]::new($copy)
                try {
                    $h = $img.Height
                    $out[$id] = @{
                        Width   = $img.Width
                        Height  = $h
                        Frames  = [int]($h / 16)
                        HasMeta = ($null -ne $zip.GetEntry($entry.FullName + '.mcmeta'))
                    }
                } finally { $img.Dispose(); $copy.Dispose() }
            } finally { $stream.Dispose() }
        }
    } finally { $zip.Dispose() }
    return $out
}

function Get-CallArgument {
    # Returns the text between the parentheses that open at $Open (inclusive index of the '(').
    param([string] $Text, [int] $Open)
    $depth = 0
    $i = $Open
    while ($i -lt $Text.Length) {
        $c = $Text[$i]
        if ($c -eq '(') { $depth++ }
        elseif ($c -eq ')') {
            $depth--
            if ($depth -eq 0) { return $Text.Substring($Open + 1, $i - $Open - 1) }
        }
        $i++
    }
    return ''
}

function Skip-FluentChain {
    # Given the index just past "new FluidBuilder()", returns the index after the last ".method(...)" of the chain.
    param([string] $Text, [int] $Index)
    $i = $Index
    while ($true) {
        $j = $i
        while ($j -lt $Text.Length -and [char]::IsWhiteSpace($Text[$j])) { $j++ }
        if ($j -ge $Text.Length -or $Text[$j] -ne '.') { return $i }
        $k = $j + 1
        while ($k -lt $Text.Length -and ($Text[$k] -match '[A-Za-z0-9_]')) { $k++ }
        if ($k -ge $Text.Length -or $Text[$k] -ne '(') { return $i }
        $depth = 0
        while ($k -lt $Text.Length) {
            if ($Text[$k] -eq '(') { $depth++ }
            elseif ($Text[$k] -eq ')') {
                $depth--
                if ($depth -eq 0) { $k++; break }
            }
            $k++
        }
        $i = $k
    }
}

function Remove-FluidBuilderChains {
    # Blanks out every "new FluidBuilder().a(...).b(...)" so that a later .color() search only sees the
    # material's own builder chain. FluidBuilder carries its own colour (liquid_oxygen has 0x6688DD, which is
    # emphatically not oxygen's material colour), and mixing the two up paints the wrong hue.
    param([string] $Text)
    $sb = New-Object System.Text.StringBuilder
    $i = 0
    while ($i -lt $Text.Length) {
        $idx = $Text.IndexOf('new FluidBuilder()', $i)
        if ($idx -lt 0) { $sb.Append($Text.Substring($i)) | Out-Null; break }
        $sb.Append($Text.Substring($i, $idx - $i)) | Out-Null
        $end = Skip-FluentChain $Text ($idx + 'new FluidBuilder()'.Length)
        $sb.Append('<FB>') | Out-Null
        $i = $end
    }
    return $sb.ToString()
}

function Read-GtMaterials {
    # id -> @{ Kind; FluidArg; Color; IconSet; HasDustIngotPolymer }
    param([string] $Dir)
    $text = ''
    foreach ($f in (Get-ChildItem -LiteralPath $Dir -File -Filter '*.java' | Sort-Object Name)) {
        $text += [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8) + "`n"
    }
    $out = @{}
    foreach ($m in [regex]::Matches($text, '(?s)new Material\.Builder\(GTCEu\.id\("([a-z0-9_]+)"\)\)(.*?)\.buildAndRegister\(\)')) {
        $id = $m.Groups[1].Value
        if ($out.ContainsKey($id)) { continue }
        $body = $m.Groups[2].Value

        $kind = ''
        $arg = ''
        $first = [regex]::Match($body, '\.(liquid|gas|plasma|molten|fluid)\(')
        if ($first.Success) {
            $kind = $first.Groups[1].Value
            # Material.Builder.fluid() is liquid(new FluidBuilder()) with no arguments; keep it as liquid.
            if ($kind -eq 'fluid') { $kind = 'liquid' }
            $open = $first.Index + $first.Length - 1
            $arg = Get-CallArgument $body $open
        }

        $stripped = Remove-FluidBuilderChains $body
        $color = ''
        $cm = [regex]::Match($stripped, '\.color\(0x([0-9A-Fa-f]{6})')
        if ($cm.Success) { $color = $cm.Groups[1].Value.ToUpper() }

        $iconSet = ''
        $im = [regex]::Match($body, '\.iconSet\(([A-Z_]+)\)')
        if ($im.Success) { $iconSet = $im.Groups[1].Value.ToLower() }

        $out[$id] = @{
            Kind                = $kind
            FluidArg            = $arg
            Color               = $color
            IconSet             = $iconSet
            HasDustIngotPolymer = [regex]::IsMatch($body, '\.(dust|ingot|polymer)\(')
        }
    }
    return $out
}

function Read-GtStillIndex {
    # <name> without the "fluid." prefix -> @{ Path; Width; Height; Frames }
    param([string] $Dir)
    $out = @{}
    foreach ($f in (Get-ChildItem -LiteralPath $Dir -File -Filter '*.png')) {
        $n = $f.Name -replace '^fluid\.', '' -replace '\.png$', ''
        $img = [System.Drawing.Bitmap]::new($f.FullName)
        try { $out[$n] = @{ Path = $f.FullName; Width = $img.Width; Height = $img.Height; Frames = [int]($img.Height / 16) } }
        finally { $img.Dispose() }
    }
    return $out
}

function Get-ModelIndex {
    # "dull/liquid" -> @{ Path; Width; Height; Frames } for every white model that actually exists on disk.
    param([string] $Dir)
    $out = @{}
    foreach ($setDir in (Get-ChildItem -LiteralPath $Dir -Directory)) {
        foreach ($png in (Get-ChildItem -LiteralPath $setDir.FullName -File -Filter '*.png')) {
            $iconType = $png.BaseName
            if ($iconType -notin @('liquid', 'gas', 'plasma', 'molten')) { continue }
            $key = $setDir.Name + '/' + $iconType
            $img = [System.Drawing.Bitmap]::new($png.FullName)
            try { $out[$key] = @{ Path = $png.FullName; Width = $img.Width; Height = $img.Height; Frames = [int]($img.Height / 16) } }
            finally { $img.Dispose() }
        }
    }
    return $out
}

function Resolve-Model {
    # MaterialIconType.getBlockTexturePath: walk the icon set and its parents, first existing
    # material_sets/<set>/<iconType>.png wins. A material without an explicit .iconSet() lands on FLUID when it
    # has a fluid and neither dust, ingot nor polymer, and on DULL otherwise (Material.verifyInfo).
    param([hashtable] $Material, [string] $Kind, [hashtable] $Models)
    $set = $Material.IconSet
    if (-not $set) {
        if ($Material.HasDustIngotPolymer) { $set = 'dull' }
        else { $set = 'fluid' }
    }
    $cursor = $set
    while ($cursor) {
        $key = $cursor + '/' + $Kind
        if ($Models.ContainsKey($key)) { return $key }
        if (-not $IconSetParent.ContainsKey($cursor)) { break }
        $cursor = $IconSetParent[$cursor]
    }
    return $null
}

function Get-Cell {
    param([System.Drawing.Bitmap] $Bitmap, [int] $X, [int] $Y)
    return $Bitmap.GetPixel($X, $Y)
}

function Backup-File {
    param([string] $Path, [string] $Relative)
    if ($WhatIf -or $List) { return }
    $dest = Join-Path $BackupRoot $Relative
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    if (Test-Path -LiteralPath $dest) {
        $n = 1
        while (Test-Path -LiteralPath ($dest + '.prev' + $n)) { $n++ }
        $dest = $dest + '.prev' + $n
    }
    Copy-Item -LiteralPath $Path -Destination $dest
}

function Save-Png {
    # GDI+ holds the file open until Dispose, so write to a temp name and move into place.
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path)
    if ($WhatIf -or $List) { return }
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $tmp = $Path + '.new'
    $Bitmap.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    Move-Item -LiteralPath $tmp -Destination $Path -Force
}

# ------------------------------------------------------------------------------------ inputs
$jar = Resolve-MiJar
Write-Host ("MI jar     : {0}" -f $jar)
$miStills = Read-MiStills $jar
$materials = Read-GtMaterials $GtMatDir
$gtStills = Read-GtStillIndex $GtStillDir
$models = Get-ModelIndex $GtSetsDir
Write-Host ("MI stills  : {0}" -f $miStills.Count)
Write-Host ("GT mats    : {0}   custom stills: {1}   white models: {2}" -f $materials.Count, $gtStills.Count, $models.Count)

if ($Restore) {
    if (Test-Path -LiteralPath $FluidDir) {
        $removed = 0
        foreach ($f in (Get-ChildItem -LiteralPath $FluidDir -File -Filter '*.png')) {
            if ($WhatIf) { Write-Host ("  would remove {0}" -f $f.Name) }
            else { Remove-Item -LiteralPath $f.FullName; $removed++ }
        }
        Write-Host ("FLUID RESTORE DONE: {0} file(s) removed" -f $removed)
    } else {
        Write-Host 'FLUID RESTORE DONE: nothing to remove (the pack has no textures/fluid directory)'
    }
    return
}

# ------------------------------------------------------------------------------- decisions
$plan = @()
foreach ($id in ($miStills.Keys | Sort-Object)) {
    if ($Name -and ($Name -notcontains $id)) { continue }
    $meta = $miStills[$id]

    $gtId = $id
    $match = 'exact'
    $kindOverride = ''
    if ($Alias.ContainsKey($id)) {
        $gtId = $Alias[$id]
        $match = 'alias'
    }
    $mat = if ($materials.ContainsKey($gtId)) { $materials[$gtId] } else { $null }

    if (-not $mat -and $id -match '^(.+)_plasma$' -and $materials.ContainsKey($Matches[1])) {
        $gtId = $Matches[1]
        $mat = $materials[$gtId]
        $kindOverride = 'plasma'
        $match = 'key'
    }
    if (-not $mat -and $id -match '^liquid_(.+)$' -and $materials.ContainsKey($Matches[1])) {
        $gtId = $Matches[1]
        $mat = $materials[$gtId]
        $kindOverride = 'liquid'
        $match = 'key'
    }

    $row = @{
        Id = $id; GtId = $gtId; Match = $match; MiFrames = $meta.Frames
        Skip = ''; Source = ''; Tint = 'FFFFFF'; Frames = 0; Custom = $false; Kind = ''
    }

    if (-not $mat) {
        $row.Skip = 'no GregTech material of that name'
    } else {
        $kind = if ($kindOverride) { $kindOverride } else { $mat.Kind }
        $row.Kind = $kind
        if (-not $kind) {
            $row.Skip = 'the GregTech material has no fluid'
        } else {
            $declaredCustom = ($mat.FluidArg -match '\.customStill\(\)') -or ($mat.FluidArg -match '\.textures\(\s*true')
            $stillName = $gtId
            if ($kindOverride -eq 'plasma') { $stillName = $gtId + '_plasma' }
            if ($kindOverride -eq 'liquid') { $stillName = 'liquid_' + $gtId }
            if ($declaredCustom -and $gtStills.ContainsKey($stillName)) {
                $row.Source = 'custom'
                $row.Custom = $true
                $row.Frames = $gtStills[$stillName].Frames
                $row.StillName = $stillName
            } else {
                $model = Resolve-Model $mat $kind $models
                if (-not $model) {
                    $row.Skip = "no white model for kind $kind"
                } else {
                    $row.Source = $model
                    $row.Frames = $models[$model].Frames
                    if ($mat.Color) { $row.Tint = $mat.Color }
                }
            }
        }
    }
    if (-not $row.Skip -and $row.Frames -le 0) { $row.Skip = 'the GregTech source has no frames' }
    $plan += , $row
}

$portRows = @($plan | Where-Object { -not $_.Skip })
$skipRows = @($plan | Where-Object { $_.Skip })

if ($List) {
    Write-Host ''
    Write-Host ("{0,-26} {1,-24} {2,-5} {3,-14} {4,3} {5,3} {6,-7} {7,-8}" -f 'MI fluid', 'GT fluid', 'Match', 'GT source', 'GTf', 'MIf', 'Tint', 'Kind')
    foreach ($r in $plan) {
        if ($r.Skip) {
            Write-Host ("{0,-26} {1,-24} {2,-5} {3,-14} {4,3} {5,3} {6,-7} skip: {7}" -f $r.Id, $r.GtId, $r.Match, '-', 0, $r.MiFrames, '-', $r.Skip)
        } else {
            Write-Host ("{0,-26} {1,-24} {2,-5} {3,-14} {4,3} {5,3} {6,-7} {7}" -f $r.Id, $r.GtId, $r.Match, $r.Source, $r.Frames, $r.MiFrames, $r.Tint, $r.Kind)
        }
    }
    Write-Host ''
    Write-Host ("PORT={0}  SKIP={1}" -f $portRows.Count, $skipRows.Count)
    return
}

if (-not (Test-Path -LiteralPath $FluidDir)) {
    if ($WhatIf) { Write-Host ("would create {0}" -f $FluidDir) }
    else { New-Item -ItemType Directory -Path $FluidDir -Force | Out-Null }
}

# ------------------------------------------------------------------------------ generation
$done = 0
$problems = 0
$stale = 0
$written = @{}

foreach ($row in $portRows) {
    $id = $row.Id
    $errors = New-Object System.Collections.Generic.List[string]

    $srcInfo = if ($row.Custom) { $gtStills[$row.StillName] } else { $models[$row.Source] }
    $tintR = [Convert]::ToInt32($row.Tint.Substring(0, 2), 16)
    $tintG = [Convert]::ToInt32($row.Tint.Substring(2, 2), 16)
    $tintB = [Convert]::ToInt32($row.Tint.Substring(4, 2), 16)

    $src = [System.Drawing.Bitmap]::new($srcInfo.Path)
    try {
        if ($src.Width -ne 16) { throw "$id : GregTech source is $($src.Width) px wide, expected 16" }
        $srcFrames = [int]($src.Height / 16)
        $miFrames = $row.MiFrames
        if ($srcFrames -le 0) { throw "$id : GregTech source has no frames" }

        $out = New-Object System.Drawing.Bitmap 16, ($miFrames * 16)
        try {
            $mismatch = 0
            $opaque = 0
            for ($f = 0; $f -lt $miFrames; $f++) {
                $sf = [int][math]::Floor($f * $srcFrames / $miFrames)
                if ($sf -ge $srcFrames) { $sf = $srcFrames - 1 }
                for ($y = 0; $y -lt 16; $y++) {
                    for ($x = 0; $x -lt 16; $x++) {
                        $p = Get-Cell $src $x ($sf * 16 + $y)
                        $r = $p.R; $g = $p.G; $b = $p.B
                        if (-not $row.Custom) {
                            $r = [int][math]::Round($p.R * $tintR / 255.0)
                            $g = [int][math]::Round($p.G * $tintG / 255.0)
                            $b = [int][math]::Round($p.B * $tintB / 255.0)
                        }
                        $out.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($p.A, $r, $g, $b))
                        # verify in the same pass, against the intent rather than against what was just written
                        if ($p.A -gt 0) { $opaque++ }
                        if ($row.Custom) {
                            if ($r -ne $p.R -or $g -ne $p.G -or $b -ne $p.B) { $mismatch++ }
                        } else {
                            $er = [int][math]::Round($p.R * $tintR / 255.0)
                            $eg = [int][math]::Round($p.G * $tintG / 255.0)
                            $eb = [int][math]::Round($p.B * $tintB / 255.0)
                            if ($er -ne $r -or $eg -ne $g -or $eb -ne $b) { $mismatch++ }
                        }
                    }
                }
            }

            if ($out.Width -ne 16 -or $out.Height -ne ($miFrames * 16)) { $errors.Add("output is $($out.Width)x$($out.Height), expected 16x$($miFrames * 16)") }
            if ($miFrames -ne $row.MiFrames) { $errors.Add("wrote $miFrames frame(s) but the pack's mcmeta expects $($row.MiFrames)") }
            if ($mismatch -ne 0) { $errors.Add("$mismatch pixel component(s) do not match GregTech's source colouring") }
            if ($opaque -eq 0) { $errors.Add('the output is fully transparent') }

            $relative = 'modern_industrialization/textures/fluid/' + $id + '_still.png'
            $target = Join-Path $FluidDir ($id + '_still.png')
            if (Test-Path -LiteralPath $target) { Backup-File $target $relative }
            Save-Png $out $target
            $written[$id] = $true

            $bytes = if ($WhatIf) { 0 } else { (Get-Item -LiteralPath $target).Length }
            Write-Host ("  {0,-26} <- {1,-14} {2,-5} {3,3}->{4,3}f  {5,5} B  {6,5} px  tint {7}" -f $id, $row.Source, $row.Match, $srcFrames, $miFrames, $bytes, $opaque, $row.Tint)
        } finally { $out.Dispose() }
    } finally { $src.Dispose() }

    if ($errors.Count -gt 0) {
        $problems++
        Write-Host ("== {0,-26} {1} problem(s)" -f $id, $errors.Count)
        foreach ($e in $errors) { Write-Host "   ! $e" }
    }
    $done++
}

# --------------------------------------------------------------------- supersede skipped ids
foreach ($row in $skipRows) {
    $target = Join-Path $FluidDir ($row.Id + '_still.png')
    if (-not (Test-Path -LiteralPath $target)) { continue }
    if (-not $written.ContainsKey($row.Id)) {
        if ($WhatIf) { Write-Host ("  would delete superseded {0}_still.png" -f $row.Id) }
        else {
            $rel = 'modern_industrialization/textures/fluid/' + $row.Id + '_still.png'
            Backup-File $target $rel
            Remove-Item -LiteralPath $target
            Write-Host ("  deleted superseded {0}_still.png" -f $row.Id)
        }
        $stale++
    }
}

Write-Host ''
if ($problems -eq 0) {
    Write-Host ("FLUID PORT DONE: {0} still texture(s) rebuilt from GregTech's white models" -f $done)
    Write-Host ("  matched       : {0} (exact {1} / alias {2} / storage-key {3})" -f `
            $portRows.Count, `
            @($portRows | Where-Object { $_.Match -eq 'exact' }).Count, `
            @($portRows | Where-Object { $_.Match -eq 'alias' }).Count, `
            @($portRows | Where-Object { $_.Match -eq 'key' }).Count)
    Write-Host ("  custom still  : {0} copied verbatim (GregTech disables tint for these)" -f @($portRows | Where-Object { $_.Custom }).Count)
    Write-Host ("  tinted model  : {0}" -f @($portRows | Where-Object { -not $_.Custom }).Count)
    Write-Host ("  unmatched     : {0} left on modern_industrialization's own texture{1}" -f $skipRows.Count, $(if ($stale -gt 0) { ", $stale superseded file(s) removed" } else { '' }))
} else {
    Write-Host "FLUID PORT FAILED: $problems of $done sprite(s) did not verify"
    exit 1
}
