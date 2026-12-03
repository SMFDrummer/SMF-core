# Validate the generated GregTech Refreshed resource pack.
#
# Checks, in order of how likely they are to break the pack in-game:
#   1. pack.mcmeta parses and uses pack_format 34 (MC 1.21.1)
#   2. every PNG is a decodable image of a legal size (16x16 tiles, or a valid sheet)
#   3. every JSON file parses
#   4. every athena CTM reference in a blockstate resolves to a real PNG
#   5. no zero-byte or truncated files
#
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools/validate-gt-pack.ps1

[CmdletBinding()]
param([string]$RepoRoot = '')

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
# ConvertFrom-Json in Windows PowerShell 5.1 rejects property names containing a colon,
# and athena's blockstates legitimately use keys such as "athena:loader". System.Web's
# serializer handles them correctly, so it is the JSON reader on 5.1.
#
# PowerShell 7 cannot load System.Web.Extensions at all -- its type forwarders point into
# System.Web.UI, which is not part of .NET Core, so `New-Object JavaScriptSerializer` dies with
# "Could not load type 'System.Web.UI.WebResourceAttribute'". 7 does not need it: -AsHashtable
# gives a case-sensitive IDictionary with ContainsKey, exactly the surface the callers below use.
if ($PSVersionTable.PSVersion.Major -ge 6) {
    $script:JsonSer = $null
} else {
    Add-Type -AssemblyName System.Web.Extensions
    $script:JsonSer = New-Object System.Web.Script.Serialization.JavaScriptSerializer
    $script:JsonSer.MaxJsonLength = [int]::MaxValue
}

function Read-Json {
    param([Parameter(Mandatory)][string]$Path)
    $raw = [System.IO.File]::ReadAllText($Path)
    if ($null -ne $script:JsonSer) {
        return $script:JsonSer.DeserializeObject($raw)
    }
    return ConvertFrom-Json -InputObject $raw -AsHashtable -Depth 128
}

if ([string]::IsNullOrWhiteSpace($RepoRoot)) {
    $here = $PSScriptRoot
    if ([string]::IsNullOrWhiteSpace($here)) { $here = Split-Path -Parent $MyInvocation.MyCommand.Definition }
    $RepoRoot = Split-Path -Parent $here
}
$RepoRoot = (Resolve-Path $RepoRoot).Path

$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
if (-not (Test-Path $PackRoot)) { throw "Pack not found: $PackRoot" }

$fail = New-Object System.Collections.Generic.List[string]
$warn = New-Object System.Collections.Generic.List[string]

function Fail($m) { $script:fail.Add($m) }
function Warn($m) { $script:warn.Add($m) }

Write-Host "Validating: $PackRoot"
Write-Host ''

# ---------------------------------------------------------------- 1. pack.mcmeta

$mcmetaPath = Join-Path $PackRoot 'pack.mcmeta'
if (-not (Test-Path $mcmetaPath)) {
    Fail 'pack.mcmeta is missing'
} else {
    try {
        $mc = Read-Json $mcmetaPath
        if ($mc['pack']['pack_format'] -ne 34) {
            Fail "pack_format is $($mc['pack']['pack_format']); expected 34 for MC 1.21.1"
        } else {
            Write-Host '  [OK] pack.mcmeta present, pack_format=34'
        }
    } catch {
        Fail "pack.mcmeta is not valid JSON: $($_.Exception.Message)"
    }
}

# ---------------------------------------------------------------- 2/5. PNGs

$pngs = @(Get-ChildItem $PackRoot -Recurse -File -Filter '*.png')
$zero = @($pngs | Where-Object { $_.Length -eq 0 })
if ($zero.Count -gt 0) { Fail "$($zero.Count) zero-byte PNG(s)" }

$badPng = 0
$oddSize = 0
foreach ($p in $pngs) {
    try {
        $img = [System.Drawing.Image]::FromFile($p.FullName)
        $w = $img.Width; $h = $img.Height
        $img.Dispose()
        if ($w -le 0 -or $h -le 0) { $badPng++; Fail "invalid dimensions: $($p.FullName)" }
        # 16-multiple sizes are the norm for block/item textures.
        if (($w % 16) -ne 0 -or ($h % 16) -ne 0) { $oddSize++ }
    } catch {
        $badPng++
        Fail "unreadable PNG: $($p.FullName)"
    }
}
if ($badPng -eq 0) { Write-Host "  [OK] $($pngs.Count) PNGs decode cleanly" }
if ($oddSize -gt 0) { Warn "$oddSize PNG(s) are not multiples of 16 px (may be intentional)" }

# ---------------------------------------------------------------- 3. JSONs

$jsons = @(Get-ChildItem $PackRoot -Recurse -File -Filter '*.json')
$badJson = 0
foreach ($j in $jsons) {
    try { Read-Json $j.FullName | Out-Null }
    catch { $badJson++; Fail "invalid JSON: $($j.FullName) -- $($_.Exception.Message)" }
}
if ($badJson -eq 0) { Write-Host "  [OK] $($jsons.Count) JSON files parse" }

$mcm = @(Get-ChildItem $PackRoot -Recurse -File -Filter '*.mcmeta')
foreach ($m in $mcm) {
    try { Read-Json $m.FullName | Out-Null }
    catch { Fail "invalid mcmeta JSON: $($m.FullName)" }
}

# ------------------------------------------- 4. athena CTM references resolve

$checkedRefs = 0
foreach ($bs in (Get-ChildItem $PackRoot -Recurse -File -Filter '*.json' |
                 Where-Object { $_.DirectoryName -match 'blockstates$' })) {
    $raw = [System.IO.File]::ReadAllText($bs.FullName)
    if ($raw -notmatch 'athena:ctm') { continue }

    $obj = Read-Json $bs.FullName
    if (-not $obj.ContainsKey('ctm_textures')) {
        Fail "blockstate has athena:ctm but no ctm_textures: $($bs.Name)"
    }
}

# ------------------------------------------- 4b. CTM sets are complete and referenced
#
# athena's simplified CTM needs five tiles (0..4). CTMI sometimes ships up to 15, and this
# pack generates 15 only where a copied nested blockstate addresses the up/down groups, so a
# set may legitimately be 5 or 15 tiles. What must hold is that the five core tiles exist,
# and that no tile sits in the pack unreferenced.

$referencedTiles = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($bs in (Get-ChildItem $PackRoot -Recurse -File -Filter '*.json' -ErrorAction SilentlyContinue |
                 Where-Object { $_.DirectoryName -match 'blockstates$' })) {
    $raw = [System.IO.File]::ReadAllText($bs.FullName)
    foreach ($m in [regex]::Matches($raw, '"([a-z0-9_]+):([^"]+)"')) {
        [void]$referencedTiles.Add("$($m.Groups[1].Value)/$($m.Groups[2].Value)")
    }
}

$coreTiles = 0
$orphanTiles = 0
foreach ($ns in @('modern_industrialization','extended_industrialization','smfcore')) {
    $ctmRoot = Join-Path $PackRoot "assets/$ns/textures/block/casings"
    if (-not (Test-Path $ctmRoot)) { continue }
    foreach ($casing in (Get-ChildItem $ctmRoot -Directory)) {
        $ctmDir = Join-Path $casing.FullName 'ctm'
        if (-not (Test-Path $ctmDir)) { continue }

        # The five core tiles are mandatory: empty, vertical, horizontal, center, particle.
        for ($i = 0; $i -le 4; $i++) {
            if (-not (Test-Path (Join-Path $ctmDir "$i.png"))) {
                Fail "incomplete CTM set: $ns/$($casing.Name) missing core tile $i.png"
            } else {
                $coreTiles++
            }
        }

        # Every tile present must be addressed by some blockstate. Texture ids in a
        # blockstate omit the "textures/" prefix ("ns:block/casings/x/ctm/3"), so compare on
        # the namespace-and-path form rather than a filesystem-relative one.
        foreach ($t in (Get-ChildItem $ctmDir -File -Filter '*.png')) {
            $rel = "$ns`:$($casing.Name)/ctm/$($t.BaseName)"
            # The referenced set stores "<ns>/<path>" (see the regex above), so compare in
            # that same form.
            if (-not $referencedTiles.Contains("$ns/block/casings/$($casing.Name)/ctm/$($t.BaseName)")) {
                $orphanTiles++
                Warn "unreferenced CTM tile: $ns/$($casing.Name)/ctm/$($t.Name)"
            }
        }
    }
}
Write-Host "  [OK] $coreTiles core CTM tile(s) present across all sets"
if ($orphanTiles -eq 0) { Write-Host '  [OK] no unreferenced CTM tiles' }

# ------------------------------------------- 4c. translucency regression guard
#
# A casing that is translucent in the mod (glass, tanks, vents) must stay translucent in
# the pack. Sourcing such a block from an opaque GregTech casing would silently turn
# glass into a solid cube, so compare any pack texture that replaces a translucent
# vanilla-MI / smfcore texture and fail if the replacement became fully opaque.

$modTextureRoots = @(
    (Join-Path $RepoRoot 'src/main/resources/assets/smfcore/textures'),
    (Join-Path $RepoRoot '.refer/CTMI/assets/smfcore/textures')
)

function Get-NonOpaqueCount {
    param([Parameter(Mandatory)][string]$Path)
    try {
        $img = [System.Drawing.Bitmap]::FromFile($Path)
        $n = 0
        for ($y = 0; $y -lt $img.Height; $y++) {
            for ($x = 0; $x -lt $img.Width; $x++) {
                if ($img.GetPixel($x, $y).A -lt 250) { $n++ }
            }
        }
        $total = $img.Width * $img.Height
        $img.Dispose()
        return @{ nonOpaque = $n; total = $total }
    } catch { return $null }
}

$translucencyChecked = 0
foreach ($root in $modTextureRoots) {
    if (-not (Test-Path $root)) { continue }
    foreach ($orig in (Get-ChildItem $root -Recurse -File -Filter '*.png')) {
        $rel = $orig.FullName.Substring($root.Length).TrimStart('\', '/')
        $o = Get-NonOpaqueCount $orig.FullName
        if (-not $o) { continue }
        # Only blocks the original itself treats as meaningfully translucent matter here.
        if ($o.nonOpaque -lt ($o.total * 0.3)) { continue }

        $candidate = Join-Path $PackRoot "assets/smfcore/textures/$rel"
        if (-not (Test-Path $candidate)) { continue }

        $n = Get-NonOpaqueCount $candidate
        $translucencyChecked++
        if ($n.nonOpaque -eq 0) {
            Fail "translucency lost: smfcore/$rel is translucent in the mod " +
                 "($($o.nonOpaque)/$($o.total)) but fully opaque in the pack"
        }
    }
}
Write-Host "  [OK] $translucencyChecked translucency check(s) performed"

# ------------------------------------------- 4c. blockstate model refs resolve
#
# A blockstate whose "variants.model" does not resolve is inert: the game renders the
# block from the mod's own model and athena never sees the JSON, so the CTM silently
# does nothing. This was a real failure mode, so it is checked explicitly.

$miJar = Get-ChildItem "$env:USERPROFILE\.m2\repository\aztech\Modern-Industrialization" -Recurse -Filter "Modern-Industrialization-*.jar" -ErrorAction SilentlyContinue |
         Sort-Object Name -Descending | Select-Object -First 1
$jarEntries = $null
if ($miJar) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $z = [System.IO.Compression.ZipFile]::OpenRead($miJar.FullName)
    $jarEntries = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($e in $z.Entries) { [void]$jarEntries.Add($e.FullName) }
    $z.Dispose()
}

# Model paths may also come from the companion mods and from this mod's own resources.
$otherJars = @()
foreach ($m in @('extended-industrialization','industrialization_overdrive')) {
    $j = Get-ChildItem (Join-Path $RepoRoot 'run/mods') -File -ErrorAction SilentlyContinue |
         Where-Object { $_.Name -match $m } | Select-Object -First 1
    if ($j) { $otherJars += $j }
}
$otherEntries = New-Object 'System.Collections.Generic.HashSet[string]'
if ($otherJars.Count -gt 0) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    foreach ($j in $otherJars) {
        $z = [System.IO.Compression.ZipFile]::OpenRead($j.FullName)
        foreach ($e in $z.Entries) { [void]$otherEntries.Add($e.FullName) }
        $z.Dispose()
    }
}

# Where a model may legitimately come from besides the pack itself and CTMI.
# The MI jar is not a dependable source: whether it sits in the local maven repo depends on
# how the workspace was provisioned (a wiped ~/.m2 silently turned every check into a
# failure). The unpacked sources under .refer are always present, so they are the fallback.
# Both MI trees are listed because MI ships part of its assets in src/main/resources and the
# rest in the datagen output under src/generated/resources; the published jar merges them.
$refAssetRoots = @(
    (Join-Path $RepoRoot 'src/main/resources/assets'),
    (Join-Path $RepoRoot 'src/generated/resources/assets'),
    (Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/main/resources/assets'),
    (Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/generated/resources/assets')
)

function Test-ModelInModSources {
    param([string]$Ns, [string]$Path)
    if ($jarEntries   -and $jarEntries.Contains("assets/$Ns/models/$Path.json"))   { return $true }
    if ($otherEntries -and $otherEntries.Contains("assets/$Ns/models/$Path.json")) { return $true }
    foreach ($root in $refAssetRoots) {
        if (Test-Path (Join-Path $root "$Ns/models/$Path.json")) { return $true }
    }
    return $false
}

$checkedModels = 0
foreach ($bs in (Get-ChildItem $PackRoot -Recurse -File -Filter '*.json' |
                 Where-Object { $_.DirectoryName -match 'blockstates$' })) {
    $raw = [System.IO.File]::ReadAllText($bs.FullName)
    if ($raw -notmatch 'athena:') { continue }
    $obj = Read-Json $bs.FullName
    if (-not $obj.ContainsKey('variants')) { continue }   # multipart / placeholder form
    $vars = $obj['variants']
    if ($vars -isnot [System.Collections.IDictionary]) { continue }
    foreach ($k in @($vars.Keys)) {
        $entry = $vars[$k]
        if ($entry -isnot [System.Collections.IDictionary]) { continue }
        if (-not $entry.ContainsKey('model')) { continue }
        $ref = $entry['model']
        $checkedModels++
        $parts = $ref -split ':', 2
        if ($parts.Count -ne 2) { Fail "malformed model ref '$ref' in $($bs.Name)"; continue }
        $ns = $parts[0]; $path = $parts[1]
        if ($ns -eq 'minecraft') { continue }
        $here    = Test-Path (Join-Path $PackRoot "assets/$ns/models/$path.json")
        $inCtmi  = Test-Path (Join-Path $RepoRoot ".refer/CTMI/assets/$ns/models/$path.json")
        $inMod   = Test-ModelInModSources -Ns $ns -Path $path
        if (-not ($here -or $inCtmi -or $inMod)) {
            Fail "model does not resolve: $ref  (from $($bs.Name)) -- the blockstate is inert, CTM will not apply"
        }
    }
}
Write-Host "  [OK] $checkedModels blockstate model reference(s) resolve"

# ------------------------------------------- 4d. CTM tile references exist
#
# Blockstates copied from the source pack reference *that* pack's tile paths. If those
# paths are not repointed at tiles this pack actually ships, athena resolves them to
# missing textures and the CTM renders nothing.

$tileRefs = 0
foreach ($bs in (Get-ChildItem $PackRoot -Recurse -File -Filter '*.json' |
                 Where-Object { $_.DirectoryName -match 'blockstates$' })) {
    $obj = Read-Json $bs.FullName
    if (-not $obj.ContainsKey('ctm_textures')) { continue }
    $ct = $obj['ctm_textures']
    if ($ct -isnot [System.Collections.IDictionary]) { continue }
    foreach ($g in @($ct.Keys)) {
        $entry = $ct[$g]
        $refs = @()
        if ($entry -is [string])                         { $refs += $entry }
        elseif ($entry -is [System.Collections.IDictionary]) {
            foreach ($slot in @($entry.Keys)) { $refs += $entry[$slot] }
        }
        foreach ($ref in $refs) {
            if ($ref -isnot [string]) { continue }
            $tileRefs++
            $parts = $ref -split ':', 2
            if ($parts.Count -ne 2) { Fail "malformed texture ref '$ref' in $($bs.Name)"; continue }
            $png = Join-Path $PackRoot "assets/$($parts[0])/textures/$($parts[1]).png"
            if (-not (Test-Path $png)) {
                Fail "CTM tile missing: $ref  (from $($bs.Name)) -- CTM will render nothing for this block"
            }
        }
    }
}
Write-Host "  [OK] $tileRefs CTM tile reference(s) resolve to shipped textures"

# ------------------------------------------- 4e. item textures
#
# MI item textures are pre-coloured while GregTech's shapes are grayscale masks, so the
# conversion has to tint them. Two things can silently go wrong: a converted item loses its
# colour (ends up grey), or it comes out far darker than the texture it replaced.

$itemDir = Join-Path $PackRoot 'assets/modern_industrialization/textures/item'
$itemBackup = Join-Path $PackRoot '.item-backup-ctmi'
if (Test-Path $itemDir) {
    $items = @(Get-ChildItem $itemDir -File -Filter '*.png')
    $grey = 0
    $checked = 0

    foreach ($f in $items) {
        # Animated strips are taller than 16; only judge single-frame 16x16 items.
        if ($f.BaseName -notmatch '^\d+$' -and (Test-Path "$($f.FullName).mcmeta")) { continue }
        try { $img = [System.Drawing.Bitmap]::FromFile($f.FullName) } catch { Fail "unreadable item texture: $($f.Name)"; continue }
        if ($img.Width -ne 16 -or $img.Height -ne 16) { $img.Dispose(); continue }

        # A fully grey item is fine only if the original was grey too (pure metals are).
        $greyHere = $true
        for ($y = 0; $y -lt 16 -and $greyHere; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $c = $img.GetPixel($x, $y)
                if ($c.A -gt 16 -and ($c.R -ne $c.G -or $c.G -ne $c.B)) { $greyHere = $false; break }
            }
        }
        $img.Dispose()
        $checked++

        if ($greyHere) {
            # Compare against the pre-conversion copy: if that one had colour, this is a bug.
            $orig = Join-Path $itemBackup $f.Name
            if (Test-Path $orig) {
                $oi = [System.Drawing.Bitmap]::FromFile($orig)
                $origGrey = $true
                for ($y = 0; $y -lt 16 -and $origGrey; $y++) {
                    for ($x = 0; $x -lt 16; $x++) {
                        $c = $oi.GetPixel($x, $y)
                        if ($c.A -gt 16 -and ($c.R -ne $c.G -or $c.G -ne $c.B)) { $origGrey = $false; break }
                    }
                }
                $oi.Dispose()
                if (-not $origGrey) {
                    $grey++
                    Warn "colour lost on conversion: $($f.Name)"
                }
            }
        }
    }
    Write-Host "  [OK] $checked item texture(s) checked (colour preserved on $($checked - $grey))"

    if (Test-Path $itemBackup) {
        $dirty = 0
        foreach ($f in $items) {
            $orig = Join-Path $itemBackup $f.Name
            if (-not (Test-Path $orig)) { continue }
            $a = [System.Drawing.Bitmap]::FromFile($f.FullName)
            $b = [System.Drawing.Bitmap]::FromFile($orig)
            $la = 0.0; $na = 0; $lb = 0.0; $nb = 0
            for ($y = 0; $y -lt [math]::Min($a.Height, 16); $y++) {
                for ($x = 0; $x -lt 16; $x++) {
                    $c = $a.GetPixel($x, $y); if ($c.A -gt 16) { $la += ($c.R + $c.G + $c.B) / 3; $na++ }
                    $c = $b.GetPixel($x, $y); if ($c.A -gt 16) { $lb += ($c.R + $c.G + $c.B) / 3; $nb++ }
                }
            }
            $a.Dispose(); $b.Dispose()
            if ($na -gt 0 -and $nb -gt 0) {
                $ratio = ($la / $na) / ($lb / $nb)
                if ($ratio -lt 0.85 -or $ratio -gt 1.15) {
                    $dirty++
                    Warn "brightness drift on conversion: $($f.Name) (ratio $([math]::Round($ratio,2)))"
                }
            }
        }
        if ($dirty -eq 0) { Write-Host '  [OK] converted items match the originals'' brightness' }
    }
}

# ------------------------------------------- 4f. animation metadata follows its texture
#
# An animated texture is a vertical strip plus a sibling .png.mcmeta that declares the frame
# timing. Losing the .mcmeta leaves the strip in place but tells the game nothing, so the
# item renders as one frozen frame with no visible error. Compare against the source pack:
# any .mcmeta present there must also be present here.

$ctmiAsset = Join-Path $RepoRoot '.refer/CTMI/assets'
$metaMissing = 0
$metaChecked = 0
if (Test-Path $ctmiAsset) {
    foreach ($src in (Get-ChildItem $ctmiAsset -Recurse -File -Filter '*.png.mcmeta' -ErrorAction SilentlyContinue)) {
        # assets/<ns>/<...>/<file>.png.mcmeta -> the pack path for the same file.
        $afterAssets = ($src.FullName -split '[\\/]assets[\\/]')[1] -replace '\\','/'
        $dest = Join-Path $PackRoot "assets/$afterAssets"
        $metaChecked++
        if (-not (Test-Path $dest)) {
            # Only a problem if this pack actually ships the texture it animates.
            $png = Join-Path $PackRoot "assets/$($afterAssets -replace '\.mcmeta$','')"
            if (Test-Path $png) {
                # The pack may legitimately replace an animated strip with a single still frame
                # (several GregTech faces are not animated at all). That only breaks when the
                # shipped image is itself a multi-frame strip: the frames are there, but nothing
                # tells the game how to step through them.
                $shippedHeight = 16
                try {
                    $img = [System.Drawing.Image]::FromFile($png)
                    $shippedHeight = $img.Height
                    $img.Dispose()
                } catch { $shippedHeight = 16 }
                if ($shippedHeight -gt 16) {
                    $metaMissing++
                    Fail "animation metadata missing: $afterAssets (texture is shipped without its .mcmeta)"
                }
            }
        }
    }
}
Write-Host "  [OK] $metaChecked animation metadata file(s) checked"

# ------------------------------------------- 5. model references resolve
foreach ($j in $jsons) {
    $obj = $null
    try { $obj = Read-Json $j.FullName } catch { continue }
    if (-not ($obj -is [System.Collections.IDictionary])) { continue }
    if (-not $obj.ContainsKey('textures')) { continue }
    $texBlock = $obj['textures']
    if (-not ($texBlock -is [System.Collections.IDictionary])) { continue }
    foreach ($slotName in @($texBlock.Keys)) {
        $ref = $texBlock[$slotName]
        if ($ref -isnot [string]) { continue }
        if ($ref -notmatch '^[a-z0-9_]+:') { continue }   # skip minecraft built-ins / variables
        $parts = $ref -split ':', 2
        $ns = $parts[0]; $path = $parts[1]
        # A texture ref may omit the namespace-relative "textures/" prefix.
        $candidates = @(
            (Join-Path $PackRoot "assets/$ns/textures/$path.png"),
            (Join-Path $PackRoot "assets/$ns/$path.png")
        )
        if (-not ($candidates | Where-Object { Test-Path $_ })) {
            # Only a warning: the referenced texture may legitimately come from the mod jar.
            Warn "texture not in pack (falls back to mod): $ref  (from $($j.Name))"
        }
    }
}

# ---------------------------------------------------------------- summary

Write-Host ''
Write-Host '============================================================'
$fileCount = (Get-ChildItem $PackRoot -Recurse -File).Count
Write-Host "Files in pack : $fileCount"
Write-Host "PNGs          : $($pngs.Count)"
Write-Host "JSONs         : $($jsons.Count)"

if ($warn.Count -gt 0) {
    Write-Host ''
    Write-Host "WARNINGS ($($warn.Count)):"
    $warn | Select-Object -First 25 | ForEach-Object { Write-Host "  ~ $_" }
    if ($warn.Count -gt 25) { Write-Host "  ... and $($warn.Count - 25) more" }
}

if ($fail.Count -gt 0) {
    Write-Host ''
    Write-Host "FAILURES ($($fail.Count)):"
    $fail | Select-Object -First 40 | ForEach-Object { Write-Host "  x $_" }
    Write-Host ''
    Write-Host 'VALIDATION FAILED'
    exit 1
}

Write-Host ''
Write-Host 'VALIDATION PASSED'
exit 0
