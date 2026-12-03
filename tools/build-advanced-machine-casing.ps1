<#
  build-advanced-machine-casing.ps1

  Target : modern_industrialization:advanced_machine_casing
  Source : gtceu mv machine casing (GregTech Refreshed block texture)

  Goal
  ----
  * Replace the casing textures with GregTech's mv casing, copied verbatim.
  * Add an athena CTM blockstate using the FLAT 5-entry ctm_textures form
    (the "5 basic connection tiles" form), with the SAME index convention
    that CTMI uses:  0=empty 1=vertical 2=horizontal 3=center 4=particle
  * Because GT's side/top/bottom are byte identical, the flat form is enough
    (athena then applies the 5 tiles to every texture of the model).

  Tile semantics -- read out of athena 4.0.6's bytecode, not guessed
  -----------------------------------------------------------------
  javap -c on CtmUtils shows the two facts that decide everything:

    parseCtmMaterials puts  particle->0  empty->1  center->2  vertical->3  horizontal->4
    getTexture(f,s,fs) = f&&s ? (fs ? 1 : 2) : f ? 3 : s ? 4 : 0

  and ConnectedBlockModel draws each face as FOUR quadrant quads (one per
  corner), calling getTexture(up,left,upLeft), (up,right,upRight),
  (down,left,downLeft), (down,right,downRight); only a fully surrounded
  block takes the single-quad fast path getTexture(dir, 1).

  So a tile is not "the state of the whole wall", it is the 16x16 that gets
  cut into four 8x8 quadrant samples.  Per tile:

    particle   (0) : neither side joins              -> raised border ALL FOUR
    empty      (1) : every side and diagonal joins   -> NO border at all
    center     (2) : both sides join, diagonal does not -> no border, but the
                     border has to terminate somewhere: a nub in all 4 corners
    vertical   (3) : the vertical neighbour joins    -> border LEFT+RIGHT only
    horizontal (4) : the horizontal neighbour joins  -> border TOP+BOTTOM only

  This matches CTMI pixel for pixel: its `empty` has no border, its `center`
  is `empty` plus exactly the four corner pixels (0,0) (15,0) (0,15) (15,15),
  its `vertical` adds the two 1 px columns, its `horizontal` the two 1 px
  rows, and its `particle` is the full ring.  GT's border is 2 px thick, so
  here the corner nubs become 2x2 blocks.

  Consequence that matters: `empty` is the INTERIOR tile.  Giving it the full
  border (an earlier version of this script did) puts a frame in the middle
  of every wall -- the border must sit on the outside only.

  How an edge is "opened"
  -----------------------
  GT's panel is a self contained framed plate: a dark outer line plus a bright
  bevel, two pixels thick on every side.  It is NOT a seamless tile (left vs
  right mean luminance differs by ~15, top vs bottom likewise).

  Rows/cols 0,1 and 14,15 are the border band; 2..13 is the interior.
  Opening an edge means: the border band on that side is replaced by interior
  content, but only across the interior span, so the perpendicular border
  stays continuous instead of getting notched.  A corner pixel becomes
  interior only when BOTH of its bands are open.

  Opposite edges are filled from the SAME interior line, so two neighbouring
  blocks meet with a single duplicated row/column - that is the minimum
  possible artefact for a source that is not periodic in 16 px.

  Usage
  -----
    powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-advanced-machine-casing.ps1
    powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-advanced-machine-casing.ps1 -WhatIf
#>

[CmdletBinding()]
param(
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Drawing

$root   = Split-Path $PSScriptRoot -Parent
$GtDir  = Join-Path $root '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu\textures\block\casings\voltage\mv'
$PackMi = Join-Path $root 'run\resourcepacks\GregTech-Refreshed-SMF\assets\modern_industrialization'
$TexOut = Join-Path $PackMi 'textures\block'
$CtmOut = Join-Path $TexOut 'advanced_machine_casing\ctm'
$BsOut  = Join-Path $PackMi 'blockstates\advanced_machine_casing.json'
$Backup = Join-Path $env:TEMP 'amc-before'

$Band = 2      # border band thickness in pixels
$Size = 16

function Get-Lum($c) {
    return 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B
}

# Images are handled as flat arrays, index = y * Size + x.
function Load-Flat([string]$path) {
    $bmp = New-Object System.Drawing.Bitmap ($path)
    if ($bmp.Width -ne $Size -or $bmp.Height -ne $Size) {
        throw "unexpected size for ${path}: $($bmp.Width)x$($bmp.Height)"
    }
    $flat = New-Object 'object[]' ($Size * $Size)
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $flat[($y * $Size + $x)] = $bmp.GetPixel($x, $y)
        }
    }
    $bmp.Dispose()
    return ,$flat
}

function Save-Flat($flat, [string]$path) {
    $dir = Split-Path $path -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $bmp = New-Object System.Drawing.Bitmap $Size, $Size, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $c = $flat[($y * $Size + $x)]
            $bmp.SetPixel($x, $y, $c)
        }
    }
    # GDI+ keeps the target handle open, so write to .new and then move.
    $tmp = "$path.new"
    $bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    if (Test-Path $path) { Remove-Item $path -Force }
    Move-Item $tmp $path
}

# ---------------------------------------------------------------- source check
$sidePath = Join-Path $GtDir 'side.png'
$topPath  = Join-Path $GtDir 'top.png'
$botPath  = Join-Path $GtDir 'bottom.png'
foreach ($p in @($sidePath, $topPath, $botPath)) {
    if (-not (Test-Path $p)) { throw "missing GT source: $p" }
}
$hSide = (Get-FileHash $sidePath -Algorithm MD5).Hash
$hTop  = (Get-FileHash $topPath  -Algorithm MD5).Hash
$hBot  = (Get-FileHash $botPath  -Algorithm MD5).Hash
if ($hSide -ne $hTop -or $hSide -ne $hBot) {
    throw 'GT side/top/bottom are no longer identical - the flat 5-entry form would lose information'
}

$src = Load-Flat $sidePath

$pal = @{}
for ($y = 0; $y -lt $Size; $y++) {
    for ($x = 0; $x -lt $Size; $x++) {
        $c = $src[($y * $Size + $x)]
        if ($c.A -ne 255) { throw "GT source has non opaque pixel at $x,$y" }
        $k = '{0},{1},{2}' -f $c.R, $c.G, $c.B
        if (-not $pal.ContainsKey($k)) { $pal[$k] = 0 }
        $pal[$k] = $pal[$k] + 1
    }
}

# -------------------------------------------------- pick representative lines
$rowLum = @{}
for ($y = 0; $y -lt $Size; $y++) {
    $s = 0.0
    for ($x = 0; $x -lt $Size; $x++) {
        $c = $src[($y * $Size + $x)]
        $s += Get-Lum $c
    }
    $rowLum[$y] = $s / $Size
}
$colLum = @{}
for ($x = 0; $x -lt $Size; $x++) {
    $s = 0.0
    for ($y = 0; $y -lt $Size; $y++) {
        $c = $src[($y * $Size + $x)]
        $s += Get-Lum $c
    }
    $colLum[$x] = $s / $Size
}

$inLo = $Band
$inHi = $Size - $Band - 1

$tmpRows = @()
for ($y = $inLo; $y -le $inHi; $y++) { $tmpRows += $rowLum[$y] }
$tmpRows = @($tmpRows | Sort-Object)
$medRow = $tmpRows[[int][math]::Floor($tmpRows.Count / 2)]

$tmpCols = @()
for ($x = $inLo; $x -le $inHi; $x++) { $tmpCols += $colLum[$x] }
$tmpCols = @($tmpCols | Sort-Object)
$medCol = $tmpCols[[int][math]::Floor($tmpCols.Count / 2)]

$rIn = $inLo
$bestR = [double]::MaxValue
for ($y = $inLo; $y -le $inHi; $y++) {
    $d = [math]::Abs($rowLum[$y] - $medRow)
    if ($d -lt $bestR) { $bestR = $d; $rIn = $y }
}
$cIn = $inLo
$bestC = [double]::MaxValue
for ($x = $inLo; $x -le $inHi; $x++) {
    $d = [math]::Abs($colLum[$x] - $medCol)
    if ($d -lt $bestC) { $bestC = $d; $cIn = $x }
}
if ($rIn + 1 -gt $inHi -or $rIn - 1 -lt $inLo) { throw 'interior row pick has no neighbour' }
if ($cIn + 1 -gt $inHi -or $cIn - 1 -lt $inLo) { throw 'interior col pick has no neighbour' }

Write-Host ("source      : {0}" -f $sidePath)
Write-Host ("palette     : {0} colour(s); side == top == bottom" -f $pal.Count)
Write-Host ("interior    : rows/cols {0}..{1}, border band {2}px" -f $inLo, $inHi, $Band)
Write-Host ("line pick   : rIn={0} (lum {1:N1}, median {2:N1})  cIn={3} (lum {4:N1}, median {5:N1})" -f $rIn, $rowLum[$rIn], $medRow, $cIn, $colLum[$cIn], $medCol)
Write-Host ''

# ------------------------------------------------------------ tile builders
# Source row used for a given destination row inside an opened horizontal band.
# Outer line and inner line use two adjacent interior rows so the replacement
# band is not a single flat stripe.
function Get-SrcRow($y) {
    if ($y -eq 0 -or $y -eq $Size - 1) { return $rIn }
    return $rIn + 1
}
function Get-SrcCol($x) {
    if ($x -eq 0 -or $x -eq $Size - 1) { return $cIn }
    return $cIn + 1
}

function New-Tile($openTop, $openBottom, $openLeft, $openRight, $keepCorners) {
    $g = New-Object 'object[]' ($Size * $Size)
    for ($y = 0; $y -lt $Size; $y++) {
        $rowBand = $null
        if ($y -lt $Band) { $rowBand = 'top' }
        elseif ($y -ge $Size - $Band) { $rowBand = 'bottom' }
        $rowOpen = $false
        if ($rowBand -eq 'top') { $rowOpen = $openTop }
        elseif ($rowBand -eq 'bottom') { $rowOpen = $openBottom }

        for ($x = 0; $x -lt $Size; $x++) {
            $colBand = $null
            if ($x -lt $Band) { $colBand = 'left' }
            elseif ($x -ge $Size - $Band) { $colBand = 'right' }
            $colOpen = $false
            if ($colBand -eq 'left') { $colOpen = $openLeft }
            elseif ($colBand -eq 'right') { $colOpen = $openRight }

            # a closed perpendicular border always wins, so the border keeps
            # running through the corners instead of being notched
            if ($colBand -ne $null -and -not $colOpen) {
                $g[($y * $Size + $x)] = $src[($y * $Size + $x)]
            }
            elseif ($rowBand -ne $null -and -not $rowOpen) {
                $g[($y * $Size + $x)] = $src[($y * $Size + $x)]
            }
            elseif ($colBand -ne $null -and $rowBand -ne $null) {
                # corner where both bands are open: the `center` tile keeps the
                # border here so the frame of a diagonal neighbour terminates
                if ($keepCorners) {
                    $g[($y * $Size + $x)] = $src[($y * $Size + $x)]
                }
                else {
                    $g[($y * $Size + $x)] = $src[( (Get-SrcRow $y) * $Size + (Get-SrcCol $x) )]
                }
            }
            elseif ($colBand -ne $null) {
                $g[($y * $Size + $x)] = $src[($y * $Size + (Get-SrcCol $x))]
            }
            elseif ($rowBand -ne $null) {
                $g[($y * $Size + $x)] = $src[((Get-SrcRow $y) * $Size + $x)]
            }
            else {
                $g[($y * $Size + $x)] = $src[($y * $Size + $x)]
            }
        }
    }
    return ,$g
}

function Get-EdgeSignature($g) {
    $inner = 0.0
    $n = 0
    for ($y = 4; $y -le 11; $y++) {
        for ($x = 4; $x -le 11; $x++) {
            $c = $g[($y * $Size + $x)]
            $inner += Get-Lum $c
            $n++
        }
    }
    $inner = $inner / $n
    $top = 0.0; $bot = 0.0; $left = 0.0; $right = 0.0
    for ($x = 0; $x -lt $Size; $x++) {
        $ct = $g[$x]
        $cb = $g[(($Size - 1) * $Size + $x)]
        $top += Get-Lum $ct
        $bot += Get-Lum $cb
    }
    for ($y = 0; $y -lt $Size; $y++) {
        $cl = $g[($y * $Size)]
        $cr = $g[($y * $Size + $Size - 1)]
        $left += Get-Lum $cl
        $right += Get-Lum $cr
    }
    return [pscustomobject]@{
        Inner  = [math]::Round($inner, 1)
        Top    = [math]::Round($top / $Size - $inner, 1)
        Bottom = [math]::Round($bot / $Size - $inner, 1)
        Left   = [math]::Round($left / $Size - $inner, 1)
        Right  = [math]::Round($right / $Size - $inner, 1)
    }
}

# File index order MUST match CTMI: 0=empty 1=vertical 2=horizontal 3=center 4=particle
# so that a byte-to-byte comparison against CTMI's ctm folder compares like with like.
$tiles = @(
    (New-Tile $true  $true  $true  $true  $false),  # 0 empty      : everything joins -> no border
    (New-Tile $true  $true  $false $false $false),  # 1 vertical   : up+down join    -> border left/right
    (New-Tile $false $false $true  $true  $false),  # 2 horizontal : left+right join -> border top/bottom
    (New-Tile $true  $true  $true  $true  $true),   # 3 center     : no border, 2x2 nubs in the 4 corners
    (New-Tile $false $false $false $false $false)   # 4 particle   : nothing joins   -> full border
)
$tileNames = @('empty', 'vertical', 'horizontal', 'center', 'particle')
$openDesc  = @('all four', 'top+bottom', 'left+right', 'all four + corner nubs', 'none')

Write-Host 'tile  key         opened             top   bottom    left   right   inner'
for ($i = 0; $i -lt 5; $i++) {
    $s = Get-EdgeSignature $tiles[$i]
    Write-Host ("{0,-4}  {1,-10}  {2,-16} {3,6} {4,6}  {5,6} {6,6}   {7}" -f `
        $i, $tileNames[$i], $openDesc[$i], $s.Top, $s.Bottom, $s.Left, $s.Right, $s.Inner)
}
Write-Host ''

# ------------------------------------------------------------ write outputs
$json = @"
{
  "variants": {
    "": {
      "model": "modern_industrialization:block/advanced_machine_casing"
    }
  },
  "athena:loader": "athena:ctm",
  "ctm_textures": {
    "empty": "modern_industrialization:block/advanced_machine_casing/ctm/0",
    "vertical": "modern_industrialization:block/advanced_machine_casing/ctm/1",
    "horizontal": "modern_industrialization:block/advanced_machine_casing/ctm/2",
    "center": "modern_industrialization:block/advanced_machine_casing/ctm/3",
    "particle": "modern_industrialization:block/advanced_machine_casing/ctm/4"
  }
}
"@

$fallbackTargets = @(
    (Join-Path $TexOut 'advanced_machine_casing.png'),
    (Join-Path $TexOut 'advanced_machine_casing_top.png'),
    (Join-Path $TexOut 'advanced_machine_casing_bottom.png')
)

if ($WhatIf) {
    Write-Host '[WhatIf] would write:'
    for ($i = 0; $i -lt 5; $i++) { Write-Host ("  {0}\{1}.png" -f $CtmOut, $i) }
    Write-Host ("  {0}" -f $BsOut)
    foreach ($t in $fallbackTargets) { Write-Host ("  {0}  <- GT mv side.png" -f $t) }
    return
}

if (-not (Test-Path $Backup)) { New-Item -ItemType Directory -Path $Backup -Force | Out-Null }
foreach ($t in $fallbackTargets) {
    if (Test-Path $t) {
        $b = Join-Path $Backup (Split-Path $t -Leaf)
        if (-not (Test-Path $b)) { Copy-Item $t $b }
    }
}

for ($i = 0; $i -lt 5; $i++) {
    Save-Flat $tiles[$i] (Join-Path $CtmOut "$i.png")
}

[System.IO.File]::WriteAllText($BsOut, $json, (New-Object System.Text.UTF8Encoding($false)))

# Fallback appearance when athena is absent, and for every model elsewhere in
# the mod that texture-references these names.
foreach ($t in $fallbackTargets) {
    $dir = Split-Path $t -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $tmp = "$t.new"
    Copy-Item $sidePath $tmp -Force
    if (Test-Path $t) { Remove-Item $t -Force }
    Move-Item $tmp $t
}

Write-Host 'written:'
for ($i = 0; $i -lt 5; $i++) {
    $p = Join-Path $CtmOut "$i.png"
    Write-Host ("  {0}  {1} bytes" -f $p, (Get-Item $p).Length)
}
Write-Host ("  {0}  {1} bytes" -f $BsOut, (Get-Item $BsOut).Length)
foreach ($t in $fallbackTargets) { Write-Host ("  {0}  {1} bytes" -f $t, (Get-Item $t).Length) }
Write-Host ("previous textures backed up to: {0}" -f $Backup)
