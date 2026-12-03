<#
    build-electrolytic-cell.ps1

    Copies GregTech's electrolytic cell artwork into SMF Core and rebuilds the block around it.

    GregTech ships the cell as two blocks states, not one texture: `active=false` is a plain
    cube_all of casings/unique/electrolytic_cell, `active=true` swaps in electrolytic_cell_active,
    a 16x32 two frame strip that animates with {"interpolate": true, "frametime": 20}. The two
    frames differ only in the colour of the 176 glowing pixels -- olive yellow in frame 0,
    cyan teal in frame 1 -- so the cell breathes between the two colours while the machine runs.

    This script copies both textures verbatim, copies GregTech's .mcmeta verbatim (so the timing
    can never drift from the original), and writes the blockstate plus the two cube_all models.
    The block class (com.smf.core.blocks.ActiveCasingBlock) supplies the `active` property, and
    CraftingMultiblockActiveMembersMixin flips it while the large electrolyzer runs a recipe.

    Only files produced by THIS script live in the lists below. The resource pack ships no
    electrolytic cell assets on purpose: the mod owns this block, so the mod is the one source.

    Usage:
        powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-electrolytic-cell.ps1
        powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-electrolytic-cell.ps1 -WhatIf
#>
[CmdletBinding()]
param(
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$RepoRoot   = Split-Path -Parent $PSScriptRoot
$GtTextures = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/casings/unique'
$ModAssets  = Join-Path $RepoRoot 'src/main/resources/assets/smfcore'
$BackupRoot = Join-Path $env:TEMP 'electrolytic-cell-before/mod'
$Utf8       = New-Object System.Text.UTF8Encoding($false)

$Id        = 'electrolytic_cell'
$Ns        = 'smfcore'
$BasePng   = Join-Path $GtTextures "$Id.png"
$ActivePng = Join-Path $GtTextures "${Id}_active.png"
$MetaPng   = Join-Path $GtTextures "${Id}_active.png.mcmeta"
$BaseMd5   = '49DD12FC44450D487F9E659E6F3D2C9C'
$ActiveMd5 = '876E36DF1F3CAE0DB8C7617B580F91A9'

$BsPath    = Join-Path $ModAssets "blockstates/$Id.json"
$MdlPath   = Join-Path $ModAssets "models/block/$Id.json"
$LitMdlPath= Join-Path $ModAssets "models/block/${Id}_active.json"
$ItemPath  = Join-Path $ModAssets "models/item/$Id.json"
$TexPath   = Join-Path $ModAssets "textures/block/$Id.png"
$ActiveTex = Join-Path $ModAssets "textures/block/${Id}_active.png"
$MetaPath  = Join-Path $ModAssets "textures/block/${Id}_active.png.mcmeta"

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

function Get-PngSize {
    param([string]$Path)
    Add-Type -AssemblyName System.Drawing
    $img = [System.Drawing.Image]::FromFile($Path)
    try { return @($img.Width, $img.Height) } finally { $img.Dispose() }
}

function New-Blockstate {
    # Two states, exactly like GregTech: the idle cell and the running cell.
    $nl = "`r`n"
    $s  = "{${nl}"
    $s += "  `"variants`": {${nl}"
    $s += "    `"active=false`": { `"model`": `"${Ns}:block/$Id`" },${nl}"
    $s += "    `"active=true`": { `"model`": `"${Ns}:block/${Id}_active`" }${nl}"
    $s += "  }${nl}"
    $s += "}${nl}"
    return $s
}

function New-CubeModel {
    param([string]$TextureId)
    $nl = "`r`n"
    $s  = "{${nl}"
    $s += "  `"parent`": `"minecraft:block/cube_all`",${nl}"
    $s += "  `"textures`": {${nl}"
    $s += "    `"all`": `"${Ns}:block/$TextureId`"${nl}"
    $s += "  }${nl}"
    $s += "}${nl}"
    return $s
}

$errors = New-Object System.Collections.ArrayList

Assert-File $BasePng   'GregTech electrolytic cell texture'
Assert-File $ActivePng 'GregTech electrolytic cell active texture'
Assert-File $MetaPng   'GregTech electrolytic cell active .mcmeta'

$baseMd5   = (Get-FileHash -LiteralPath $BasePng   -Algorithm MD5).Hash
$activeMd5 = (Get-FileHash -LiteralPath $ActivePng -Algorithm MD5).Hash
if ($baseMd5   -ne $BaseMd5)   { throw "base texture changed: $baseMd5 (expected $BaseMd5)" }
if ($activeMd5 -ne $ActiveMd5) { throw "active texture changed: $activeMd5 (expected $ActiveMd5)" }

$baseSize   = Get-PngSize $BasePng
$activeSize = Get-PngSize $ActivePng
if ($baseSize[0] -ne 16 -or $baseSize[1] -ne 16) {
    throw "base texture is $($baseSize[0])x$($baseSize[1]), expected 16x16" }
if ($activeSize[0] -ne 16 -or $activeSize[1] -ne 32) {
    throw "active texture is $($activeSize[0])x$($activeSize[1]), expected 16x32 (two frames)" }

Write-Host "== $Id"
Write-Host "   GT base   : $baseMd5  $($baseSize[0])x$($baseSize[1])"
Write-Host "   GT active : $activeMd5  $($activeSize[0])x$($activeSize[1])  ($([int]($activeSize[1] / $activeSize[0])) frames)"

if ($WhatIf) {
    Write-Host "   [whatif] would write blockstate $BsPath"
    Write-Host "   [whatif] would write model      $MdlPath"
    Write-Host "   [whatif] would write model      $LitMdlPath"
    Write-Host "   [whatif] would copy base texture   -> $TexPath"
    Write-Host "   [whatif] would copy active texture -> $ActiveTex"
    Write-Host "   [whatif] would copy .mcmeta         -> $MetaPath"
    Write-Host ''
    Write-Host 'WHATIF DONE (nothing written)'
    exit 0
}

foreach ($p in @($BsPath, $MdlPath, $LitMdlPath, $ItemPath, $TexPath, $ActiveTex, $MetaPath)) {
    Backup-File $p (($p.Substring($ModAssets.Length).TrimStart('\', '/') -replace '\\', '/'))
}

$bsDir = Split-Path -Parent $BsPath
if (-not (Test-Path -LiteralPath $bsDir)) { New-Item -ItemType Directory -Path $bsDir -Force | Out-Null }

[System.IO.File]::WriteAllText($BsPath,     (New-Blockstate), $Utf8)
[System.IO.File]::WriteAllText($MdlPath,    (New-CubeModel $Id), $Utf8)
[System.IO.File]::WriteAllText($LitMdlPath, (New-CubeModel "${Id}_active"), $Utf8)

Copy-Item -LiteralPath $BasePng   -Destination $TexPath   -Force
Copy-Item -LiteralPath $ActivePng -Destination $ActiveTex -Force
# Copied, not rebuilt: the frametime and interpolation are GregTech's, and they stay GregTech's.
Copy-Item -LiteralPath $MetaPng   -Destination $MetaPath  -Force

# --- verification ---
$bsText   = Get-Content -LiteralPath $BsPath     -Raw
$mdlText  = Get-Content -LiteralPath $MdlPath    -Raw
$litText  = Get-Content -LiteralPath $LitMdlPath -Raw
$itemText = Get-Content -LiteralPath $ItemPath   -Raw

if ($bsText -notmatch 'active=false') { [void]$errors.Add("$Id : blockstate has no idle variant") }
if ($bsText -notmatch 'active=true')  { [void]$errors.Add("$Id : blockstate has no active variant") }
if ($bsText -match 'athena')          { [void]$errors.Add("$Id : blockstate still mentions athena") }
if ($bsText -notmatch [regex]::Escape("${Ns}:block/${Id}_active")) {
    [void]$errors.Add("$Id : blockstate active variant does not point at the animated model") }
if ($mdlText -notmatch [regex]::Escape("${Ns}:block/$Id")) {
    [void]$errors.Add("$Id : idle model does not sample ${Ns}:block/$Id") }
if ($litText -notmatch [regex]::Escape("${Ns}:block/${Id}_active")) {
    [void]$errors.Add("$Id : active model does not sample ${Ns}:block/${Id}_active") }
foreach ($pair in @(@('idle', $mdlText), @('active', $litText))) {
    if ($pair[1] -match 'loader|athena|gtceu:') {
        [void]$errors.Add("$Id : $($pair[0]) model must be a plain cube_all (no loader, no athena, no gtceu: textures)") }
}
if ($itemText -notmatch [regex]::Escape("${Ns}:block/$Id")) {
    [void]$errors.Add("$Id : item model does not inherit the idle block model") }
if ((Get-FileHash -LiteralPath $TexPath   -Algorithm MD5).Hash -ne $BaseMd5) {
    [void]$errors.Add("$Id : copied base texture is not the GregTech one") }
if ((Get-FileHash -LiteralPath $ActiveTex -Algorithm MD5).Hash -ne $ActiveMd5) {
    [void]$errors.Add("$Id : copied active texture is not the GregTech one") }
if ((Get-FileHash -LiteralPath $MetaPath  -Algorithm MD5).Hash -ne (Get-FileHash -LiteralPath $MetaPng -Algorithm MD5).Hash) {
    [void]$errors.Add("$Id : .mcmeta is not GregTech's own animation metadata") }

Write-Host "   blockstate : $((Get-Item -LiteralPath $BsPath).Length) B"
Write-Host "   models     : $((Get-Item -LiteralPath $MdlPath).Length) B + $((Get-Item -LiteralPath $LitMdlPath).Length) B"
Write-Host "   textures   : $((Get-Item -LiteralPath $TexPath).Length) B + $((Get-Item -LiteralPath $ActiveTex).Length) B"
Write-Host "   mcmeta     : $((Get-Item -LiteralPath $MetaPath).Length) B"

Write-Host ''
if ($errors.Count -gt 0) {
    foreach ($e in $errors) { Write-Host "x $e" }
    Write-Host 'ELECTROLYTIC CELL FAILED'
    exit 1
}
Write-Host "ELECTROLYTIC CELL DONE: $Id now uses GregTech's two frame glow, driven by the active blockstate"
exit 0
