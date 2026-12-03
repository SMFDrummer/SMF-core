Add-Type -AssemblyName System.Drawing
$p = "run\resourcepacks\GregTech-Refreshed-SMF\assets\modern_industrialization\textures\item"
$img = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path "$p\or_gate.png").Path)
"or_gate: $($img.Width)x$($img.Height) = $($img.Height/16) frames"
Write-Host ""
$g = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path ".refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu\textures\item\advanced_smd_transistor.png").Path)

Write-Host "=== YOUR or_gate frame 0, mapped from the GT source ==="
$map = @{}
$counts = @{}
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $s = $g.GetPixel($x, $y)
        if ($s.A -le 16) { continue }
        $sk = "$($s.R),$($s.G),$($s.B)"
        $m = $img.GetPixel($x, $y)
        $mk = "$($m.R),$($m.G),$($m.B)"
        if (-not $map.ContainsKey($sk)) { $map[$sk] = @{} }
        if (-not $map[$sk].ContainsKey($mk)) { $map[$sk][$mk] = @() }
        $map[$sk][$mk] += "($x,$y)"
        if (-not $counts.ContainsKey($sk)) { $counts[$sk] = 0 }
        $counts[$sk]++
    }
}
foreach ($sk in ($counts.Keys | Sort-Object { [int](($_ -split ',')[0]) })) {
    "  src ({0,-16}) x{1}" -f $sk, $counts[$sk]
    foreach ($mk in ($map[$sk].Keys | Sort-Object)) {
        $cells = $map[$sk][$mk]
        "       -> ({0,-16}) x{1,-3} {2}" -f $mk, $cells.Count, ($cells -join ' ')
    }
}
$g.Dispose()
$img.Dispose()

Write-Host ""
Write-Host "=== RED cells only (R clearly leads G and B) ==="
$img2 = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path "$p\or_gate.png").Path)
$reds = @{}
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $img2.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        if (($c.R -gt $c.G + 20) -and ($c.R -gt $c.B + 20)) {
            $k = "$($c.R),$($c.G),$($c.B)"
            if (-not $reds.ContainsKey($k)) { $reds[$k] = @() }
            $reds[$k] += "($x,$y)"
        }
    }
}
foreach ($k in $reds.Keys) {
    "  ({0,-16}) x{1,-3} {2}" -f $k, $reds[$k].Count, ($reds[$k] -join ' ')
}
$img2.Dispose()
