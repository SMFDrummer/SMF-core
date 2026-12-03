Add-Type -AssemblyName System.Drawing
$p = "run\resourcepacks\GregTech-Refreshed-SMF\assets\modern_industrialization\textures\item"
$img = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path "$p\op_amp.png").Path)

Write-Host "=== op_amp LEFT strip (5,5)(6,6)(7,7) ==="
foreach ($pt in @(@(5,5),@(6,6),@(7,7))) {
    $vals = @()
    for ($f = 0; $f -lt 12; $f++) {
        $c = $img.GetPixel($pt[0], $f * 16 + $pt[1])
        $vals += "($($c.R),$($c.G),$($c.B))"
    }
    "  ({0},{1}) : {2}" -f $pt[0], $pt[1], ($vals -join ' ')
}

Write-Host ""
Write-Host "=== op_amp RIGHT strip (9,4)(10,5)(11,6) ==="
foreach ($pt in @(@(9,4),@(10,5),@(11,6))) {
    $vals = @()
    for ($f = 0; $f -lt 12; $f++) {
        $c = $img.GetPixel($pt[0], $f * 16 + $pt[1])
        $vals += "($($c.R),$($c.G),$($c.B))"
    }
    "  ({0},{1}) : {2}" -f $pt[0], $pt[1], ($vals -join ' ')
}

Write-Host ""
Write-Host "=== within each strip at a given frame, do the 3 cells differ? ==="
foreach ($f in @(0, 3, 6, 9)) {
    Write-Host ("  frame " + $f + ":")
    $l = @()
    foreach ($pt in @(@(5,5),@(6,6),@(7,7))) {
        $c = $img.GetPixel($pt[0], $f * 16 + $pt[1])
        $l += "($($pt[0]),$($pt[1]))=($($c.R),$($c.G),$($c.B))"
    }
    "    LEFT : " + ($l -join '   ')
    $r = @()
    foreach ($pt in @(@(9,4),@(10,5),@(11,6))) {
        $c = $img.GetPixel($pt[0], $f * 16 + $pt[1])
        $r += "($($pt[0]),$($pt[1]))=($($c.R),$($c.G),$($c.B))"
    }
    "    RIGHT: " + ($r -join '   ')
}
$img.Dispose()
