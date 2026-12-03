# Probe: build the full data table the real porter will embed.
# Emits %TEMP%\fluid-final\fluidmap.csv with one row per matched MI fluid:
#   MI id, GT id, GT fluid key, GT still source (custom file or white model), GT material colour,
#   GT bucket liquid theme colour, MI frame count, MI is-gas flag.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem

$RepoRoot = Split-Path -Parent $PSScriptRoot
$OutDir = Join-Path $env:TEMP 'fluid-final'
$MatDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials'
$StillDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block'
$GtBucketDir = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$MiFluids = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/main/java/aztech/modern_industrialization/MIFluids.java'
$MiJar = 'D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar'

# ---- GT materials ------------------------------------------------------------------------------
$text = ''
foreach ($f in (Get-ChildItem $MatDir -File -Filter '*.java' | Sort-Object Name)) {
    $text += [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8) + "`n"
}
$rx = [regex]::new('new Material\.Builder\(GTCEu\.id\("([a-z0-9_]+)"\)\)(.*?)\.buildAndRegister\(\)', 'Singleline')
$mats = @{}
foreach ($m in $rx.Matches($text)) {
    $id = $m.Groups[1].Value; $body = $m.Groups[2].Value
    $col = ''
    $cm = [regex]::Match($body, '\.color\(0x([0-9A-Fa-f]{6})')
    if ($cm.Success) { $col = $cm.Groups[1].Value.ToUpper() }
    $order = @([regex]::Matches($body, '\.(liquid|gas|plasma|molten)\(') | ForEach-Object { $_.Groups[1].Value })
    $icon = 'dull'
    $im = [regex]::Match($body, '\.iconSet\(\s*(?:MaterialIconSet\.)?([A-Z0-9_]+)\s*\)')
    if ($im.Success) { $icon = $im.Groups[1].Value.ToLowerInvariant() }
    $mats[$id] = [pscustomobject]@{
        Id = $id; Color = $col; Keys = $order; Custom = $body.Contains('customStill'); IconSet = $icon
    }
}

# ---- MI fluids --------------------------------------------------------------------------------
$miText = [System.IO.File]::ReadAllText($MiFluids, [System.Text.Encoding]::UTF8)
$miRx = [regex]::new('fluid\("([^"]+)",\s*"([^"]+)",\s*0x([0-9a-fA-F]{8})\s*([^;]*)\)\s*;')
$mi = @()
foreach ($m in $miRx.Matches($miText)) {
    $arg = $m.Groups[4].Value
    # isGas is the last argument: `..., true)` or `..., NEAR_OPACITY, true)` etc.
    $isGas = [bool]([regex]::IsMatch($arg, ',?\s*true\s*$'))
    $mi += [pscustomobject]@{ Id = $m.Groups[2].Value; Arg = $arg; IsGas = $isGas }
}

$Alias = [ordered]@{
    'crude_oil' = 'oil'; 'biodiesel' = 'bio_diesel'; 'boosted_diesel' = 'cetane_boosted_diesel'
    'plant_oil' = 'seed_oil'; 'nylon' = 'polycaprolactam'; 'molten_redstone' = 'redstone'
}

# icon set parents, mirroring tools/material-alias.ps1
$IconParents = @{
    'dull' = $null; 'metallic' = $null; 'magnetic' = 'metallic'; 'shiny' = 'metallic'
    'bright' = 'shiny'; 'diamond' = 'shiny'; 'emerald' = 'diamond'; 'gem_horizontal' = 'emerald'
    'gem_vertical' = 'emerald'; 'ruby' = 'emerald'; 'opal' = 'ruby'; 'glass' = 'ruby'
    'netherstar' = 'glass'; 'fine' = $null; 'sand' = 'fine'; 'wood' = 'fine'; 'rough' = 'fine'
    'flint' = 'rough'; 'lignite' = 'rough'; 'quartz' = 'rough'; 'certus' = 'quartz'
    'lapis' = 'quartz'; 'fluid' = 'dull'; 'radioactive' = 'metallic'
}

function Resolve-WhiteModel {
    param([string] $IconSet, [string] $Key)
    $set = $IconSet
    for ($i = 0; $i -lt 12 -and $set; $i++) {
        $p = Join-Path $StillDir "material_sets/$set/$Key.png"
        if (Test-Path $p) { return [pscustomobject]@{ Set = $set; Path = $p } }
        $set = $IconParents[$set]
    }
    return $null
}

# ---- GT bucket liquid theme ---------------------------------------------------------------
$lowC = @('5,6','5,8','5,9','6,9','5,10','6,10','7,10','8,10','9,10','10,10','3,11','4,11','5,11','6,11','7,11','8,11','9,11','10,11','11,11','12,11','4,12','5,12','6,12','7,12','8,12','9,12','10,12','11,12')
$highC = @('4,3','5,3','6,3','7,3','8,3','9,3','10,3','11,3','3,4','4,4','5,4','6,4','7,4','8,4','9,4','10,4','11,4','12,4','5,5','6,5','7,5','8,5','9,5','10,5','9,6','10,6','10,7','10,9')
function Get-GtBucketTheme {
    param([string] $GtId)
    $p = Join-Path $GtBucketDir ($GtId + '_bucket.png')
    if (-not (Test-Path $p)) { return $null }
    $b = New-Object System.Drawing.Bitmap($p)
    $useHigh = $false
    foreach ($c in $highC) { $xy = $c -split ','; if ($b.GetPixel([int]$xy[0]*8+4, [int]$xy[1]*8+4).A -gt 0) { $useHigh = $true; break } }
    $cells = if ($useHigh) { $highC } else { $lowC }
    $best = $null; $bestL = -1; $maxChroma = 0
    foreach ($c in $cells) {
        $xy = $c -split ','
        $px = $b.GetPixel([int]$xy[0]*8+4, [int]$xy[1]*8+4)
        if ($px.A -eq 0) { continue }
        $l = [int]$px.R + [int]$px.G + [int]$px.B
        $chroma = ([Math]::Max($px.R, [Math]::Max($px.G, $px.B)) - [Math]::Min($px.R, [Math]::Min($px.G, $px.B)))
        if ($chroma -gt $maxChroma) { $maxChroma = $chroma }
        if ($l -gt $bestL) { $bestL = $l; $best = $px }
    }
    $b.Dispose()
    if (-not $best) { return $null }
    return [pscustomobject]@{ R = $best.R; G = $best.G; B = $best.B; Chroma = $maxChroma; Band = $(if ($useHigh) { 'high' } else { 'low' }) }
}

# ---- MI jar frame counts ----------------------------------------------------------------------
$z = [System.IO.Compression.ZipFile]::OpenRead($MiJar)
$miFrames = @{}
foreach ($e in $z.Entries) {
    if ($e.FullName -notmatch '^assets/modern_industrialization/textures/fluid/([a-z0-9_]+)_still\.png$') { continue }
    $id = [regex]::Match($e.FullName, '/([a-z0-9_]+)_still\.png$').Groups[1].Value
    $ms = New-Object System.IO.MemoryStream
    $s = $e.Open(); $s.CopyTo($ms); $s.Dispose()
    $ms.Position = 0
    $b = New-Object System.Drawing.Bitmap($ms)
    $miFrames[$id] = [int]($b.Height / 16)
    $b.Dispose(); $ms.Dispose()
}
$z.Dispose()

# ---- assemble ---------------------------------------------------------------------------------
$rows = @(); $skipped = @()
foreach ($f in ($mi | Sort-Object Id)) {
    $gtId = $f.Id; $how = 'exact'
    if (-not $mats.ContainsKey($gtId)) {
        if ($Alias.Contains($f.Id)) { $gtId = $Alias[$f.Id]; $how = 'alias' } else { $gtId = $null }
    }
    if (-not $gtId) { $skipped += "$($f.Id): no GT material"; continue }
    $mat = $mats[$gtId]

    # Pick the GT fluid key that matches MI's own state; fall back to whatever the material has.
    $want = if ($f.IsGas) { @('gas', 'liquid', 'plasma', 'molten') } else { @('liquid', 'molten', 'gas', 'plasma') }
    $key = $null
    foreach ($w in $want) { if ($mat.Keys -contains $w) { $key = $w; break } }
    if (-not $key) { $skipped += "$($f.Id): GT $gtId has no fluid"; continue }

    $src = $null; $srcKind = $null; $colour = 'FFFFFF'
    if ($mat.Custom) {
        $customName = if ($key -eq 'plasma') { "fluid.$gtId.plasma.png" } else { "fluid.$gtId.png" }
        $p = Join-Path $StillDir "fluids/$customName"
        if (Test-Path $p) { $src = $p; $srcKind = 'custom'; $colour = 'ASIS' }
    }
    if (-not $src) {
        $wm = Resolve-WhiteModel $mat.IconSet $key
        if (-not $wm) { $skipped += "$($f.Id): GT $gtId has no $key white model"; continue }
        $src = $wm.Path; $srcKind = "white/$($wm.Set)/$key"
        $colour = if ($mat.Color) { $mat.Color } else { 'FFFFFF' }
    }

    $b = New-Object System.Drawing.Bitmap($src)
    $gtFrames = [int]($b.Height / 16); $gtH = $b.Height
    $b.Dispose()

    $theme = Get-GtBucketTheme $gtId
    $rows += [pscustomobject]@{
        MiId = $f.Id; GtId = $gtId; Match = $how; Key = $key; IsGas = $f.IsGas
        SrcKind = $srcKind; Src = (Split-Path $src -Leaf); GtColour = $colour
        GtFrames = $gtFrames; GtH = $gtH; MiFrames = $miFrames[$f.Id]
        ThemeR = $(if ($theme) { $theme.R } else { -1 })
        ThemeG = $(if ($theme) { $theme.G } else { -1 })
        ThemeB = $(if ($theme) { $theme.B } else { -1 })
        ThemeChroma = $(if ($theme) { $theme.Chroma } else { -1 })
    }
}

$rows | Export-Csv (Join-Path $OutDir 'fluidmap.csv') -NoTypeInformation -Encoding UTF8
Write-Output ("matched = {0}   skipped = {1}" -f $rows.Count, $skipped.Count)
Write-Output ''
Write-Output ('  {0,-26} {1,-26} {2,-6} {3,-20} {4,-8} {5,4}->{6,-4} {7,-12} {8}' -f 'MI', 'GT', 'key', 'source', 'colour', 'gtf', 'mif', 'theme', 'chroma')
foreach ($r in $rows) {
    '  {0,-26} {1,-26} {2,-6} {3,-20} {4,-8} {5,4}->{6,-4} {7,-12} {8}' -f `
        $r.MiId, $r.GtId, $r.Key, $r.Src, $r.GtColour, $r.GtFrames, $r.MiFrames, ("{0},{1},{2}" -f $r.ThemeR, $r.ThemeG, $r.ThemeB), $r.ThemeChroma
}
Write-Output ''
Write-Output '== skipped =='
$skipped | ForEach-Object { "  $_" }
Write-Output ''
Write-Output '== frame remap summary =='
$rows | Group-Object { "$($_.GtFrames)->$($_.MiFrames)" } | Sort-Object Name | ForEach-Object { "  gt {0,-8} : {1}" -f $_.Name, $_.Count }
