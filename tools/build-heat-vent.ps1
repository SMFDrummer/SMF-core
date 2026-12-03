# heat_vent: take GregTech's own textures and drop the athena CTM override.
#
# Run:  powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-heat-vent.ps1 [-WhatIf]
#
# Why this is a file copy and not a recolour: gtceu:heat_vent is a plain cube_all plus a
# second, fully lit layer. There is nothing to derive -- the source pixels are the answer.
#
# Mod side (src/main/resources/assets/smfcore/):
#   textures/block/heat_vent.png              <- gtceu block/casings/unique/heat_vent.png
#   textures/block/heat_vent_bloom.png        <- gtceu block/casings/unique/heat_vent_bloom.png
#   textures/block/heat_vent_bloom.png.mcmeta  the animation section only
#   removed: textures/block/heat_vent_active.png
#            textures/block/casings/heat_vent/ and textures/block/casings/heat_vent_active/
#
# Pack side (run/resourcepacks/GregTech-Refreshed-SMF/assets/smfcore/):
#   blockstates/heat_vent.json, textures/block/heat_vent*.png and
#   textures/block/casings/heat_vent/ are deleted. The pack used to route heat_vent through
#   $GtVoltage.hv and emit an athena five-tile set whose variants table had a single "" key,
#   which shadowed the mod's active=false/active=true blockstate. With the mod carrying the
#   GregTech pixels itself the pack has nothing left to contribute for this block.
#
# The model json files are hand written, not generated here:
#   models/block/heat_vent.json         cube_all -> smfcore:block/heat_vent
#   models/block/heat_vent_active.json  two 16^3 layers, upper one lit via neoforge_data
#   models/item/heat_vent.json          parent smfcore:block/heat_vent
#   blockstates/heat_vent.json          untouched: active=false / active=true
#
# Render type is already handled in code: SMFCore.kt registers
#   ItemBlockRenderTypes.setRenderLayer(SMFBlocks.HEAT_VENT.get(), RenderType.cutoutMipped())
# which is exactly what GregTech's ActiveBlockBuilder does. The bloom texture is pure cutout
# (alpha is only ever 0 or 255), so without that layer its empty texels would draw black.
#
# Note: the .mcmeta keeps only {"animation":{"frametime":1}}. GregTech's own file also carries
# {"gtceu":{"bloom":true}}; that flag is read by GregTech's renderer, and a "gtceu" section
# shipped by smfcore would be a lie about who owns the flag. The emissive look comes from the
# neoforge_data block_light/sky_light of 15 on the upper element instead.

[CmdletBinding()]
param(
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$RepoRoot = Split-Path -Parent $PSScriptRoot
if (-not $RepoRoot) { throw 'cannot resolve the repository root' }

$GtUniqueDir = Join-Path $RepoRoot '.refer\GregTech-Modern-1.21\src\main\resources\assets\gtceu\textures\block\casings\unique'
$ModAssets   = Join-Path $RepoRoot 'src\main\resources\assets\smfcore'
$ModTexDir   = Join-Path $ModAssets 'textures\block'
$PackAssets  = Join-Path $RepoRoot 'run\resourcepacks\GregTech-Refreshed-SMF\assets\smfcore'
$BackupDir   = Join-Path $env:TEMP 'heat-vent-before'

# Source of truth, pinned so that a silent GregTech art change cannot slip through unnoticed.
$Sources = @(
    [pscustomobject]@{ Name = 'heat_vent.png';             Md5 = 'CC3E2F9C4CFE5FCEFC389A6BEA8D8A3B'; Size = 2012 }
    [pscustomobject]@{ Name = 'heat_vent_bloom.png';       Md5 = '31159CA5A72D24FE09488E7D4310C6FD'; Size = 4583 }
    [pscustomobject]@{ Name = 'heat_vent_bloom.png.mcmeta'; Md5 = '4D51B0D2667C2BD2C4FDEFC811CD47C7'; Size = 87 }
)

Write-Host '[heat_vent] checking the GregTech source files'
foreach ($src in $Sources) {
    $path = Join-Path $GtUniqueDir $src.Name
    if (-not (Test-Path -LiteralPath $path)) { throw "missing GregTech source: $path" }
    $item = Get-Item -LiteralPath $path
    if ($item.Length -ne $src.Size) {
        throw ("GregTech source {0} is {1} bytes, expected {2}. Re-inspect the texture before rebuilding." -f $src.Name, $item.Length, $src.Size)
    }
    $md5 = (Get-FileHash -LiteralPath $path -Algorithm MD5).Hash
    if ($md5 -ne $src.Md5) {
        throw ("GregTech source {0} changed (MD5 {1}, expected {2}). Re-inspect the texture before rebuilding." -f $src.Name, $md5, $src.Md5)
    }
    Write-Host ("  ok  {0,-26} {1,6} bytes  {2}" -f $src.Name, $item.Length, $md5)
}

function Backup-File {
    # The mod and the pack use identical relative paths (textures\block\heat_vent.png), so the
    # namespace has to be part of the destination. Without it the second copy silently skipped
    # itself ("never overwrite the rollback copy") and the pack's own file was not kept.
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string]$Namespace
    )
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $rel = $Path.Substring($Root.Length).TrimStart('\')
    $dest = Join-Path (Join-Path $BackupDir $Namespace) $rel
    if (Test-Path -LiteralPath $dest) { return }   # never overwrite the rollback copy
    if ($WhatIf) { Write-Host "  whatif backup $Namespace\$rel"; return }
    $parent = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $dest -Force
}

# ---------------------------------------------------------------- copy the textures

Write-Host '[heat_vent] writing the mod textures'
$copies = @(
    @{ From = 'heat_vent.png';       To = 'heat_vent.png' }
    @{ From = 'heat_vent_bloom.png'; To = 'heat_vent_bloom.png' }
)
foreach ($c in $copies) {
    $from = Join-Path $GtUniqueDir $c.From
    $to   = Join-Path $ModTexDir $c.To
    Backup-File -Path $to -Root $ModAssets -Namespace 'mod'
    if ($WhatIf) { Write-Host "  whatif copy $($c.From) -> $($c.To)"; continue }
    Copy-Item -LiteralPath $from -Destination $to -Force
    $md5 = (Get-FileHash -LiteralPath $to -Algorithm MD5).Hash
    Write-Host ("  {0,-26} {1,6} bytes  {2}" -f $c.To, (Get-Item -LiteralPath $to).Length, $md5)
}

# The animation section of the mcmeta, with GregTech's bloom flag stripped.
$srcMeta = Join-Path $GtUniqueDir 'heat_vent_bloom.png.mcmeta'
$metaJson = Get-Content -LiteralPath $srcMeta -Raw | ConvertFrom-Json
if (-not ($metaJson.PSObject.Properties.Name -contains 'animation')) {
    throw "GregTech's heat_vent_bloom.png.mcmeta no longer declares an animation section"
}
$frameTime = [int]$metaJson.animation.frametime
$outMeta = [pscustomobject]@{ animation = [pscustomobject]@{ frametime = $frameTime } }
$metaText = ($outMeta | ConvertTo-Json -Depth 5 -Compress) + "`n"
$metaPath = Join-Path $ModTexDir 'heat_vent_bloom.png.mcmeta'
Backup-File -Path $metaPath -Root $ModAssets -Namespace 'mod'
if ($WhatIf) {
    Write-Host "  whatif write heat_vent_bloom.png.mcmeta $($metaText.Trim())"
} else {
    [System.IO.File]::WriteAllText($metaPath, $metaText, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host ("  {0,-26} {1,6} bytes  {2}" -f 'heat_vent_bloom.png.mcmeta', (Get-Item -LiteralPath $metaPath).Length, $metaText.Trim())
}

# ---------------------------------------------------------------- remove the CTM leftovers

Write-Host '[heat_vent] removing the athena CTM leftovers'
$modRemovals = @(
    (Join-Path $ModTexDir 'heat_vent_active.png')
    (Join-Path $ModTexDir 'casings\heat_vent')
    (Join-Path $ModTexDir 'casings\heat_vent_active')
)
foreach ($path in $modRemovals) {
    if (-not (Test-Path -LiteralPath $path)) { Write-Host "  gone  $($path.Substring($ModAssets.Length).TrimStart('\'))"; continue }
    $rel = $path.Substring($ModAssets.Length).TrimStart('\')
    if (Test-Path -LiteralPath $path -PathType Container) {
        foreach ($f in (Get-ChildItem -LiteralPath $path -Recurse -File)) {
            Backup-File -Path $f.FullName -Root $ModAssets -Namespace 'mod'
        }
        if ($WhatIf) { Write-Host "  whatif remove dir  $rel"; continue }
        Remove-Item -LiteralPath $path -Recurse -Force
    } else {
        Backup-File -Path $path -Root $ModAssets -Namespace 'mod'
        if ($WhatIf) { Write-Host "  whatif remove file $rel"; continue }
        Remove-Item -LiteralPath $path -Force
    }
    Write-Host "  removed $rel"
}

# ---------------------------------------------------------------- drop the pack override

Write-Host '[heat_vent] clearing the pack override so the mod assets win'
if (-not (Test-Path -LiteralPath $PackAssets)) {
    Write-Host "  no pack assets at $PackAssets"
} else {
    $packTargets = @()
    $packState = Join-Path $PackAssets 'blockstates\heat_vent.json'
    if (Test-Path -LiteralPath $packState) { $packTargets += (Get-Item -LiteralPath $packState) }
    $packTexDir = Join-Path $PackAssets 'textures\block'
    if (Test-Path -LiteralPath $packTexDir) {
        $packTargets += (Get-ChildItem -LiteralPath $packTexDir -File -Filter 'heat_vent*.png')
    }
    $packCtm = Join-Path $PackAssets 'textures\block\casings\heat_vent'
    if (Test-Path -LiteralPath $packCtm) { $packTargets += (Get-Item -LiteralPath $packCtm) }

    foreach ($target in $packTargets) {
        $rel = $target.FullName.Substring($PackAssets.Length).TrimStart('\')
        if ($target.PSIsContainer) {
            foreach ($f in (Get-ChildItem -LiteralPath $target.FullName -Recurse -File)) {
                Backup-File -Path $f.FullName -Root $PackAssets -Namespace 'pack'
            }
            if ($WhatIf) { Write-Host "  whatif remove dir  $rel"; continue }
            Remove-Item -LiteralPath $target.FullName -Recurse -Force
        } else {
            Backup-File -Path $target.FullName -Root $PackAssets -Namespace 'pack'
            if ($WhatIf) { Write-Host "  whatif remove file $rel"; continue }
            Remove-Item -LiteralPath $target.FullName -Force
        }
        Write-Host "  removed $rel"
    }
}

if ($WhatIf) {
    Write-Host '[heat_vent] -WhatIf: nothing was written'
    return
}

# ---------------------------------------------------------------- verification

Write-Host '[heat_vent] verifying'
$failures = @()

$expect = @(
    @{ Name = 'heat_vent.png';       Md5 = 'CC3E2F9C4CFE5FCEFC389A6BEA8D8A3B' }
    @{ Name = 'heat_vent_bloom.png'; Md5 = '31159CA5A72D24FE09488E7D4310C6FD' }
)
foreach ($e in $expect) {
    $path = Join-Path $ModTexDir $e.Name
    if (-not (Test-Path -LiteralPath $path)) { $failures += "missing $($e.Name)"; continue }
    $md5 = (Get-FileHash -LiteralPath $path -Algorithm MD5).Hash
    if ($md5 -ne $e.Md5) { $failures += "$($e.Name) is not the GregTech file (MD5 $md5)" }
}

$metaCheck = Join-Path $ModTexDir 'heat_vent_bloom.png.mcmeta'
if (-not (Test-Path -LiteralPath $metaCheck)) {
    $failures += 'missing heat_vent_bloom.png.mcmeta'
} else {
    $text = Get-Content -LiteralPath $metaCheck -Raw
    if ($text -match 'gtceu') { $failures += 'heat_vent_bloom.png.mcmeta still carries the gtceu section' }
    if ($text -notmatch '"animation"') { $failures += 'heat_vent_bloom.png.mcmeta has no animation section' }
}

foreach ($gone in @(
        (Join-Path $ModTexDir 'heat_vent_active.png')
        (Join-Path $ModTexDir 'casings\heat_vent')
        (Join-Path $ModTexDir 'casings\heat_vent_active')
        (Join-Path $PackAssets 'blockstates\heat_vent.json')
        (Join-Path $PackAssets 'textures\block\casings\heat_vent')
    )) {
    if (Test-Path -LiteralPath $gone) { $failures += "still present: $gone" }
}

$packTexDir = Join-Path $PackAssets 'textures\block'
if (Test-Path -LiteralPath $packTexDir) {
    $left = @(Get-ChildItem -LiteralPath $packTexDir -File -Filter 'heat_vent*.png')
    if ($left.Count -gt 0) { $failures += "pack still ships $($left.Count) heat_vent texture(s)" }
}

$modelMain = Join-Path $ModAssets 'models\block\heat_vent.json'
$modelActive = Join-Path $ModAssets 'models\block\heat_vent_active.json'
foreach ($model in @($modelMain, $modelActive)) {
    if (-not (Test-Path -LiteralPath $model)) { $failures += "missing model $model"; continue }
    $text = Get-Content -LiteralPath $model -Raw
    if ($text -match 'athena') { $failures += "$(Split-Path -Leaf $model) still declares an athena loader" }
}
if (Test-Path -LiteralPath $modelMain) {
    $mainJson = Get-Content -LiteralPath $modelMain -Raw | ConvertFrom-Json
    if ($mainJson.textures.all -ne 'smfcore:block/heat_vent') { $failures += 'heat_vent.json does not point at smfcore:block/heat_vent' }
}
if (Test-Path -LiteralPath $modelActive) {
    $activeJson = Get-Content -LiteralPath $modelActive -Raw | ConvertFrom-Json
    if (@($activeJson.elements).Count -ne 2) { $failures += 'heat_vent_active.json does not have exactly two elements' }
    $upper = @($activeJson.elements)[1]
    if ($upper.shade -ne $false) { $failures += 'the upper layer of heat_vent_active.json does not disable shade' }
    if ($upper.neoforge_data.block_light -ne 15 -or $upper.neoforge_data.sky_light -ne 15) {
        $failures += 'the upper layer of heat_vent_active.json is not fully lit'
    }
    if ($activeJson.textures.top -ne 'smfcore:block/heat_vent_bloom') { $failures += 'the upper layer does not sample smfcore:block/heat_vent_bloom' }
}

if ($failures.Count -gt 0) {
    foreach ($f in $failures) { Write-Host "  x $f" }
    throw "heat_vent verification failed ($($failures.Count) problem(s))"
}

Write-Host '  ok  two GregTech textures in place'
Write-Host '  ok  bloom mcmeta keeps the animation and drops the gtceu flag'
Write-Host '  ok  no athena loader, no CTM tiles, no pack override'
Write-Host 'HEAT VENT DONE: gtceu casings/unique/heat_vent + heat_vent_bloom, two-layer active model'
