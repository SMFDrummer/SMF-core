Add-Type -AssemblyName System.Drawing
$p = "run\resourcepacks\GregTech-Refreshed-SMF\assets\modern_industrialization\textures\item"
$g = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path ".refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu\textures\item\advanced_smd_transistor.png").Path)

$anim = @('5,5','6,6','7,7','9,4','10,5','11,6','4,5','5,6','6,7','8,4','9,5','10,6')
$animSet = @{}
foreach ($k in $anim) { $animSet[$k] = $true }

foreach ($n in @('and_gate','or_gate')) {
    Write-Host "=== $n : every frame, non-animated cells vs GT ==="
    $img = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path "$p\$n.png").Path)
    $frames = $img.Height / 16
    $allOk = $true
    for ($f = 0; $f -lt $frames; $f++) {
        $diff = 0
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                if ($animSet.ContainsKey("$x,$y")) { continue }
                if ($img.GetPixel($x, $f * 16 + $y).ToArgb() -ne $g.GetPixel($x, $y).ToArgb()) { $diff++ }
            }
        }
        if ($diff -gt 0) { $allOk = $false; "  frame $f : $diff differences" }
    }
    if ($allOk) { "  all $frames frames: non-animated cells identical to GT" }
    $img.Dispose()
    Write-Host ""
}
$g.Dispose()
