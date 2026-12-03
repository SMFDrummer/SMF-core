# Probe (decisive): is Modern Industrialization's bucket ALREADY GregTech's bucket drawing?
# For every fluid both sides have under the same name AND the same alpha mask, count how many of
# the 146 opaque cells are identical. Read-only.
#
# NOTE (PS 5.1): `[Color]::FromArgb($arr[$x, $y])` is a PARSE ERROR -- a two-dimensional index
# may not sit directly inside a method call. Every pixel read goes through Get-Col below.
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$src = @'
using System;
using System.Drawing;
using System.IO;
using System.Text;
public class Bd {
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
}
'@
Add-Type -TypeDefinition $src -ReferencedAssemblies 'System.Drawing'

function Get-Col {
    param($Arr, [int] $X, [int] $Y)
    $raw = $Arr[$X, $Y]
    return [System.Drawing.Color]::FromArgb($raw)
}

$GtDir = '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu'
$Jar = 'D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar'

$GtPx = @{}; $GtAlpha = @{}
foreach ($f in (Get-ChildItem $GtDir -Filter '*_bucket.png' -File)) {
    $px = [Bd]::LoadGt($f.FullName)
    $GtPx[$f.BaseName] = $px; $GtAlpha[$f.BaseName] = [Bd]::Alpha($px)
}
$MiPx = @{}; $MiAlpha = @{}
$zip = [System.IO.Compression.ZipFile]::OpenRead($Jar)
foreach ($e in ($zip.Entries | Where-Object { $_.FullName -like 'assets/modern_industrialization/textures/item/*_bucket.png' })) {
    $s = $e.Open(); $ms = New-Object System.IO.MemoryStream; $s.CopyTo($ms); $s.Dispose()
    $n = [System.IO.Path]::GetFileNameWithoutExtension($e.FullName)
    $px = [Bd]::LoadBytes($ms.ToArray()); $MiPx[$n] = $px; $MiAlpha[$n] = [Bd]::Alpha($px)
    $ms.Dispose()
}
$zip.Dispose()

Write-Output 'fluid                                 exact/146  grey  both-liq  body-eq-RGB/118'
$TE = 0; $TG = 0; $TL = 0; $TBE = 0; $TN = 0; $TB = 0
foreach ($n in ($MiPx.Keys | Sort-Object)) {
    if (-not $GtPx.ContainsKey($n)) { continue }
    if ($GtAlpha[$n] -ne $MiAlpha[$n]) { continue }
    $g = $GtPx[$n]; $m = $MiPx[$n]
    $ex = 0; $gr = 0; $liq = 0; $bex = 0; $nb = 0; $op = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $gc = Get-Col $g $x $y
            if ($gc.A -eq 0) { continue }
            $mc = Get-Col $m $x $y
            $op++
            $gGrey = [Bd]::Grey($gc)
            $mGrey = [Bd]::Grey($mc)
            if ($gc.ToArgb() -eq $mc.ToArgb()) { $ex++ }
            if ($gGrey) { $gr++ }
            if ((-not $gGrey) -and (-not $mGrey)) { $liq++ }
            if ($gGrey) {
                $nb++
                if ($gc.ToArgb() -eq $mc.ToArgb()) { $bex++ }
            }
        }
    }
    $TE += $ex; $TG += $gr; $TL += $liq; $TBE += $bex; $TN += $op; $TB += $nb
    Write-Output ('{0,-36} {1,4}/{2} {3,4} {4,8}  {5,4}/{6}' -f $n, $ex, $op, $gr, $liq, $bex, $nb)
}
Write-Output ''
Write-Output ("TOTALS over {0} cells: exact {1} ({2:P1})   grey in GT {3}   both liquid {4}" -f $TN, $TE, ($TE / $TN), $TG, $TL)
Write-Output ("body (grey-in-GT) cells {0}: identical RGB {1} ({2:P1})" -f $TB, $TBE, ($TBE / $TB))
