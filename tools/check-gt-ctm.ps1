<#
.SYNOPSIS
    Sanity check a GregTech style connected-texture pair: <name>.png (16x16) + <name>_ctm.png (32x32).

.DESCRIPTION
    smfcore:gt_ctm assumes a fixed sheet layout:

        sheet 32x32 = 4 rows x 4 cols of 8x8 cells
        base  16x16 = 2 rows x 2 cols of 8x8 quadrants

    Reading a quadrant, h = the horizontal neighbour joins, v = the vertical neighbour joins,
    d = the diagonal joins:

        !h && !v      -> base quadrant (row, col)          full frame on all four sides
        h && v && d   -> sheet cell  (row,     col)        no frame (interior)
        h && v && !d  -> sheet cell  (row + 2, col + 2)    corner piece
        h && !v       -> sheet cell  (row,     col + 2)    left / right frame
        !h && v       -> sheet cell  (row + 2, col)        top / bottom frame

    So the sheet COLUMN index carries horizontal connectivity and the ROW index carries vertical
    connectivity. This script measures every cell against cell (0,0) (the interior cell) and
    reports which sides look decorated, so a human can confirm the sheet really is that layout
    before it is dropped into a resource pack.

.PARAMETER Base
    16x16 texture, e.g. ...\gtceu\textures\block\casings\solid\machine_casing_solid_steel.png

.PARAMETER Sheet
    32x32 sheet. Defaults to <Base> with "_ctm" appended before the extension.

.PARAMETER Threshold
    Mean luminance delta (0..255) that counts as "this side is decorated". Default 8.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Base,
    [string]$Sheet,
    [double]$Threshold = 8
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

if (-not $Sheet) {
    $Sheet = [System.IO.Path]::Combine(
        [System.IO.Path]::GetDirectoryName($Base),
        ([System.IO.Path]::GetFileNameWithoutExtension($Base) + '_ctm.png'))
}

function Load-Bitmap([string]$Path) {
    $full = (Resolve-Path -LiteralPath $Path).Path
    return New-Object System.Drawing.Bitmap([System.Drawing.Image]::FromFile($full))
}

function Get-LumAt($bmp, [int]$x, [int]$y) {
    $c = $bmp.GetPixel($x, $y)
    return 0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B
}

# Mean luminance of every column (index 0..7) and every row (0..7) inside one 8x8 cell.
function Get-CellProfile($bmp, [int]$cx, [int]$cy) {
    $cols = New-Object 'double[]' 8
    $rows = New-Object 'double[]' 8
    for ($j = 0; $j -lt 8; $j++) {
        for ($i = 0; $i -lt 8; $i++) {
            $lum = Get-LumAt $bmp ($cx + $i) ($cy + $j)
            $cols[$i] += $lum
            $rows[$j] += $lum
        }
    }
    for ($i = 0; $i -lt 8; $i++) { $cols[$i] = $cols[$i] / 8.0 }
    for ($j = 0; $j -lt 8; $j++) { $rows[$j] = $rows[$j] / 8.0 }
    return [pscustomobject]@{ Cols = $cols; Rows = $rows }
}

function Get-BandMean([double[]]$values, [int]$from, [int]$to) {
    $sum = 0.0
    for ($i = $from; $i -le $to; $i++) { $sum += $values[$i] }
    return $sum / ($to - $from + 1)
}

Write-Host ''
Write-Host "base  : $Base"
Write-Host "sheet : $Sheet"
Write-Host ''

$bmpBase = Load-Bitmap $Base
$bmpSheet = Load-Bitmap $Sheet
$failed = $false

try {
    Write-Host ("base  size {0}x{1}" -f $bmpBase.Width, $bmpBase.Height)
    Write-Host ("sheet size {0}x{1}" -f $bmpSheet.Width, $bmpSheet.Height)
    if ($bmpBase.Width -ne 16 -or $bmpBase.Height -ne 16) {
        Write-Host 'WARN  base texture is not 16x16; an 8px quadrant grid will not line up'
    }
    if ($bmpSheet.Width -ne 32 -or $bmpSheet.Height -ne 32) {
        Write-Host 'ERROR sheet texture is not 32x32; smfcore:gt_ctm samples a 4x4 grid of 8x8 cells'
        $failed = $true
    }

    $ref = Get-CellProfile $bmpSheet 0 0

    Write-Host ''
    Write-Host ("--- per cell, delta against cell (0,0) on each side, threshold {0}" -f $Threshold)
    Write-Host '    expected sides: (0..1,0..1) none | row 2 top | row 3 bottom | col 2 left | col 3 right'
    Write-Host '                    {2,3}^2 = two sides at once (corner piece)'
    Write-Host ''
    Write-Host '  cell     L      R      T      B    sides'

    for ($row = 0; $row -lt 4; $row++) {
        for ($col = 0; $col -lt 4; $col++) {
            $p = Get-CellProfile $bmpSheet ($col * 8) ($row * 8)
            $dL = (Get-BandMean $p.Cols 0 3) - (Get-BandMean $ref.Cols 0 3)
            $dR = (Get-BandMean $p.Cols 4 7) - (Get-BandMean $ref.Cols 4 7)
            $dT = (Get-BandMean $p.Rows 0 3) - (Get-BandMean $ref.Rows 0 3)
            $dB = (Get-BandMean $p.Rows 4 7) - (Get-BandMean $ref.Rows 4 7)

            $sides = @()
            if ([math]::Abs($dL) -ge $Threshold) { $sides += 'left' }
            if ([math]::Abs($dR) -ge $Threshold) { $sides += 'right' }
            if ([math]::Abs($dT) -ge $Threshold) { $sides += 'top' }
            if ([math]::Abs($dB) -ge $Threshold) { $sides += 'bottom' }
            $sideText = if ($sides.Count -eq 0) { '-' } else { $sides -join ',' }

            Write-Host ("  {0}/{1}  {2,6} {3,6} {4,6} {5,6}   {6}" -f $row, $col,
                [math]::Round($dL, 1), [math]::Round($dR, 1), [math]::Round($dT, 1), [math]::Round($dB, 1), $sideText)
        }
    }

    Write-Host ''
    Write-Host '--- base 16x16 quadrants, delta against the sheet interior cell'
    Write-Host '  cell     L      R      T      B    sides'
    for ($row = 0; $row -lt 2; $row++) {
        for ($col = 0; $col -lt 2; $col++) {
            $p = Get-CellProfile $bmpBase ($col * 8) ($row * 8)
            $dL = (Get-BandMean $p.Cols 0 3) - (Get-BandMean $ref.Cols 0 3)
            $dR = (Get-BandMean $p.Cols 4 7) - (Get-BandMean $ref.Cols 4 7)
            $dT = (Get-BandMean $p.Rows 0 3) - (Get-BandMean $ref.Rows 0 3)
            $dB = (Get-BandMean $p.Rows 4 7) - (Get-BandMean $ref.Rows 4 7)
            $sides = @()
            if ([math]::Abs($dL) -ge $Threshold) { $sides += 'left' }
            if ([math]::Abs($dR) -ge $Threshold) { $sides += 'right' }
            if ([math]::Abs($dT) -ge $Threshold) { $sides += 'top' }
            if ([math]::Abs($dB) -ge $Threshold) { $sides += 'bottom' }
            $sideText = if ($sides.Count -eq 0) { '-' } else { $sides -join ',' }
            Write-Host ("  {0}/{1}  {2,6} {3,6} {4,6} {5,6}   {6}" -f $row, $col,
                [math]::Round($dL, 1), [math]::Round($dR, 1), [math]::Round($dT, 1), [math]::Round($dB, 1), $sideText)
        }
    }

    # The four interior cells must all agree with cell (0,0); if any of them is decorated, every
    # wall would show a border in the middle of it.
    $interiorBad = @()
    for ($row = 0; $row -lt 2; $row++) {
        for ($col = 0; $col -lt 2; $col++) {
            $p = Get-CellProfile $bmpSheet ($col * 8) ($row * 8)
            foreach ($pair in @(
                    @{ Name = 'left'; A = (Get-BandMean $p.Cols 0 3); B = (Get-BandMean $ref.Cols 0 3) },
                    @{ Name = 'right'; A = (Get-BandMean $p.Cols 4 7); B = (Get-BandMean $ref.Cols 4 7) },
                    @{ Name = 'top'; A = (Get-BandMean $p.Rows 0 3); B = (Get-BandMean $ref.Rows 0 3) },
                    @{ Name = 'bottom'; A = (Get-BandMean $p.Rows 4 7); B = (Get-BandMean $ref.Rows 4 7) })) {
                if ([math]::Abs($pair.A - $pair.B) -ge $Threshold) {
                    $interiorBad += ("{0}/{1} {2}" -f $row, $col, $pair.Name)
                }
            }
        }
    }

    Write-Host ''
    if ($failed) {
        Write-Host 'GT CTM CHECK FAILED (bad texture size)'
    } elseif ($interiorBad.Count -gt 0) {
        Write-Host ("WARN  interior cells differ from cell 0/0: {0}" -f ($interiorBad -join '; '))
        Write-Host '      the sheet may not follow the assumed layout - inspect the table above'
    } else {
        Write-Host 'GT CTM CHECK PASSED'
    }
} finally {
    $bmpBase.Dispose()
    $bmpSheet.Dispose()
}

if ($failed) { exit 1 }
exit 0
