# Convert MI item textures to GregTech shapes.
#
# GregTech ships its item art as grayscale masks under
#   assets/gtceu/textures/item/material_sets/<set>/<shape>.png
# and tints them per material at runtime, which a resource pack cannot reproduce for another
# mod's items. So each MI item is rebuilt as: GregTech's shape silhouette, recoloured with
# the average colour of the MI texture it replaces. That keeps MI's material palette (copper
# stays orange, aluminium stays blue-grey) while adopting GregTech's shapes.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/convert-item-textures.ps1
#   ... -WhatIf     report the plan without writing anything

[CmdletBinding()]
param(
    [string]$RepoRoot = '',
    [switch]$WhatIf
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

if ([string]::IsNullOrWhiteSpace($RepoRoot)) {
    $here = $PSScriptRoot
    if ([string]::IsNullOrWhiteSpace($here)) { $here = Split-Path -Parent $MyInvocation.MyCommand.Definition }
    $RepoRoot = Split-Path -Parent $here
}
$RepoRoot = (Resolve-Path $RepoRoot).Path

$ItemDir  = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$GtSets   = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/item/material_sets'
$CtmiItem = Join-Path $RepoRoot '.refer/CTMI/assets/modern_industrialization/textures/item'

if (-not (Test-Path $GtSets))   { throw "GregTech material_sets not found: $GtSets" }
if (-not (Test-Path $CtmiItem)) { throw "CTMI item textures not found: $CtmiItem" }

# Seed the target directory from CTMI on every run. The converter needs the pristine MI
# textures present both as the source of each material's colour and as the set of items to
# convert; re-running it on already-converted output would sample the tinted result and
# darken the palette a little more each time.
if (-not (Test-Path $ItemDir)) { New-Item -ItemType Directory -Path $ItemDir -Force | Out-Null }

$source = @(Get-ChildItem $CtmiItem -File -Filter '*.png')
Copy-Item (Join-Path $CtmiItem '*.png') $ItemDir -Force

# Animation metadata has to travel with its texture. CTMI ships singularity.png as a strip
# plus a .png.mcmeta declaring the frame timing; seeding only the PNG leaves the strip in
# place but tells the game nothing about how to play it, so the item renders as a single
# frozen frame. Copy every .mcmeta through unchanged.
$metaCount = 0
foreach ($mc in (Get-ChildItem $CtmiItem -File -Filter '*.mcmeta' -ErrorAction SilentlyContinue)) {
    Copy-Item -LiteralPath $mc.FullName -Destination (Join-Path $ItemDir $mc.Name) -Force
    $metaCount++
}

Write-Host "seeded $($source.Count) MI item texture(s) and $metaCount animation metadata file(s) from CTMI"

# ---------------------------------------------------------------- shape mapping
#
# MI suffix -> the GregTech shape file that should replace it. Only entries listed here are
# converted; anything absent is left untouched, as the user asked.

$ShapeMap = [ordered]@{
    'dust'          = 'dust'
    'tiny_dust'     = 'dust_tiny'
    'crushed_dust'  = 'crushed'
    'plate'         = 'plate'
    'large_plate'   = 'plate_dense'
    'double_ingot'  = 'ingot_double'
    'ingot'         = 'ingot'
    'hot_ingot'     = 'ingot_hot'
    'nugget'        = 'nugget'
    'rod'           = 'rod'
    'gear'          = 'gear'
    'ring'          = 'ring'
    'bolt'          = 'bolt'
    'wire'          = 'wire_fine'
    'fine_wire'     = 'wire_fine'
    'rotor'         = 'rotor'
    'curved_plate'  = 'plate'
    'blade'         = 'turbine_blade'
    'drill_head'    = 'tool_head_drill'
}

# Which GregTech material set to draw a shape from. GregTech organises by surface finish, so
# dusty things come from "dull", shiny metals from "shiny", gems from "gem_*", and so on.
#
# MI suffix -> GT set name.
$SetForShape = [ordered]@{
    'dust'          = 'dull'
    'tiny_dust'     = 'dull'
    'crushed_dust'  = 'dull'
    'plate'         = 'metallic'
    'large_plate'   = 'metallic'
    'double_ingot'  = 'metallic'
    'ingot'         = 'metallic'
    'hot_ingot'     = 'metallic'
    'nugget'        = 'metallic'
    'rod'           = 'metallic'
    'gear'          = 'shiny'
    'ring'          = 'shiny'
    'bolt'          = 'shiny'
    'wire'          = 'shiny'
    'fine_wire'     = 'shiny'
    'rotor'         = 'shiny'
    'curved_plate'  = 'metallic'
    'blade'         = 'shiny'
    'drill_head'    = 'shiny'
}

# MI materials that are not metals, so a non-metal GregTech set reads better.
#   suffix-less material name -> forced GT set
$SetForMaterial = [ordered]@{
    'brick'        = 'rough'
    'fire_clay'    = 'rough'
    'carbon'       = 'rough'
    'coal'         = 'lignite'
    'lignite_coal' = 'lignite'
    'coke'         = 'rough'
    'diamond'      = 'diamond'
    'emerald'      = 'emerald'
    'lapis'        = 'lapis'
    'quartz'       = 'quartz'
    'ruby'         = 'ruby'
    'salt'         = 'fine'
    'sulfur'       = 'fine'
    'redstone'     = 'fine'
    'bauxite'      = 'dull'
    'monazite'     = 'dull'
    'manganese'    = 'dull'
    'neodymium'    = 'dull'
    'yttrium'      = 'dull'
    'plutonium'    = 'dull'
    'uranium'      = 'dull'
    'uranium_235'  = 'dull'
    'uranium_238'  = 'dull'
    'le_uranium'   = 'dull'
    'he_uranium'   = 'dull'
    'le_mox'       = 'dull'
    'he_mox'       = 'dull'
    'silicon'      = 'dull'
    'soldering_alloy' = 'dull'
    'uncooked_steel'  = 'dull'
    'battery_alloy'   = 'dull'
    'blastproof_alloy'= 'dull'
    'nuclear_alloy'   = 'dull'
}

# MI names its raw ores "raw_<material>" (a prefix, not a suffix) and GregTech has a
# matching raw_ore shape, so these are handled by a separate pass.
$RawOreSet = 'dull'

# ---------------------------------------------------------------- helpers

function Get-GtShapePath {
    <# Resolve a GregTech shape file for a given set, with fallbacks across sets. #>
    param(
        [Parameter(Mandatory)][string]$Set,
        [Parameter(Mandatory)][string]$Shape
    )
    $candidates = @($Set, 'dull', 'metallic', 'shiny', 'bright', 'rough', 'fine')
    foreach ($s in $candidates) {
        $p = Join-Path $GtSets "$s/$Shape.png"
        if (Test-Path $p) { return $p }
    }
    return $null
}

function Get-AverageColor {
    <#
      Average colour of the opaque pixels in a texture. This is the MI material colour that
      the GregTech silhouette gets painted with.
    #>
    param([Parameter(Mandatory)][string]$Path)

    $img = [System.Drawing.Bitmap]::FromFile($Path)
    $r = 0; $g = 0; $b = 0; $n = 0
    for ($y = 0; $y -lt $img.Height; $y++) {
        for ($x = 0; $x -lt $img.Width; $x++) {
            $c = $img.GetPixel($x, $y)
            if ($c.A -lt 16) { continue }
            $r += $c.R; $g += $c.G; $b += $c.B; $n++
        }
    }
    $img.Dispose()
    if ($n -eq 0) { return @{ R = 255; G = 255; B = 255 } }
    return @{ R = [int]($r / $n); G = [int]($g / $n); B = [int]($b / $n) }
}

function New-TintedShape {
    <#
      Paint a GregTech grayscale shape with a material colour.

      The shape's luminance drives the tint ramp so GregTech's shading and highlights
      survive, but the ramp is normalised against the shape's own mean luminance first.
      Without that step the result comes out uniformly darker than the MI texture it
      replaces (the masks average well below mid-grey), and the whole set would read as
      muddier than the originals. Alpha is taken from the shape, so silhouettes and any
      cut-out detail are preserved.
    #>
    param(
        [Parameter(Mandatory)][string]$ShapePath,
        [Parameter(Mandatory)][hashtable]$Color,
        [Parameter(Mandatory)][string]$OutPath
    )

    $shape = [System.Drawing.Bitmap]::FromFile($ShapePath)
    $w = $shape.Width; $h = $shape.Height

    # Mean luminance of the opaque pixels, used to normalise the ramp.
    $sum = 0.0; $n = 0
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $c = $shape.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $sum += ($c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114)
            $n++
        }
    }
    $mean = if ($n -gt 0) { $sum / $n } else { 128.0 }
    if ($mean -lt 1) { $mean = 1 }

    $bmp = New-Object System.Drawing.Bitmap $w, $h, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $c = $shape.GetPixel($x, $y)
            if ($c.A -eq 0) {
                $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                continue
            }

            # Normalised luminance: 1.0 means "as bright as this shape normally is".
            $lum = ($c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114) / $mean

            # Compress mildly so highlights do not blow out and shadows stay visible.
            $scale = 0.70 + 0.30 * $lum
            if ($scale -gt 1.15) { $scale = 1.15 }

            $r = [math]::Min(255, [int]($Color.R * $scale))
            $g = [math]::Min(255, [int]($Color.G * $scale))
            $b = [math]::Min(255, [int]($Color.B * $scale))

            $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
        }
    }

    $dir = Split-Path -Parent $OutPath
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $bmp.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    $shape.Dispose()
}

# ---------------------------------------------------------------- plan

# Match "<material>_<shape>", longest suffix first so tiny_dust wins over dust.
$suffixes = $ShapeMap.Keys | Sort-Object { $_.Length } -Descending

$plan = New-Object System.Collections.Generic.List[object]
foreach ($f in (Get-ChildItem $ItemDir -File -Filter '*.png')) {
    $name = $f.BaseName

    # "raw_<material>" is a prefix form; map it to GregTech's raw_ore shape.
    if ($name -match '^raw_(.+)$') {
        $src = Get-GtShapePath -Set $RawOreSet -Shape 'raw_ore'
        if ($src) {
            $plan.Add([pscustomobject]@{
                File     = $f.FullName
                Name     = $name
                Material = $matches[1]
                Shape    = 'raw_ore'
                Set      = $RawOreSet
                Source   = $src
            })
        }
        continue
    }

    $shapeKey = $null
    $material = $null
    foreach ($s in $suffixes) {
        if ($name.EndsWith("_$s")) {
            $shapeKey = $s
            $material = $name.Substring(0, $name.Length - $s.Length - 1)
            break
        }
    }
    if (-not $shapeKey) { continue }

    $shape = $ShapeMap[$shapeKey]
    $set = if ($SetForMaterial.Contains($material)) { $SetForMaterial[$material] } else { $SetForShape[$shapeKey] }
    $src = Get-GtShapePath -Set $set -Shape $shape
    if (-not $src) { continue }

    $plan.Add([pscustomobject]@{
        File     = $f.FullName
        Name     = $name
        Material = $material
        Shape    = $shape
        Set      = $set
        Source   = $src
    })
}

Write-Host "MI item textures      : $((Get-ChildItem $ItemDir -File -Filter '*.png').Count)"
Write-Host "convertible by shape  : $($plan.Count)"
Write-Host "left untouched        : $((Get-ChildItem $ItemDir -File -Filter '*.png').Count - $plan.Count)"
Write-Host ''

if ($WhatIf) {
    $plan | Group-Object Set | Sort-Object Name | ForEach-Object {
        Write-Host "  set $($_.Name): $($_.Count) item(s)"
    }
    Write-Host ''
    Write-Host 'Sample mapping:'
    $plan | Select-Object -First 30 | ForEach-Object {
        Write-Host ("  {0,-34} -> {1}/{2}.png" -f $_.Name, $_.Set, $_.Shape)
    }
    Write-Host ''
    Write-Host 'Set -WhatIf was given; nothing was written.'
    exit 0
}

# ---------------------------------------------------------------- convert

$done = 0
$failed = 0
foreach ($item in $plan) {
    try {
        $color = Get-AverageColor -Path $item.File
        New-TintedShape -ShapePath $item.Source -Color $color -OutPath $item.File
        $done++
    } catch {
        $failed++
        Write-Warning "failed: $($item.Name) -- $($_.Exception.Message)"
    }
}

Write-Host "converted : $done"
Write-Host "failed    : $failed"
Write-Host 'Done.'
