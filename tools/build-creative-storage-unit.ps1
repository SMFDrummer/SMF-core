# Rebuilds modern_industrialization:creative_storage_unit as GregTech's gtceu:creative_energy.
#
# GregTech's creative energy block is the MAX voltage casing with an emissive "energy emitter" glyph
# on every face:
#
#   assets/gtceu/models/block/machine/creative_energy.json
#     parent  gtceu:block/machine/template/sided/single
#     bottom  gtceu:block/casings/voltage/max/bottom
#     top     gtceu:block/casings/voltage/max/top
#     side    gtceu:block/casings/voltage/max/side      <- 16x160, ten frames
#     overlay gtceu:block/void                          (no face overlay at all)
#     overlay_emissive gtceu:block/overlay/machine/overlay_energy_emitter
#
# ... and sided/single points every one of the six faces at those same two slots, so the emitter is
# drawn full-bright on all six sides on top of the casing.
#
# The model has to be cutout, not solid: GregTech's emitter sheet is 192 black pixels with alpha 0
# plus 64 glyph pixels, and the solid layer ignores alpha entirely, so the emitter quad would paint
# the whole face black and bury the (animated) casing underneath.  Cutout alpha-tests the quad, so
# only the glyph survives and the casing shows through everywhere else.
#
# MI's block is a plain cube (cube_bottom_top, side + top, bottom reuses top), so this script copies
# the three GregTech textures verbatim and writes a two element model: the casing cube, plus the
# emitter cube with neoforge_data light 15 / shade false.  A plain model (no loader) still bakes into
# a usable item model, so the held block shows the emitter too, exactly like GregTech's item model
# which is just the machine model.
#
# Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-creative-storage-unit.ps1 [-WhatIf]

param([switch]$WhatIf)

$ErrorActionPreference = 'Stop'
$RepoRoot   = Split-Path -Parent $PSScriptRoot
$GtTextures = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block'
$PackRoot   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$Assets     = Join-Path $PackRoot 'assets/modern_industrialization'
$BackupRoot = Join-Path $env:TEMP 'creative-storage-unit-before/pack'
$Utf8       = New-Object System.Text.UTF8Encoding($false)

$errors = New-Object System.Collections.ArrayList
function Add-Error { param([string]$Message) [void]$errors.Add($Message) }
function Get-Md5 { param([string]$Path) return (Get-FileHash -LiteralPath $Path -Algorithm MD5).Hash }

function Backup-File {
    param([string]$Path, [string]$Rel)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $dest = Join-Path $BackupRoot $Rel
    if (Test-Path -LiteralPath $dest) { return }
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $dest -Force
}

function Assert-Source {
    param([string]$Rel, [int]$Size, [string]$Md5)
    $path = Join-Path $GtTextures $Rel
    if (-not (Test-Path -LiteralPath $path)) { Add-Error "missing GregTech asset: $Rel"; return $null }
    $len = (Get-Item -LiteralPath $path).Length
    if ($len -ne $Size) { Add-Error ("{0}: {1} B, expected {2}" -f $Rel, $len, $Size); return $null }
    $hash = Get-Md5 $path
    if ($hash -ne $Md5) { Add-Error ("{0}: MD5 {1}, expected {2}" -f $Rel, $hash, $Md5); return $null }
    return $path
}

$Id = 'creative_storage_unit'

# side (animated) / top / emitter, pinned by size and hash
$side    = Assert-Source 'casings/voltage/max/side.png'                            1286 '9E2E7A97D1B9B1C210E8F9EC81250DC5'
$sideMc  = Assert-Source 'casings/voltage/max/side.png.mcmeta'                      587 '49E402ACEC33DC65789781D17A97D2FA'
$top     = Assert-Source 'casings/voltage/max/top.png'                              445 '4F3679D9BEAC90CDB4E7B3B4719EEFE2'
$emitter = Assert-Source 'overlay/machine/overlay_energy_emitter.png'              255 '2DC94043FC26528B35921E64068EEE53'

# The two layer model.  Element 0 is the casing, element 1 is the emitter drawn full bright on all
# six faces -- the same shape GregTech's sided/single template produces for creative_energy.
$model = @'
{
  "parent": "minecraft:block/block",
  "render_type": "minecraft:cutout",
  "textures": {
    "particle": "modern_industrialization:block/creative_storage_unit",
    "top": "modern_industrialization:block/creative_storage_unit_top",
    "side": "modern_industrialization:block/creative_storage_unit",
    "emitter": "modern_industrialization:block/creative_storage_unit_emitter"
  },
  "elements": [
    {
      "from": [0, 0, 0],
      "to": [16, 16, 16],
      "faces": {
        "down":  { "uv": [0, 0, 16, 16], "texture": "#top", "cullface": "down" },
        "up":    { "uv": [0, 0, 16, 16], "texture": "#top", "cullface": "up" },
        "north": { "uv": [0, 0, 16, 16], "texture": "#side", "cullface": "north" },
        "south": { "uv": [0, 0, 16, 16], "texture": "#side", "cullface": "south" },
        "west":  { "uv": [0, 0, 16, 16], "texture": "#side", "cullface": "west" },
        "east":  { "uv": [0, 0, 16, 16], "texture": "#side", "cullface": "east" }
      }
    },
    {
      "from": [0, 0, 0],
      "to": [16, 16, 16],
      "shade": false,
      "neoforge_data": { "block_light": 15, "sky_light": 15 },
      "faces": {
        "down":  { "uv": [0, 0, 16, 16], "texture": "#emitter", "cullface": "down" },
        "up":    { "uv": [0, 0, 16, 16], "texture": "#emitter", "cullface": "up" },
        "north": { "uv": [0, 0, 16, 16], "texture": "#emitter", "cullface": "north" },
        "south": { "uv": [0, 0, 16, 16], "texture": "#emitter", "cullface": "south" },
        "west":  { "uv": [0, 0, 16, 16], "texture": "#emitter", "cullface": "west" },
        "east":  { "uv": [0, 0, 16, 16], "texture": "#emitter", "cullface": "east" }
      }
    }
  ]
}
'@

$copies = @(
    @{ Src = $side;    Out = 'textures/block/creative_storage_unit.png' },
    @{ Src = $sideMc;  Out = 'textures/block/creative_storage_unit.png.mcmeta' },
    @{ Src = $top;     Out = 'textures/block/creative_storage_unit_top.png' },
    @{ Src = $emitter; Out = 'textures/block/creative_storage_unit_emitter.png' }
)
$modelRel = "models/block/$Id.json"

Write-Host "== $Id  <- gtceu:creative_energy (MAX casing + energy emitter on every face)"

foreach ($item in $copies) {
    if ($null -eq $item.Src) { continue }
    $out = Join-Path $Assets $item.Out
    if ($WhatIf) { Write-Host ("   would copy {0,-56} {1,5} B" -f $item.Out, (Get-Item -LiteralPath $item.Src).Length); continue }
    $dir = Split-Path -Parent $out
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Backup-File -Path $out -Rel $item.Out
    Copy-Item -LiteralPath $item.Src -Destination $out -Force
    Write-Host ("   {0,-56} {1,5} B" -f $item.Out, (Get-Item -LiteralPath $out).Length)
}

$modelOut = Join-Path $Assets $modelRel
if ($WhatIf) {
    Write-Host "   would write $modelRel (two elements: casing + full-bright emitter)"
} else {
    $dir = Split-Path -Parent $modelOut
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Backup-File -Path $modelOut -Rel $modelRel
    [System.IO.File]::WriteAllText($modelOut, $model + "`n", $Utf8)
    Write-Host ("   {0,-56} {1,5} B" -f $modelRel, (Get-Item -LiteralPath $modelOut).Length)
}

# ---------------------------------------------------------------------------------------------
# verification
# ---------------------------------------------------------------------------------------------

if (-not $WhatIf) {
    foreach ($item in $copies) {
        if ($null -eq $item.Src) { continue }
        $out = Join-Path $Assets $item.Out
        if (-not (Test-Path -LiteralPath $out)) { Add-Error "missing output: $($item.Out)"; continue }
        if ((Get-Md5 $out) -ne (Get-Md5 $item.Src)) { Add-Error "$($item.Out) is not a byte copy of GregTech's asset" }
    }

    $sideOut = Join-Path $Assets 'textures/block/creative_storage_unit.png'
    if (Test-Path -LiteralPath $sideOut) {
        Add-Type -AssemblyName System.Drawing
        $bmp = [System.Drawing.Bitmap]::FromFile($sideOut)
        if ($bmp.Width -ne 16 -or $bmp.Height -ne 160) { Add-Error "creative_storage_unit.png is $($bmp.Width)x$($bmp.Height), expected 16x160 (ten frames)" }
        $bmp.Dispose()
    }
    if (-not (Test-Path -LiteralPath ($sideOut + '.mcmeta'))) { Add-Error 'creative_storage_unit.png.mcmeta is missing; the side would show a squashed strip' }

    if (Test-Path -LiteralPath $modelOut) {
        $json = [System.IO.File]::ReadAllText($modelOut)
        if ($json -notmatch '"render_type":\s*"minecraft:cutout"') { Add-Error 'the model must be cutout, or the emitter quad paints its transparent pixels black over the casing' }
        if ($json -notmatch '"neoforge_data"') { Add-Error 'the model lost the light override for the emitter' }
        if ($json -notmatch '"block_light": 15') { Add-Error 'the emitter is no longer full bright' }
        if (([regex]::Matches($json, '"from"')).Count -ne 2) { Add-Error 'the model should have exactly two elements' }
        if ($json -match 'gtceu:') { Add-Error 'the model must not reference gtceu: textures' }
        foreach ($slot in @('#top', '#side', '#emitter')) {
            if ($json -notmatch [regex]::Escape($slot)) { Add-Error "the model no longer uses $slot" }
        }
    } else { Add-Error "missing model: $modelRel" }

    $itemModel = Join-Path $Assets 'models/item/creative_storage_unit.json'
    if (Test-Path -LiteralPath $itemModel) {
        $json = [System.IO.File]::ReadAllText($itemModel)
        if ($json -match 'loader') { Add-Error 'the item model must stay a plain parent reference' }
    }
}

if ($errors.Count -gt 0) {
    Write-Host ''
    Write-Host 'CREATIVE STORAGE UNIT FAILED'
    foreach ($e in $errors) { Write-Host "   - $e" }
    exit 1
}

if ($WhatIf) { Write-Host ''; Write-Host 'CREATIVE STORAGE UNIT DRY RUN OK' }
else { Write-Host ''; Write-Host 'CREATIVE STORAGE UNIT DONE: MAX casing, ten frame side, emitter on all six faces' }
