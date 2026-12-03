Add-Type -AssemblyName System.Drawing
$root = 'D:\IdeaProjects\SMF-core\.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu\textures\block\casings\voltage'
foreach ($t in @('lv', 'mv', 'hv', 'ev', 'uev')) {
    $p = Join-Path $root "$t\side.png"
    $b = [System.Drawing.Bitmap]::FromFile($p)
    $tone = @{}
    $sr = 0; $sg = 0; $sb = 0; $n = 0
    for ($y = 0; $y -lt $b.Height; $y++) {
        for ($x = 0; $x -lt $b.Width; $x++) {
            $c = $b.GetPixel($x, $y)
            if ($c.A -lt 200) { continue }
            $k = "$($c.R),$($c.G),$($c.B)"
            if ($tone.ContainsKey($k)) { $tone[$k]++ } else { $tone[$k] = 1 }
            $sr += $c.R; $sg += $c.G; $sb += $c.B; $n++
        }
    }
    $mean = "$([int]($sr/$n)),$([int]($sg/$n)),$([int]($sb/$n))"
    Write-Host ("{0}  {1}x{2}  mean {3}  tones {4}" -f $t, $b.Width, $b.Height, $mean, $tone.Count)
    $tone.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 4 | ForEach-Object { Write-Host ("     {0} x{1}" -f $_.Key, $_.Value) }
    $b.Dispose()
}
