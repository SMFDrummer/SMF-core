#requires -Version 5.1
<#
    build-pipe-casing.ps1

    Copies a GregTech pipe casing texture, byte for byte, over one of SMF Core's own pipe casings.

    These blocks are the simplest case in the whole project: GregTech's pipe casings are plain
    `cube_all` models sampling a plain 16x16 texture -- no tinted layer, no composite, no
    32x32 sheet, no .mcmeta. So "copy GregTech's" really is a file copy; nothing has to be
    re-coloured or flattened.

    The texture is written to two places on purpose:
      src/main/resources/assets/smfcore/textures/block/<id>.png   the mod's own art is replaced,
      run/resourcepacks/GregTech-Refreshed-SMF/...                so the pack still wins in game.
    Without the mod copy the block would snap back to SMF's old art whenever the pack is off.

    Only blocks produced by THIS script live in $Table.

    Usage:
        powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-pipe-casing.ps1
        powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-pipe-casing.ps1 -Name stainless_steel_machine_pipe_casing
        powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-pipe-casing.ps1 -WhatIf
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
$GtRoot     = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$ModAssets  = Join-Path $RepoRoot 'src/main/resources/assets/smfcore'
$PackAssets = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/smfcore'
$BackupRoot = Join-Path $env:TEMP 'pipe-casing-before'

$Table = [ordered]@{
    'steel_machine_pipe_casing' = @{
        # gtceu:block/casings/pipe/machine_casing_pipe_steel
        GtPath = 'textures/block/casings/pipe/machine_casing_pipe_steel.png'
        Md5    = 'CB44E2201ED3523067796DA4A3E50878'
        Size   = 509
    }
    'stainless_steel_machine_pipe_casing' = @{
        # gtceu:block/casings/pipe/machine_casing_pipe_tungstensteel
        GtPath = 'textures/block/casings/pipe/machine_casing_pipe_tungstensteel.png'
        Md5    = '53B6E4794A4BAD02E00666BAD24557CF'
        Size   = 513
    }
    'titanium_machine_pipe_casing' = @{
        # gtceu:block/casings/pipe/machine_casing_pipe_titanium
        GtPath = 'textures/block/casings/pipe/machine_casing_pipe_titanium.png'
        Md5    = '1B069887C7044942D5F5B4F82754DB97'
        Size   = 510
    }
}

function Assert-File {
    param([string]$Path, [string]$What)
    if (-not (Test-Path -LiteralPath $Path)) { throw "$What not found: $Path" }
}

function Backup-File {
    # The source root is part of the backup path; the same relative path exists under both the
    # mod and the pack, and folding them together silently drops one rollback copy.
    param([string]$Path, [string]$Root, [string]$Namespace)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $rel = $Path.Substring($Root.Length).TrimStart('\', '/') -replace '\\', '/'
    $dest = Join-Path (Join-Path $BackupRoot $Namespace) $rel
    if (Test-Path -LiteralPath $dest) { return }   # never overwrite a rollback copy
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $dest -Force
}

$targets = @()
if ($Name -ne '') {
    if (-not $Table.Contains($Name)) { throw "unknown pipe casing '$Name'; known: $($Table.Keys -join ', ')" }
    $targets = @($Name)
} else {
    $targets = @($Table.Keys)
}

$utf8 = New-Object System.Text.UTF8Encoding($false)
$errors = New-Object System.Collections.ArrayList

foreach ($id in $targets) {
    $spec = $Table[$id]
    $gtPng = Join-Path $GtRoot $spec.GtPath
    Assert-File $gtPng 'GregTech pipe casing texture'

    $gtSize = (Get-Item -LiteralPath $gtPng).Length
    $gtMd5  = (Get-FileHash -LiteralPath $gtPng -Algorithm MD5).Hash
    if ($gtSize -ne $spec.Size) { throw "GregTech texture size changed for '$id': $gtSize B (expected $($spec.Size))" }
    if ($gtMd5  -ne $spec.Md5)  { throw "GregTech texture changed for '$id': $gtMd5 (expected $($spec.Md5))" }

    $relTex   = "textures/block/$id.png"
    $modPng   = Join-Path $ModAssets $relTex
    $packPng  = Join-Path $PackAssets $relTex
    $bsPath   = Join-Path $ModAssets "blockstates/$id.json"
    $mdlPath  = Join-Path $ModAssets "models/block/$id.json"
    $itemPath = Join-Path $ModAssets "models/item/$id.json"

    Write-Host ""
    Write-Host "== $id"
    Write-Host "   GT source : $($spec.GtPath)  $gtSize B  $gtMd5"

    if ($WhatIf) {
        Write-Host "   [whatif] would copy it over $modPng"
        Write-Host "   [whatif] would copy it over $packPng"
        continue
    }

    Assert-File $modPng 'the mod texture to replace'
    Backup-File $modPng  $ModAssets  'mod'
    Backup-File $packPng $PackAssets 'pack'

    $dir = Split-Path -Parent $modPng
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $dir = Split-Path -Parent $packPng
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }

    Copy-Item -LiteralPath $gtPng -Destination $modPng  -Force
    Copy-Item -LiteralPath $gtPng -Destination $packPng -Force

    # --- verification ---
    foreach ($pair in @(@($modPng, 'mod'), @($packPng, 'pack'))) {
        $p = $pair[0]
        if (-not (Test-Path -LiteralPath $p)) { [void]$errors.Add("$id : $($pair[1]) copy is missing") ; continue }
        if ((Get-FileHash -LiteralPath $p -Algorithm MD5).Hash -ne $spec.Md5) {
            [void]$errors.Add("$id : $($pair[1]) copy is not the GregTech texture") }
    }

    $bmp = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $modPng).Path)
    $w = $bmp.Width; $h = $bmp.Height
    $opaque = $true; $tones = @{}
    for ($y2 = 0; $y2 -lt $h; $y2++) {
        for ($x2 = 0; $x2 -lt $w; $x2++) {
            $c = $bmp.GetPixel($x2, $y2)
            if ($c.A -ne 255) { $opaque = $false }
            $k = "$($c.R),$($c.G),$($c.B)"
            $tones[$k] = 1 + [int]$tones[$k]
        }
    }
    $bmp.Dispose()
    if ($w -ne 16 -or $h -ne 16) { [void]$errors.Add("$id : texture is ${w}x${h}, GregTech pipe casings are 16x16") }
    if (-not $opaque) { [void]$errors.Add("$id : texture has translucent pixels; a cube_all casing must be opaque") }

    if (Test-Path -LiteralPath "$modPng.mcmeta") {
        [void]$errors.Add("$id : a stale .mcmeta sits next to the texture; GregTech's pipe casing has none") }

    # The model chain must stay plain: a loader or a tint would mean someone routed this block
    # through the CTM geometry, which returns no elements and breaks the held item.
    $bsText = Get-Content -LiteralPath $bsPath -Raw
    if ($bsText -notmatch [regex]::Escape("smfcore:block/$id")) { [void]$errors.Add("$id : blockstate does not point at its own model") }
    if ($bsText -match 'athena|loader') { [void]$errors.Add("$id : blockstate gained a loader") }
    $mdlText = Get-Content -LiteralPath $mdlPath -Raw
    if ($mdlText -notmatch [regex]::Escape('minecraft:block/cube_all')) { [void]$errors.Add("$id : block model is no longer a plain cube_all") }
    if ($mdlText -notmatch [regex]::Escape("smfcore:block/$id")) { [void]$errors.Add("$id : block model does not sample smfcore:block/$id") }
    if ($mdlText -match 'loader|athena') { [void]$errors.Add("$id : block model gained a loader") }
    $itemText = Get-Content -LiteralPath $itemPath -Raw
    if ($itemText -match 'loader|athena') { [void]$errors.Add("$id : item model gained a loader") }

    Write-Host "   mod  : $((Get-Item -LiteralPath $modPng).Length) B  $((Get-FileHash -LiteralPath $modPng -Algorithm MD5).Hash)"
    Write-Host "   pack : $((Get-Item -LiteralPath $packPng).Length) B  $((Get-FileHash -LiteralPath $packPng -Algorithm MD5).Hash)"
    Write-Host "   art  : ${w}x${h}, $($tones.Count) tone(s), opaque"
}

Write-Host ""
if ($WhatIf) { Write-Host 'WHATIF DONE (nothing written)'; exit 0 }

if ($errors.Count -gt 0) {
    foreach ($e in $errors) { Write-Host "x $e" }
    Write-Host 'PIPE CASING FAILED'
    exit 1
}
Write-Host "PIPE CASING DONE: $($targets.Count) block(s) now carry GregTech's pipe casing texture verbatim"
exit 0
