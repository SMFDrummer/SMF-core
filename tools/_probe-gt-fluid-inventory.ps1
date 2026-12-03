# Probe: build the authoritative GT fluid inventory used by the port script.
# Read-only. Emits %TEMP%\fluid-final\gt-fluids.csv
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$RepoRoot = Split-Path -Parent $PSScriptRoot
$MatDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials'
$StillDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/fluids'
$MsDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/material_sets'
$BktDir = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$OutDir = Join-Path $env:TEMP 'fluid-final'
New-Item -ItemType Directory -Force $OutDir | Out-Null

# ---- 1. material blocks ----
$text = ''
foreach ($f in (Get-ChildItem $MatDir -File -Filter '*.java' | Sort-Object Name)) {
    $text += [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8) + "`n"
}
$rx = [regex]::new('new Material\.Builder\(GTCEu\.id\("([a-z0-9_]+)"\)\)(.*?)\.buildAndRegister\(\)', 'Singleline')
$mats = [ordered]@{}
foreach ($m in $rx.Matches($text)) {
    $id = $m.Groups[1].Value
    $body = $m.Groups[2].Value
    $col = ''
    $cm = [regex]::Match($body, '\.color\(0x([0-9A-Fa-f]{6})')
    if ($cm.Success) { $col = $cm.Groups[1].Value.ToUpper() }
    $kinds = @()
    if ($body -match '\.liquid\(') { $kinds += 'liquid' }
    if ($body -match '\.gas\(') { $kinds += 'gas' }
    if ($body -match '\.plasma\(') { $kinds += 'plasma' }
    if ($body -match '\.molten\(') { $kinds += 'molten' }
    if ($body -match '(?<!\.liquid\()\.fluid\(') { $kinds += 'fluid' }
    $cs = $body -match 'customStill'
    $mats[$id] = [pscustomobject]@{ Id = $id; Color = $col; Kinds = ($kinds -join '+'); CustomStill = $cs }
}
Write-Output ("GT materials parsed = {0}" -f $mats.Count)

# ---- 2. template inventory ----
function Get-Info {
    param([string] $Path)
    $b = New-Object System.Drawing.Bitmap($Path)
    $r = [pscustomobject]@{ W = $b.Width; H = $b.Height; Frames = [int]($b.Height / 16); Bytes = (Get-Item $Path).Length }
    $b.Dispose()
    return $r
}
$tpl = [ordered]@{}
foreach ($t in @('fluid/liquid', 'dull/liquid', 'dull/molten', 'dull/gas', 'dull/plasma')) {
    $p = Join-Path $MsDir ($t + '.png')
    if (Test-Path $p) {
        $i = Get-Info $p
        $tpl[$t] = $i
        "  tpl {0,-14} {1}x{2} f={3} {4} B" -f $t, $i.W, $i.H, $i.Frames, $i.Bytes | Write-Output
    }
}

# ---- 3. custom still inventory ----
$stills = @{}
foreach ($f in (Get-ChildItem $StillDir -File -Filter '*.png')) {
    $n = $f.BaseName -replace '^fluid\.', ''
    if ($n -eq 'submerged_fluid_overlay') { continue }
    $stills[$n] = Get-Info $f.FullName
}
Write-Output ("custom stills = {0}" -f $stills.Count)

# ---- 4. bucket inventory: kind + liquid cells colour ----
$LowLiquid = @('5,6', '5,8', '5,9', '6,9', '5,10', '6,10', '7,10', '8,10', '9,10', '10,10', '3,11', '4,11', '5,11', '6,11', '7,11', '8,11', '9,11', '10,11', '11,11', '12,11', '4,12', '5,12', '6,12', '7,12', '8,12', '9,12', '10,12', '11,12')
$HighLiquid = @('4,3', '5,3', '6,3', '7,3', '8,3', '9,3', '10,3', '11,3', '3,4', '4,4', '5,4', '6,4', '7,4', '8,4', '9,4', '10,4', '11,4', '12,4', '5,5', '6,5', '7,5', '8,5', '9,5', '10,5', '9,6', '10,6', '10,7', '10,9')
$buckets = @{}
foreach ($f in (Get-ChildItem $BktDir -File -Filter '*_bucket.png')) {
    $id = $f.BaseName -replace '_bucket$', ''
    $b = New-Object System.Drawing.Bitmap($f.FullName)
    # sample the 8x8 block centre for each liquid cell
    $cells = @()
    foreach ($set in @(@($LowLiquid, 'low'), @($HighLiquid, 'high'))) {
        $list = $set[0]; $kind = $set[1]
        $cnt = 0; $best = -1; $bestC = $null; $sum = 0
        foreach ($c in $list) {
            $p = $c -split ','
            $c2 = $b.GetPixel(([int]$p[0]) * 8 + 4, ([int]$p[1]) * 8 + 4)
            if ($c2.A -gt 0) {
                $cnt++
                $l = $c2.R + $c2.G + $c2.B
                $sum += $l
                if ($l -gt $best) { $best = $l; $bestC = $c2 }
            }
        }
        if ($cnt -gt 0) {
            $cells += [pscustomobject]@{ Kind = $kind; Cells = $cnt; Bright = $bestC; Mean = [int]($sum / $cnt / 3) }
        }
    }
    $b.Dispose()
    $k = if ($cells.Count -eq 0) { 'none' } elseif ($cells[0].Kind -eq 'low') { 'gas' } else { 'fluid' }
    $buckets[$id] = [pscustomobject]@{ Id = $id; Kind = $k; Cells = ($(if ($cells.Count) { $cells[0].Cells } else { 0 })); Bright = ($(if ($cells.Count) { "$($cells[0].Bright.R),$($cells[0].Bright.G),$($cells[0].Bright.B)" } else { '' })) }
}
Write-Output ("GT buckets = {0}" -f $buckets.Count)

# ---- 5. join ----
$rows = @()
foreach ($id in $mats.Keys) {
    $ma = $mats[$id]
    $st = $stills[$id]
    $bk = $buckets[$id]
    $src = ''
    $sw = 0; $sh = 0; $sf = 0
    if ($st) { $src = 'custom'; $sw = $st.W; $sh = $st.H; $sf = $st.Frames }
    elseif ($ma.Kinds -ne '') {
        $t = if ($ma.Kinds -match 'gas') { 'dull/gas' } elseif ($ma.Kinds -match 'plasma') { 'dull/plasma' } elseif ($ma.Kinds -match 'molten') { 'dull/molten' } elseif ($ma.Kinds -match 'liquid') { 'dull/liquid' } else { 'fluid/liquid' }
        $src = $t; $sw = $tpl[$t].W; $sh = $tpl[$t].H; $sf = $tpl[$t].Frames
    }
    $rows += [pscustomobject]@{
        Id           = $id
        Color        = $ma.Color
        Kinds        = $ma.Kinds
        CustomStill  = $ma.CustomStill
        StillSource  = $src
        StillW       = $sw
        StillH       = $sh
        StillFrames  = $sf
        BucketKind   = ($(if ($bk) { $bk.Kind } else { 'none' }))
        BucketCells  = ($(if ($bk) { $bk.Cells } else { 0 }))
        BucketBright = ($(if ($bk) { $bk.Bright } else { '' }))
    }
}
$rows | Sort-Object Id | Export-Csv (Join-Path $OutDir 'gt-fluids.csv') -NoTypeInformation -Encoding UTF8
Write-Output ''
Write-Output '== inventory summary =='
Write-Output ("  with still source : {0}" -f ($rows | Where-Object { $_.StillSource -ne '' }).Count)
Write-Output ("  with bucket       : {0}" -f ($rows | Where-Object { $_.BucketKind -ne 'none' }).Count)
Write-Output ("  csv               : {0}" -f (Join-Path $OutDir 'gt-fluids.csv'))
