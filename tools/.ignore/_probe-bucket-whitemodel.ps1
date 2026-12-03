# Probe: build the WHITE MODEL of each GregTech bucket mask.
#   per liquid cell: mean relative luminance across all buckets of the mask, each bucket first
#   normalised by its own brightest liquid cell. That average is the shading template a repaint
#   needs -- it is independent of which fluid a template bucket happens to hold.
# Also dumps, per Modern Industrialization fluid, the colour ramp found on its own 24 liquid cells.
# Read-only.
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$src = @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Text;

public class Bw {
    public static int[,] LoadGt(string path) {
        using (var b = new Bitmap(path)) {
            int sx = b.Width / 16, sy = b.Height / 16;
            var a = new int[16, 16];
            for (int y = 0; y < 16; y++) for (int x = 0; x < 16; x++) a[x, y] = b.GetPixel(x * sx, y * sy).ToArgb();
            return a;
        }
    }
    public static int[,] LoadBytes(byte[] bytes) {
        using (var ms = new MemoryStream(bytes)) using (var b = new Bitmap(ms)) {
            var a = new int[16, 16];
            for (int y = 0; y < 16; y++) for (int x = 0; x < 16; x++) a[x, y] = b.GetPixel(x, y).ToArgb();
            return a;
        }
    }
    public static string Alpha(int[,] a) {
        var sb = new StringBuilder();
        for (int y = 0; y < 16; y++) { for (int x = 0; x < 16; x++) sb.Append(Color.FromArgb(a[x, y]).A > 0 ? '#' : '.'); sb.Append('|'); }
        return sb.ToString();
    }
    public static bool Grey(Color c) { return c.R == c.G && c.G == c.B; }
    public static double Lum(Color c) { return 0.299 * c.R + 0.587 * c.G + 0.114 * c.B; }
}
'@
Add-Type -TypeDefinition $src -ReferencedAssemblies 'System.Drawing'

$GtDir = '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu'
$Jar = 'D:\.env\gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar'

$GtPx = @{}; $GtAlpha = @{}
foreach ($f in (Get-ChildItem $GtDir -Filter '*_bucket.png' -File)) {
    $px = [Bw]::LoadGt($f.FullName)
    $GtPx[$f.BaseName] = $px
    $GtAlpha[$f.BaseName] = [Bw]::Alpha($px)
}
$GasAlpha = $GtAlpha['steam_bucket']
$FluAlpha = $GtAlpha['sulfuric_acid_bucket']

$GasLiquid = @('5,6', '5,8', '5,9', '6,9', '5,10', '6,10', '7,10', '8,10', '9,10', '10,10', '3,11', '4,11', '5,11', '6,11', '7,11', '8,11', '9,11', '10,11', '11,11', '12,11', '4,12', '5,12', '6,12', '7,12', '8,12', '9,12', '10,12', '11,12')
$FluLiquid = @('4,3', '5,3', '6,3', '7,3', '8,3', '9,3', '10,3', '11,3', '3,4', '4,4', '5,4', '6,4', '7,4', '8,4', '9,4', '10,4', '11,4', '12,4', '5,5', '6,5', '7,5', '8,5', '9,5', '10,5', '9,6', '10,6', '10,7', '10,9')

function WhiteModel {
    param([string] $AlphaKey, [string[]] $Liq)
    $names = @($GtAlpha.Keys | Where-Object { $GtAlpha[$_] -eq $AlphaKey })
    $acc = @{}
    foreach ($c in $Liq) { $acc[$c] = 0.0 }
    foreach ($n in $names) {
        $arr = $GtPx[$n]
        $peak = 0.0
        foreach ($c in $Liq) {
            $p = $c -split ','
            $raw = $arr[[int]$p[0], [int]$p[1]]
            $l = [Bw]::Lum([System.Drawing.Color]::FromArgb($raw))
            if ($l -gt $peak) { $peak = $l }
        }
        if ($peak -le 0) { continue }
        foreach ($c in $Liq) {
            $p = $c -split ','
            $raw = $arr[[int]$p[0], [int]$p[1]]
            $l = [Bw]::Lum([System.Drawing.Color]::FromArgb($raw))
            $acc[$c] += ($l / $peak)
        }
    }
    $out = [ordered]@{}
    foreach ($c in $Liq) { $out[$c] = [math]::Round($acc[$c] / $names.Count, 4) }
    return $out
}

$gasModel = WhiteModel $GasAlpha $GasLiquid
$fluModel = WhiteModel $FluAlpha $FluLiquid

Write-Output '==== GAS white model (28 liquid cells, relative luminance 0..1) ===='
foreach ($c in $GasLiquid) { Write-Output ('  {0,5} {1,7}' -f $c, $gasModel[$c]) }
Write-Output ''
Write-Output '==== FLUID white model ===='
foreach ($c in $FluLiquid) { Write-Output ('  {0,5} {1,7}' -f $c, $fluModel[$c]) }

Write-Output ''
Write-Output '==== white model rendered as ASCII (0=darkest .. 9=brightest) ===='
function RenderModel {
    param($Model, [string[]] $Liq, [string] $Title)
    Write-Output "-- $Title --"
    $vals = @($Liq | ForEach-Object { $Model[$_] })
    $lo = ($vals | Measure-Object -Minimum).Minimum
    $hi = ($vals | Measure-Object -Maximum).Maximum
    for ($y = 0; $y -lt 16; $y++) {
        $line = ''
        for ($x = 0; $x -lt 16; $x++) {
            $k = "$x,$y"
            if ($Model.Contains($k)) {
                $r = ($Model[$k] - $lo) / ($hi - $lo)
                $line += [string][int][math]::Floor($r * 9.99)
            } elseif ($Liq -notcontains $k) {
                $line += ' '
            } else { $line += '?' }
        }
        Write-Output ('  ' + $line)
    }
}
RenderModel $gasModel $GasLiquid 'GAS'
RenderModel $fluModel $FluLiquid 'FLUID'

Write-Output ''
Write-Output '==== MI per-fluid ramp on its own 24 liquid cells ===='
$MiGas = @('4,3', '5,3', '6,3', '7,3', '8,3', '9,3', '10,3', '11,3', '3,4', '4,4', '5,4', '6,4', '7,4', '8,4', '9,4', '10,4', '11,4', '12,4', '5,5', '6,5', '7,5', '8,5', '9,5', '10,5')
$MiFlu = @('5,10', '6,10', '7,10', '8,10', '9,10', '10,10', '3,11', '4,11', '5,11', '6,11', '7,11', '8,11', '9,11', '10,11', '11,11', '12,11', '4,12', '5,12', '6,12', '7,12', '8,12', '9,12', '10,12', '11,12')

$MiPx = @{}; $MiAlpha = @{}
$zip = [System.IO.Compression.ZipFile]::OpenRead($Jar)
foreach ($e in ($zip.Entries | Where-Object { $_.FullName -like 'assets/modern_industrialization/textures/item/*_bucket.png' })) {
    $s = $e.Open(); $ms = New-Object System.IO.MemoryStream; $s.CopyTo($ms); $s.Dispose()
    $n = [System.IO.Path]::GetFileNameWithoutExtension($e.FullName)
    $px = [Bw]::LoadBytes($ms.ToArray()); $MiPx[$n] = $px; $MiAlpha[$n] = [Bw]::Alpha($px)
    $ms.Dispose()
}
$zip.Dispose()

foreach ($n in ($MiPx.Keys | Sort-Object)) {
    $cells = if ($MiAlpha[$n] -eq $GasAlpha) { $MiGas } else { $MiFlu }
    $arr = $MiPx[$n]
    $seen = @{}
    $rows = @()
    foreach ($c in $cells) {
        $p = $c -split ','
        $raw = $arr[[int]$p[0], [int]$p[1]]
        $col = [System.Drawing.Color]::FromArgb($raw)
        if ($col.A -eq 0) { continue }
        $k = '{0},{1},{2}' -f $col.R, $col.G, $col.B
        if ($seen.ContainsKey($k)) { continue }
        $seen[$k] = 0
        $rows += [pscustomobject]@{ RGB = $k; L = [Bw]::Lum($col) }
    }
    $txt = (@($rows | Sort-Object L) | ForEach-Object { $_.RGB }) -join ' '
    Write-Output ('  {0,-42} n={1,2}  {2}' -f $n, $rows.Count, $txt)
}
