# Throwaway probe: composite a 3x3 wall from a GregTech base + _ctm pair, using exactly the
# quadrant selection rule smfcore:gt_ctm implements, and print it as ASCII.
#
# A correct sheet layout gives: one continuous frame around the OUTER perimeter of the wall,
# no frame anywhere inside, and matching colours across every internal seam.
#
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\_probe-wall.ps1 -Base <16x16 png>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Base,
    [string]$Sheet,
    [switch]$Raw
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

if (-not $Sheet) { $Sheet = [System.IO.Path]::ChangeExtension($Base, $null).TrimEnd('.') + '_ctm.png' }
if (-not (Test-Path -LiteralPath $Sheet)) { throw "missing sheet: $Sheet" }

$bmpBase = New-Object System.Drawing.Bitmap -ArgumentList (Resolve-Path $Base).Path
$bmpSheet = New-Object System.Drawing.Bitmap -ArgumentList (Resolve-Path $Sheet).Path
if ($bmpBase.Width -ne 16 -or $bmpBase.Height -ne 16) { throw "base must be 16x16, got $($bmpBase.Width)x$($bmpBase.Height)" }
if ($bmpSheet.Width -ne 32 -or $bmpSheet.Height -ne 32) { throw "sheet must be 32x32, got $($bmpSheet.Width)x$($bmpSheet.Height)" }

# Pick the source pixel for one quadrant pixel. row/col are quadrant indices (0/1).
function Get-Px {
    param([int]$row, [int]$col, [bool]$h, [bool]$v, [bool]$d, [int]$qx, [int]$qy)
    if (-not $h -and -not $v) {
        return $bmpBase.GetPixel($col * 8 + $qx, $row * 8 + $qy)
    }
    $cellRow = $row
    $cellCol = $col
    if ($h -and $v -and -not $d) { $cellRow = $row + 2; $cellCol = $col + 2 }
    elseif ($h)                  { $cellRow = $row + 2 }
    else                         { $cellCol = $col + 2 }
    return $bmpSheet.GetPixel($cellCol * 8 + $qx, $cellRow * 8 + $qy)
}

$N = 3
$W = $N * 16
$lum = New-Object 'double[,]' $W, $W
$rgb = New-Object 'System.Drawing.Color[,]' $W, $W

for ($ty = 0; $ty -lt $N; $ty++) {
    for ($tx = 0; $tx -lt $N; $tx++) {
        $up = $ty -gt 0
        $down = $ty -lt ($N - 1)
        $left = $tx -gt 0
        $right = $tx -lt ($N - 1)
        $upLeft = $up -and $left
        $upRight = $up -and $right
        $downLeft = $down -and $left
        $downRight = $down -and $right
        for ($row = 0; $row -lt 2; $row++) {
            for ($col = 0; $col -lt 2; $col++) {
                if ($col -eq 0) { $h = $left } else { $h = $right }
                if ($row -eq 0) { $v = $up } else { $v = $down }
                if ($col -eq 0) { if ($row -eq 0) { $d = $upLeft } else { $d = $downLeft } }
                else { if ($row -eq 0) { $d = $upRight } else { $d = $downRight } }
                for ($qy = 0; $qy -lt 8; $qy++) {
                    for ($qx = 0; $qx -lt 8; $qx++) {
                        $c = Get-Px -row $row -col $col -h $h -v $v -d $d -qx $qx -qy $qy
                        $px = $tx * 16 + $col * 8 + $qx
                        $py = $ty * 16 + $row * 8 + $qy
                        $rgb[$px, $py] = $c
                        $lum[$px, $py] = 0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B
                    }
                }
            }
        }
    }
}

$ramp = ' .:-=+*#%@'
Write-Host ("3x3 wall, {0}x{1}" -f $W, $W)
Write-Host ('   ' + (0..($W - 1) | ForEach-Object { if ($_ % 8 -eq 0) { '|' } else { ' ' } }) -join '')
for ($y = 0; $y -lt $W; $y++) {
    $line = ''
    for ($x = 0; $x -lt $W; $x++) {
        $lv = $lum[$x, $y]
        $i = [int][math]::Floor($lv / 255.0 * ($ramp.Length - 1))
        if ($i -lt 0) { $i = 0 }
        if ($i -ge $ramp.Length) { $i = $ramp.Length - 1 }
        $line += $ramp[$i]
    }
    Write-Host ('{0,3} {1}' -f $y, $line)
}

# Seam check: |delta| between the two pixels that meet across every internal block boundary.
Write-Host ''
Write-Host 'internal seams (mean |dLum| across the two adjacent pixel columns/rows)'
$sumX = 0.0
$cntX = 0
for ($tx = 0; $tx -lt ($N - 1); $tx++) {
    $x0 = ($tx + 1) * 16 - 1
    $x1 = $x0 + 1
    for ($y = 0; $y -lt $W; $y++) {
        $a = $lum[$x0, $y]
        $b = $lum[$x1, $y]
        $sumX += [math]::Abs($a - $b)
        $cntX++
    }
}
$sumY = 0.0
$cntY = 0
for ($ty = 0; $ty -lt ($N - 1); $ty++) {
    $y0 = ($ty + 1) * 16 - 1
    $y1 = $y0 + 1
    for ($x = 0; $x -lt $W; $x++) {
        $a = $lum[$x, $y0]
        $b = $lum[$x, $y1]
        $sumY += [math]::Abs($a - $b)
        $cntY++
    }
}
# Reference: the same statistic inside a single tile (no boundary), to know what "smooth" is here.
$refX = 0.0
$refC = 0
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 14; $x++) {
        $a = $lum[$x, $y]
        $b = $lum[($x + 1), $y]
        $refX += [math]::Abs($a - $b)
        $refC++
    }
}
$ref = $refX / $refC
$seamX = $sumX / $cntX
$seamY = $sumY / $cntY
Write-Host ("  vertical seams   {0,6:N2}   (tile-internal reference {1,6:N2})  ratio {2,5:N2}" -f $seamX, $ref, ($seamX / $ref))
Write-Host ("  horizontal seams {0,6:N2}   (tile-internal reference {1,6:N2})  ratio {2,5:N2}" -f $seamY, $ref, ($seamY / $ref))

$bmpBase.Dispose()
$bmpSheet.Dispose()
