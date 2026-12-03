# Probe: decide the bucket porting strategy.
#   1. every MI fluid's own colour peak (brightest opaque tone) and whether it is coloured at all
#   2. for the same-name same-mask fluids: does GregTech's hue AGREE with Modern Industrialization's?
#      (if it does, copying GregTech's bucket verbatim is safe; if it does not, the whole set has to
#      be repainted from MI's own ramp so neighbouring fluids stay in one family)
#   3. the per-mask averaged liquid template (white model), needed by the repaint fallback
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

public class BP {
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
        var sb = new System.Text.StringBuilder();
        for (int y = 0; y < 16; y++) { for (int x = 0; x < 16; x++) sb.Append(Color.FromArgb(a[x, y]).A > 0 ? '#' : '.'); sb.Append('|'); }
        return sb.ToString();
    }
    public static double Lum(Color c) { return 0.299 * c.R + 0.587 * c.G + 0.114 * c.B; }
    public static bool Grey(Color c) { return c.R == c.G && c.G == c.B; }
    // hue in degrees (0..360), saturation 0..1
    public static double Hue(Color c) {
        double r = c.R / 255.0, g = c.G / 255.0, b = c.B / 255.0;
        double mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b));
        double d = mx - mn;
        if (d < 1e-9) return -1;
        double h;
        if (mx == r) h = 60 * (((g - b) / d) % 6);
        else if (mx == g) h = 60 * (((b - r) / d) + 2);
        else h = 60 * (((r - g) / d) + 4);
        if (h < 0) h += 360;
        return h;
    }
    public static double Sat(Color c) {
        int mx = Math.Max(c.R, Math.Max(c.G, c.B)), mn = Math.Min(c.R, Math.Min(c.G, c.B));
        if (mx == 0) return 0;
        return (double)(mx - mn) / mx;
    }
    // brightest coloured opaque pixel, else brightest opaque pixel
    public static Color Peak(int[,] a) {
        Color best = Color.Empty; double bl = -1;
        Color bestAny = Color.Empty; double bl2 = -1;
        for (int y = 0; y < 16; y++) for (int x = 0; x < 16; x++) {
            var c = Color.FromArgb(a[x, y]);
            if (c.A == 0) continue;
            double l = Lum(c);
            if (l > bl2) { bl2 = l; bestAny = c; }
            if (!Grey(c) && l > bl) { bl = l; best = c; }
        }
        if (best == Color.Empty) return bestAny;
        return best;
    }
    public static string PeakInfo(int[,] a) {
        var c = Peak(a);
        int nCol = 0;
        var seen = new HashSet<int>();
        for (int y = 0; y < 16; y++) for (int x = 0; x < 16; x++) {
            var p = Color.FromArgb(a[x, y]);
            if (p.A == 0 || Grey(p)) continue;
            if (seen.Add(p.ToArgb())) nCol++;
        }
        return string.Format("{0,3},{1,3},{2,3} hue {3,6:F1} sat {4:F2} nCol {5,2}", c.R, c.G, c.B, Hue(c), Sat(c), nCol);
    }
}
'@
Add-Type -TypeDefinition $src -ReferencedAssemblies 'System.Drawing'

$GtDir = '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu'
$Jar = 'D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar'

$GtPx = @{}; $GtAlpha = @{}
foreach ($f in (Get-ChildItem $GtDir -Filter '*_bucket.png' -File)) {
    $px = [BP]::LoadGt($f.FullName)
    $GtPx[$f.BaseName] = $px
    $GtAlpha[$f.BaseName] = [BP]::Alpha($px)
}
$zip = [System.IO.Compression.ZipFile]::OpenRead($Jar)
$MiPx = @{}; $MiAlpha = @{}
foreach ($e in ($zip.Entries | Where-Object { $_.FullName -like 'assets/modern_industrialization/textures/item/*_bucket.png' })) {
    $s = $e.Open(); $ms = New-Object System.IO.MemoryStream; $s.CopyTo($ms); $s.Dispose()
    $n = [System.IO.Path]::GetFileNameWithoutExtension($e.FullName)
    $px = [BP]::LoadBytes($ms.ToArray()); $MiPx[$n] = $px; $MiAlpha[$n] = [BP]::Alpha($px)
    $ms.Dispose()
}
$zip.Dispose()

Write-Output '========== MI fluids: own colour peak =========='
foreach ($n in ($MiPx.Keys | Sort-Object)) {
    Write-Output ('  {0,-38} {1}' -f $n, [BP]::PeakInfo($MiPx[$n]))
}

Write-Output ''
Write-Output '========== same-name same-mask: GT peak vs MI peak =========='
$agree = 0; $disagree = 0; $rows = @()
foreach ($n in ($MiPx.Keys | Sort-Object)) {
    $g = $n
    if (-not $GtPx.ContainsKey($g)) { continue }
    if ($GtAlpha[$g] -ne $MiAlpha[$n]) { continue }
    $gp = [BP]::Peak($GtPx[$g]); $mp = [BP]::Peak($MiPx[$n])
    $gh = [BP]::Hue($gp); $mh = [BP]::Hue($mp)
    $dh = [math]::Abs($gh - $mh)
    if ($dh -gt 180) { $dh = 360 - $dh }
    $ok = ($gh -lt 0 -and $mh -lt 0) -or ($dh -le 30)
    if ($ok) { $agree++ } else { $disagree++ }
    $rows += [pscustomobject]@{ N = $n; G = ('{0,3},{1,3},{2,3}' -f $gp.R, $gp.G, $gp.B); M = ('{0,3},{1,3},{2,3}' -f $mp.R, $mp.G, $mp.B); DH = [math]::Round($dh, 1); OK = $ok }
}
foreach ($r in $rows) { Write-Output ('  {0,-36} GT {1}   MI {2}   dHue {3,6}  {4}' -f $r.N, $r.G, $r.M, $r.DH, $(if ($r.OK) { 'agree' } else { 'DIFFER' })) }
Write-Output ("  -> agree {0}, differ {1}" -f $agree, $disagree)
