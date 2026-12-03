<#
.SYNOPSIS
    Builds the connected-texture sheet for vanilla glass and the models that use it.

.DESCRIPTION
    GregTech's connected textures are a 32x32 sheet holding a 4x4 grid of 8x8 cells. The ordinary
    16x16 texture supplies the four "corner" cells (its own 2x2 quadrants) for a block that joins
    nothing on that quadrant; every other combination indexes one cell of the sheet:

        (0..1, 0..1)  both sides and the diagonal join  -> no frame at all   (strip column and row)
        (2..3, 0..1)  only the vertical neighbour joins -> row stripped, the left/right frame stays
        (0..1, 2..3)  only the horizontal neighbour joins -> column stripped, the top/bottom frame stays
        (2..3, 2..3)  both join, diagonal does not      -> a single frame pixel at the outer corner

    Vanilla glass is a 1px frame around a transparent pane, so the cells are produced by copying the
    matching 8x8 quadrant of glass.png verbatim and clearing the 1px line on every side that joins
    away. Nothing is resized or resampled: every kept pixel is the original vanilla pixel.

    The block model keeps pointing at the untouched minecraft:block/glass sprite, so the ordinary
    look stays vanilla; only the connection sheet is new. The item model is a plain cube_all
    because a loader model has no element list and would render an empty item.

.NOTES
    The output belongs to the mod, not to the resource pack: the geometry loader only exists when
    smfcore is installed, and the render layer must be declared in the model because NeoForge does
    not pass a JSON "render_type" to a custom geometry.
#>
[CmdletBinding()]
param(
    [switch] $WhatIf
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$PSScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $PSScriptRoot

Add-Type -AssemblyName System.Drawing

$SrcPath = Join-Path $PSScriptRoot '_vanilla\glass.png'
$SrcSize = 147

$AssetsRoot = Join-Path $RepoRoot 'src\main\resources\assets\minecraft'
$TexPath = Join-Path $AssetsRoot 'textures\block\glass_ctm.png'
$ModelPath = Join-Path $AssetsRoot 'models\block\glass.json'
$ItemPath = Join-Path $AssetsRoot 'models\item\glass.json'
$StatePath = Join-Path $AssetsRoot 'blockstates\glass.json'

$SheetSize = 32
$CellSize = 8
$CellGrid = 4

function Read-Bitmap([string] $Path) {
    return [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)
}

function Save-Png([System.Drawing.Bitmap] $Bitmap, [string] $Path) {
    $folder = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    $temp = Join-Path $env:TEMP ('glass-ctm-' + [System.Guid]::NewGuid().ToString('N') + '.png')
    $Bitmap.Save($temp, [System.Drawing.Imaging.ImageFormat]::Png)
    Move-Item -LiteralPath $temp -Destination $Path -Force
}

function Write-Text([string] $Path, [string] $Text) {
    $folder = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Text, $utf8)
}

# ---------------------------------------------------------------- source

if (-not (Test-Path -LiteralPath $SrcPath)) {
    throw "vanilla glass texture is missing: $SrcPath (extract assets/minecraft/textures/block/glass.png from the client resources jar first)"
}
$srcSize = (Get-Item -LiteralPath $SrcPath).Length
if ($srcSize -ne $SrcSize) { throw "vanilla glass.png is $srcSize B, expected $SrcSize B" }
"source     : glass.png  $srcSize B  $((Get-FileHash -LiteralPath $SrcPath -Algorithm MD5).Hash)"

$bmpSrc = Read-Bitmap $SrcPath
if ($bmpSrc.Width -ne 16 -or $bmpSrc.Height -ne 16) {
    throw "vanilla glass.png is $($bmpSrc.Width)x$($bmpSrc.Height), expected 16x16"
}

# The frame colour, taken from the top-left corner of the vanilla texture. Only the single pixel of
# the diagonal cell needs it: vanilla art has no counterpart for a corner that stands alone.
$frameColour = $bmpSrc.GetPixel(0, 0)
"frame      : {0},{1},{2}  alpha {3}" -f $frameColour.R, $frameColour.G, $frameColour.B, $frameColour.A

# ---------------------------------------------------------------- sheet

$bmpSheet = New-Object System.Drawing.Bitmap($SheetSize, $SheetSize, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$cleared = [System.Drawing.Color]::FromArgb(0, 0, 0, 0)

$cells = 0
for ($cellY = 0; $cellY -lt $CellGrid; $cellY++) {
    for ($cellX = 0; $cellX -lt $CellGrid; $cellX++) {
        $quadX = $cellX % 2
        $quadY = $cellY % 2
        $originX = $cellX * $CellSize
        $originY = $cellY * $CellSize

        $interior = ($cellX -lt 2) -and ($cellY -lt 2)
        $sideFrame = ($cellX -ge 2) -and ($cellY -lt 2)     # neighbour above/below joins: row goes, column stays
        $topFrame = ($cellX -lt 2) -and ($cellY -ge 2)      # neighbour left/right joins: column goes, row stays
        $diagonal = ($cellX -ge 2) -and ($cellY -ge 2)

        if ($diagonal) {
            # Both sides join but the diagonal does not, so the only thing left is the single frame
            # pixel at this quadrant's outer corner. GregTech draws exactly one pixel here too.
            $cornerX = if ($quadX -eq 0) { 0 } else { $CellSize - 1 }
            $cornerY = if ($quadY -eq 0) { 0 } else { $CellSize - 1 }
            $bmpSheet.SetPixel($originX + $cornerX, $originY + $cornerY, $frameColour)
            $cells++
            continue
        }

        $stripColumn = $interior -or $topFrame
        $stripRow = $interior -or $sideFrame
        # The surviving frame line keeps its corner pixel: GregTech's cell (2,0) is frame on the
        # whole left column even though the top row there is body.
        $keepColumn = $sideFrame
        $keepRow = $topFrame

        for ($y = 0; $y -lt $CellSize; $y++) {
            for ($x = 0; $x -lt $CellSize; $x++) {
                $colour = $bmpSrc.GetPixel(($quadX * $CellSize) + $x, ($quadY * $CellSize) + $y)
                $onOuterColumn = (($quadX -eq 0) -and ($x -eq 0)) -or (($quadX -eq 1) -and ($x -eq ($CellSize - 1)))
                $onOuterRow = (($quadY -eq 0) -and ($y -eq 0)) -or (($quadY -eq 1) -and ($y -eq ($CellSize - 1)))
                $drop = ($stripColumn -and $onOuterColumn) -or ($stripRow -and $onOuterRow)
                if (($keepColumn -and $onOuterColumn) -or ($keepRow -and $onOuterRow)) { $drop = $false }
                if ($drop) { $colour = $cleared }
                $bmpSheet.SetPixel($originX + $x, $originY + $y, $colour)
            }
        }
        $cells++
    }
}
if ($cells -ne 16) { throw "wrote $cells cell(s), expected 16" }

# ---------------------------------------------------------------- models

$modelText = @'
{
  "parent": "minecraft:block/block",
  "loader": "smfcore:gt_ctm",
  "render_type": "minecraft:cutout",
  "textures": {
    "all": "minecraft:block/glass",
    "ctm": "minecraft:block/glass_ctm",
    "particle": "minecraft:block/glass"
  }
}
'@
$itemText = @'
{
  "parent": "minecraft:block/cube_all",
  "textures": {
    "all": "minecraft:block/glass"
  }
}
'@
$stateText = @'
{
  "variants": {
    "": {
      "model": "minecraft:block/glass"
    }
  }
}
'@

if ($WhatIf) {
    "whatif     : would write glass_ctm.png, models/block/glass.json, models/item/glass.json, blockstates/glass.json"
} else {
    Save-Png $bmpSheet $TexPath
    Write-Text $ModelPath ($modelText.TrimEnd() + "`n")
    Write-Text $ItemPath ($itemText.TrimEnd() + "`n")
    Write-Text $StatePath ($stateText.TrimEnd() + "`n")
    "written    : glass_ctm.png  $((Get-Item -LiteralPath $TexPath).Length) B"
}

$bmpSrc.Dispose()
$bmpSheet.Dispose()

# ---------------------------------------------------------------- verify

if ($WhatIf) { return }

$problems = New-Object System.Collections.Generic.List[string]
$check = Read-Bitmap $TexPath
if ($check.Width -ne $SheetSize -or $check.Height -ne $SheetSize) {
    $problems.Add("sheet is $($check.Width)x$($check.Height), expected ${SheetSize}x$SheetSize")
}

function Test-CellEdgeEmpty {
    param([System.Drawing.Bitmap] $Bitmap, [int] $CellX, [int] $CellY, [string] $Edge)
    for ($i = 0; $i -lt 8; $i++) {
        $x = switch ($Edge) { 'left' { 0 } 'right' { 7 } default { $i } }
        $y = switch ($Edge) { 'top' { 0 } 'bottom' { 7 } default { $i } }
        if ($Bitmap.GetPixel(($CellX * 8) + $x, ($CellY * 8) + $y).A -ne 0) { return $false }
    }
    return $true
}

function Get-CellEdgeOpaque {
    param([System.Drawing.Bitmap] $Bitmap, [int] $CellX, [int] $CellY, [string] $Edge)
    $count = 0
    for ($i = 0; $i -lt 8; $i++) {
        $x = switch ($Edge) { 'left' { 0 } 'right' { 7 } default { $i } }
        $y = switch ($Edge) { 'top' { 0 } 'bottom' { 7 } default { $i } }
        if ($Bitmap.GetPixel(($CellX * 8) + $x, ($CellY * 8) + $y).A -ne 0) { $count++ }
    }
    return $count
}

# interior: both sides join, so neither outer edge may carry a frame
if (-not (Test-CellEdgeEmpty $check 0 0 'left')) { $problems.Add('interior cell (0,0) still has a frame on its left edge') }
if (-not (Test-CellEdgeEmpty $check 0 0 'top')) { $problems.Add('interior cell (0,0) still has a frame on its top edge') }
if (-not (Test-CellEdgeEmpty $check 1 1 'right')) { $problems.Add('interior cell (1,1) still has a frame on its right edge') }
if (-not (Test-CellEdgeEmpty $check 1 1 'bottom')) { $problems.Add('interior cell (1,1) still has a frame on its bottom edge') }

# vertical neighbour only: the row goes, the left/right frame stays
if ((Get-CellEdgeOpaque $check 2 0 'left') -ne 8) { $problems.Add('side-frame cell (2,0) lost part of its left column') }
if ((Get-CellEdgeOpaque $check 2 0 'top') -ne 1) { $problems.Add('side-frame cell (2,0) should keep only the corner pixel of its top row') }

# horizontal neighbour only: the column goes, the top/bottom frame stays
if ((Get-CellEdgeOpaque $check 0 2 'top') -ne 8) { $problems.Add('top-frame cell (0,2) lost part of its top row') }
if ((Get-CellEdgeOpaque $check 0 2 'left') -ne 1) { $problems.Add('top-frame cell (0,2) should keep only the corner pixel of its left column') }

# both join but the diagonal does not: a single frame pixel at the outer corner
$cornerOpaque = 0
for ($y = 0; $y -lt 8; $y++) {
    for ($x = 0; $x -lt 8; $x++) {
        if ($check.GetPixel((2 * 8) + $x, (2 * 8) + $y).A -ne 0) { $cornerOpaque++ }
    }
}
if ($cornerOpaque -ne 1) { $problems.Add("diagonal cell (2,2) has $cornerOpaque opaque pixel(s), expected 1") }
elseif ($check.GetPixel(2 * 8, 2 * 8).A -eq 0) { $problems.Add('diagonal cell (2,2) does not put its pixel on the outer corner') }

# untouched art: quadrant (0,0) of the sheet must match the vanilla top-left quadrant outside the
# stripped line, and the frame colour must still be the vanilla one
$vanilla = Read-Bitmap $SrcPath
$mismatch = 0
for ($y = 1; $y -lt 8; $y++) {
    for ($x = 1; $x -lt 8; $x++) {
        if ($check.GetPixel($x, $y).ToArgb() -ne $vanilla.GetPixel($x, $y).ToArgb()) { $mismatch++ }
    }
}
if ($mismatch -ne 0) { $problems.Add("$mismatch pixel(s) of the interior quadrant differ from vanilla glass") }
$vanilla.Dispose()
$check.Dispose()

$modelRead = [System.IO.File]::ReadAllText($ModelPath)
if ($modelRead -notmatch '"render_type"\s*:\s*"minecraft:cutout"') { $problems.Add('block model does not ask for cutout') }
if ($modelRead -notmatch 'smfcore:gt_ctm') { $problems.Add('block model does not use smfcore:gt_ctm') }
if ($modelRead -match 'gtceu:') { $problems.Add('block model points at a gtceu texture') }
$itemRead = [System.IO.File]::ReadAllText($ItemPath)
if ($itemRead -match 'gt_ctm|loader') { $problems.Add('item model must stay a plain cube_all (a loader model has no elements)') }
$stateRead = [System.IO.File]::ReadAllText($StatePath)
if ($stateRead -notmatch 'minecraft:block/glass') { $problems.Add('blockstate does not point at minecraft:block/glass') }

if ($problems.Count -gt 0) {
    "GLASS CTM FAILED"
    $problems | ForEach-Object { "  - $_" }
    exit 1
}

"GLASS CTM DONE: 16 cell(s) in glass_ctm.png, connected vanilla glass with render_type cutout"
