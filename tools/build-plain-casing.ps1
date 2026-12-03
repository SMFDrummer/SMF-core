# Replaces a casing that used to go through a connected-texture loader with a plain, non-connecting
# casing taken verbatim from GregTech. Used for blocks where the user explicitly asked to drop CTM.
#
# This script only manages the blocks listed in $Table below. Anything else that still uses athena is
# handled by tools/build-gt-ctm-casing.ps1 (32x32 GregTech sheets) -- do not add entries from that table
# here, and do not add entries from this table there, or the two will fight over the same blockstate.
#
# Outputs, all under run/resourcepacks/GregTech-Refreshed-SMF/assets/<ns>/:
#   blockstates/<id>.json                      plain variants, no "athena:loader"
#   textures/block/<id>.png                    GregTech's side texture
#   textures/block/<id>_top.png                same file (GregTech's top is byte-identical to side)
#   textures/block/<id>_bottom.png             same file
# and removes textures/block/<id>/ (the old ctm tile folder) when present.
#
# The block model is left alone: Modern Industrialization ships a cube_bottom_top model for these
# casings that samples <id>, <id>_top and <id>_bottom, and GregTech's three faces are identical, so a
# cube_bottom_top fed the same texture is visually a cube_all.

param(
    [string]$Name = '',
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets'
$GtRoot   = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures'
$BackupRoot = Join-Path $env:TEMP 'plain-casing-before/pack'
$Utf8 = New-Object System.Text.UTF8Encoding($false)

$Table = [ordered]@{
    # GregTech ships one file reused for all three faces here.
    'advanced_machine_casing' = @{
        Ns      = 'modern_industrialization'
        GtBase  = 'block/casings/voltage/mv/side'
        BaseMd5 = '95C53BB69FD438930D7365AF99927AEC'
        Size    = 439
    }
    # GregTech's bronze steam casing has its own side texture; top and bottom are one shared file.
    # Its athena tiles sit under textures/block/casings/bronze, not under the block id (hence CtmDir),
    # and texture/block/bronze_machine_casing_side.png is a leftover nothing references (hence Dead).
    'bronze_machine_casing' = @{
        Ns         = 'modern_industrialization'
        GtBase     = 'block/casings/steam/bronze/side'
        BaseMd5    = 'C2B025441FC5EEDAA8EF90E84F6F45BC'
        Size       = 404
        GtTop      = 'block/casings/steam/bronze/top'
        TopMd5     = 'C684D95FA03F8A90E7B43F133CCCCF02'
        TopSize    = 433
        GtBottom   = 'block/casings/steam/bronze/bottom'
        BottomMd5  = 'C684D95FA03F8A90E7B43F133CCCCF02'
        BottomSize = 433
        CtmDir     = 'casings/bronze'
        Dead       = @('bronze_machine_casing_side.png')
    }
    # GregTech's voltage casings. There is no connected sheet for any of them, so these are straight
    # copies; the faces do differ though (hv's side and top are one file, ev's top and bottom are,
    # uev's three are all distinct), hence the explicit GtTop/GtBottom entries.
    'turbo_machine_casing' = @{
        Ns         = 'modern_industrialization'
        GtBase     = 'block/casings/voltage/hv/side'
        BaseMd5    = '036454E927AC0D931447FB278607FF8E'
        Size       = 483
        GtTop      = 'block/casings/voltage/hv/top'
        TopMd5     = '036454E927AC0D931447FB278607FF8E'
        TopSize    = 483
        GtBottom   = 'block/casings/voltage/hv/bottom'
        BottomMd5  = '4EA8B54FBC10C5CDB70A1D41E03FE64F'
        BottomSize = 411
    }
    'highly_advanced_machine_casing' = @{
        Ns         = 'modern_industrialization'
        GtBase     = 'block/casings/voltage/ev/side'
        BaseMd5    = '7509866089554466BC548BBA927F6601'
        Size       = 485
        GtTop      = 'block/casings/voltage/ev/top'
        TopMd5     = '32CDF6B7265B5E2C796F2F34F39E9978'
        TopSize    = 473
        GtBottom   = 'block/casings/voltage/ev/bottom'
        BottomMd5  = '32CDF6B7265B5E2C796F2F34F39E9978'
        BottomSize = 473
    }
    'quantum_machine_casing' = @{
        Ns         = 'modern_industrialization'
        GtBase     = 'block/casings/voltage/uev/side'
        BaseMd5    = '57E30D41D404B1DB49C59156E825B0D1'
        Size       = 2286
        GtTop      = 'block/casings/voltage/uev/top'
        TopMd5     = '9EC01A8CBD475C05A270CB81EF9F2B30'
        TopSize    = 2464
        GtBottom   = 'block/casings/voltage/uev/bottom'
        BottomMd5  = '5A61D9DF7F9E55430002AA181493DE14'
        BottomSize = 2209
    }
}

function Get-Md5([string]$Path) { (Get-FileHash $Path -Algorithm MD5).Hash }

function Assert-File {
    param([string]$Path, [string]$Label, [int]$Size, [string]$Md5)
    if (-not (Test-Path $Path)) { throw "$Label missing: $Path" }
    $len = (Get-Item $Path).Length
    if ($Size -gt 0 -and $len -ne $Size) { throw "$Label size $len, expected $Size ($Path)" }
    if ($Md5) { $got = Get-Md5 $Path; if ($got -ne $Md5) { throw "$Label md5 $got, expected $Md5 ($Path)" } }
}

function Backup-File {
    param([string]$Path, [string]$Rel)
    if (-not (Test-Path $Path)) { return }
    $dest = Join-Path $BackupRoot $Rel
    if (Test-Path $dest) { return }
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest) | Out-Null
    Copy-Item $Path $dest -Force
}

function New-PlainBlockstate([string]$Ns, [string]$Id) {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('{')
    [void]$sb.AppendLine('  "variants": {')
    [void]$sb.AppendLine('    "": {')
    [void]$sb.AppendLine("      `"model`": `"${Ns}:block/${Id}`"")
    [void]$sb.AppendLine('    }')
    [void]$sb.AppendLine('  }')
    [void]$sb.AppendLine('}')
    $sb.ToString()
}

$errors = New-Object System.Collections.Generic.List[string]
$written = 0

foreach ($id in $Table.Keys) {
    if ($Name -and $Name -ne $id) { continue }
    $spec = $Table[$id]
    $ns = $spec.Ns
    $Assets = Join-Path $PackRoot $ns

    # An entry may name its own top/bottom files, each with its own size and md5, when GregTech's
    # three faces differ; otherwise the three faces are one identical file sitting next to the side.
    $topRel  = if ($spec.Contains('GtTop'))     { $spec.GtTop }     else { $spec.GtBase -replace '/side$', '/top' }
    $botRel  = if ($spec.Contains('GtBottom'))  { $spec.GtBottom }  else { $spec.GtBase -replace '/side$', '/bottom' }
    $topMd5v = if ($spec.Contains('TopMd5'))    { $spec.TopMd5 }    else { $spec.BaseMd5 }
    $botMd5v = if ($spec.Contains('BottomMd5')) { $spec.BottomMd5 } else { $spec.BaseMd5 }
    $topSize = if ($spec.Contains('TopSize'))    { $spec.TopSize }    else { $spec.Size }
    $botSize = if ($spec.Contains('BottomSize')) { $spec.BottomSize } else { $spec.Size }

    $gtSide   = Join-Path $GtRoot "$($spec.GtBase).png"
    $gtTop    = Join-Path $GtRoot "$topRel.png"
    $gtBottom = Join-Path $GtRoot "$botRel.png"
    Assert-File $gtSide   'GT side'   $spec.Size $spec.BaseMd5
    Assert-File $gtTop    'GT top'    $topSize   $topMd5v
    Assert-File $gtBottom 'GT bottom' $botSize   $botMd5v

    $bsPath  = Join-Path $Assets "blockstates/$id.json"
    $mdlPath = Join-Path $Assets "models/block/$id.json"
    $texPath = Join-Path $Assets "textures/block/$id.png"
    $topPath = Join-Path $Assets "textures/block/${id}_top.png"
    $botPath = Join-Path $Assets "textures/block/${id}_bottom.png"
    $ctmRel  = if ($spec.Contains('CtmDir')) { $spec.CtmDir } else { $id }
    $ctmDir  = Join-Path $Assets "textures/block/$ctmRel"
    $deadFiles = if ($spec.Contains('Dead')) { @($spec.Dead) } else { @() }

    $bsExists = Test-Path $bsPath
    $ctmCount = if (Test-Path $ctmDir) { @(Get-ChildItem $ctmDir -Recurse -File).Count } else { 0 }

    Write-Host ''
    Write-Host "[$id] ns=$ns"
    Write-Host "   gt source : $($spec.GtBase)  $($spec.Size) B  $($spec.BaseMd5)"

    if ($WhatIf) {
        Write-Host "   would write    blockstates/$id.json (plain variants, no athena)"
        Write-Host "   would copy     side<-$($spec.GtBase)  top<-$topRel  bottom<-$botRel"
        Write-Host "   would remove   textures/block/$ctmRel/ ($ctmCount file(s))"
        foreach ($dead in $deadFiles) { Write-Host "   would remove   textures/block/$dead (unreferenced)" }
        continue
    }

    Backup-File $bsPath  "assets/$ns/blockstates/$id.json"
    Backup-File $mdlPath "assets/$ns/models/block/$id.json"
    Backup-File $texPath "assets/$ns/textures/block/$id.png"
    Backup-File $topPath "assets/$ns/textures/block/${id}_top.png"
    Backup-File $botPath "assets/$ns/textures/block/${id}_bottom.png"
    if (Test-Path $ctmDir) {
        foreach ($f in Get-ChildItem $ctmDir -Recurse -File) {
            $rel = 'assets/{0}/textures/block/{1}/{2}' -f $ns, $ctmRel, $f.FullName.Substring($ctmDir.Length + 1).Replace('\', '/')
            Backup-File $f.FullName $rel
        }
    }
    foreach ($dead in $deadFiles) {
        Backup-File (Join-Path $Assets "textures/block/$dead") "assets/$ns/textures/block/$dead"
    }

    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $bsPath) | Out-Null
    [System.IO.File]::WriteAllText($bsPath, (New-PlainBlockstate $ns $id), $Utf8)
    Copy-Item $gtSide   $texPath -Force
    Copy-Item $gtTop    $topPath -Force
    Copy-Item $gtBottom $botPath -Force
    if (Test-Path $ctmDir) { Remove-Item $ctmDir -Recurse -Force }
    foreach ($dead in $deadFiles) {
        $deadPath = Join-Path $Assets "textures/block/$dead"
        if (Test-Path $deadPath) { Remove-Item $deadPath -Force }
    }

    # NOTE: -f must be inside parentheses. Write-Host binds "-f" as an abbreviation of
    # -ForegroundColor, so an unparenthesised "'...' -f $x" fails with a bizarre ConsoleColor error.
    Write-Host ('   blockstate : {0} B  plain variants' -f (Get-Item $bsPath).Length)
    Write-Host ('   side       : {0,4} B  md5 {1}' -f (Get-Item $texPath).Length, (Get-Md5 $texPath))
    Write-Host ('   top        : {0,4} B  md5 {1}' -f (Get-Item $topPath).Length, (Get-Md5 $topPath))
    Write-Host ('   bottom     : {0,4} B  md5 {1}' -f (Get-Item $botPath).Length, (Get-Md5 $botPath))
    Write-Host ('   removed    : {0} ctm tile(s)' -f $ctmCount)
    $written++

    # ---------------------------------------------------------------- verification
    $bsText = [System.IO.File]::ReadAllText($bsPath)
    if ($bsText -match 'athena') { $errors.Add("${id}: blockstate still mentions athena") }
    if ($bsText -notmatch [regex]::Escape("${ns}:block/${id}")) { $errors.Add("${id}: blockstate does not point at ${ns}:block/${id}") }
    $variantCount = ([regex]::Matches($bsText, '"model"')).Count
    if ($variantCount -ne 1) { $errors.Add("${id}: blockstate has $variantCount model reference(s), expected 1") }

    foreach ($pair in @(@('side', $texPath, $spec.BaseMd5), @('top', $topPath, $topMd5v), @('bottom', $botPath, $botMd5v))) {
        if (-not (Test-Path $pair[1])) { $errors.Add("${id}: $($pair[0]) texture missing"); continue }
        $md5 = Get-Md5 $pair[1]
        if ($md5 -ne $pair[2]) { $errors.Add("${id}: $($pair[0]) texture md5 $md5 is not the GT source") }
    }

    foreach ($dead in $deadFiles) {
        if (Test-Path (Join-Path $Assets "textures/block/$dead")) { $errors.Add("${id}: dead texture $dead still present") }
    }

    if (Test-Path $ctmDir) { $errors.Add("${id}: ctm tile folder still exists") }

    if (-not (Test-Path $mdlPath)) {
        $errors.Add("${id}: block model missing, the blockstate would be inert")
    } else {
        $mdlText = [System.IO.File]::ReadAllText($mdlPath)
        foreach ($key in @("${ns}:block/${id}", "${ns}:block/${id}_top", "${ns}:block/${id}_bottom")) {
            if ($mdlText -notmatch [regex]::Escape($key)) { $errors.Add("${id}: block model does not sample $key") }
        }
    }
}

Write-Host ''
if ($errors.Count -gt 0) {
    Write-Host "PLAIN CASING FAILED ($($errors.Count) issue(s)):"
    foreach ($e in $errors) { Write-Host "   ! $e" }
    exit 1
}
if ($WhatIf) {
    Write-Host 'PLAIN CASING DRY RUN: nothing was written'
} else {
    Write-Host "PLAIN CASING DONE: $written casing(s) now render GregTech's texture verbatim, with no connected-texture loader"
}
