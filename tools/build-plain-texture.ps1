# Replaces a plain block texture with a file taken verbatim from GregTech, and -- when the block has
# been given an `active` blockstate on the Java side -- builds that lit variant as well.
#
# "Plain" means the block ships a single cube_all model with no connected-texture sheet and no
# animation .mcmeta, so the resting port is one texture file: the blockstate and block model keep
# pointing at <namespace>:block/<id>, and we simply put GregTech's artwork at that path. This is why
# the script is separate from build-plain-casing.ps1 (that one also has to drop athena and emit
# _top/_bottom copies).
#
# ACTIVE VARIANT
# GregTech paints the running state with a second geometry layer: blockstates/<id>.json maps
# active=true to a cube_2_layer/all model whose top layer is <something>_bloom.png. Modern
# Industrialization blocks have a single plain model, so the bloom is composited onto the base instead
# and exported as <id>_active.png, with a two-variant blockstate and a plain cube_all model to match.
# The block itself must declare the property; for the Fusion Chamber that is done by MIBlockCoilMixin,
# which hands every id in its list to ActiveCasingBlock.
#
# This script only manages the blocks listed in $Table below. Do not add entries that belong to
# build-gt-ctm-casing.ps1, build-plain-casing.ps1, build-machine-skins.ps1 or build-plasma-casing.ps1
# -- those own the blockstate/model of their blocks and the two would fight.
#
# Outputs, under run/resourcepacks/GregTech-Refreshed-SMF/assets/<ns>/:
#   textures/block/<id>.png          GregTech's file, byte for byte
#   textures/block/<id>_active.png   base + bloom composited        (only with ActiveGt)
#   blockstates/<id>.json            active=false / active=true     (only with ActiveGt)
#   models/block/<id>_active.json    plain cube_all                 (only with ActiveGt)
# and removes a stale <id>.png.mcmeta sitting next to the base texture when present.
#
# Every file that already existed is saved to %TEMP%\plain-texture-before\pack\<ns>\... and the mod's
# own copies to %TEMP%\plain-texture-before\mod\<ns>\..., so an old hand-drawn tile can never be lost.

param(
    [string]$Name = '',
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets'
$ModRoot  = Join-Path $RepoRoot 'src/main/resources/assets'
$GtRoot   = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures'
$Utf8 = New-Object System.Text.UTF8Encoding($false)

$Table = [ordered]@{
    # GregTech's fusion coil is a plain 16x16 cube: dark steel casing with a raised grey ring. Its
    # blockstate only adds an active=true variant that swaps in cube_2_layer/all with
    # fusion_coil_bloom on top. Modern Industrialization's Fusion Chamber is a plain non-conductor
    # block, but MIBlockCoilMixin now hands it ActiveCasingBlock, so it carries the same `active`
    # property and the ring can light up while the reactor runs.
    'modern_industrialization:fusion_chamber' = @{
        Gt         = 'block/casings/fusion/fusion_coil.png'
        Md5        = '4A0751AFC37903D20598DC521998752F'
        Size       = 580
        ActiveGt   = 'block/casings/fusion/fusion_coil_bloom.png'
        ActiveMd5  = '23F35F798FEBA34C440B24ECB4FE0317'
        ActiveSize = 345
    }
}

function Backup-File {
    param([string]$Path, [string]$Root, [string]$Namespace)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $rel = $Path.Substring($Root.Length).TrimStart('\', '/')
    $dest = Join-Path (Join-Path $env:TEMP "plain-texture-before/$Namespace") $rel
    if (Test-Path -LiteralPath $dest) { return }
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $dest
}

function Get-Md5 { param([string]$Path) (Get-FileHash -LiteralPath $Path -Algorithm MD5).Hash }

function Write-Text {
    param([string]$Path, [string]$Text)
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [System.IO.File]::WriteAllText($Path, $Text, $Utf8)
}

# GregTech renders the running state as cube_2_layer/all: the bloom is drawn over the base and its
# transparent pixels let the base through, so compositing is a straight source-over with a binary
# alpha. The result is what the block looks like while the machine runs.
function New-Composite {
    param([string]$BasePath, [string]$TopPath, [string]$OutPath)
    $baseBmp = New-Object System.Drawing.Bitmap($BasePath)
    $topBmp  = New-Object System.Drawing.Bitmap($TopPath)
    try {
        $outBmp = New-Object System.Drawing.Bitmap($baseBmp.Width, $baseBmp.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        try {
            $changed = 0
            for ($y = 0; $y -lt $baseBmp.Height; $y++) {
                for ($x = 0; $x -lt $baseBmp.Width; $x++) {
                    $b = $baseBmp.GetPixel($x, $y)
                    $t = $topBmp.GetPixel($x, $y)
                    if ($t.A -eq 0) {
                        $outBmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $b.R, $b.G, $b.B))
                    } else {
                        $outBmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $t.R, $t.G, $t.B))
                        $changed++
                    }
                }
            }
            $tmp = "$OutPath.new"
            $outBmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
            Move-Item -LiteralPath $tmp -Destination $OutPath -Force
            return $changed
        } finally { $outBmp.Dispose() }
    } finally {
        $baseBmp.Dispose()
        $topBmp.Dispose()
    }
}

Add-Type -AssemblyName System.Drawing

$wanted = @($Table.Keys)
if ($Name) {
    $hit = @($wanted | Where-Object { $_ -eq $Name -or $_ -eq "modern_industrialization:$Name" })
    if ($hit.Count -eq 0) { throw "unknown name '$Name'; expected one of: $($wanted -join ', ')" }
    $wanted = $hit
}

$errors = New-Object System.Collections.Generic.List[string]
$done = 0

foreach ($key in $wanted) {
    $spec = $Table[$key]
    $parts = $key.Split(':')
    $ns = $parts[0]
    $id = $parts[1]
    $rel = "textures/block/$id.png"

    Write-Host ""
    Write-Host "[$key]"

    $src = Join-Path $GtRoot $spec.Gt
    if (-not (Test-Path -LiteralPath $src)) { $errors.Add("${key}: GregTech source missing: $($spec.Gt)"); continue }
    $srcSize = (Get-Item -LiteralPath $src).Length
    $srcMd5 = Get-Md5 $src
    Write-Host "   GT source : $($spec.Gt)  $srcSize B  $srcMd5"
    if ($srcSize -ne $spec.Size) { $errors.Add("${key}: source is $srcSize B, expected $($spec.Size) B") }
    if ($srcMd5 -ne $spec.Md5) { $errors.Add("${key}: source md5 is $srcMd5, expected $($spec.Md5)") }

    $hasActive = $spec.ContainsKey('ActiveGt')
    $activeSrc = $null
    if ($hasActive) {
        $activeSrc = Join-Path $GtRoot $spec.ActiveGt
        if (-not (Test-Path -LiteralPath $activeSrc)) {
            $errors.Add("${key}: GregTech bloom source missing: $($spec.ActiveGt)")
            continue
        }
        $actSize = (Get-Item -LiteralPath $activeSrc).Length
        $actMd5 = Get-Md5 $activeSrc
        Write-Host "   GT bloom  : $($spec.ActiveGt)  $actSize B  $actMd5"
        if ($actSize -ne $spec.ActiveSize) { $errors.Add("${key}: bloom is $actSize B, expected $($spec.ActiveSize) B") }
        if ($actMd5 -ne $spec.ActiveMd5) { $errors.Add("${key}: bloom md5 is $actMd5, expected $($spec.ActiveMd5)") }
    }

    $dst = Join-Path (Join-Path $PackRoot $ns) $rel
    $dstDir = Split-Path -Parent $dst
    $oldSize = if (Test-Path -LiteralPath $dst) { (Get-Item -LiteralPath $dst).Length } else { 0 }
    Write-Host "   target    : assets/$ns/$rel  (was $oldSize B)"

    if ($WhatIf) {
        Write-Host "   [whatif] would copy verbatim"
        if ($hasActive) { Write-Host "   [whatif] would also build $id`_active.png + blockstate + active model" }
        continue
    }

    if (-not (Test-Path -LiteralPath $dstDir)) { New-Item -ItemType Directory -Path $dstDir -Force | Out-Null }
    Backup-File -Path $dst -Root $PackRoot -Namespace 'pack'
    Backup-File -Path (Join-Path (Join-Path $ModRoot $ns) $rel) -Root $ModRoot -Namespace 'mod'

    [System.IO.File]::Copy($src, $dst, $true)
    $mcmeta = "$dst.mcmeta"
    if (Test-Path -LiteralPath $mcmeta) {
        Backup-File -Path $mcmeta -Root $PackRoot -Namespace 'pack'
        Remove-Item -LiteralPath $mcmeta -Force
        Write-Host "   removed   : stale $(Split-Path -Leaf $mcmeta)"
    }

    $newSize = (Get-Item -LiteralPath $dst).Length
    $newMd5 = Get-Md5 $dst
    Write-Host "   written   : $newSize B  $newMd5"
    if ($newMd5 -ne $spec.Md5) { $errors.Add("${key}: written file md5 $newMd5 does not match the source") }

    # ---- active variant ----------------------------------------------------------------------
    if ($hasActive) {
        $activeDst = Join-Path $dstDir "$id`_active.png"
        Backup-File -Path $activeDst -Root $PackRoot -Namespace 'pack'
        $litPixels = New-Composite -BasePath $dst -TopPath $activeSrc -OutPath $activeDst
        Write-Host "   active    : $(Split-Path -Leaf $activeDst)  $((Get-Item -LiteralPath $activeDst).Length) B  ($litPixels lit pixel(s))"
        if ($litPixels -le 0) { $errors.Add("${key}: bloom painted no pixel; the lit variant would look identical") }

        $statePath = Join-Path (Join-Path $PackRoot $ns) "blockstates/$id.json"
        $modelPath = Join-Path (Join-Path $PackRoot $ns) "models/block/$id`_active.json"
        Backup-File -Path $statePath -Root $PackRoot -Namespace 'pack'
        Backup-File -Path $modelPath -Root $PackRoot -Namespace 'pack'

        $stateText = @"
{
  "variants": {
    "active=false": {
      "model": "$ns`:block/$id"
    },
    "active=true": {
      "model": "$ns`:block/$id`_active"
    }
  }
}
"@
        Write-Text -Path $statePath -Text $stateText
        $modelText = @"
{
  "parent": "minecraft:block/cube_all",
  "textures": {
    "all": "$ns`:block/$id`_active"
  }
}
"@
        Write-Text -Path $modelPath -Text $modelText

        $stateRead = Get-Content -LiteralPath $statePath -Raw
        if ($stateRead -notmatch '"active=false"' -or $stateRead -notmatch '"active=true"') {
            $errors.Add("${key}: blockstate does not declare both active=false and active=true")
        }
        if ($stateRead -match 'athena|"loader"') { $errors.Add("${key}: blockstate still references a loader") }
        $modelRead = Get-Content -LiteralPath $modelPath -Raw
        if ($modelRead -match '"loader"') { $errors.Add("${key}: active model carries a loader") }
        if ($modelRead -notmatch [regex]::Escape("$ns`:block/$id`_active")) {
            $errors.Add("${key}: active model does not sample $ns`:block/$id`_active")
        }

        # The two variants have to differ, otherwise the property buys nothing.
        $baseBmp = New-Object System.Drawing.Bitmap($dst)
        $litBmp  = New-Object System.Drawing.Bitmap($activeDst)
        try {
            $diff = 0
            for ($y = 0; $y -lt $baseBmp.Height; $y++) {
                for ($x = 0; $x -lt $baseBmp.Width; $x++) {
                    if ($baseBmp.GetPixel($x, $y).ToArgb() -ne $litBmp.GetPixel($x, $y).ToArgb()) { $diff++ }
                }
            }
            Write-Host "   diff      : $diff pixel(s) differ between idle and lit"
            if ($diff -le 0) { $errors.Add("${key}: lit texture is identical to the idle one") }
        } finally { $baseBmp.Dispose(); $litBmp.Dispose() }
    }

    # ---- basic checks ------------------------------------------------------------------------
    $bmp = New-Object System.Drawing.Bitmap($dst)
    try {
        if ($bmp.Width -ne 16 -or $bmp.Height -ne 16) {
            $errors.Add("${key}: texture is $($bmp.Width)x$($bmp.Height), expected 16x16")
        }
        $holes = 0
        for ($y = 0; $y -lt $bmp.Height; $y++) {
            for ($x = 0; $x -lt $bmp.Width; $x++) {
                if ($bmp.GetPixel($x, $y).A -ne 255) { $holes++ }
            }
        }
        if ($holes -ne 0) { $errors.Add("${key}: $holes pixel(s) are not fully opaque") }
        Write-Host "   opaque    : $($bmp.Width * $bmp.Height - $holes)/$($bmp.Width * $bmp.Height)"
    } finally { $bmp.Dispose() }

    # The idle model has to keep sampling exactly the path we just wrote, otherwise the new file
    # would sit there unused. When the pack does not override the model, the mod's generated copy is
    # the contract.
    $modelCandidates = @(
        (Join-Path (Join-Path $PackRoot $ns) "models/block/$id.json"),
        (Join-Path $RepoRoot ".refer/Modern-Industrialization-1.21.x/src/generated/resources/assets/$ns/models/block/$id.json")
    )
    $idleModel = $null
    foreach ($cand in $modelCandidates) { if (Test-Path -LiteralPath $cand) { $idleModel = $cand; break } }
    if (-not $idleModel) { $errors.Add("${key}: no block model found for $ns`:block/$id") }
    else {
        $idleRead = Get-Content -LiteralPath $idleModel -Raw
        if ($idleRead -notmatch [regex]::Escape("$ns`:block/$id")) {
            $errors.Add("${key}: $(Split-Path -Leaf $idleModel) does not sample $ns`:block/$id")
        }
        if ($idleRead -match '"loader"') { $errors.Add("${key}: idle model still carries a loader; this is not a plain block") }
        Write-Host "   idle model: $(Split-Path -Leaf $idleModel) samples $ns`:block/$id"
    }

    $done++
}

Write-Host ""
if ($errors.Count -gt 0) {
    Write-Host "PLAIN TEXTURE FAILED:" -ForegroundColor Red
    $errors | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
    exit 1
}
if ($WhatIf) { Write-Host "PLAIN TEXTURE (what-if): $($wanted.Count) block(s) would be updated"; exit 0 }
Write-Host "PLAIN TEXTURE DONE: $done block(s) now carry GregTech's artwork verbatim"
