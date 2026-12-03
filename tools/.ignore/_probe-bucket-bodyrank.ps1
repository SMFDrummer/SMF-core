# Probe: are Modern Industrialization's bucket bodies the SAME drawing as GregTech's, with only a
# small grey offset? MI's body greys are 53,114,120,150,152,168,216,255 and GT's are
# 52,113,148,166,213,252 -- i.e. likely the same six-step ladder shifted by +1..+3, plus MI's two
# extra tones where its liquid band bleeds into the body cells.
# Test: map every body cell to the nearest rung of the six-step ladder on each side, then compare.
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

public class Br {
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
    public static int Nearest(int[] ladder, int v) {
        int best = -1, bd = int.MaxValue;
        for (int i = 0; i < ladder.Length; i++) { int d = Math.Abs(ladder[i] - v); if (d < bd) { bd = d; best = i; } }
        return best;
    }
}
'@
Add-Type -TypeDefinition $src -ReferencedAssemblies 'System.Drawing'

$GtDir = '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu'
$Jar = 'D:\.env.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar'
$Jar = $Jar.Replace('\.env.gradle', '\.env\.gradle')

$GtPx = @{}; $GtAlpha = @{}
foreach ($f in (Get-ChildItem $GtDir -Filter '*_bucket.png' -File)) {
    $px = [Br]::LoadGt($f.FullName)
    $GtPx[$f.BaseName] = $px
    $GtAlpha[$f.BaseName] = [Br]::Alpha($px)
}
[int[]]$GtLad = @(52, 113, 148, 166, 213, 252)
[int[]]$MiLad = @(53, 114, 150, 168, 216, 255)   # the six that correspond to GT's
$GasAlpha = $GtAlpha['steam_bucket']
$FluAlpha = $GtAlpha['sulfuric_acid_bucket']
$GasLiquid = @('5,6', '5,8', '5,9', '6,9', '5,10', '6,10', '7,10', '8,10', '9,10', '10,10', '3,11', '4,11', '5,11', '6,11', '7,11', '8,11', '9,11', '10,11', '11,11', '12,11', '4,12', '5,12', '6,12', '7,12', '8,12', '9,12', '10,12', '11,12')
$FluLiquid = @('4,3', '5,3', '6,3', '7,3', '8,3', '9,3', '10,3', '11,3', '3,4', '4,4', '5,4', '6,4', '7,4', '8,4', '9,4', '10,4', '11,4', '12,4', '5,5', '6,5', '7,5', '8,5', '9,5', '10,5', '9,6', '10,6', '10,7', '10,9')

# body cells = all opaque cells minus the liquid cells, per mask
function BodyCells([string]$alpha, [string[]]$liq) {
    $out = New-Object System.Collections.Generic.List[string]
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            if ($alpha[($y * 17) + $x] -ne '#') { continue }
            if ($liq -contains "$x,$y") { continue }
            $out.Add("$x,$y")
        }
    }
    return , $out
}
$GasBody = BodyCells $GasAlpha $GasLiquid
$FluBody = BodyCells $FluAlpha $FluLiquid
Write-Output ("GAS body cells = {0}   FLUID body cells = {1}" -f $GasBody.Count, $FluBody.Count)

$MiPx = @{}; $MiAlpha = @{}
$zip = [System.IO.Compression.ZipFile]::OpenRead($Jar)
foreach ($e in ($zip.Entries | Where-Object { $_.FullName -like 'assets/modern_industrialization/textures/item/*_bucket.png' })) {
    $s = $e.Open(); $ms = New-Object System.IO.MemoryStream; $s.CopyTo($ms); $s.Dispose()
    $n = [System.IO.Path]::GetFileNameWithoutExtension($e.FullName)
    $px = [Br]::LoadBytes($ms.ToArray()); $MiPx[$n] = $px; $MiAlpha[$n] = [Br]::Alpha($px)
    $ms.Dispose()
}
$zip.Dispose()

Write-Output ''
Write-Output 'name                                  mask   cells  same  mirror  MI-tones-used'
$T = @{ same = 0; mir = 0; n = 0 }
foreach ($n in ($MiPx.Keys | Sort-Object)) {
    if (-not $GtPx.ContainsKey($n)) { continue }
    $isGas = ($MiAlpha[$n] -eq $GasAlpha)
    if ($isGas -and $GtAlpha[$n] -ne $GasAlpha) { continue }
    if (-not $isGas -and $GtAlpha[$n] -ne $FluAlpha) { continue }
    $body = if ($isGas) { $GasBody } else { $FluBody }
    $gt = $GtPx[$n]; $mi = $MiPx[$n]
    $same = 0; $mir = 0; $used = @{}
    foreach ($c in $body) {
        $p = $c -split ','
        $x = [int]$p[0]; $y = [int]$p[1]
        $mx = 15 - $x
        $rawG = $gt[$x, $y]
        $rawM = $mi[$x, $y]
        $rawGm = $gt[$mx, $y]
        $gcol = [System.Drawing.Color]::FromArgb($rawG)
        $mcol = [System.Drawing.Color]::FromArgb($rawM)
        $gm = [System.Drawing.Color]::FromArgb($rawGm)
        if (-not [Br]::Grey($mcol)) { continue }
        $used[$mcol.R] = 0
        $gr = [Br]::Nearest($GtLad, $gcol.R)
        $mr = [Br]::Nearest($MiLad, $mcol.R)
        if (($mcol.R -eq 120) -or ($mcol.R -eq 152)) { continue }   # MI's extra liquid-band tones
        if ($gr -eq $mr) { $same++ }
        if ([Br]::Nearest($GtLad, $gm.R) -eq $mr) { $mir++ }
        $T.n++
    }
    $T.same += $same; $T.mir += $mir
    Write-Output ('{0,-36} {1,-6} {2,5} {3,5} {4,7}  {5}' -f $n, $(if ($isGas) { 'GAS' } else { 'FLUID' }), $body.Count, $same, $mir, (($used.Keys | Sort-Object) -join ','))
}
Write-Output ''
Write-Output ("TOTAL cells {0}: identical {1} ({2:P1})  mirrored {3} ({4:P1})" -f $T.n, $T.same, ($T.same / $T.n), $T.mir, ($T.mir / $T.n))
