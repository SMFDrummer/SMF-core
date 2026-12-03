# _probe-fluid-final.ps1 -- one-off census for the fluid/bucket port.
# Reads: MI jar (fluids + stills), GT source tree (materials, templates, custom stills),
#        GregTech_Refreshed_v0.7_Modern (bucket sprites).
# Writes: %TEMP%\fluid-final2\{fluids.csv,buckets.csv,stills.csv}
# Read only against the repo. ASCII only on purpose (PS 5.1 + no-BOM files).

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$OutDir = Join-Path $env:TEMP 'fluid-final2'
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir | Out-Null }

$GtBucketDir = Join-Path $RepoRoot '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu'
$GtTexRoot   = Join-Path $RepoRoot '.refer\GregTech-Modern-1.21\src\main\resources\assets\gtceu\textures\block'
$GtStillDir  = Join-Path $GtTexRoot 'fluids'
$GtSetsDir   = Join-Path $GtTexRoot 'material_sets'
$MatDir      = Join-Path $RepoRoot '.refer\GregTech-Modern-1.21\src\main\java\com\gregtechceu\gtceu\common\data\materials'

$MiJarCandidates = @()
if ($env:GRADLE_USER_HOME) { $MiJarCandidates += (Join-Path $env:GRADLE_USER_HOME 'caches\modules-2\files-2.1\aztech\Modern-Industrialization') }
$MiJarCandidates += 'D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization'
$MiJarCandidates += (Join-Path $HOME '.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization')
$MiJar = $null
foreach ($c in $MiJarCandidates) {
    if (Test-Path -LiteralPath $c) {
        $f = Get-ChildItem -LiteralPath $c -Recurse -File -Filter '*.jar' | Where-Object { $_.Name -notlike '*sources*' } | Sort-Object Length -Descending | Select-Object -First 1
        if ($f) { $MiJar = $f.FullName; break }
    }
}
if (-not $MiJar) { throw 'modern_industrialization jar not found' }
Write-Host ("MI jar : {0} ({1} B)" -f $MiJar, (Get-Item -LiteralPath $MiJar).Length)

# ---------------------------------------------------------------- GT materials
$all = ''
foreach ($f in (Get-ChildItem -LiteralPath $MatDir -File -Filter '*.java' | Sort-Object Name)) {
    $all += [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8) + "`n"
}
$mats = [ordered]@{}
foreach ($m in [regex]::Matches($all, '(?s)new Material\.Builder\(GTCEu\.id\("([a-z0-9_]+)"\)\)(.*?)\.buildAndRegister\(\)')) {
    $id = $m.Groups[1].Value
    $body = $m.Groups[2].Value
    if ($mats.Contains($id)) { continue }
    $calls = @()
    foreach ($c in [regex]::Matches($body, '\.(liquid|gas|plasma|molten|fluid)\(')) { $calls += $c.Groups[1].Value }
    $col = ''
    $cm = [regex]::Match($body, '\.color\(0x([0-9A-Fa-f]{6})\)')
    if ($cm.Success) { $col = $cm.Groups[1].Value.ToUpper() }
    $sets = @()
    $sm = [regex]::Match($body, '\.iconSet\(([A-Z_,\s]+)\)')
    if ($sm.Success) { $sets = ($sm.Groups[1].Value -split ',') | ForEach-Object { $_.Trim() } | Where-Object { $_ } }
    $mats[$id] = @{ Id = $id; Calls = $calls; Color = $col; IconSets = $sets }
}
Write-Host ("GT materials: {0}" -f $mats.Count)

# ------------------------------------------------------------------ MI fluids
$mi = @()
$zip = [System.IO.Compression.ZipFile]::OpenRead($MiJar)
try {
    $entry = $zip.GetEntry('assets/modern_industrialization/textures/fluid/water_like.png')
    $names = @()
    foreach ($e in $zip.Entries) {
        if ($e.FullName -like 'assets/modern_industrialization/textures/fluid/*_still.png') {
            $names += [System.IO.Path]::GetFileNameWithoutExtension($e.FullName) -replace '_still$', ''
        }
    }
    $stillNames = $names | Sort-Object -Unique
} finally { }
$zip.Dispose()
Write-Host ("MI stills   : {0}" -f $stillNames.Count)

# --------------------------------------------------------------- GT templates
function Get-AlphaStats([string]$Path) {
    $bmp = New-Object System.Drawing.Bitmap($Path)
    try {
        $hist = @{}
        for ($y = 0; $y -lt $bmp.Height; $y++) {
            for ($x = 0; $x -lt $bmp.Width; $x++) {
                $a = $bmp.GetPixel($x, $y).A
                if ($hist.ContainsKey($a)) { $hist[$a]++ } else { $hist[$a] = 1 }
            }
        }
        return @{ W = $bmp.Width; H = $bmp.Height; Frames = [int]($bmp.Height / 16); Hist = $hist }
    } finally { $bmp.Dispose() }
}

$tplRows = @()
foreach ($t in @('dull\liquid.png', 'dull\gas.png', 'dull\plasma.png', 'dull\molten.png', 'fluid\liquid.png')) {
    $p = Join-Path $GtSetsDir $t
    $s = Get-AlphaStats $p
    $tplRows += [pscustomobject]@{ Name = ($t -replace '\\', '/'); Bytes = (Get-Item -LiteralPath $p).Length; W = $s.W; H = $s.H; Frames = $s.Frames; AlphaKeys = (($s.Hist.Keys | Sort-Object) -join ',') }
}
$tplRows | Format-Table -AutoSize | Out-String | Write-Host

# ---------------------------------------------------------- GT custom stills
$customStills = @{}
foreach ($f in (Get-ChildItem -LiteralPath $GtStillDir -File -Filter '*.png')) {
    $n = $f.Name -replace '^fluid\.', '' -replace '\.png$', ''
    $s = Get-AlphaStats $f.FullName
    $customStills[$n] = @{ Name = $n; File = $f.FullName; Bytes = $f.Length; W = $s.W; H = $s.H; Frames = $s.Frames }
}
Write-Host ("GT custom stills: {0}" -f $customStills.Count)

# -------------------------------------------------------- GT template colour
function Get-TemplateTheme([string]$Path) {
    $bmp = New-Object System.Drawing.Bitmap($Path)
    try {
        $n = 0; $sr = 0; $sg = 0; $sb = 0; $peak = -1; $peakC = $null
        $hist = @{}
        for ($y = 0; $y -lt $bmp.Height; $y++) {
            for ($x = 0; $x -lt $bmp.Width; $x++) {
                $p = $bmp.GetPixel($x, $y)
                if ($p.A -eq 0) { continue }
                $n++; $sr += $p.R; $sg += $p.G; $sb += $p.B
                $lum = [int](0.2126 * $p.R + 0.7152 * $p.G + 0.0722 * $p.B)
                if ($lum -gt $peak) { $peak = $lum; $peakC = "$($p.R),$($p.G),$($p.B),$($p.A)" }
                $k = "$($p.R),$($p.G),$($p.B),$($p.A)"
                if ($hist.ContainsKey($k)) { $hist[$k]++ } else { $hist[$k] = 1 }
            }
        }
        return @{ N = $n; Avg = "$([int]($sr/$n)),$([int]($sg/$n)),$([int]($sb/$n))"; Peak = $peakC; Colors = $hist.Count }
    } finally { $bmp.Dispose() }
}
$tplTheme = @{}
foreach ($t in @('dull\liquid.png', 'dull\gas.png', 'dull\plasma.png', 'dull\molten.png', 'fluid\liquid.png')) {
    $p = Join-Path $GtSetsDir $t
    $k = ($t -replace '\\', '/')
    $tplTheme[$k] = Get-TemplateTheme $p
    Write-Host ("  template {0,-18} opaque={1,-5} colours={2,-3} avg={3,-12} peak={4}" -f $k, $tplTheme[$k].N, $tplTheme[$k].Colors, $tplTheme[$k].Avg, $tplTheme[$k].Peak)
}

# --------------------------------------------------------------- GT buckets
$LowCells = @('5,6', '5,8', '5,9', '6,9', '5,10', '6,10', '7,10', '8,10', '9,10', '10,10', '3,11', '4,11', '5,11', '6,11', '7,11', '8,11', '9,11', '10,11', '11,11', '12,11', '4,12', '5,12', '6,12', '7,12', '8,12', '9,12', '10,12', '11,12')
$HighCells = @('4,3', '5,3', '6,3', '7,3', '8,3', '9,3', '10,3', '11,3', '3,4', '4,4', '5,4', '6,4', '7,4', '8,4', '9,4', '10,4', '11,4', '12,4', '5,5', '6,5', '7,5', '8,5', '9,5', '10,5', '9,6', '10,6', '10,7', '10,9')

function Get-BucketInfo([string]$Path) {
    $bmp = New-Object System.Drawing.Bitmap($Path)
    try {
        $opaque = 0
        $all = @{}
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $p = $bmp.GetPixel($x * 8 + 4, $y * 8 + 4)
                if ($p.A -eq 0) { continue }
                $opaque++
                $k = "$($p.R),$($p.G),$($p.B)"
                if ($all.ContainsKey($k)) { $all[$k]++ } else { $all[$k] = 1 }
            }
        }
        # the liquid band is whichever 28-cell set holds colours absent from the other set
        $res = @{ Opaque = $opaque; Band = ''; Cells = 0; Peak = ''; Body = 0 }
        foreach ($grp in @(@('low', $LowCells), @('high', $HighCells))) {
            $other = if ($grp[0] -eq 'low') { $HighCells } else { $LowCells }
            $bodyPal = @{}
            for ($y = 0; $y -lt 16; $y++) {
                for ($x = 0; $x -lt 16; $x++) {
                    $k = "$x,$y"
                    if ($grp[1] -contains $k) { continue }
                    $p = $bmp.GetPixel($x * 8 + 4, $y * 8 + 4)
                    if ($p.A -eq 0) { continue }
                    $c = "$($p.R),$($p.G),$($p.B)"
                    if ($bodyPal.ContainsKey($c)) { $bodyPal[$c]++ } else { $bodyPal[$c] = 1 }
                }
            }
            $cells = 0; $peak = -1; $peakC = ''
            foreach ($c in $grp[1]) {
                $xy = $c -split ','
                $p = $bmp.GetPixel([int]$xy[0] * 8 + 4, [int]$xy[1] * 8 + 4)
                if ($p.A -eq 0) { continue }
                $k = "$($p.R),$($p.G),$($p.B)"
                if ($bodyPal.ContainsKey($k)) { continue }
                $cells++
                $lum = [int](0.2126 * $p.R + 0.7152 * $p.G + 0.0722 * $p.B)
                if ($lum -gt $peak) { $peak = $lum; $peakC = "$($p.R),$($p.G),$($p.B)" }
            }
            if ($cells -gt $res.Cells) { $res.Band = $grp[0]; $res.Cells = $cells; $res.Peak = $peakC; $res.Body = $bodyPal.Count }
        }
        return $res
    } finally { $bmp.Dispose() }
}

$bucketFiles = @{}
foreach ($f in (Get-ChildItem -LiteralPath $GtBucketDir -File -Filter '*_bucket.png')) {
    $bucketFiles[($f.Name -replace '_bucket\.png$', '')] = $f.FullName
}
Write-Host ("GT buckets      : {0}" -f $bucketFiles.Count)

# --------------------------------------------------------------- decisions
$Alias = @{
    'crude_oil'     = 'oil'
    'biodiesel'     = 'bio_diesel'
    'boosted_diesel' = 'cetane_boosted_diesel'
    'plant_oil'     = 'seed_oil'
    'nylon'         = 'polycaprolactam'
}

$fluidRows = @()
foreach ($id in $stillNames) {
    $gtId = if ($Alias.ContainsKey($id)) { $Alias[$id] } else { $id }
    $match = if ($Alias.ContainsKey($id)) { 'alias' } elseif ($mats.Contains($gtId)) { 'exact' } else { 'none' }
    $mat = $null
    if ($mats.Contains($gtId)) { $mat = $mats[$gtId] }
    $calls = if ($mat) { $mat.Calls } else { @() }
    $kind = ($calls -join '+')
    $custom = ($gtId -and $customStills.ContainsKey($gtId))
    $stillSrc = ''
    if ($custom) { $stillSrc = 'custom' }
    elseif ($mat -and $calls.Count -gt 0) {
        $first = $calls[0]
        if ($first -eq 'molten') { $stillSrc = 'dull/molten' }
        elseif ($first -eq 'plasma') { $stillSrc = 'dull/plasma' }
        elseif ($first -eq 'gas') { $stillSrc = 'dull/gas' }
        elseif ($mat.IconSets -contains 'DULL') { $stillSrc = 'dull/liquid' }
        else { $stillSrc = 'fluid/liquid' }
    }
    $act = 'SKIP'
    $why = ''
    if ($match -eq 'none') { $why = 'no GT material of that name' }
    elseif ($calls.Count -eq 0) { $why = "GT material has no fluid" }
    elseif ($stillSrc -eq '') { $why = 'no resolvable still' }
    else {
        $needBucket = $false
        $act = 'PORT'
    }
    $fluidRows += [pscustomobject]@{
        MiId = $id; Match = $match; GtId = $gtId; Kind = $kind; CustomStill = $custom; StillSrc = $stillSrc
        GtColor = $(if ($mat) { $mat.Color } else { '' }); Action = $act; Why = $why
    }
}
$fluidRows | Export-Csv -LiteralPath (Join-Path $OutDir 'fluids.csv') -NoTypeInformation -Encoding UTF8

$portRows = $fluidRows | Where-Object { $_.Action -eq 'PORT' }
Write-Host ("PORT={0} SKIP={1}" -f $portRows.Count, ($fluidRows.Count - $portRows.Count))

# ------------------------------------------------------- per-port measurements
$bucketRows = @()
foreach ($r in $portRows) {
    $bi = $null
    $bp = $bucketFiles[$r.GtId]
    if ($bp) { $bi = Get-BucketInfo $bp }
    $stillPath = ''
    $frames = 0
    if ($r.CustomStill) {
        $stillPath = $customStills[$r.GtId].File
        $frames = $customStills[$r.GtId].Frames
    } else {
        $stillPath = Join-Path $GtSetsDir ($r.StillSrc -replace '/', '\')
        $frames = [int]((New-Object System.Drawing.Bitmap($stillPath)).Height / 16)
    }
    $bucketRows += [pscustomobject]@{
        MiId = $r.MiId; GtId = $r.GtId; Kind = $r.Kind; Custom = $r.CustomStill; StillSrc = $r.StillSrc
        StillFrames = $frames; GtColor = $r.GtColor
        HasBucket = [bool]$bp; BucketBand = $(if ($bi) { $bi.Band } else { '' })
        BucketCells = $(if ($bi) { $bi.Cells } else { 0 }); BucketPeak = $(if ($bi) { $bi.Peak } else { '' })
    }
}
$bucketRows | Export-Csv -LiteralPath (Join-Path $OutDir 'buckets.csv') -NoTypeInformation -Encoding UTF8

"{0,-26} {1,-24} {2,-6} {3,-8} {4,-14} {5,3} {6,-14} {7,-6} {8,-5} {9}" -f 'MiId','GtId','Kind','Custom','Still','F','GtColor','Bucket','Band','Cells'
foreach ($b in $bucketRows) {
    "{0,-26} {1,-24} {2,-6} {3,-8} {4,-14} {5,3} {6,-14} {7,-6} {8,-5} {9}" -f $b.MiId, $b.GtId, $b.Kind, $b.Custom, $b.StillSrc, $b.StillFrames, $b.GtColor, $b.HasBucket, $b.BucketBand, $b.BucketCells
}
Write-Host ''
Write-Host ("no GT bucket : {0}" -f ($bucketRows | Where-Object { -not $_.HasBucket }).Count)
Write-Host ("cells != 28  : {0}" -f ($bucketRows | Where-Object { $_.HasBucket -and $_.BucketCells -ne 28 }).Count)
Write-Host ("out: {0}" -f $OutDir)
