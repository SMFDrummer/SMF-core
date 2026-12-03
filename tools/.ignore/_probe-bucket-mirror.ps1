# Probe (C# heavy lifting, avoids the PS 5.1 two-dimensional-index-in-argument parser bug):
# is Modern Industrialization's own bucket body the SAME drawing as GregTech's, mirrored?
# Compares per-cell TONE RANK over the 118 invariant body cells, in both orientations.
# Read-only.
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem

$src = @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Linq;

public class BucketProbe {
    public static int[,] Load16(string path) {
        using (var b = new Bitmap(path)) {
            int sx = b.Width / 16, sy = b.Height / 16;
            var a = new int[16, 16];
            for (int y = 0; y < 16; y++) for (int x = 0; x < 16; x++) a[x, y] = b.GetPixel(x * sx, y * sy).ToArgb();
            return a;
        }
    }
    public static int[,] FromBytes(byte[] bytes) {
        using (var ms = new MemoryStream(bytes)) using (var b = new Bitmap(ms)) {
            var a = new int[16, 16];
            for (int y = 0; y < 16; y++) for (int x = 0; x < 16; x++) a[x, y] = b.GetPixel(x, y).ToArgb();
            return a;
        }
    }
    public static string Mask(int[,] a) {
        var sb = new System.Text.StringBuilder();
        for (int y = 0; y < 16; y++) { for (int x = 0; x < 16; x++) sb.Append(Color.FromArgb(a[x, y]).A > 0 ? '#' : '.'); sb.Append('|'); }
        return sb.ToString();
    }
    // Grey tone of a cell (0-255), or -1 when the cell is not grey / not opaque.
    public static int Tone(int[,] a, int x, int y) {
        var c = Color.FromArgb(a[x, y]);
        if (c.A == 0) return -1;
        if (c.R != c.G || c.G != c.B) return -999;
        return c.R;
    }
    // rank of a value inside a sorted ladder
    public static int Rank(int[] ladder, int v) { return Array.IndexOf(ladder, v); }
}
'@
Add-Type -TypeDefinition $src -ReferencedAssemblies 'System.Drawing', 'System.IO.Compression', 'System.IO.Compression.FileSystem'

$GtDir = '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu'
$Jar = 'D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar'

# ---- GT side ----
$Gt = @{}
foreach ($f in (Get-ChildItem $GtDir -Filter '*_bucket.png' -File)) {
    $Gt[$f.BaseName] = [BucketProbe]::Load16($f.FullName)
}
$GtByMask = @{}
foreach ($k in $Gt.Keys) {
    $m = [BucketProbe]::Mask($Gt[$k])
    if (-not $GtByMask.ContainsKey($m)) { $GtByMask[$m] = New-Object System.Collections.Generic.List[string] }
    $GtByMask[$m].Add($k)
}

# invariant body cells per mask (opaque + same value in every bucket of the group)
$BodyCells = @{}
foreach ($m in $GtByMask.Keys) {
    $cells = New-Object System.Collections.Generic.List[object]
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $set = New-Object System.Collections.Generic.HashSet[int]
            foreach ($k in $GtByMask[$m]) { [void]$set.Add($Gt[$k][$x, $y]) }
            if ($set.Count -eq 1) {
                $raw = $Gt[$GtByMask[$m][0]][$x, $y]
                if ([System.Drawing.Color]::FromArgb($raw).A -gt 0) { $cells.Add(@($x, $y)) }
            }
        }
    }
    $BodyCells[$m] = $cells
    Write-Output ("GT mask ({0} buckets): body cells = {1}" -f $GtByMask[$m].Count, $cells.Count)
}

# ---- MI side ----
$zip = [System.IO.Compression.ZipFile]::OpenRead($Jar)
$Mi = @{}
$MiBytes = @{}
foreach ($e in ($zip.Entries | Where-Object { $_.FullName -like 'assets/modern_industrialization/textures/item/*_bucket.png' })) {
    $s = $e.Open(); $ms = New-Object System.IO.MemoryStream; $s.CopyTo($ms); $s.Dispose()
    $Mi[[System.IO.Path]::GetFileNameWithoutExtension($e.FullName)] = [BucketProbe]::FromBytes($ms.ToArray())
    $ms.Dispose()
}
$zip.Dispose()
Write-Output ("MI buckets = {0}" -f $Mi.Count)

# ---- comparison ----
Write-Output ''
Write-Output 'name                                      mask  direct  mirrored'
$TotDirect = 0; $TotMirror = 0; $TotCells = 0; $N = 0
foreach ($n in ($Mi.Keys | Sort-Object)) {
    $gn = $n + '_bucket'
    if (-not $Gt.ContainsKey($gn)) { continue }
    $mm = [BucketProbe]::Mask($Mi[$n])
    if (-not $BodyCells.ContainsKey($mm)) { continue }
    $cells = $BodyCells[$mm]
    # MI's own tone ladder over the body cells, and GT's ladder
    $miSet = New-Object System.Collections.Generic.HashSet[int]
    $gtSet = New-Object System.Collections.Generic.HashSet[int]
    foreach ($c in $cells) { [void]$miSet.Add([BucketProbe]::Tone($Mi[$n], $c[0], $c[1])); [void]$gtSet.Add([BucketProbe]::Tone($Gt[$gn], $c[0], $c[1])) }
    [int[]]$miLad = @($miSet | Sort-Object)
    [int[]]$gtLad = @($gtSet | Sort-Object)
    $sameD = 0; $sameM = 0
    foreach ($c in $cells) {
        $x = $c[0]; $y = $c[1]
        $mir = 15 - $x
        $rv = [BucketProbe]::Tone($Mi[$n], $x, $y)
        $rDirect = [BucketProbe]::Tone($Gt[$gn], $x, $y)
        $rMirror = [BucketProbe]::Tone($Gt[$gn], $mir, $y)
        if ([BucketProbe]::Rank($miLad, $rv) -eq [BucketProbe]::Rank($gtLad, $rDirect)) { $sameD++ }
        if ([BucketProbe]::Rank($miLad, $rv) -eq [BucketProbe]::Rank($gtLad, $rMirror)) { $sameM++ }
    }
    $TotDirect += $sameD; $TotMirror += $sameM; $TotCells += $cells.Count; $N++
    Write-Output ('{0,-40} {1,4} {2,6}  {3,7}' -f $n, $cells.Count, $sameD, $sameM)
}
Write-Output ''
Write-Output ('fluids compared = {0}   direct = {1}/{2}   mirrored = {3}/{2}' -f $N, $TotDirect, $TotCells, $TotMirror)
