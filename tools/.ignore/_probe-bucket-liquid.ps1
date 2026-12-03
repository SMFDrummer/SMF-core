# Probe: measure how GregTech paints the liquid cells of a bucket, so port-buckets.ps1 can
# reproduce the same shading when it has no GregTech render for a fluid.
# Read-only.
Add-Type -AssemblyName System.Drawing
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$GtDir = '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu'

function Down16([string]$Path) {
    $b = [System.Drawing.Bitmap]::FromFile($Path)
    $sx = $b.Width / 16
    $sy = $b.Height / 16
    $arr = New-Object 'int[,]' 16, 16
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $arr[$x, $y] = $b.GetPixel([int]($x * $sx), [int]($y * $sy)).ToArgb()
        }
    }
    $b.Dispose()
    return , $arr
}

# ---- liquid-cell lists, measured earlier ----
$LiquidLiquid = @(
    @(4, 3), @(5, 3), @(6, 3), @(7, 3), @(8, 3), @(9, 3), @(10, 3), @(11, 3),
    @(3, 4), @(4, 4), @(5, 4), @(6, 4), @(7, 4), @(8, 4), @(9, 4), @(10, 4), @(11, 4), @(12, 4),
    @(5, 5), @(6, 5), @(7, 5), @(8, 5), @(9, 5), @(10, 5),
    @(9, 6), @(10, 6), @(10, 7), @(10, 9))
$LiquidGas = @(
    @(5, 10), @(6, 10), @(7, 10), @(8, 10), @(9, 10), @(10, 10),
    @(3, 11), @(4, 11), @(5, 11), @(6, 11), @(7, 11), @(8, 11), @(9, 11), @(10, 11), @(11, 11), @(12, 11),
    @(4, 12), @(5, 12), @(6, 12), @(7, 12), @(8, 12), @(9, 12), @(10, 12), @(11, 12),
    @(5, 6), @(5, 8), @(5, 9), @(6, 9))

foreach ($pair in @(
        @('sulfuric_acid', 'liquid'),
        @('argon', 'gas'),
        @('oxygen', 'gas'),
        @('diesel', 'liquid'))) {
    $name = $pair[0]
    $arr = Down16 (Join-Path $GtDir ($name + '_bucket.png'))
    $cells = if ($pair[1] -eq 'liquid') { $LiquidLiquid } else { $LiquidGas }
    Write-Output ("==== GT {0}_bucket ({1} mask) ====" -f $name, $pair[1])
    $rows = @()
    foreach ($cell in $cells) {
        $raw = $arr[$cell[0], $cell[1]]
        $c = [System.Drawing.Color]::FromArgb($raw)
        $lum = [int](0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B)
        $rows += [pscustomobject]@{ X = $cell[0]; Y = $cell[1]; R = $c.R; G = $c.G; B = $c.B; Lum = $lum }
    }
    $rows | Sort-Object Lum -Descending | ForEach-Object {
        Write-Output ('   ({0,2},{1,2})  {2,3},{3,3},{4,3}  lum {5,3}' -f $_.X, $_.Y, $_.R, $_.G, $_.B, $_.Lum)
    }
    Write-Output ''
}

# ---- do the liquid cells of one bucket all share hue, and do they differ only in luminance? ----
Write-Output '==== hue / saturation spread over the liquid cells ===='
foreach ($pair in @(@('sulfuric_acid', 'liquid'), @('diesel', 'liquid'), @('argon', 'gas'), @('oxygen', 'gas'), @('steam', 'gas'), @('creosote', 'liquid'))) {
    $name = $pair[0]
    $arr = Down16 (Join-Path $GtDir ($name + '_bucket.png'))
    $cells = if ($pair[1] -eq 'liquid') { $LiquidLiquid } else { $LiquidGas }
    $hs = @()
    foreach ($cell in $cells) {
        $raw = $arr[$cell[0], $cell[1]]
        $c = [System.Drawing.Color]::FromArgb($raw)
        $max = [math]::Max($c.R, [math]::Max($c.G, $c.B))
        $min = [math]::Min($c.R, [math]::Min($c.G, $c.B))
        $sat = if ($max -eq 0) { 0 } else { [int](100 * ($max - $min) / $max) }
        $hs += ('{0},{1},{2}/s{3}' -f $c.R, $c.G, $c.B, $sat)
    }
    $u = @($hs | Sort-Object -Unique)
    Write-Output ('  {0,-14} distinct={1,2}  {2}' -f $name, $u.Count, ($u -join ' '))
}
