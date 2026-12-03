<#
    build-gt-ctm-casing.ps1

    Points a Modern Industrialization casing at GregTech's own 32x32 connected
    texture sheet instead of the five hand-sliced athena tiles.

    The resource pack ships its own byte-identical copies of the GregTech base
    texture (<id>.png) and the 32x32 sheet (<id>_ctm.png) under the
    modern_industrialization namespace. Do NOT point the model at gtceu: instead:
    GregTech rewrites any baked model that samples a texture with a
    {"gtceu":{"connection_texture":...}} .mcmeta into its own CTMBakedModel, which
    drops the ModelData MI passes down -- machines then lose MachineModelClientData
    and draw their front overlay on the north face no matter where the player looks.
    Rendering is done by the "smfcore:gt_ctm" geometry loader
    (src/main/java/com/smf/core/client/model/gtctm/).

    Only casings produced by THIS script live in $Table. Never add an entry for
    a casing that another tool owns.

    Usage:
        powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-gt-ctm-casing.ps1
        powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-gt-ctm-casing.ps1 -Name heatproof_machine_casing
        powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-gt-ctm-casing.ps1 -WhatIf
#>
[CmdletBinding()]
param(
    [string]$Name = '',
    [ValidateSet('ctm', 'plain')]
    [string]$MachineShell = 'ctm',
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$RepoRoot  = Split-Path -Parent $PSScriptRoot
$PackRoot  = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$GtRoot    = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
# A few GregTech casing textures never made it into the Refreshed export and only exist in the
# GregTech-Modern source tree (the HPCA computer casings, for instance). Entries opt in with Src='modern'.
$GtModernRoot = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu'
$BackupRoot = Join-Path $env:TEMP 'gt-ctm-casing-before/pack'
$BackupModRoot = Join-Path $env:TEMP 'gt-ctm-casing-before/mod'
$Utf8 = New-Object System.Text.UTF8Encoding($false)

# id -> GT block texture base (without .png / _ctm.png) plus pinned hashes.
# Ns is the resource namespace the block itself lives in, so the script knows which
# assets/<ns>/ tree to rewrite.
# IsMachineCasing = $false for blocks MI never exposes through
# models/machine_casing/<key>.json (coils, plating, glass...); otherwise the script
# would invent a machine-casing model that nothing loads.
$Table = [ordered]@{
    'heatproof_machine_casing' = @{
        Ns        = 'modern_industrialization'
        GtBase    = 'block/casings/solid/machine_casing_heatproof'
        BaseMd5   = '21F9CDC3E6F906764BA0188C733D3D36'
        SheetMd5  = '2E2297FDE30DE9223EA2AD7E3F47043C'
        IsMachineCasing = $true
    }
    # Modern Industrialization registers this one as MachineCasings.FROSTPROOF (a block imitation built
    # on MIMaterials.ALUMINUM's special casing), so machines use it as a shell and the machine casing
    # model has to carry the connected texture too. GregTech's file is called machine_casing_frost_proof
    # with a separate "proof" word -- the block is "frostproof" but the texture is "frost_proof".
    'frostproof_machine_casing' = @{
        Ns        = 'modern_industrialization'
        GtBase    = 'block/casings/solid/machine_casing_frost_proof'
        BaseMd5   = '1873DE110DCBC985EBE3317842EFADF2'
        SheetMd5  = 'C3FC864A3619B8B648750B93D36BC482'
        IsMachineCasing = $true
    }
    # GregTech's computer casing is an orientable_with_bottom model: front / side / back share one
    # texture, top / bottom share a plainer one, and each pair ships its own 32x32 sheet. The loader
    # accepts an optional top / bottom override, so the caps keep GregTech's plainer plate instead of
    # repeating the side fittings, which is as close as a plain cube_all block can get.
    # Its textures only exist in the GregTech-Modern tree, hence Src = 'modern'.
    'blastproof_casing' = @{
        Ns          = 'modern_industrialization'
        GtBase      = 'block/casings/hpca/computer_casing/side'
        BaseMd5     = 'B754B324440FB76827DDF53A89A0DEF0'
        SheetMd5    = 'FFB4661C9F36D83D1F72D6F6821317D3'
        GtCap       = 'block/casings/hpca/computer_casing/top'
        CapMd5      = '903EEA2A8023B6CC204D0BA01F084BEE'
        CapSheetMd5 = '69B30AD81E2DD1C048EE7A067B44A6ED'
        Src         = 'modern'
        IsMachineCasing = $false
    }
    'tempered_glass' = @{
        Ns        = 'smfcore'
        GtBase    = 'block/casings/transparent/tempered_glass'
        BaseMd5   = '1CBBD5AB9FAC3E2AC2B4402254889657'
        SheetMd5  = '1E7A71EE725A89918EC9A1376FAA9051'
        IsMachineCasing = $false
        MirrorMod = $true
    }
    # Coils are NOT handled here. They carry an "active" blockstate property
    # (com.smf.core.blocks.CoilBlock) with a bloom baked into the lit texture, so they need
    # two models instead of one -- see tools/build-gt-ctm-coil.ps1. Never add them back.
    # MirrorMod: also rewrite the copy that ships inside the mod (src/main/resources).
    # A resource pack only overrides what the mod already ships, so a mod-side athena
    # blockstate plus its own tiles can still win and the placed block keeps the mod's old
    # art even while the pack serves the new model. Making the mod self-consistent removes
    # that failure mode entirely.
    'nonconducting_casing' = @{
        Ns        = 'smfcore'
        GtBase    = 'block/casings/gcym/nonconducting_casing'
        BaseMd5   = '5C824E567BE8AE7352251B779A9C5F47'
        SheetMd5  = 'BB0D0FFDCDC618C901AFA5BF29ADBFFD'
        IsMachineCasing = $false
        MirrorMod = $true
    }
    # Both the pack and the mod still carried a three-slot athena blockstate whose ctm/0..4 tiles
    # were never shipped, so the block drew missing textures. GregTech ships a proper 32x32 sheet
    # for it (gcym/high_temperature_smelting_casing_ctm), which is what we point at now.
    'high_temperature_smelting_machine_casing' = @{
        Ns        = 'smfcore'
        GtBase    = 'block/casings/gcym/high_temperature_smelting_casing'
        BaseMd5   = '5ED549554E95F5D32DC924CD7B0A30DD'
        SheetMd5  = 'D33B0568DBB924A10D6782C2515C4CA3'
        IsMachineCasing = $false
        MirrorMod = $true
    }
    # GregTech's GCYM industrial steam casing (2399 B base + 861 B 32x32 sheet).
    # MI exposes this block as MachineCasings.BRONZE_PLATED_BRICKS
    # (MachineCasings.java:56), so machines using it as a shell need the
    # models/machine_casing entry as well.
    'bronze_plated_bricks' = @{
        Ns        = 'modern_industrialization'
        GtBase    = 'block/casings/gcym/industrial_steam_casing'
        BaseMd5   = 'CC97089FFD55D6C4C5E8FC714607F6E0'
        SheetMd5  = 'E430AAC88B518FC3E5A8D1DAB4EFDD4C'
        IsMachineCasing = $true
    }
    'clean_stainless_steel_machine_casing' = @{
        Ns        = 'modern_industrialization'
        GtBase    = 'block/casings/mechanic/machine_casing_turbine_stainless_steel'
        BaseMd5   = '62FEB6D23435922879ECA2B12B307EFA'
        SheetMd5  = '17568F4DFAA0AD10C60F03D41B72F857'
        IsMachineCasing = $true
    }
    # MI registers this one as MachineCasings.STEEL with the key "modern_industrialization:steel",
    # i.e. NOT the block id. Its generated models/machine_casing/steel.json is
    # {"block": "modern_industrialization:steel_machine_casing", "loader": "...:use_block_model"},
    # so machines already resolve through the block model -- no extra machine casing file needed
    # here, hence IsMachineCasing = $false.
    # Its old athena tiles live in casings/steel (not casings/steel_machine_casing), hence CtmDir.
    'steel_machine_casing' = @{
        Ns        = 'modern_industrialization'
        GtBase    = 'block/casings/solid/machine_casing_solid_steel'
        BaseMd5   = 'BBD1EACC5C43AE6A7DEC3C9F2B578D6F'
        SheetMd5  = 'B6D752BD1CD3B0C3BA06CFA997B3E349'
        CtmDir    = 'casings/steel'
        IsMachineCasing = $false
    }
    # MI registers this one as MachineCasings.SOLID_TITANIUM with the block id as the key, so the
    # machine casing model is the file machines actually load -- write it as well.
    # The block is "solid_titanium_machine_casing" but GregTech's block is "stable_machine_casing"
    # and the texture is "machine_casing_stable_titanium".
    'solid_titanium_machine_casing' = @{
        Ns        = 'modern_industrialization'
        GtBase    = 'block/casings/solid/machine_casing_stable_titanium'
        BaseMd5   = '6C0A593F23513FB4F6F783DE6917B674'
        SheetMd5  = '123ACA340A08D16EC998A2CC9157D2FF'
        IsMachineCasing = $true
    }

    # GregTech's block is high_power_casing, but the textures live under hpca/.
    # Copied verbatim for now -- the colour pass is deliberately NOT applied here,
    # because a separate tint is planned for this casing.
    'plasma_handling_iridium_machine_casing' = @{
        Ns        = 'modern_industrialization'
        GtBase    = 'block/casings/hpca/high_power_casing'
        BaseMd5   = 'AFA3EB94DE7ECA2B5B63565796D1EE37'
        SheetMd5  = '6DE189C268875E2C4AFBD086D733C486'
        IsMachineCasing = $true
    }

    # MI registers this one as MachineCasings.NUCLEAR (MachineCasings.java:76) with the block id as
    # the key, so the machine casing model is the file machines actually load -- write it as well.
    # GregTech's block is "corrosion_proof_casing" and the textures sit under casings/gcym/.
    'nuclear_casing' = @{
        Ns        = 'modern_industrialization'
        GtBase    = 'block/casings/gcym/corrosion_proof_casing'
        BaseMd5   = 'D34EB11AD53F0940B6BA63409EDDBFF6'
        SheetMd5  = '9C0930144A5177834B2280F2CA54DD96'
        IsMachineCasing = $true
    }
}

function Assert-File {
    param([string]$Path, [string]$What)
    if (-not (Test-Path -LiteralPath $Path)) { throw "$What not found: $Path" }
}

function Backup-File {
    param([string]$Path, [string]$Rel, [string]$Root = $BackupRoot)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $dest = Join-Path $Root $Rel
    if (Test-Path -LiteralPath $dest) { return }   # never overwrite a rollback copy
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $dest -Force
}

function New-Blockstate {
    # Plain variants: no athena:loader, so nothing overrides the model.
    param([string]$Ns, [string]$Id)
    return "{`r`n  `"variants`": {`r`n    `"`": { `"model`": `"${Ns}:block/$Id`" }`r`n  }`r`n}`r`n"
}

function New-CtmModel {
    # THE TEXTURE NAMESPACE IS LOAD-BEARING.
    # GregTech post-processes the whole bake result and REPLACES any model that samples a texture
    # carrying a {"gtceu":{"connection_texture":...}} .mcmeta with its own CTMBakedModel wrapper
    # (ModelEventHelper.onModifyBakingResult). That wrapper does not preserve the ModelData it is
    # handed, so MI loses MachineModelClientData, frontDirection falls back to NORTH and the machine
    # front overlay lands on the wrong face. Shipping our own copies under the block's own
    # namespace keeps GregTech away from these models.
    param([string]$Ns, [string]$Id, [switch]$Cap)
    $nl = "`r`n"
    $s  = "{${nl}"
    # The vanilla parent is what supplies the display transforms. Without it the
    # block renders at 1:1 in the hand and fills the whole screen.
    $s += "  `"parent`": `"minecraft:block/block`",${nl}"
    $s += "  `"loader`": `"smfcore:gt_ctm`",${nl}"
    $s += "  `"textures`": {${nl}"
    $s += "    `"all`": `"${Ns}:block/$Id`",${nl}"
    $s += "    `"particle`": `"${Ns}:block/$Id`",${nl}"
    if ($Cap) {
        # Caps carry their own ordinary texture and sheet; the loader maps them onto UP / DOWN only,
        # so the sides keep GregTech's side art. Both cap faces share one pair because GregTech's
        # computer casing uses the same texture for its top and bottom.
        $s += "    `"ctm`": `"${Ns}:block/${Id}_ctm`",${nl}"
        $s += "    `"top`": `"${Ns}:block/${Id}_cap`",${nl}"
        $s += "    `"top_ctm`": `"${Ns}:block/${Id}_cap_ctm`",${nl}"
        $s += "    `"bottom`": `"${Ns}:block/${Id}_cap`",${nl}"
        $s += "    `"bottom_ctm`": `"${Ns}:block/${Id}_cap_ctm`"${nl}"
    } else {
        $s += "    `"ctm`": `"${Ns}:block/${Id}_ctm`"${nl}"
    }
    $s += "  }${nl}"
    $s += "}${nl}"
    return $s
}

function New-MachineCasingModel {
    # MI builds a machine's shell from the casing model at
    # models/machine_casing/<key>.json (MachineBakedModel.getCasingModel). Its own datagen points
    # that at the casing block through the use_block_model loader, a pointless indirection for us:
    # declare the CTM geometry here directly. The shell then connects exactly like the casing wall
    # it is embedded in, because the geometry loader compares CASING SURFACES rather than block
    # identities (see GtCtmSurface.java) -- a machine presents its casing, and a hatch presents the
    # casing the shape matcher linked it to.
    param([string]$Ns, [string]$Id)
    return New-CtmModel $Ns $Id
}

function New-PlainMachineCasingModel {
    # Escape hatch (-MachineShell plain): an opaque cube that never touches the custom loader.
    param([string]$Ns, [string]$Id)
    $nl = "`r`n"
    $s  = "{${nl}"
    $s += "  `"parent`": `"minecraft:block/cube_all`",${nl}"
    $s += "  `"textures`": {${nl}"
    $s += "    `"all`": `"${Ns}:block/$Id`"${nl}"
    $s += "  }${nl}"
    $s += "}${nl}"
    return $s
}

$targets = @()
if ($Name -ne '') {
    if (-not $Table.Contains($Name)) { throw "unknown casing '$Name'; known: $($Table.Keys -join ', ')" }
    $targets = @($Name)
} else {
    $targets = @($Table.Keys)
}

$errors = New-Object System.Collections.ArrayList

foreach ($id in $targets) {
    $spec = $Table[$id]
    $ns   = $spec.Ns
    $Assets = Join-Path $PackRoot "assets/$ns"
    $srcRoot = if ($spec.Contains('Src') -and $spec.Src -eq 'modern') { $GtModernRoot } else { $GtRoot }
    $gtBasePng  = Join-Path $srcRoot ("textures/$($spec.GtBase).png")
    $gtSheetPng = Join-Path $srcRoot ("textures/$($spec.GtBase)_ctm.png")
    Assert-File $gtBasePng  'GregTech base texture'
    Assert-File $gtSheetPng 'GregTech CTM sheet'

    $baseMd5  = (Get-FileHash -LiteralPath $gtBasePng  -Algorithm MD5).Hash
    $sheetMd5 = (Get-FileHash -LiteralPath $gtSheetPng -Algorithm MD5).Hash
    if ($baseMd5 -ne $spec.BaseMd5)  { throw "base texture changed for '$id': $baseMd5 (expected $($spec.BaseMd5))" }
    if ($sheetMd5 -ne $spec.SheetMd5) { throw "CTM sheet changed for '$id': $sheetMd5 (expected $($spec.SheetMd5))" }

    # Optional cap pair (top / bottom). Only a handful of GregTech casings separate their caps from
    # their sides, and MI blocks are plain cube_all, so the caps are what makes the copy faithful.
    $hasCap = $spec.Contains('GtCap')
    if ($hasCap) {
        $gtCapPng      = Join-Path $srcRoot ("textures/$($spec.GtCap).png")
        $gtCapSheetPng = Join-Path $srcRoot ("textures/$($spec.GtCap)_ctm.png")
        Assert-File $gtCapPng      'GregTech cap texture'
        Assert-File $gtCapSheetPng 'GregTech cap CTM sheet'
        $capMd5      = (Get-FileHash -LiteralPath $gtCapPng      -Algorithm MD5).Hash
        $capSheetMd5 = (Get-FileHash -LiteralPath $gtCapSheetPng -Algorithm MD5).Hash
        if ($capMd5 -ne $spec.CapMd5) { throw "cap texture changed for '$id': $capMd5 (expected $($spec.CapMd5))" }
        if ($capSheetMd5 -ne $spec.CapSheetMd5) { throw "cap CTM sheet changed for '$id': $capSheetMd5 (expected $($spec.CapSheetMd5))" }
    }

    $bsPath  = Join-Path $Assets "blockstates/$id.json"
    $mdlPath = Join-Path $Assets "models/block/$id.json"
    $texPath = Join-Path $Assets "textures/block/$id.png"
    $sheetPath = Join-Path $Assets "textures/block/${id}_ctm.png"
    $capPath      = Join-Path $Assets "textures/block/${id}_cap.png"
    $capSheetPath = Join-Path $Assets "textures/block/${id}_cap_ctm.png"
    # Most casings keep their old athena tiles under textures/block/casings/<id>, but a few sit in a
    # differently named folder (Modern Industrialization's steel casing uses casings/steel), so allow
    # an explicit override instead of guessing.
    $ctmRel  = if ($spec.ContainsKey('CtmDir')) { $spec.CtmDir } else { "casings/$id" }
    $ctmDir  = Join-Path $Assets "textures/block/$ctmRel"
    $mcmPath = Join-Path $Assets "models/machine_casing/$id.json"
    $itemPath = Join-Path $Assets "models/item/$id.json"

    Write-Host ""
    Write-Host "== $id"
    Write-Host "   GT base : $($spec.GtBase).png  $baseMd5"
    Write-Host "   GT sheet: $($spec.GtBase)_ctm.png  $sheetMd5"
    if ($hasCap) {
        Write-Host "   GT cap  : $($spec.GtCap).png  $capMd5"
        Write-Host "   GT cap s: $($spec.GtCap)_ctm.png  $capSheetMd5"
    }

    if ($WhatIf) {
        Write-Host "   [whatif] would write blockstate $bsPath"
        Write-Host "   [whatif] would write model      $mdlPath"
        Write-Host "   [whatif] would write item model $itemPath"
        Write-Host "   [whatif] would copy base texture into $texPath"
        Write-Host "   [whatif] would copy CTM sheet  into $sheetPath"
        if ($hasCap) {
            Write-Host "   [whatif] would copy cap texture into $capPath"
            Write-Host "   [whatif] would copy cap CTM sheet into $capSheetPath"
        }
        if ($spec.IsMachineCasing) { Write-Host "   [whatif] would write machine casing model $mcmPath" }
        if ($ns -eq 'smfcore' -and $spec.ContainsKey('MirrorMod') -and $spec.MirrorMod) {
            Write-Host "   [whatif] would mirror blockstate/model/item/2 textures into src/main/resources/assets/$ns"
            Write-Host "   [whatif] would remove the mod's own athena tiles under src/main/resources/assets/$ns/textures/block/casings/$id"
        }
        if (Test-Path -LiteralPath $ctmDir) { Write-Host "   [whatif] would remove athena tiles in $ctmDir" }
        foreach ($dead in @("$id`_top.png", "$id`_side.png", "$id`_bottom.png")) {
            $p = Join-Path $Assets "textures/block/$dead"
            if (Test-Path -LiteralPath $p) { Write-Host "   [whatif] would remove dead texture $dead" }
        }
        continue
    }

    Backup-File $bsPath  "blockstates/$id.json"
    Backup-File $mdlPath "models/block/$id.json"
    Backup-File $texPath "textures/block/$id.png"
    Backup-File $sheetPath "textures/block/${id}_ctm.png"
    Backup-File $capPath "textures/block/${id}_cap.png"
    Backup-File $capSheetPath "textures/block/${id}_cap_ctm.png"
    Backup-File $itemPath "models/item/$id.json"

    $bsDir = Split-Path -Parent $bsPath
    if (-not (Test-Path -LiteralPath $bsDir))  { New-Item -ItemType Directory -Path $bsDir -Force | Out-Null }
    $mdlDir = Split-Path -Parent $mdlPath
    if (-not (Test-Path -LiteralPath $mdlDir)) { New-Item -ItemType Directory -Path $mdlDir -Force | Out-Null }

    [System.IO.File]::WriteAllText($bsPath,  (New-Blockstate $ns $id), $Utf8)
    [System.IO.File]::WriteAllText($mdlPath, (New-CtmModel $ns $id -Cap:$hasCap), $Utf8)

    # The held item must not inherit the custom-geometry model. NeoForge bakes an item model from
    # BlockModel#getElements() of its parent, and a model that declares a `loader` reports an empty
    # element list (BlockModel: `if (customData.hasCustomGeometry()) return emptyList();`), so the
    # item would bake to zero quads and vanish from the hand and the inventory.
    $itemDir = Split-Path -Parent $itemPath
    if (-not (Test-Path -LiteralPath $itemDir)) { New-Item -ItemType Directory -Path $itemDir -Force | Out-Null }
    [System.IO.File]::WriteAllText($itemPath, (New-PlainMachineCasingModel $ns $id), $Utf8)

    Copy-Item -LiteralPath $gtBasePng -Destination $texPath -Force
    Copy-Item -LiteralPath $gtSheetPng -Destination $sheetPath -Force
    if ($hasCap) {
        Copy-Item -LiteralPath $gtCapPng -Destination $capPath -Force
        Copy-Item -LiteralPath $gtCapSheetPng -Destination $capSheetPath -Force
    }

    # --- mod-side mirror ------------------------------------------------------
    # See the MirrorMod comment above the table: bring the copy that ships inside the mod
    # to exactly the same state, so the block cannot fall back to the mod's own athena set.
    $modAssets = $null
    $modRemoved = 0
    if ($ns -eq 'smfcore' -and $spec.ContainsKey('MirrorMod') -and $spec.MirrorMod) {
        $modAssets = Join-Path $RepoRoot "src/main/resources/assets/$ns"
        $mBs      = Join-Path $modAssets "blockstates/$id.json"
        $mMdl     = Join-Path $modAssets "models/block/$id.json"
        $mItem    = Join-Path $modAssets "models/item/$id.json"
        $mTex     = Join-Path $modAssets "textures/block/$id.png"
        $mSheet   = Join-Path $modAssets "textures/block/${id}_ctm.png"
        $mCtmDir  = Join-Path $modAssets "textures/block/$ctmRel"

        foreach ($p in @($mBs, $mMdl, $mItem, $mTex, $mSheet)) {
            if (-not (Test-Path -LiteralPath $p)) { continue }
            Backup-File $p (($p.Substring($modAssets.Length).TrimStart('\', '/') -replace '\\', '/')) -Root $BackupModRoot
        }
        foreach ($d in @((Split-Path -Parent $mBs), (Split-Path -Parent $mMdl), (Split-Path -Parent $mItem), (Split-Path -Parent $mTex))) {
            if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
        }
        [System.IO.File]::WriteAllText($mBs,   (New-Blockstate $ns $id), $Utf8)
        [System.IO.File]::WriteAllText($mMdl,  (New-CtmModel $ns $id), $Utf8)
        [System.IO.File]::WriteAllText($mItem, (New-PlainMachineCasingModel $ns $id), $Utf8)
        Copy-Item -LiteralPath $gtBasePng  -Destination $mTex   -Force
        Copy-Item -LiteralPath $gtSheetPng -Destination $mSheet -Force

        $modDead = @()
        if (Test-Path -LiteralPath $mCtmDir) { $modDead += @(Get-ChildItem -LiteralPath $mCtmDir -Recurse -File) }
        foreach ($dead in @("$id`_top.png", "$id`_side.png", "$id`_bottom.png")) {
            $p = Join-Path $modAssets "textures/block/$dead"
            if (Test-Path -LiteralPath $p) { $modDead += @(Get-Item -LiteralPath $p) }
        }
        foreach ($f in $modDead) {
            $rel = $f.FullName.Substring($modAssets.Length).TrimStart('\', '/') -replace '\\', '/'
            Backup-File $f.FullName $rel -Root $BackupModRoot
            Remove-Item -LiteralPath $f.FullName -Force
        }
        if (Test-Path -LiteralPath $mCtmDir) { Remove-Item -LiteralPath $mCtmDir -Recurse -Force }
        $modRemoved = $modDead.Count
    }

    # Machine shell: same connected look as the casing wall (see New-MachineCasingModel).
    # Only MI machine casings have a models/machine_casing/<key>.json; for everything else
    # (coils, plating, glass) writing one would just create a model nothing ever loads.
    if ($spec.IsMachineCasing) {
        Backup-File $mcmPath "models/machine_casing/$id.json"
        $mcmDir = Split-Path -Parent $mcmPath
        if (-not (Test-Path -LiteralPath $mcmDir)) { New-Item -ItemType Directory -Path $mcmDir -Force | Out-Null }
        $mcmText = if ($MachineShell -eq 'plain') { New-PlainMachineCasingModel $ns $id } else { New-MachineCasingModel $ns $id }
        [System.IO.File]::WriteAllText($mcmPath, $mcmText, $Utf8)
    }

    # Dead files left behind by the old athena pipeline.
    $deadFiles = @()
    if (Test-Path -LiteralPath $ctmDir) {
        $deadFiles += @(Get-ChildItem -LiteralPath $ctmDir -Recurse -File)
    }
    foreach ($dead in @("$id`_top.png", "$id`_side.png", "$id`_bottom.png")) {
        $p = Join-Path $Assets "textures/block/$dead"
        if (Test-Path -LiteralPath $p) { $deadFiles += @(Get-Item -LiteralPath $p) }
    }
    foreach ($f in $deadFiles) {
        $rel = $f.FullName.Substring($Assets.Length).TrimStart('\', '/') -replace '\\', '/'
        Backup-File $f.FullName $rel
        Remove-Item -LiteralPath $f.FullName -Force
    }
    if (Test-Path -LiteralPath $ctmDir) { Remove-Item -LiteralPath $ctmDir -Recurse -Force }

    # --- verification ---
    $bsText  = Get-Content -LiteralPath $bsPath  -Raw
    $mdlText = Get-Content -LiteralPath $mdlPath -Raw
    if ($bsText -match 'athena') {
        [void]$errors.Add("$id : blockstate still mentions athena"); }
    if ($bsText -notmatch [regex]::Escape("${ns}:block/$id")) {
        [void]$errors.Add("$id : blockstate does not point at its own model"); }
    if ($mdlText -notmatch '"smfcore:gt_ctm"') {
        [void]$errors.Add("$id : model is missing the smfcore:gt_ctm loader"); }
    if ($mdlText -notmatch [regex]::Escape("${ns}:block/${id}_ctm")) {
        [void]$errors.Add("$id : model does not reference the CTM sheet") }
    if ($mdlText -match 'gtceu:') {
        [void]$errors.Add("$id : model samples a gtceu: texture -- GregTech will replace it with its own CTMBakedModel and MI loses the front direction") }
    if ($hasCap) {
        if ($mdlText -notmatch [regex]::Escape("`"top`": `"${ns}:block/${id}_cap`"")) {
            [void]$errors.Add("$id : model has no cap override for the top face") }
        if ($mdlText -notmatch [regex]::Escape("`"bottom`": `"${ns}:block/${id}_cap`"")) {
            [void]$errors.Add("$id : model has no cap override for the bottom face") }
        if (-not (Test-Path -LiteralPath $capPath)) {
            [void]$errors.Add("$id : cap texture was not copied into the pack") }
        elseif ((Get-FileHash -LiteralPath $capPath -Algorithm MD5).Hash -ne $spec.CapMd5) {
            [void]$errors.Add("$id : cap texture in the pack is not the GregTech cap") }
        if (-not (Test-Path -LiteralPath $capSheetPath)) {
            [void]$errors.Add("$id : cap CTM sheet was not copied into the pack") }
        elseif ((Get-FileHash -LiteralPath $capSheetPath -Algorithm MD5).Hash -ne $spec.CapSheetMd5) {
            [void]$errors.Add("$id : cap CTM sheet in the pack is not the GregTech cap sheet") }
    } else {
        if ($mdlText -match '_cap') {
            [void]$errors.Add("$id : model references a cap texture but the entry declares none") }
    }
    $itemText = Get-Content -LiteralPath $itemPath -Raw
    if ($itemText -match 'smfcore:gt_ctm') {
        [void]$errors.Add("$id : item model routes through smfcore:gt_ctm, which bakes to no quads and makes the item invisible") }
    if ($itemText -notmatch [regex]::Escape('minecraft:block/cube_all')) {
        [void]$errors.Add("$id : item model is not a plain cube_all") }
    if ($itemText -notmatch [regex]::Escape("${ns}:block/$id")) {
        [void]$errors.Add("$id : item model does not sample ${ns}:block/$id") }
    if (-not (Test-Path -LiteralPath $sheetPath)) {
        [void]$errors.Add("$id : CTM sheet was not copied into the pack") }
    elseif ((Get-FileHash -LiteralPath $sheetPath -Algorithm MD5).Hash -ne $spec.SheetMd5) {
        [void]$errors.Add("$id : CTM sheet in the pack is not the GregTech sheet") }
    if (Test-Path -LiteralPath $ctmDir) {
        [void]$errors.Add("$id : athena tile directory still present"); }
    $newTexMd5 = (Get-FileHash -LiteralPath $texPath -Algorithm MD5).Hash
    if ($newTexMd5 -ne $spec.BaseMd5) {
        [void]$errors.Add("$id : fallback texture is not the GregTech base ($newTexMd5)") }

    if (-not $spec.IsMachineCasing) {
        # Nothing loads models/machine_casing/<key>.json for this block; make sure the script
        # did not leave one behind from an earlier run.
        if (Test-Path -LiteralPath $mcmPath) {
            [void]$errors.Add("$id : a machine casing model exists but MI never loads one for this block") }
    } elseif (-not (Test-Path -LiteralPath $mcmPath)) {
        [void]$errors.Add("$id : machine casing model was not written")
    } else {
        $mcmRead = Get-Content -LiteralPath $mcmPath -Raw
        if ($MachineShell -eq 'plain') {
            if ($mcmRead -match 'smfcore:gt_ctm|use_block_model|athena') {
                [void]$errors.Add("$id : plain machine casing model still routes the machine shell through a custom loader") }
            if ($mcmRead -notmatch [regex]::Escape("${ns}:block/$id")) {
                [void]$errors.Add("$id : plain machine casing model does not sample the casing texture") }
            Write-Host "   machine    : $((Get-Item -LiteralPath $mcmPath).Length) B  plain cube"
        } else {
            if ($mcmRead -notmatch '"smfcore:gt_ctm"') {
                [void]$errors.Add("$id : machine casing model is not using the smfcore:gt_ctm loader") }
            if ($mcmRead -notmatch [regex]::Escape("${ns}:block/${id}_ctm")) {
                [void]$errors.Add("$id : machine casing model does not reference the CTM sheet") }
            if ($mcmRead -match 'gtceu:') {
                [void]$errors.Add("$id : machine casing model samples a gtceu: texture -- GregTech will replace it with its own CTMBakedModel and MI loses the front direction") }
            if ($mcmRead -match 'use_block_model|athena') {
                [void]$errors.Add("$id : machine casing model still defers to another loader") }
            Write-Host "   machine    : $((Get-Item -LiteralPath $mcmPath).Length) B  connected (gt_ctm)"
        }
    }

    # --- verification (mod side) ----------------------------------------------
    if ($modAssets) {
        $mBsText   = Get-Content -LiteralPath $mBs   -Raw
        $mMdlText  = Get-Content -LiteralPath $mMdl  -Raw
        $mItemText = Get-Content -LiteralPath $mItem -Raw
        if ($mBsText -match 'athena') {
            [void]$errors.Add("$id : mod blockstate still mentions athena -- the placed block would keep the mod's own tiles") }
        if ($mBsText -notmatch [regex]::Escape("${ns}:block/$id")) {
            [void]$errors.Add("$id : mod blockstate does not point at its own model") }
        if ($mMdlText -notmatch '"smfcore:gt_ctm"') {
            [void]$errors.Add("$id : mod block model is missing the smfcore:gt_ctm loader") }
        if ($mMdlText -match 'gtceu:') {
            [void]$errors.Add("$id : mod block model samples a gtceu: texture") }
        if ($mItemText -match 'smfcore:gt_ctm') {
            [void]$errors.Add("$id : mod item model routes through smfcore:gt_ctm and would bake to nothing") }
        if (Test-Path -LiteralPath $mCtmDir) {
            [void]$errors.Add("$id : the mod still ships athena tiles for this block") }
        if (-not (Test-Path -LiteralPath $mSheet)) {
            [void]$errors.Add("$id : the mod has no CTM sheet") }
        elseif ((Get-FileHash -LiteralPath $mSheet -Algorithm MD5).Hash -ne $spec.SheetMd5) {
            [void]$errors.Add("$id : the mod's CTM sheet is not the GregTech sheet") }
        if ((Get-FileHash -LiteralPath $mTex -Algorithm MD5).Hash -ne $spec.BaseMd5) {
            [void]$errors.Add("$id : the mod's base texture is not the GregTech base") }
        Write-Host "   mod mirror : blockstate/model/item/textures rewritten, $modRemoved file(s) removed"
    }

    Write-Host "   blockstate : $((Get-Item -LiteralPath $bsPath).Length) B"
    Write-Host "   model      : $((Get-Item -LiteralPath $mdlPath).Length) B"
    Write-Host "   fallback   : $((Get-Item -LiteralPath $texPath).Length) B  md5 $newTexMd5"
    Write-Host "   removed    : $($deadFiles.Count) file(s) + athena tile directory"
}

Write-Host ""
if ($WhatIf) { Write-Host 'WHATIF DONE (nothing written)' ; exit 0 }

if ($errors.Count -gt 0) {
    foreach ($e in $errors) { Write-Host "x $e" }
    Write-Host 'GT CTM CASING FAILED'
    exit 1
}
Write-Host "GT CTM CASING DONE: $($targets.Count) casing(s) now read GregTech's 32x32 sheet directly"
exit 0
