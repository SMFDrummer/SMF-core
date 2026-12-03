# Probe: exact alpha-mask and body-tone comparison between GregTech's 434 buckets and
# Modern Industrialization's 72. All heavy lifting in C# so the PS 5.1 parser stays out of the way.
# Tests three hypotheses for MI's body: identical / mirrored / vertically flipped.
# Read-only.
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$src = @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Text;

public class Bk {
    public string Name;
    public int[,] Px = new int[16, 16];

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
    // grey tone (0..255) or -1 for transparent, -999 for coloured
    public static int Tone(int[,] a, int x, int y) {
        var c = Color.FromArgb(a[x, y]);
        if (c.A == 0) return -1;
        if (c.R != c.G || c.G != c.B) return -999;
        return c.R;
    }
    public static string Ladder(int[,] a, List<int[]> cells) {
        var s = new SortedSet<int>();
        foreach (var c in cells) { int t = Tone(a, c[0], c[1]); if (t >= 0) s.Add(t); }
        return string.Join("/", s);
    }
    public static int Rank(int[] ladder, int v) { return Array.IndexOf(ladder, v); }
}
'@
Add-Type -TypeDefinition $src -ReferencedAssemblies 'System.Drawing', 'System.IO.Compression', 'System.IO.Compression.FileSystem'

$GtDir = '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu'

# ---------- GT ----------
$GtAlpha = @{}
$GtTone = @{}
foreach ($f in (Get-ChildItem $GtDir -Filter '*_bucket.png' -File)) {
    $px = [Bk]::LoadGt($f.FullName)
    $GtAlpha[$f.BaseName] = [Bk]::Alpha($px)
    $GtTone[$f.BaseName] = $px
}
$Groups = @{}
foreach ($k in $GtAlpha.Keys) { $m = $GtAlpha[$k]; if (-not $Groups.ContainsKey($m)) { $Groups[$m] = New-Object System.Collections.Generic.List[string] }; $Groups[$m].Add($k) }
Write-Output '===== GT alpha-mask groups ====='
foreach ($m in $Groups.Keys) { Write-Output ("  {0,4} buckets" -f $Groups[$m].Count); Write-Output ("       $m") }

# For each GT group: which opaque cells are COLOURED in at least one bucket (liquid) vs grey always (body)
Write-Output ''
Write-Output '===== per-group cell classification ====='
$LiquidCells = @{}
foreach ($m in $Groups.Keys) {
    $liq = New-Object System.Collections.Generic.List[int[]]
    $colouredAnywhere = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $anyCol = $false
            foreach ($k in $Groups[$m]) { if ([Bk]::Tone($GtTone[$k], $x, $y) -eq -999) { $anyCol = $true; break } }
            if ($anyCol) { $liq.Add(@($x, $y)); $colouredAnywhere++ }
        }
    }
    $LiquidCells[$m] = $liq
    Write-Output ("  group[{0} buckets]: coloured(=liquid) cells anywhere = {1}" -f $Groups[$m].Count, $colouredAnywhere)
}

# ---------- MI ----------
$Jar = 'D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar'
$MiAlpha = @{}
$MiPx = @{}
$zip = [System.IO.Compression.ZipFile]::OpenRead($Jar)
foreach ($e in ($zip.Entries | Where-Object { $_.FullName -like 'assets/modern_industrialization/textures/item/*_bucket.png' })) {
    $s = $e.Open(); $ms = New-Object System.IO.MemoryStream; $s.CopyTo($ms); $s.Dispose()
    $n = [System.IO.Path]::GetFileNameWithoutExtension($e.FullName)
    $px = [Bk]::LoadBytes($ms.ToArray())
    $MiAlpha[$n] = [Bk]::Alpha($px)
    $MiPx[$n] = $px
    $ms.Dispose()
}
$zip.Dispose()
$MiGroups = @{}
foreach ($k in $MiAlpha.Keys) { $m = $MiAlpha[$k]; if (-not $MiGroups.ContainsKey($m)) { $MiGroups[$m] = New-Object System.Collections.Generic.List[string] }; $MiGroups[$m].Add($k) }
Write-Output ''
Write-Output ('===== MI alpha-mask groups ({0} buckets) =====' -f $MiAlpha.Count)
foreach ($m in $MiGroups.Keys) { Write-Output ("  {0,4} buckets" -f $MiGroups[$m].Count); Write-Output ("       $m") }

Write-Output ''
Write-Output '===== does every MI alpha match some GT alpha? ====='
foreach ($m in $MiGroups.Keys) {
    if ($Groups.ContainsKey($m)) { Write-Output ("  MATCH  MI group of {0} == GT group of {1}" -f $MiGroups[$m].Count, $Groups[$m].Count) }
    else { Write-Output ("  NO MATCH for MI group of {0}" -f $MiGroups[$m].Count) }
}

# ---------- body comparison: identical / mirrored / flipped ----------
Write-Output ''
Write-Output '===== body drawing: MI vs GT (per-cell tone RANK, over the GT group''s grey-only cells) ====='
$res = @{}
foreach ($mm in $MiGroups.Keys) {
    # a GT group with the same alpha
    if (-not $Groups.ContainsKey($mm)) { continue }
    $gNames = $Groups[$mm]
    $liqCells = $LiquidCells[$mm]
    $bodyCells = New-Object System.Collections.Generic.List[int[]]
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $isLiq = $false
            foreach ($c in $liqCells) { if ($c[0] -eq $x -and $c[1] -eq $y) { $isLiq = $true; break } }
            if (-not $isLiq -and [Bk]::Tone($GtTone[$gNames[0]], $x, $y) -ge 0) { $bodyCells.Add(@($x, $y)) }
        }
    }
    Write-Output ("  MI group of {0}: GT twin {1} buckets, body cells (grey in GT) = {2}, GT liquid cells = {3}" -f $MiGroups[$mm].Count, $gNames.Count, $bodyCells.Count, $liqCells.Count)

    # body tone ladders actually used, per side, over the union of both groups
    $gtLadSet = New-Object System.Collections.Generic.SortedSet[int]
    $miLadSet = New-Object System.Collections.Generic.SortedSet[int]
    foreach ($c in $bodyCells) {
        foreach ($g in $gNames) { [void]$gtLadSet.Add([Bk]::Tone($GtTone[$g], $c[0], $c[1])) }
        foreach ($i in $MiGroups[$mm]) { [void]$miLadSet.Add([Bk]::Tone($MiPx[$i], $c[0], $c[1])) }
    }
    [int[]]$gtLad = @($gtLadSet); [int[]]$miLad = @($miLadSet)
    Write-Output ("      GT body tone ladder = {0}" -f ($gtLad -join ','))
    Write-Output ("      MI body tone ladder = {0}" -f ($miLad -join ','))

    # rank agreement over the same-name pairs, 3 orientations
    $pairs = 0; $idOK = 0; $mirOK = 0; $flipOK = 0; $tot = 0
    foreach ($i in $MiGroups[$mm]) {
        $g = $i
        if (-not $GtTone.ContainsKey($g)) { continue }
        $pairs++
        foreach ($c in $bodyCells) {
            $x = $c[0]; $y = $c[1]
            $mv = [Bk]::Tone($MiPx[$i], $x, $y)
            $mr = [Bk]::Rank($miLad, $mv)
            if ($mr -eq [Bk]::Rank($gtLad, [Bk]::Tone($GtTone[$g], $x, $y))) { $idOK++ }
            if ($mr -eq [Bk]::Rank($gtLad, [Bk]::Tone($GtTone[$g], 15 - $x, $y))) { $mirOK++ }
            if ($mr -eq [Bk]::Rank($gtLad, [Bk]::Tone($GtTone[$g], $x, 15 - $y))) { $flipOK++ }
            $tot++
        }
    }
    Write-Output ("      same-name pairs = {0}, cells = {1}:  identical {2}, mirrored {3}, vflipped {4}" -f $pairs, $tot, $idOK, $mirOK, $flipOK)
}
