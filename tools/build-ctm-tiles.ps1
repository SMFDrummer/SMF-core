# Derive atlas tiles 1..3 of an athena:ctm set from tiles 0 and 4.
#
#   tools/build-ctm-tiles.ps1                       # default set: smfcore heat_vent
#   tools/build-ctm-tiles.ps1 -Band 1               # thinner frame
#   tools/build-ctm-tiles.ps1 -Dir <path> -WhatIf
#
# ASCII-only source (PowerShell 5.1 decodes a BOM-less .ps1 as ANSI).
#
# ---------------------------------------------------------------------------
# Why 0 and 4 are the only inputs
# ---------------------------------------------------------------------------
# athena's ConnectedBlockModel does not draw one quad per face. It draws four quadrant
# quads, each calling CtmUtils.getTexture(first, second, diagonal):
#
#   both neighbours join -> diagonal ? empty : center
#   first joins only     -> vertical
#   second joins only    -> horizontal
#   neither joins        -> particle
#
# with parseCtmMaterials assigning particle=0, empty=1, center=2, vertical=3,
# horizontal=4 by KEY NAME. So a face carries one of five looks:
#
#   particle  : all four edges are real borders   -> the fully framed tile
#   empty     : no edge is a border               -> the plain interior tile
#   center    : no edge is a border, but the diagonal is missing
#   vertical  : only left/right edges are borders
#   horizontal: only top/bottom edges are borders
#
# Those five are one picture plus five subsets of its border ring, which is why the other
# three tiles can be cut out of the two extremes:
#
#   tile 3 (center)     = tile 0, with the four outer corner pixels of tile 4
#   tile 1 (vertical)   = tile 0, with the left/right band of tile 4
#   tile 2 (horizontal) = tile 0, with the top/bottom band of tile 4
#
# Everything outside the band keeps tile 0 pixel for pixel, so the interior of a wall never
# changes; only the frame appears. Checked against the mod's own five-tile set in
# src/main/resources/assets/smfcore/.../heat_vent/ctm: the corner rule reproduces their
# tile 3 exactly, and their borders are 4 px wide, which is what -Band defaults to.
#
# Tiles 0 and 4 are inputs and are never written.

[CmdletBinding()]
param(
    [string]$Dir = '',
    [int]$Band = 0,
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Drawing

$Root = Split-Path $PSScriptRoot -Parent
if ([string]::IsNullOrWhiteSpace($Dir)) {
    $Dir = Join-Path $Root 'run\resourcepacks\GregTech-Refreshed-SMF\assets\smfcore\textures\block\casings\heat_vent\ctm'
}
$Size = 16
if ($Band -ne 0 -and ($Band -lt 1 -or $Band -gt 7)) { throw "-Band must be 0 (auto) or 1..7 (got $Band)" }

foreach ($n in 0, 1, 2, 3, 4) {
    if (-not (Test-Path (Join-Path $Dir ("{0}.png" -f $n)))) { throw "missing tile $n in $Dir" }
}

function Read-Tile([string]$Path) {
    $bmp = New-Object System.Drawing.Bitmap($Path)
    if ($bmp.Width -ne $Size -or $bmp.Height -ne $Size) { throw "$Path is not 16x16" }
    $cells = New-Object 'object[]' ($Size * $Size)
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) { $cells[$y * $Size + $x] = $bmp.GetPixel($x, $y) }
    }
    $bmp.Dispose()
    return , $cells
}
function Write-Tile([object[]]$Cells, [string]$Path) {
    $bmp = New-Object System.Drawing.Bitmap($Size, $Size)
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) { $bmp.SetPixel($x, $y, [System.Drawing.Color]$Cells[$y * $Size + $x]) }
    }
    # Save elsewhere first: GDI+ keeps the handle open, so writing over the source path fails.
    $tmp = Join-Path $env:TEMP ('ctm-tile-' + [guid]::NewGuid().ToString('N') + '.png')
    $bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Copy-Item $tmp $Path -Force
    Remove-Item $tmp -Force
}
function Cell-Key($c) { return ('{0},{1},{2},{3}' -f $c.A, $c.R, $c.G, $c.B) }

$t0 = Read-Tile (Join-Path $Dir '0.png')
$t4 = Read-Tile (Join-Path $Dir '4.png')

# How wide is the frame that tile 4 adds on top of tile 0? Widen the band until the two
# tiles stop disagreeing outside it: everything beyond that width is shared interior art,
# so pasting it back onto tile 0 would change nothing. If no width works, tile 4 is not a
# framed version of tile 0 and the caller has to say what to use.
if ($Band -eq 0) {
    for ($k = 1; $k -le 7; $k++) {
        $outside = 0
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                $inBand = ($x -lt $k) -or ($x -ge ($Size - $k)) -or ($y -lt $k) -or ($y -ge ($Size - $k))
                if ($inBand) { continue }
                if ((Cell-Key $t0[$y * $Size + $x]) -ne (Cell-Key $t4[$y * $Size + $x])) { $outside++ }
            }
        }
        if ($outside -eq 0) { $Band = $k; break }
    }
    if ($Band -eq 0) {
        throw 'tile 0 and tile 4 differ outside any band, so tile 4 is not a framed tile 0 -- pass -Band explicitly'
    }
    Write-Host ("frame width detected from the art: {0} px (tiles 0 and 4 are identical beyond it)" -f $Band)
    Write-Host ''
}

# band membership: the outer $Band columns / rows
function In-BandX([int]$x) { return ($x -lt $Band) -or ($x -ge ($Size - $Band)) }
function In-BandY([int]$y) { return ($y -lt $Band) -or ($y -ge ($Size - $Band)) }

$built = @{}
foreach ($n in 1, 2, 3) { $built[$n] = New-Object 'object[]' ($Size * $Size) }
for ($y = 0; $y -lt $Size; $y++) {
    for ($x = 0; $x -lt $Size; $x++) {
        $i = $y * $Size + $x
        $inX = In-BandX $x
        $inY = In-BandY $y
        $corner = (($x -eq 0) -or ($x -eq ($Size - 1))) -and (($y -eq 0) -or ($y -eq ($Size - 1)))
        $built[1][$i] = if ($inX) { $t4[$i] } else { $t0[$i] }   # vertical   : left/right frame
        $built[2][$i] = if ($inY) { $t4[$i] } else { $t0[$i] }   # horizontal : top/bottom frame
        $built[3][$i] = if ($corner) { $t4[$i] } else { $t0[$i] } # center     : corners only
    }
}

$names = @{ 1 = 'vertical'; 2 = 'horizontal'; 3 = 'center' }
Write-Host ("=== deriving tiles from 0.png and 4.png  (band {0} px)  in {1}" -f $Band, $Dir)
foreach ($n in 1, 2, 3) {
    $from4 = 0
    for ($i = 0; $i -lt ($Size * $Size); $i++) {
        if ((Cell-Key $built[$n][$i]) -ne (Cell-Key $t0[$i])) { $from4++ }
    }
    Write-Host ("  {0}.png  {1,-10} : {2,3} px from tile 4, {3,3} px keep tile 0" -f $n, $names[$n], $from4, (($Size * $Size) - $from4))
}

# ------------------------------------------------------------------ guards
$palette = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($c in $t0) { [void]$palette.Add((Cell-Key $c)) }
foreach ($c in $t4) { [void]$palette.Add((Cell-Key $c)) }
foreach ($n in 1, 2, 3) {
    foreach ($c in $built[$n]) {
        if (-not $palette.Contains((Cell-Key $c))) { throw "tile $n invented colour $((Cell-Key $c))" }
    }
}
# the interior (outside both bands) must be untouched tile 0 in every derived tile
for ($y = $Band; $y -lt ($Size - $Band); $y++) {
    for ($x = $Band; $x -lt ($Size - $Band); $x++) {
        $i = $y * $Size + $x
        foreach ($n in 1, 2, 3) {
            if ((Cell-Key $built[$n][$i]) -ne (Cell-Key $t0[$i])) { throw "tile $n changed the interior at ($x,$y)" }
        }
    }
}

# ------------------------------------------------------------------ backup
$bkDir = Join-Path $env:TEMP 'heat-vent-ctm-before'
Write-Host ''
Write-Host '=== backup'
if (-not $WhatIf) {
    if (-not (Test-Path $bkDir)) { New-Item -ItemType Directory -Path $bkDir -Force | Out-Null }
    foreach ($n in 1, 2, 3) {
        $src = Join-Path $Dir ("{0}.png" -f $n)
        $dst = Join-Path $bkDir ("{0}.png" -f $n)
        # Only ever keep the first copy: this is the rollback point.
        if (-not (Test-Path $dst)) { Copy-Item $src $dst; Write-Host ("  saved {0}.png" -f $n) }
    }
    Write-Host ("  rollback copies in {0}" -f $bkDir)
} else {
    Write-Host ("  (WhatIf) would keep the first copy of 1..3 in {0}" -f $bkDir)
}

# ------------------------------------------------------------------ write
Write-Host ''
Write-Host '=== write'
foreach ($n in 1, 2, 3) {
    $p = Join-Path $Dir ("{0}.png" -f $n)
    if ($WhatIf) { Write-Host ("  (WhatIf) {0}" -f $p); continue }
    Write-Tile $built[$n] $p
    Write-Host ("  {0}.png  {1} bytes" -f $n, (Get-Item $p).Length)
}

# ------------------------------------------------------------------ verify
Write-Host ''
Write-Host '=== verify'
$ok = $true
if (-not $WhatIf) {
    foreach ($n in 1, 2, 3) {
        $v = Read-Tile (Join-Path $Dir ("{0}.png" -f $n))
        $bad = 0
        for ($i = 0; $i -lt ($Size * $Size); $i++) {
            if ((Cell-Key $v[$i]) -ne (Cell-Key $built[$n][$i])) { $bad++ }
        }
        if ($bad -ne 0) { $ok = $false }
        Write-Host ("  {0}.png {1,-10} round-trips : {2}" -f $n, $names[$n], $(if ($bad -eq 0) { 'yes' } else { "NO, $bad pixel(s)" }))
    }
    # nesting: center -> vertical/horizontal -> particle, each only adds ring pixels
    $bad = 0
    for ($i = 0; $i -lt ($Size * $Size); $i++) {
        if ((Cell-Key $built[1][$i]) -ne (Cell-Key $t4[$i]) -and (Cell-Key $built[1][$i]) -ne (Cell-Key $t0[$i])) { $bad++ }
        if ((Cell-Key $built[2][$i]) -ne (Cell-Key $t4[$i]) -and (Cell-Key $built[2][$i]) -ne (Cell-Key $t0[$i])) { $bad++ }
    }
    if ($bad -ne 0) { $ok = $false }
    Write-Host ("  {0,-28} : {1}" -f 'every pixel is 0 or 4', $(if ($bad -eq 0) { 'yes' } else { 'NO' }))
}
Write-Host ''
if ($ok) { Write-Host ("CTM TILES 1..3 DONE  (band {0} px)" -f $Band) }
else { Write-Host 'CTM TILES INCOMPLETE'; exit 1 }
