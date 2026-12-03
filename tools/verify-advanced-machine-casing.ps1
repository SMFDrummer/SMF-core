<#
  verify-advanced-machine-casing.ps1

  Reads everything back from disk and proves the athena CTM setup for
  modern_industrialization:advanced_machine_casing.

  Checks
  ------
   1  blockstate exists, is valid JSON, uses athena:ctm
   2  ctm_textures has exactly the 5 basic keys, mapped in CTMI order
      (empty=0 vertical=1 horizontal=2 center=3 particle=4)
   3  all 5 referenced textures exist, are 16x16, fully opaque
   4  every colour used is a colour of the GT source (nothing invented)
   5  tiles 0 and 4 are pixel identical to the GT source
   6  interior (rows/cols 2..13) is untouched in every tile
   7  vertical keeps its LEFT/RIGHT border through every row
   8  horizontal keeps its TOP/BOTTOM border through every column
   9  vertical joins seamlessly up/down, horizontal joins seamlessly left/right
  10  center joins seamlessly on all four sides
  11  no decoration left on the opened sides (measured, not assumed)
  12  the three plain textures equal the GT source byte for byte
  13  no leftover .mcmeta
#>

[CmdletBinding()]
param(
    [switch]$Quiet
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Drawing

$root   = Split-Path $PSScriptRoot -Parent
$GtDir  = Join-Path $root '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu\textures\block\casings\voltage\mv'
$PackMi = Join-Path $root 'run\resourcepacks\GregTech-Refreshed-SMF\assets\modern_industrialization'
$TexOut = Join-Path $PackMi 'textures\block'
$CtmOut = Join-Path $TexOut 'advanced_machine_casing\ctm'
$BsPath = Join-Path $PackMi 'blockstates\advanced_machine_casing.json'

$Size = 16
$pass = 0
$fail = 0
function Check([string]$name, [bool]$ok, [string]$detail) {
    if ($ok) {
        $script:pass++
        if (-not $Quiet) { Write-Host ("PASS  {0,-46} {1}" -f $name, $detail) }
    }
    else {
        $script:fail++
        Write-Host ("FAIL  {0,-46} {1}" -f $name, $detail)
    }
}

function Get-Lum($c) { return 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B }

function Load-Flat([string]$path) {
    $bmp = New-Object System.Drawing.Bitmap ($path)
    if ($bmp.Width -ne $Size -or $bmp.Height -ne $Size) { throw "bad size: $path" }
    $flat = New-Object 'object[]' ($Size * $Size)
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) { $flat[($y * $Size + $x)] = $bmp.GetPixel($x, $y) }
    }
    $bmp.Dispose()
    return ,$flat
}

function Same-Px($a, $b) { return ($a.R -eq $b.R -and $a.G -eq $b.G -and $a.B -eq $b.B -and $a.A -eq $b.A) }
function Key-Px($c) { return ('{0},{1},{2}' -f $c.R, $c.G, $c.B) }

# ------------------------------------------------------------------- source
$sidePath = Join-Path $GtDir 'side.png'
$src = Load-Flat $sidePath
$pal = @{}
foreach ($c in $src) { $pal[(Key-Px $c)] = $true }

# --------------------------------------------------------------- 1 json form
Check 'blockstate file exists' (Test-Path $BsPath) $BsPath
if (-not (Test-Path $BsPath)) { Write-Host 'cannot continue'; exit 1 }

# NOTE: ConvertFrom-Json in PowerShell 5.1 refuses object keys that contain a
# colon, and "athena:loader" is exactly such a key.  Parse by hand instead.
$rawJson = [System.IO.File]::ReadAllText($BsPath)

$depth = 0
$minDepth = 0
foreach ($ch in $rawJson.ToCharArray()) {
    if ($ch -eq '{') { $depth++ }
    elseif ($ch -eq '}') { $depth--; if ($depth -lt $minDepth) { $minDepth = $depth } }
}
$braceOk = ($depth -eq 0) -and ($minDepth -eq 0) -and ($rawJson.TrimStart().StartsWith('{'))
Check 'blockstate braces are balanced' $braceOk ("depth ends at {0}" -f $depth)

$loaderOk = [regex]::IsMatch($rawJson, '"athena:loader"\s*:\s*"athena:ctm"')
Check 'athena:loader == athena:ctm' $loaderOk ''

$map = @{}
$mCt = [regex]::Match($rawJson, '"ctm_textures"\s*:\s*\{')
if ($mCt.Success) {
    $start = $mCt.Index + $mCt.Length
    $d = 1
    $i = $start
    while ($i -lt $rawJson.Length) {
        $ch = $rawJson[$i]
        if ($ch -eq '{') { $d++ }
        elseif ($ch -eq '}') { $d--; if ($d -eq 0) { break } }
        $i++
    }
    $ctmBlock = $rawJson.Substring($start, $i - $start)
    foreach ($pm in [regex]::Matches($ctmBlock, '"([A-Za-z_]+)"\s*:\s*"([^"]*)"')) {
        $map[$pm.Groups[1].Value] = $pm.Groups[2].Value
    }
}

# --------------------------------------------------------------- 2 key order
$expect = [ordered]@{
    empty      = '0'
    vertical   = '1'
    horizontal = '2'
    center     = '3'
    particle   = '4'
}
Check 'ctm_textures has exactly 5 basic keys' ($map.Count -eq 5) ("keys: " + (($map.Keys | Sort-Object) -join ','))

$orderOk = $true
$orderDetail = @()
foreach ($k in $expect.Keys) {
    if (-not $map.ContainsKey($k)) { $orderOk = $false; $orderDetail += "$k MISSING"; continue }
    $v = $map[$k]
    $okKey = $v.EndsWith('/' + $expect[$k])
    if (-not $okKey) { $orderOk = $false }
    $orderDetail += ("$k->" + $(if ($okKey) { $expect[$k] } else { $v }))
}
Check 'index order matches CTMI' $orderOk ($orderDetail -join '  ')

# ------------------------------------------------------------ 3 textures in
$tileFiles = @()
for ($i = 0; $i -lt 5; $i++) {
    $p = Join-Path $CtmOut "$i.png"
    $tileFiles += $p
    Check ("tile {0} exists" -f $i) (Test-Path $p) ''
}

$present = @($tileFiles | Where-Object { Test-Path $_ })
$tiles = @()
foreach ($p in $present) { $tiles += ,(Load-Flat $p) }

$opaqueOk = $true
foreach ($g in $tiles) { foreach ($c in $g) { if ($c.A -ne 255) { $opaqueOk = $false } } }
Check 'all tiles 16x16 and fully opaque' $opaqueOk ("{0} tile(s) loaded" -f $tiles.Count)

# ------------------------------------------------------------- 4 palette
$foreign = 0
$foreignList = @()
foreach ($g in $tiles) {
    foreach ($c in $g) {
        $k = Key-Px $c
        if (-not $pal.ContainsKey($k)) {
            $foreign++
            if ($foreignList.Count -lt 6) { $foreignList += $k }
        }
    }
}
Check 'no colour outside the GT palette' ($foreign -eq 0) ("{0} foreign pixel(s) {1}" -f $foreign, ($foreignList -join ' '))

# ------------------------------------------------- 5 tiles 0 / 4 identical
if ($tiles.Count -eq 5) {
    foreach ($idx in @(0, 4)) {
        $diff = 0
        for ($i = 0; $i -lt ($Size * $Size); $i++) { if (-not (Same-Px $tiles[$idx][$i] $src[$i])) { $diff++ } }
        Check ("tile {0} identical to GT source" -f $idx) ($diff -eq 0) ("{0} differing pixel(s)" -f $diff)
    }
}

# ------------------------------------------------------- 6 interior intact
if ($tiles.Count -eq 5) {
    $bad = @()
    for ($t = 0; $t -lt 5; $t++) {
        $d = 0
        for ($y = 2; $y -le 13; $y++) {
            for ($x = 2; $x -le 13; $x++) {
                if (-not (Same-Px $tiles[$t][($y * $Size + $x)] $src[($y * $Size + $x)])) { $d++ }
            }
        }
        if ($d -ne 0) { $bad += ("tile{0}:{1}" -f $t, $d) }
    }
    Check 'interior untouched in every tile' ($bad.Count -eq 0) $(if ($bad.Count -eq 0) { 'rows/cols 2..13 == GT' } else { $bad -join ' ' })
}

# ---------------------------------------- 7/8 perpendicular border intact
if ($tiles.Count -eq 5) {
    $edgeCols = @(0, 1, ($Size - 2), ($Size - 1))
    $edgeRows = @(0, 1, ($Size - 2), ($Size - 1))

    $d = 0
    for ($y = 0; $y -lt $Size; $y++) {
        foreach ($x in $edgeCols) {
            if (-not (Same-Px $tiles[1][($y * $Size + $x)] $src[($y * $Size + $x)])) { $d++ }
        }
    }
    Check 'vertical keeps its left/right border' ($d -eq 0) ("{0} border pixel(s) changed" -f $d)

    $d = 0
    for ($x = 0; $x -lt $Size; $x++) {
        foreach ($y in $edgeRows) {
            if (-not (Same-Px $tiles[2][($y * $Size + $x)] $src[($y * $Size + $x)])) { $d++ }
        }
    }
    Check 'horizontal keeps its top/bottom border' ($d -eq 0) ("{0} border pixel(s) changed" -f $d)
}

# ------------------------------------------------------------ 9/10 seams
function Count-RowDiff($g1, $y1, $g2, $y2, $from, $to) {
    $d = 0
    for ($x = $from; $x -le $to; $x++) {
        if (-not (Same-Px $g1[($y1 * $Size + $x)] $g2[($y2 * $Size + $x)])) { $d++ }
    }
    return $d
}
function Count-ColDiff($g1, $x1, $g2, $x2, $from, $to) {
    $d = 0
    for ($y = $from; $y -le $to; $y++) {
        if (-not (Same-Px $g1[($y * $Size + $x1)] $g2[($y * $Size + $x2)])) { $d++ }
    }
    return $d
}

if ($tiles.Count -eq 5) {
    # vertical: bottom row of one block meets top row of the next
    $d = Count-RowDiff $tiles[1] ($Size - 1) $tiles[1] 0 2 13
    Check 'vertical joins seamlessly up/down' ($d -eq 0) ("{0} differing pixel(s) across the seam" -f $d)

    $d = Count-ColDiff $tiles[2] ($Size - 1) $tiles[2] 0 2 13
    Check 'horizontal joins seamlessly left/right' ($d -eq 0) ("{0} differing pixel(s) across the seam" -f $d)

    $d1 = Count-RowDiff $tiles[3] ($Size - 1) $tiles[3] 0 0 ($Size - 1)
    $d2 = Count-ColDiff $tiles[3] ($Size - 1) $tiles[3] 0 0 ($Size - 1)
    Check 'center joins seamlessly on all four sides' (($d1 -eq 0) -and ($d2 -eq 0)) ("row {0}, col {1} differing pixel(s)" -f $d1, $d2)
}

# -------------------------------------------- 11 opened sides are undecorated
if ($tiles.Count -eq 5) {
    function Sig($g, [string]$side) {
        $inner = 0.0; $n = 0
        for ($y = 4; $y -le 11; $y++) { for ($x = 4; $x -le 11; $x++) { $inner += Get-Lum $g[($y * $Size + $x)]; $n++ } }
        $inner = $inner / $n
        $s = 0.0
        if ($side -eq 'top') { for ($x = 0; $x -lt $Size; $x++) { $s += Get-Lum $g[$x] } }
        elseif ($side -eq 'bottom') { for ($x = 0; $x -lt $Size; $x++) { $s += Get-Lum $g[(($Size - 1) * $Size + $x)] } }
        elseif ($side -eq 'left') { for ($y = 0; $y -lt $Size; $y++) { $s += Get-Lum $g[($y * $Size)] } }
        else { for ($y = 0; $y -lt $Size; $y++) { $s += Get-Lum $g[($y * $Size + $Size - 1)] } }
        return [math]::Round($s / $Size - $inner, 1)
    }

    $sig = @()
    $sig += ("empty T{0}/B{1}/L{2}/R{3}" -f (Sig $tiles[0] 'top'), (Sig $tiles[0] 'bottom'), (Sig $tiles[0] 'left'), (Sig $tiles[0] 'right'))
    $sig += ("vert T{0}/B{1}/L{2}/R{3}" -f (Sig $tiles[1] 'top'), (Sig $tiles[1] 'bottom'), (Sig $tiles[1] 'left'), (Sig $tiles[1] 'right'))
    $sig += ("horz T{0}/B{1}/L{2}/R{3}" -f (Sig $tiles[2] 'top'), (Sig $tiles[2] 'bottom'), (Sig $tiles[2] 'left'), (Sig $tiles[2] 'right'))
    $sig += ("cent T{0}/B{1}/L{2}/R{3}" -f (Sig $tiles[3] 'top'), (Sig $tiles[3] 'bottom'), (Sig $tiles[3] 'left'), (Sig $tiles[3] 'right'))

    $frame = @((Sig $tiles[0] 'top'), (Sig $tiles[0] 'bottom'), (Sig $tiles[0] 'left'), (Sig $tiles[0] 'right'))
    $strong = 30.0
    $ok = $true
    foreach ($s in $frame) { if ([math]::Abs($s) -lt $strong) { $ok = $false } }
    Check 'empty/particle carry a full border' $ok ($sig[0])

    $ok = ([math]::Abs((Sig $tiles[1] 'top')) -lt 40) -and ([math]::Abs((Sig $tiles[1] 'bottom')) -lt 40) -and
          ([math]::Abs((Sig $tiles[1] 'left')) -gt $strong) -and ([math]::Abs((Sig $tiles[1] 'right')) -gt $strong)
    Check 'vertical decorates left/right only' $ok $sig[1]

    $ok = ([math]::Abs((Sig $tiles[2] 'left')) -lt 40) -and ([math]::Abs((Sig $tiles[2] 'right')) -lt 40) -and
          ([math]::Abs((Sig $tiles[2] 'top')) -gt $strong) -and ([math]::Abs((Sig $tiles[2] 'bottom')) -gt $strong)
    Check 'horizontal decorates top/bottom only' $ok $sig[2]

    $ok = $true
    foreach ($s in @((Sig $tiles[3] 'top'), (Sig $tiles[3] 'bottom'), (Sig $tiles[3] 'left'), (Sig $tiles[3] 'right'))) {
        if ([math]::Abs($s) -gt 20) { $ok = $false }
    }
    Check 'center is undecorated on all sides' $ok $sig[3]
}

# ------------------------------------------------ 12 plain fallback textures
$plain = @(
    (Join-Path $TexOut 'advanced_machine_casing.png'),
    (Join-Path $TexOut 'advanced_machine_casing_top.png'),
    (Join-Path $TexOut 'advanced_machine_casing_bottom.png')
)
$hs = (Get-FileHash $sidePath -Algorithm MD5).Hash
$bad = @()
foreach ($p in $plain) {
    if (-not (Test-Path $p)) { $bad += ('missing ' + (Split-Path $p -Leaf)); continue }
    if ((Get-FileHash $p -Algorithm MD5).Hash -ne $hs) { $bad += (Split-Path $p -Leaf) }
    $b = New-Object System.Drawing.Bitmap ($p)
    if ($b.Width -ne $Size -or $b.Height -ne $Size) { $bad += ('bad size ' + (Split-Path $p -Leaf)) }
    $b.Dispose()
}
Check 'plain textures equal the GT source' ($bad.Count -eq 0) $(if ($bad.Count -eq 0) { '3 files, md5 identical' } else { $bad -join ', ' })

# ------------------------------------------------------------- 13 no mcmeta
$mc = @(Get-ChildItem $CtmOut -Filter '*.mcmeta' -ErrorAction SilentlyContinue)
foreach ($p in $plain) { if (Test-Path "$p.mcmeta") { $mc += Get-Item "$p.mcmeta" } }
Check 'no leftover .mcmeta' ($mc.Count -eq 0) ("{0} file(s)" -f $mc.Count)

# ------------------------------------------------------------------- verdict
Write-Host ''
if ($fail -eq 0) {
    Write-Host ("advanced_machine_casing VERIFIED   ({0} checks passed)" -f $pass)
}
else {
    Write-Host ("advanced_machine_casing FAILED     ({0} passed, {1} failed)" -f $pass, $fail)
    exit 1
}
