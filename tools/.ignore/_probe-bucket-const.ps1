# Probe: collect the exact constants a bucket porter needs.
#   - the 28 liquid cells of each of GregTech's two bucket masks, sorted
#   - the 118 body cells (the rest of the 146 opaque cells)
#   - the two donor files' sizes and MD5s
#   - how many MI fluids fall in each of the three porting cases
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

public class Bq {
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
    public static bool Clean8(string path) {
        using (var b = new Bitmap(path)) {
            if (b.Width % 16 != 0 || b.Height % 16 != 0) return false;
            int s = b.Width / 16;
            for (int y = 0; y < b.Height; y++) for (int x = 0; x < b.Width; x++)
                if (b.GetPixel(x, y).ToArgb() != b.GetPixel((x / s) * s, (y / s) * s).ToArgb()) return false;
            return true;
        }
    }
}
'@
Add-Type -TypeDefinition $src -ReferencedAssemblies 'System.Drawing'

$GtDir = '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu'
$Jar = 'D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar'

$GtPx = @{}; $GtAlpha = @{}; $notClean = 0
foreach ($f in (Get-ChildItem $GtDir -Filter '*_bucket.png' -File)) {
    if (-not [Bq]::Clean8($f.FullName)) { $notClean++ }
    $px = [Bq]::LoadGt($f.FullName)
    $GtPx[$f.BaseName] = $px
    $GtAlpha[$f.BaseName] = [Bq]::Alpha($px)
}
Write-Output ("GT buckets = {0}   not a clean 8x upscale = {1}" -f $GtPx.Count, $notClean)

$byAlpha = @{}
foreach ($k in $GtAlpha.Keys) { $m = $GtAlpha[$k]; if (-not $byAlpha.ContainsKey($m)) { $byAlpha[$m] = New-Object System.Collections.Generic.List[string] }; $byAlpha[$m].Add($k) }

foreach ($m in $byAlpha.Keys) {
    $names = $byAlpha[$m]
    # liquid = opaque cell that is coloured in at least one bucket of this mask
    $liq = New-Object System.Collections.Generic.List[string]
    $body = New-Object System.Collections.Generic.List[string]
    $opaque = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $any = $false; $anyOp = $false
            foreach ($n in $names) {
                $arr = $GtPx[$n]
                $raw = $arr[$x, $y]
                $c = [System.Drawing.Color]::FromArgb($raw)
                if ($c.A -gt 0) { $anyOp = $true; if (-not [Bq]::Grey($c)) { $any = $true } }
            }
            if (-not $anyOp) { continue }
            $opaque++
            if ($any) { $liq.Add("$x,$y") } else { $body.Add("$x,$y") }
        }
    }
    $key = if ($liq.Contains('4,12')) { 'GAS' } else { 'FLUID' }
    Write-Output ''
    Write-Output ("==== {0} mask: {1} buckets, opaque {2}, liquid {3}, body {4} ====" -f $key, $names.Count, $opaque, $liq.Count, $body.Count)
    Write-Output ('  liquid: ' + ($liq -join ' '))
    Write-Output ('  body  : ' + ($body -join ' '))
    Write-Output ('  alpha : ' + $m)
}

Write-Output ''
Write-Output '==== donor files ===='
foreach ($d in @('steam_bucket.png', 'sulfuric_acid_bucket.png', 'argon_bucket.png', 'diesel_bucket.png')) {
    $p = Join-Path $GtDir $d
    $it = Get-Item $p
    Write-Output ('  {0,-28} {1,7} B  {2}' -f $d, $it.Length, (Get-FileHash $p -Algorithm MD5).Hash)
}

Write-Output ''
Write-Output '==== MI fluids: alpha group ===='
$zip = [System.IO.Compression.ZipFile]::OpenRead($Jar)
$groups = @{}
foreach ($e in ($zip.Entries | Where-Object { $_.FullName -like 'assets/modern_industrialization/textures/item/*_bucket.png' })) {
    $s = $e.Open(); $ms = New-Object System.IO.MemoryStream; $s.CopyTo($ms); $s.Dispose()
    $n = [System.IO.Path]::GetFileNameWithoutExtension($e.FullName)
    $px = [Bq]::LoadBytes($ms.ToArray())
    $a = [Bq]::Alpha($px)
    $k = if ($byAlpha.ContainsKey($a)) { 'GT-mask-' + $(if ($GtAlpha['steam_bucket'] -eq $a) { 'GAS' } else { 'FLUID' }) } else { 'NO-GT-MASK' }
    if (-not $groups.ContainsKey($k)) { $groups[$k] = New-Object System.Collections.Generic.List[string] }
    $groups[$k].Add($n)
    # painted cells = opaque, non-grey
    $painted = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $raw = $px[$x, $y]
            $c = [System.Drawing.Color]::FromArgb($raw)
            if ($c.A -gt 0 -and -not [Bq]::Grey($c)) { $painted++ }
        }
    }
    $ms.Dispose()
}
$zip.Dispose()
foreach ($k in $groups.Keys) { Write-Output ('  {0,-12} {1,3} fluids' -f $k, $groups[$k].Count) }

Write-Output ''
Write-Output '==== case split ===='
$direct = 0; $mismatch = 0; $nogt = 0; $mm = @()
foreach ($k in $groups.Keys) {
    foreach ($n in $groups[$k]) {
        if (-not $GtAlpha.ContainsKey($n)) { $nogt++; continue }
        if ($GtAlpha[$n] -eq ($GtAlpha['steam_bucket'])) {
            if ($k -eq 'GT-mask-GAS') { $direct++ } else { $mismatch++; $mm += $n }
        } else {
            if ($k -eq 'GT-mask-FLUID') { $direct++ } else { $mismatch++; $mm += $n }
        }
    }
}
Write-Output ("  gt-verbatim (same name, same mask) = {0}" -f $direct)
Write-Output ("  mask mismatch                      = {0}  ({1})" -f $mismatch, (($mm | Sort-Object) -join ' '))
Write-Output ("  no GT bucket at all                = {0}" -f $nogt)
